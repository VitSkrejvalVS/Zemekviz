#!/usr/bin/env python3
"""Adapt the authoritative 150-entry pack, recording all geography/media evidence.
Offline rebuild from cached sources; optional --source-dir performs Natural Earth checks.
"""
import argparse
import csv
import hashlib
import io
import json
import math
import re
import shutil
import unicodedata
import zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
PACK=ROOT/'zemekviz_natural_wonders_codex'
DOC=ROOT/'Documentation/NaturalWonders'
REGIONS={'europe':'europe','asia':'asia','africa':'africa','north-america':'northAmerica','south-america':'southAmerica','oceania':'oceania'}
def normalized(value):
    s=''.join(c for c in unicodedata.normalize('NFKD',value).lower() if not unicodedata.combining(c))
    s=re.sub(r'\b(mount|mountains|mountain|mt|the|glacier|desert)\b','',s)
    return ''.join(c for c in s if c.isalnum())
def km(a,b):
    lat1,lon1=map(math.radians,a);lat2,lon2=map(math.radians,b)
    h=math.sin((lat2-lat1)/2)**2+math.cos(lat1)*math.cos(lat2)*math.sin((lon2-lon1)/2)**2
    return 12742*math.asin(min(1,math.sqrt(h)))
def source_features(directory):
    if directory is None:return [],[]
    import shapefile
    from shapely.geometry import shape
    features,manifest=[],[]
    archives=['ne_10m_geography_regions_elevation_points','ne_10m_geography_regions_points','ne_10m_geography_regions_polys','ne_10m_glaciated_areas']
    for name in archives:
        path=directory/(name+'.zip')
        if not path.is_file():raise FileNotFoundError(path)
        stem=path.stem
        with zipfile.ZipFile(path) as archive:
            reader=shapefile.Reader(shp=io.BytesIO(archive.read(stem+'.shp')),dbf=io.BytesIO(archive.read(stem+'.dbf')))
            for item in reader.iterShapeRecords():
                data={k.lower():v for k,v in item.record.as_dict().items()}
                features.append((data,shape(item.shape.__geo_interface__),stem))
            version=archive.read(stem+'.VERSION.txt').decode().strip()
        manifest.append(dict(id=stem,version=version,sha256=hashlib.sha256(path.read_bytes()).hexdigest(),url='https://naturalearth.s3.amazonaws.com/10m_physical/'+path.name,license='Public domain'))
    return features,manifest

