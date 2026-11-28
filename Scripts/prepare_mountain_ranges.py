#!/usr/bin/env python3
"""Build offline GMBA v2 mountain resources. pip install pyshp==2.3.1 shapely==2.0.7
Usage: python Scripts/prepare_mountain_ranges.py [--source inventory.zip]
Optional verified study facts come from Documentation/MountainRanges/*-evidence.json.
"""
import argparse,csv,hashlib,io,json,urllib.request,zipfile
from collections import Counter
from pathlib import Path
import shapefile
from shapely.geometry import shape,mapping,Polygon,MultiPolygon,box
from shapely import make_valid
from shapely.affinity import translate
ROOT=Path(__file__).resolve().parents[1]
URL='https://data.earthenv.org/mountains/standard/GMBA_Inventory_v2.0_standard.zip'

def polygon_parts(g):
    if g.geom_type=='Polygon':return [g]
    if hasattr(g,'geoms'):return [p for child in g.geoms for p in polygon_parts(child)]
    return []
def normalize(g):
    # Unwrap each ring before clipping and shifting to [-180,180], preserving holes.
    parts=[]
    for poly in polygon_parts(g):
        def ring(points,center=None):
            result=[]
            for x,y,*_ in points:
                ref=result[-1][0] if result else (center if center is not None else x)
                while x-ref>180:x-=360
                while x-ref < -180:x+=360
                result.append((x,y))
            return result
        outer=ring(poly.exterior.coords);center=sum(x for x,y in outer)/len(outer)
        p=Polygon(outer,[ring(r.coords,center) for r in poly.interiors])
        if not p.is_valid:p=make_valid(p)
        for delta in [-360,0,360]:
            clipped=translate(p,xoff=delta).intersection(box(-180,-90,180,90))
            parts.extend(polygon_parts(clipped))
    return MultiPolygon(parts) if len(parts)>1 else parts[0]
