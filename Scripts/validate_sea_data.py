#!/usr/bin/env python3
"""Independent 65+25 sea inventory, provenance, topology and marine-sample audit.
Requires the existing Shapely 2.0.7 dependency; no runtime dependency.
"""
import collections
import csv
import gzip
import hashlib
import json
import math
from pathlib import Path
from shapely import make_valid, union_all
from shapely.geometry import Point, shape

ROOT=Path(__file__).resolve().parents[1]

def validate():
    resource=ROOT/'GeographyQuiz/Resources/sea-maps.geojson'
    features=json.loads(resource.read_bytes())['features']
    reference=json.loads((ROOT/'Tests/reference-seas.json').read_text())
    additions=list(csv.DictReader((ROOT/'Documentation/SeaSources/additions.csv').open()))
    manifest=json.loads((ROOT/'Documentation/SeaSources/manifest.json').read_text())
    errors=[]
    def check(value,message):
        if not value:errors.append(message)
    by={f['properties']['id']:f for f in features}
    expected={r['id'] for r in reference['originals']}|{r['id'] for r in reference['additions']}
    check(len(features)==len(by)==90 and set(by)==expected,'90 unique original/addition IDs')
    check(len({f['properties']['nameCs'] for f in features})==90,'unique Czech names')
    check(len(additions)==25 and {r['id'] for r in additions}=={r['id'] for r in reference['additions']},'canonical CSV inventory')
    for old in reference['originals']:
        f=by[old['id']]
        check(all(f['properties'][key]==old[key] for key in ['id','nameCs','regions']),old['id']+': original metadata changed')
        digest=hashlib.sha256(json.dumps(f['geometry'],sort_keys=True,separators=(',',':')).encode()).hexdigest()
        check(digest==old['geometrySHA256'],old['id']+': original geometry changed')
    land=union_all([make_valid(shape(f['geometry'])) for f in json.loads((ROOT/'GeographyQuiz/Resources/country-maps.geojson').read_text())['features']])
    for row in reference['additions']:
        f=by[row['id']];g=f['geometry'];polygon=shape(g)
        check(g['type']=='MultiPolygon' and not polygon.is_empty and polygon.is_valid,row['id']+': invalid polygon')
        check(all(len(ring)>=4 and ring[0]==ring[-1] and all(len(p)==2 and all(math.isfinite(v) for v in p) and -180<=p[0]<=180 and -90<=p[1]<=90 for p in ring) for part in g['coordinates'] for ring in part),row['id']+': ring/coordinate validity')
        check(polygon.contains(Point(row['coordinate'])) and not land.covers(Point(row['coordinate'])),row['id']+': sample is not marine interior')
        source=next(s for s in manifest['additions'] if s['id']==row['id'])
        check(source['provider']=='Natural Earth' and source['license']=='Public domain' and bool(source['sourceIDs']) and len(source['sourceSHA256'])==64,row['id']+': provenance/license')
        canonical=next(r for r in additions if r['id']==row['id'])
        check(f['properties']['nameCs']==canonical['name_cs'] and f['properties']['regions']==canonical['regions'].split(';'),row['id']+': canonical metadata mismatch')
    check(manifest['catalogSHA256']==hashlib.sha256(resource.read_bytes()).hexdigest(),'manifest catalog checksum')
    names={'marine50':'ne_50m_geography_marine_polys.geojson','marine10':'ne_10m_geography_marine_polys.geojson','scotia':'scotia.json','celtic':'celtic.json','argentine':'argentine.geojson'}
    for key,name in names.items():
        raw=gzip.decompress((ROOT/'Documentation/SeaSources/inputs'/(name+'.gz')).read_bytes())
        check(hashlib.sha256(raw).hexdigest()==manifest['inputs'][key],name+': cached input checksum')
    counts=collections.Counter(r for f in features for r in f['properties']['regions'])
    americas={f['properties']['id'] for f in features if set(f['properties']['regions'])&{'northAmerica','southAmerica'}}
    check(len(americas)==18,'merged Americas unique pool')
    report=dict(passed=not errors,total=len(features),added=25,originalsPreserved=65,regionalCounts=dict(counts),mergedAmericas=len(americas),errors=errors,
                geographicalLimitations=['Gulf of Venezuela uses a documented headland/coastal-arc derivation; Natural Earth coastline snaps are generalized by approximately 2.4/3.8 km.','Great Australian Bight and Gulf of Guinea follow the named Natural Earth marine-area conventions.'],licensingBlockers=[])
    (ROOT/'Documentation/SeaSources/validation.json').write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n')
    print(json.dumps(report,ensure_ascii=False,indent=2))
    return not errors

if __name__=='__main__':
    raise SystemExit(0 if validate() else 1)
