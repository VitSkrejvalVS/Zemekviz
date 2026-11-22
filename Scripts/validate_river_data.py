#!/usr/bin/env python3
"""Independent catalog, WGS84 chainage, visibility and pin collision audit.
Full acceptance is the default. --allow-partial validates an explicitly incomplete build.
"""
import argparse
import csv
import hashlib
import json
import math
import sys
from collections import Counter
from pathlib import Path
from pyproj import Geod

ROOT=Path(__file__).resolve().parents[1]
GEOD=Geod(ellps='WGS84')
QUOTAS={'europe':[20,30,30],'asia':[25,35,30],'africa':[15,25,20],
        'northAmerica':[20,25,25],'southAmerica':[15,20,15],'oceania':[10,10,10]}
TIERS=['easy','medium','hard']
# Independent copy of the app's fixed geographic windows and projection centers.
MAPS={'europe':(-27,65,33,82,20,55),'asia':(25,180,-12,83,100,36),
 'africa':(-26,64,-36,38,20,0),'northAmerica':(-190,-45,4,84,-110,43),
 'southAmerica':(-92,-32,-58,14,-62,-20),'oceania':(110,218,-50,31,162,-14)}

def project(point,region):
    w,e,s,n,lon0,lat0=MAPS[region]
    lon,lat=point
    delta=math.radians((lon-lon0+180)%360-180)
    phi,phi0=math.radians(lat),math.radians(lat0)
    k=math.sqrt(2/(1+math.sin(phi0)*math.sin(phi)+math.cos(phi0)*math.cos(phi)*math.cos(delta)))
    return k*math.cos(phi)*math.sin(delta),-k*(math.cos(phi0)*math.sin(phi)-math.sin(phi0)*math.cos(phi)*math.cos(delta))

def bounds(region):
    w,e,s,n,*_=MAPS[region]
    points=[]
    for i in range(41):
        f=i/40
        points += [project([w+(e-w)*f,s],region),project([w+(e-w)*f,n],region),
                   project([w,s+(n-s)*f],region),project([e,s+(n-s)*f],region)]
    return min(x for x,y in points),min(y for x,y in points),max(x for x,y in points),max(y for x,y in points)

def scale(region,size):
    a,b,c,d=bounds(region)
    return min((size[0]-20)/(c-a),(size[1]-20)/(d-b))

def nearest_chainage(points,pin):
    """Find nearest geodesic point independently via bounded 1D minimization."""
    total=0; nearest=(float('inf'),0)
    for a,b in zip(points,points[1:]):
        az,_,length=GEOD.inv(*a,*b)
        if not length>0: raise ValueError('zero-length segment')
        def separation(meters):
            x,y,_=GEOD.fwd(*a,az,meters)
            return GEOD.inv(x,y,*pin)[2]
        lo,hi=0,length
        for _ in range(44):
            left=lo+(hi-lo)/3;right=hi-(hi-lo)/3
            if separation(left)<separation(right): hi=right
            else: lo=left
        along=(lo+hi)/2
        candidate=(separation(along),total+along)
        if candidate[0]<nearest[0]:nearest=candidate
        total+=length
    return nearest[0],nearest[1]/total,total

