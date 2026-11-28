#!/usr/bin/env python3
"""Validate only the new mountain module's bundled catalog and geometry."""
import csv, json
from pathlib import Path
from shapely.geometry import shape
ROOT=Path(__file__).resolve().parents[1]
def main():
    catalog=json.loads((ROOT/'GeographyQuiz/Resources/mountain-ranges.json').read_text())
    features=json.loads((ROOT/'GeographyQuiz/Resources/mountain-maps.geojson').read_text())['features']
    selection=list(csv.DictReader((ROOT/'Documentation/MountainRanges/selection.csv').open()))
    index={r['id']:r for r in catalog}
    assert len(index)==len(catalog)==178
    assert sum(len(r['regions']) for r in catalog)==180
    assert {r['sourceID'] for r in catalog}=={r['sourceID'] for r in selection}
    assert {f['properties']['id'] for f in features}==set(index)
    assert len(features)==len(catalog)
    for f in features:
        g=shape(f['geometry'])
        assert g.is_valid and not g.is_empty and g.area>0, f['properties']['id']
        assert g.bounds[0]>=-180 and g.bounds[2]<=180 and g.bounds[1]>=-90 and g.bounds[3]<=90
    for r in catalog:
        assert r['id']==r['geometryID']=='mountain-gmba-'+r['sourceID']
        assert r['id'] not in r['ancestorIDs']
        assert r['layer']==len(r['ancestorIDs'])
        assert r['parentID']==(r['ancestorIDs'][-1] if r['ancestorIDs'] else None)
        for p,a in enumerate(r['ancestorIDs']):assert index[a]['ancestorIDs']==r['ancestorIDs'][:p]
        assert 'photo' not in r, r['id']
    print(f'PASS: {len(catalog)} unique ranges, 180 memberships, {len(features)} valid geometries.')
if __name__=='__main__':main()