def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--source',type=Path);args=parser.parse_args()
    raw=args.source.read_bytes() if args.source else urllib.request.urlopen(URL,timeout=600).read()
    digest=hashlib.sha256(raw).hexdigest()
    manifest_path=ROOT/'Documentation/MountainRanges/source-manifest.json'
    if manifest_path.exists() and json.loads(manifest_path.read_text())['sha256']!=digest:raise ValueError('GMBA source checksum changed; review vintage before rebuilding')
    z=zipfile.ZipFile(io.BytesIO(raw))
    def part(ext):return io.BytesIO(z.read(next(n for n in z.namelist() if not n.startswith('__MACOSX') and n.lower().endswith(ext))))
    reader=shapefile.Reader(shp=part('.shp'),dbf=part('.dbf'),shx=part('.shx'))
    records={str(r['GMBA_V2_ID']):(index,r.as_dict()) for index,r in enumerate(reader.records())}
    selected=list(csv.DictReader((ROOT/'Documentation/MountainRanges/selection.csv').open()))
    source_ids={r['sourceID'] for r in selected};assert len(source_ids)==len(selected)
    ids={s:'mountain-gmba-'+s for s in source_ids}
    def evidence(name):
        p=ROOT/'Documentation/MountainRanges'/name
        return json.loads(p.read_text()) if p.exists() else {}
    metadata=evidence('metadata-evidence.json')
    catalog=[];features=[];audit=[]
    for item in selected:
        sid=item['sourceID'];index,record=records[sid];assert record['DBaseName']==item['sourceName'],sid
        assert record['Feature'] not in ['Mountain peak', 'Volcano'], (sid,record['Feature'])
        path=[s.strip() for s in record['Path_ID'].split('>')]
        ancestor_ids=[ids[s] for s in path[:-1] if s in source_ids]
        source=shape(reader.shape(index).__geo_interface__)
        geometry=normalize(source).simplify(.004,preserve_topology=True)
        if not geometry.is_valid:geometry=make_valid(geometry)
        parts=polygon_parts(geometry);assert parts and sum(p.area for p in parts)>0
        geometry=MultiPolygon(parts) if len(parts)>1 else parts[0]
        gid=ids[sid];info=metadata.get(gid,{})
        source_name=record['Name_EN'] or record['MapName']
        systems={'10001','11201','11300','11820','12031','12686','11400','12174','11123','12105','12218','11134','12120','12189'}
        feature_type='highland' if 'Highland' in record['Feature'] or 'Highlands' in record['MapName'] or sid=='16920' else 'mountainSystem' if sid in systems else 'mountainRange'
        continents=item['regions'].split(';')
        region_names={'europe':'Evropa','asia':'Asie','africa':'Afrika','northAmerica':'Severní Amerika','southAmerica':'Jižní Amerika','oceania':'Austrálie a Oceánie'}
        description=info.get('descriptionCs')
        if not description:description=('Rozsáhlý horský systém' if feature_type=='mountainSystem' else 'Vysočina' if feature_type=='highland' else 'Pohoří')+' v oblasti '+', '.join(region_names[c] for c in continents)+'.'
        catalog.append(dict(id=gid,geometryID=gid,sourceID=sid,nameCs=item['nameCs'],nameEn=source_name,regions=continents,
                            tier=item['tier'],parentID=ancestor_ids[-1] if ancestor_ids else None,ancestorIDs=ancestor_ids,
                            sourceParentID=path[-2] if len(path)>1 else None,hierarchyLevel=record['Hier_Lvl'],layer=len(ancestor_ids),
                            featureType=feature_type,sourcePath=record['Path'],countries=info.get('countriesCs') or [c.strip() for c in record['Countries'].split(',') if c.strip()],
                            highestPeak=info.get('highestPeak'),highestElevationMeters=info.get('highestElevationMeters'),descriptionCs=description,
                            wikidataID=record['WikiDataUR'].rsplit('/',1)[-1] if record['WikiDataUR'] else None,
                            sources=[v for v in [URL,record['WikiDataUR']]+info.get('sources',[]) if v]))
        def rounded(value):
            if isinstance(value,(list,tuple)):return [rounded(v) for v in value]
            return round(value,6) if isinstance(value,float) else value
        geo=mapping(geometry)
        geo=dict(type=geo['type'],coordinates=rounded(geo['coordinates']))
        assert shape(geo).is_valid, gid
        features.append(dict(type='Feature',properties=dict(id=gid),geometry=geo))
        audit.append(dict(id=gid,sourceName=record['DBaseName'],sourceFeature=record['Feature'],sourcePolygons=len(polygon_parts(source)),polygons=len(parts),valid=geometry.is_valid,sourceAreaDegrees=source.area,processedAreaDegrees=geometry.area))
    catalog.sort(key=lambda x:x['id']);features.sort(key=lambda x:x['properties']['id'])
    out=ROOT/'GeographyQuiz/Resources'
    (out/'mountain-ranges.json').write_text(json.dumps(catalog,ensure_ascii=False,indent=2)+'\n')
    (out/'mountain-maps.geojson').write_text(json.dumps(dict(type='FeatureCollection',features=features),separators=(',',':'))+'\n')
    manifest=dict(source=URL,doi='https://doi.org/10.48601/earthenv-t9k2-1407',version='GMBA Mountain Inventory v2.0 standard (2022)',sha256=digest,
                  license='CC BY 4.0',licenseURL='https://creativecommons.org/licenses/by/4.0/',
                  attribution='Snethlage MA, Geschke J, Ranipeta A, et al. (2022). A hierarchical inventory of the world’s mountains for global comparative mountain science. Scientific Data 9, 149. https://doi.org/10.1038/s41597-022-01256-y',
                  modifications='Selected named ranges; normalized antimeridian; repaired invalid geometry; topology-preserving simplification at 0.004 degrees. GMBA boundaries are approximate.',
                  uniqueRanges=len(catalog),memberships=sum(len(c['regions']) for c in catalog),layers=dict(Counter(c['layer'] for c in catalog)),
                  continents={c:dict(Counter(r['tier'] for r in catalog if c in r['regions'])) for c in ['europe','asia','africa','northAmerica','southAmerica','oceania']})
    manifest_path.write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n')
    (ROOT/'Documentation/MountainRanges/geometry-audit.json').write_text(json.dumps(audit,indent=2)+'\n')
    print(json.dumps(manifest,ensure_ascii=False,indent=2))
if __name__=='__main__':main()