def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--source-dir',type=Path)
    args=parser.parse_args()
    assert 222 < km((0,179),(0,-179)) < 223
    assert normalized('Mount Kīlauea') == normalized('Kilauea')
    seed=json.loads((PACK/'natural_wonders_catalog.json').read_text())['entries']
    names=json.loads((DOC/'czech-names.json').read_text())
    refs=json.loads((DOC/'wikimedia-geography.json').read_text())
    photos_path=PACK/'sourced_photos/photo_attributions.json'
    photos=json.loads(photos_path.read_text())['photos'] if photos_path.exists() else {}
    features,manifest=source_features(args.source_dir)
    prior=json.loads((DOC/'geo-evidence.json').read_text()) if (DOC/'geo-evidence.json').exists() else {}
    results=[];evidence={};corrections=[]
    assert len(seed)==150 and set(names)=={e['id'] for e in seed}
    for entry in seed:
        e=dict(entry);ident=e['id'];ref=refs.get(ident,{})
        review=dict(status='pending',sources=[],notes='Supplied provisional anchor retained; independent feature extent/coordinate review still pending.')
        if ident=='north-america-greenland-ice-sheet':
            e['anchor']=dict(e['anchor'],longitude=-46.0)
            corrections.append(dict(id=ident,original=entry['anchor'],corrected=e['anchor'],reason='Representative point moved west inside the same ice sheet and existing North America map window; not a centroid.',source='ne_10m_glaciated_areas'))
        # The supplied Cape of Good Hope point is Cape Point, a different headland.
        if ident=='africa-cape-of-good-hope':
            e['anchor']=dict(e['anchor'],latitude=-34.358055555556,longitude=18.471944444444)
            review=dict(status='corrected_source_cross_checked',sources=[ref['wikidataURL'],'https://www.sanparks.org/parks/table-mountain/what-to-do/attractions/cape-of-good-hope-cape-point'],notes='Corrected Cape Point / Cape of Good Hope conflation to the Cape of Good Hope headland coordinate; public coordinate precision is not a survey claim.')
            corrections.append(dict(id=ident,original=entry['anchor'],corrected=e['anchor'],reason=review['notes'],source=review['sources']))
        if ident=='oceania-to-sua-ocean-trench':
            e['anchor']=dict(e['anchor'],latitude=-14.04392,longitude=-171.56229)
            review=dict(status='corrected_official_map_checked',sources=['https://www.samoa.travel/plan-book/activities/to-sua-ocean-trench/'],notes='Samoa Tourism Authority listing embeds its location map at -14.04392, -171.56229, beside Lotofaga on the south coast of Upolu. Supplied inland/eastern anchor corrected; map coordinate is not a survey claim.')
            corrections.append(dict(id=ident,original=entry['anchor'],corrected=e['anchor'],reason=review['notes'],source=review['sources']))
        point=(e['anchor']['latitude'],e['anchor']['longitude'])
        comparisons=[]
        for record,geometry,source in features:
            is_ice=ident=='north-america-greenland-ice-sheet' and source=='ne_10m_glaciated_areas'
            qid=record.get('wikidataid')
            source_name=normalized(record.get('name','') or '')
            name_match=bool(source_name) and source_name in {normalized(e['name']),normalized(ref.get('title',''))}
            if not (is_ice or name_match or qid and qid==ref.get('qid')):continue
            if geometry.geom_type in ['Polygon','MultiPolygon']:
                from shapely.geometry import Point
                if geometry.covers(Point(point[1],point[0])):
                    review=dict(status='natural_earth_area_checked',sources=['https://www.naturalearthdata.com/downloads/10m-physical-vectors/10m-physical-labels/'],notes=f'Anchor inside named cartographic feature ({record.get("name") or "Greenland ice sheet"}); {source}. Natural Earth boundaries are generalized, not authoritative surveyed boundaries.')
                    comparisons.append(dict(source=source,ne_id=record.get('ne_id'),name=record.get('name'),contains=True))
            elif geometry.geom_type=='Point' and e['anchor']['kind']=='specific':
                separation=km(point,(geometry.y,geometry.x))
                if separation<=2:
                    review=dict(status='natural_earth_point_checked',sources=['https://www.naturalearthdata.com/downloads/10m-physical-vectors/10m-physical-labels/'],notes=f'Named Natural Earth landmark/elevation point within {separation:.3f} km; {source}. Seed retained.')
                    comparisons.append(dict(source=source,ne_id=record.get('ne_id'),name=record.get('name'),distanceKm=separation))
        if review['status']=='pending' and ref.get('qid') and not ref.get('isDisambiguation'):
            coordinates=ref.get('wikidataCoordinates') or []
            if coordinates:
                separation=min(km(point,(c['latitude'],c['longitude'])) for c in coordinates)
                if e['anchor']['kind']=='specific' and separation<=2:
                    review=dict(status='wikimedia_coordinate_cross_checked',sources=[ref['wikidataURL'],ref['sourceURL']],notes=f'Named Wikimedia coordinates within {separation:.3f} km. These references may share data; an independent authoritative point audit remains outstanding.')
                else:
                    review['sources']=[ref['wikidataURL'],ref['sourceURL']]
                    review['notes']+=f' Named reference point differs by {separation:.1f} km; a region reference point is not proof that a representative anchor lies within its boundary.'
        if not features and ident in prior and ident not in {'africa-cape-of-good-hope','oceania-to-sua-ocean-trench'}:review=prior[ident]['review']
        evidence[ident]=dict(review=review,naturalEarth=comparisons if features else prior.get(ident,{}).get('naturalEarth',[]),reference=ref.get('wikidataURL'))
        e['continent']=REGIONS[e['continent']];e['nameCs']=names[ident];e['geoReview']=review
        e.pop('photoSearchQuery',None)
        photo=photos.get(ident)
        if photo:
            filename=Path(photo['localAsset']).name
            source=PACK/'sourced_photos'/photo['localAsset']
            assert hashlib.sha256(source.read_bytes()).hexdigest()==photo['sha256']
            asset='wonder-photo-'+ident
            image_set=ROOT/'GeographyQuiz/Resources/Assets.xcassets'/(asset+'.imageset');image_set.mkdir(parents=True,exist_ok=True)
            shutil.copyfile(source,image_set/filename)
            (image_set/'Contents.json').write_text(json.dumps(dict(images=[dict(filename=filename,idiom='universal')],info=dict(author='xcode',version=1)),indent=2)+'\n')
            e['photo']=dict(localAsset=asset,workTitle=photo['workTitle'] or photo['fileTitle'].removeprefix('File:'),author=photo['author'],attribution=photo.get('attribution'),sourcePage=photo['sourcePage'],licenseName=photo['licenseName'],licenseUrl=photo['licenseUrl'].rstrip('/')+'/',changes='Zmenšený náhled Wikimedia; bez ořezu a dalších obrazových úprav.',sha256=photo['sha256'])
        else:e['photo']=None
        results.append(e)
    (ROOT/'GeographyQuiz/Resources/natural-wonders.json').write_text(json.dumps(results,ensure_ascii=False,indent=2)+'\n')
    (DOC/'geo-evidence.json').write_text(json.dumps(evidence,ensure_ascii=False,indent=2)+'\n')
    (DOC/'anchor-corrections.json').write_text(json.dumps(corrections,ensure_ascii=False,indent=2)+'\n')
    if manifest:(DOC/'natural-earth-sources.json').write_text(json.dumps(manifest,indent=2)+'\n')
    with (PACK/'geo_anchor_review.csv').open(encoding='utf-8-sig') as file:rows=list(csv.DictReader(file))
    for row,e in zip(rows,results):
        assert row['id']==e['id']
        review=e['geoReview'];row.update(verificationStatus=review['status'],verifiedLatitude=e['anchor']['latitude'] if review['status']!='pending' else '',verifiedLongitude=e['anchor']['longitude'] if review['status']!='pending' else '',sourceURL=' | '.join(review['sources']),reviewNotes='Reviewed 2026-11-22 by Codex. '+review['notes'])
    with (PACK/'geo_anchor_review.csv').open('w',newline='') as file:
        writer=csv.DictWriter(file,fieldnames=list(rows[0]),lineterminator='\n');writer.writeheader();writer.writerows(rows)
    with (PACK/'natural_wonders_review.csv').open(encoding='utf-8-sig') as file:photo_rows=list(csv.DictReader(file))
    for row in photo_rows:row['photoStatus']='approved' if row['id'] in photos else 'pending'
    with (PACK/'natural_wonders_review.csv').open('w',newline='') as file:
        writer=csv.DictWriter(file,fieldnames=list(photo_rows[0]),lineterminator='\n');writer.writeheader();writer.writerows(photo_rows)
    print('Prepared',len(results),'entries,',sum(e['photo'] is not None for e in results),'approved photos')
    from collections import Counter
    print(Counter(e['geoReview']['status'] for e in results))
if __name__=='__main__':main()
