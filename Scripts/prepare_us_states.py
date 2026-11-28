#!/usr/bin/env python3
"""Prepare the offline map: Python 3.9+, pip install pyshp==2.3.1.

Usage: python Scripts/prepare_us_states.py [--source /path/to/cb_2024_us_state_5m.zip]
No additional simplification: retain Census 1:5m shared borders, holes and islands.
Coordinates are preprojected spherical LAEA, matching the existing map projection.
"""
import argparse
import csv
import hashlib
import io
import json
import math
from pathlib import Path
import urllib.request
import zipfile
import shapefile

ROOT = Path(__file__).resolve().parents[1]
URL = 'https://www2.census.gov/geo/tiger/GENZ2024/shp/cb_2024_us_state_5m.zip'

def project(lon, lat, center):
    phi, phi0 = math.radians(lat), math.radians(center[1])
    delta = math.radians((lon - center[0] + 180) % 360 - 180)
    k = math.sqrt(2 / (1 + math.sin(phi0)*math.sin(phi) + math.cos(phi0)*math.cos(phi)*math.cos(delta)))
    return [k*math.cos(phi)*math.sin(delta), -k*(math.cos(phi0)*math.sin(phi)-math.sin(phi0)*math.cos(phi)*math.cos(delta))]

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source', type=Path)
    args = parser.parse_args()
    raw = args.source.read_bytes() if args.source else urllib.request.urlopen(URL, timeout=60).read()
    expected_sha256 = 'c9db0e395c11a1f94a8017fde4f4c7cbee1dca6eb37ba8f1ccaab927df70885f'
    if hashlib.sha256(raw).hexdigest() != expected_sha256:
        raise ValueError('Source differs from reviewed Census 2024 archive; review and update the pinned checksum first')
    archive = zipfile.ZipFile(io.BytesIO(raw))
    def part(ext):
        return io.BytesIO(archive.read(next(n for n in archive.namelist() if n.endswith(ext))))
    reader = shapefile.Reader(shp=part('.shp'), shx=part('.shx'), dbf=part('.dbf'))
    with (ROOT/'Documentation/USStates/catalog-editorial.csv').open() as file:
        editorial = {r['usps']: r for r in csv.DictReader(file)}
    assert len(editorial) == 50
    catalog, features = [], []
    for record in reader.iterShapeRecords():
        props = record.record.as_dict()
        code = props['STUSPS']
        if code not in editorial:
            continue
        state = dict(editorial[code], id='US-'+code, iso3166_2='US-'+code, nameEn=props['NAME'],
                     areaKm2=round((int(props['ALAND'])+int(props['AWATER']))/1e6, 3))
        catalog.append(state)
        geo = record.shape.__geo_interface__
        polygons = geo['coordinates'] if geo['type'] == 'MultiPolygon' else [geo['coordinates']]
        center = (-154, 64) if code == 'AK' else (-157, 20.5) if code == 'HI' else (-96, 38)
        projected = [[[project(*point[:2], center) for point in ring] for ring in polygon] for polygon in polygons]
        # A single isotropic affine transform per inset preserves polygon shapes.
        if code in ('AK', 'HI'):
            points = [p for polygon in projected for ring in polygon for p in ring]
            minx, maxx = min(p[0] for p in points), max(p[0] for p in points)
            miny, maxy = min(p[1] for p in points), max(p[1] for p in points)
            box = (-.46, .15, .27, .19) if code == 'AK' else (-.14, .22, .17, .12)
            scale = min(box[2]/(maxx-minx), box[3]/(maxy-miny))
            for p in points:
                p[:] = [box[0]+(p[0]-minx)*scale, box[1]+(p[1]-miny)*scale]
        projected = [[[[round(x, 9), round(y, 9)] for x, y in ring] for ring in polygon] for polygon in projected]
        features.append(dict(id=state['id'], polygons=projected))
    catalog.sort(key=lambda s: s['id'])
    features.sort(key=lambda s: s['id'])
    assert len(catalog) == len(features) == 50
    assert {s['id'] for s in catalog} == {f['id'] for f in features}
    resources = ROOT/'GeographyQuiz/Resources'
    (resources/'us-states.json').write_text(json.dumps(catalog, ensure_ascii=False, indent=2)+'\n')
    (resources/'us-state-maps.json').write_text(json.dumps(dict(features=features), separators=(',', ':'))+'\n')
    manifest = dict(source=URL, vintage=2024, scale='1:5,000,000', sha256=hashlib.sha256(raw).hexdigest(),
                    projection='Spherical Lambert azimuthal equal-area; mainland (-96,38), Alaska (-154,64), Hawaii (-157,20.5)',
                    simplification='None beyond Census cartographic generalization; all source rings retained',
                    count=len(catalog), vertices=sum(len(r) for f in features for p in f['polygons'] for r in p))
    (ROOT/'Documentation/USStates/source-manifest.json').write_text(json.dumps(manifest, indent=2)+'\n')
    print(json.dumps(manifest, indent=2))

if __name__ == '__main__':
    main()