def validate(allow_partial=False):
    catalog=json.loads((ROOT/'GeographyQuiz/Resources/rivers.json').read_text())
    collection=json.loads((ROOT/'GeographyQuiz/Resources/river-maps.geojson').read_text())
    reference=json.loads((ROOT/'Tests/reference-rivers.json').read_text())
    expected={r['id']:r for r in reference}
    errors=[]
    def check(value,message):
        if not value:errors.append(message)
    check(len(reference)==380 and len(expected)==380,'reference must contain 380 unique IDs')
    for region,values in QUOTAS.items():
        for tier,count in zip(TIERS,values):
            check(sum(r['continent']==region and r['tier']==tier for r in reference)==count,f'reference quota {region}/{tier}')
    features=collection['features']
    check(all(f.get('type')=='Feature' for f in features),'GeoJSON feature type')
    geometry={f['properties']['id']:f['geometry'] for f in features}
    check(collection['type']=='FeatureCollection','GeoJSON collection type')
    check(len(geometry)==len(features),'duplicate geometry IDs')
    ids={r['id'] for r in catalog}
    check(len(ids)==len(catalog),'duplicate catalog IDs')
    check(set(geometry)==ids,'geometry/catalog mismatch')
    check(len({r['nameCs'] for r in catalog})==len(catalog),'duplicate Czech names')
    check(len({r['sourceID'] for r in catalog})==len(catalog),'duplicate geographic identities')
    manifest=json.loads((ROOT/'Documentation/RiverSources/manifest.json').read_text())
    editorial_path=ROOT/'Documentation/RiverSources/editorial-mainstems.json'
    editorial=json.loads(editorial_path.read_text())
    check(manifest['editorialMainstems']['sha256']==hashlib.sha256(editorial_path.read_bytes()).hexdigest(),'editorial provenance checksum')
    check(set(manifest['editorialMainstems']['ids'])==set(editorial)<=ids,'editorial rivers missing from catalog')
    original_audit=json.loads((ROOT/'Documentation/RiverSources/major-river-audit.json').read_text())
    check(set(editorial)=={r['id'] for r in original_audit},'original Easy audit inventory mismatch')
    labels=json.loads((ROOT/'Documentation/RiverSources/czech-labels.json').read_text())
    check(manifest['nameSource']['license']=='CC0' and manifest['nameSource']['sha256']==hashlib.sha256((ROOT/'Documentation/RiverSources/czech-labels.json').read_bytes()).hexdigest(),'Czech name provenance checksum')
    source_ids={s['id'] for s in manifest['sources'] if s['license']=='Public domain' and len(s['sha256'])==64}
    for r in catalog:
        rid=r['id'];ref=expected.get(rid)
        check(ref is not None and (ref['continent'],ref['tier'])==(r['continent'],r['tier']),rid+': reference mismatch')
        check(bool(r['nameCs'].strip()) and r['license']=='Public domain' and set(r['sources'])<=source_ids and bool(r['sourceFeatures']),rid+': name/provenance')
        if r['sourceID'] in labels:check(r['nameCs']==labels[r['sourceID']],rid+': Czech label mismatch')
        g=geometry[rid]
        paths=[g['coordinates']] if g['type']=='LineString' else g['coordinates'] if g['type']=='MultiLineString' else []
        check(bool(paths) and all(len(p)>=2 for p in paths),rid+': empty or unsupported line')
        for a,b in zip(paths,paths[1:]):check(a[-1]==b[0],rid+': disconnected multipart')
        points=paths[0]+[v for p in paths[1:] for v in p[1:]] if paths else []
        check(all(len(p)==2 and all(math.isfinite(x) for x in p) and -180<=p[0]<=180 and -90<=p[1]<=90 for p in points),rid+': coordinate range')
        if len(points)<2:continue
        check(all(0<GEOD.inv(*a,*b)[2]<=100000 for a,b in zip(points,points[1:])),rid+': zero or discontinuous segment')
        pin=r['pin'];distance,fraction,length=nearest_chainage(points,pin['coordinate'])
        check(distance<=1,rid+': pin not on unsimplified geodesic line')
        check(abs(fraction-pin['fractionAlongMainstem'])<1e-6,rid+': chainage fraction mismatch')
        check(abs(length-r['mainstemLengthMeters'])<1,rid+': length mismatch')
        f=pin['fractionAlongMainstem']
        check(0.35<=f<=0.65 and (f==0.5 or pin['manuallyAdjusted'] and bool(pin['overrideReason'])),rid+': pin override')
        w,e,s,n,c,_=MAPS[r['continent']];lon,lat=pin['coordinate'];lon=c+(lon-c+180)%360-180
        check(w<=lon<=e and s<=lat<=n,rid+': invisible pin')
    collision_report=[]
    for region in QUOTAS:
        for tier in ['all']+TIERS:
            selected=[r for r in catalog if r['continent']==region and (tier=='all' or r['tier']==tier)]
            for size in [(346,220),(390,500),(800,550)]:
                collisions=0;unresolved=[]
                for i,a in enumerate(selected):
                    p=project(a['pin']['coordinate'],region)
                    for b in selected[i+1:]:
                        q=project(b['pin']['coordinate'],region)
                        separation=math.dist(p,q)*scale(region,size)
                        if separation<44:collisions+=1
                        if separation*96<44:unresolved.append([a['id'],b['id']])
                check(not unresolved,f'{region}/{tier}/{size}: unexpandable pins {unresolved}')
                collision_report.append(dict(region=region,tier=tier,size=size,overviewCollisions=collisions,unexpandable=unresolved))
    missing=sorted(set(expected)-ids)
    full=not missing and len(catalog)==380
    report=dict(validatedPlayable=len(catalog),required=380,fullContentComplete=full,counts={region:{tier:sum(r['continent']==region and r['tier']==tier for r in catalog) for tier in TIERS} for region in QUOTAS},missingIDs=missing,errors=errors,collisions=collision_report)
    (ROOT/'Documentation/river-validation.json').write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n')
    lines=['# Rivers validation','',f'Playable connected cartographic records: **{len(catalog)} / 380**. Full-content acceptance: **'+('PASS' if full and not errors else 'FAIL')+'**.','',
      'Natural Earth geometry is cartographically generalized. All Easy-tier candidates are included using explicit reviewed path selections and documented approximate endpoint joins where needed; see `RiverSources/editorial-mainstems.json`. Anchors describe mapped extents, not surveyed physical headwaters. Unresolved Medium/Hard candidates remain excluded.','',
      '| Region | Easy | Medium | Hard | Total |','|---|---:|---:|---:|---:|']
    for region,counts in report['counts'].items():lines.append('| '+region+' | '+' | '.join(str(counts[t]) for t in TIERS)+' | '+str(sum(counts.values()))+' |')
    lines+=['','## Checks','',f'- Runtime dataset errors: {len(errors)}.',f'- Missing candidates: {len(missing)}; per-ID causes in `RiverSources/manifest.json`.',
      '- Geodesic chainage checked independently by nearest-point minimization against every unsimplified segment (1 m tolerance).',
      '- Collision checks: all six regions, all four filters, 346×220 / 390×500 / 800×550 map sizes, overview and maximum zoom 96.',
      '- Overlapping overview targets are clusters; every included pair must separate at maximum zoom.',
      '- Full 380-content validation deliberately exits nonzero until all quotas are filled.','']
    lines+=['- '+e for e in errors]
    (ROOT/'Documentation/RIVERS-VALIDATION.md').write_text('\n'.join(lines))
    print(json.dumps({k:report[k] for k in ['validatedPlayable','fullContentComplete','counts','errors']},ensure_ascii=False,indent=2))
    if not allow_partial and not full:
        print(f"FULL CONTENT VALIDATION FAILED: {len(catalog)}/380 playable; {len(missing)} candidate IDs still missing. See RiverSources/manifest.json for exact causes.", file=sys.stderr)
    return not errors and (allow_partial or full)

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--allow-partial',action='store_true')
    raise SystemExit(0 if validate(p.parse_args().allow_partial) else 1)
