#!/usr/bin/env python3
"""Validate Zeměkvíz natural-wonders seed, warn about overlapping map anchors."""
import argparse
import collections
import json
import math
import sys
from pathlib import Path

EXPECTED = ('europe', 'asia', 'africa', 'north-america', 'south-america', 'oceania')

def haversine_km(a, b):
    rlat1, rlon1 = math.radians(a['latitude']), math.radians(a['longitude'])
    rlat2, rlon2 = math.radians(b['latitude']), math.radians(b['longitude'])
    dlat = rlat2 - rlat1
    dlon = rlon2 - rlon1
    h = math.sin(dlat/2)**2 + math.cos(rlat1) * math.cos(rlat2) * math.sin(dlon/2)**2
    return 6371.0 * 2.0 * math.asin(min(1, math.sqrt(h)))

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('catalog', nargs='?', default='natural_wonders_catalog.json')
    p.add_argument('--close-km', type=float, default=80, help='Warn about pins closer than this (default: 80 km)')
    args = p.parse_args()
    data = json.loads(Path(args.catalog).read_text(encoding='utf-8'))
    items = data.get('entries')
    errors, warnings = [], []
    if not isinstance(items, list):
        print('ERROR: entries must be an array'); return 1
    counts = collections.Counter()
    ids = set()
    for idx, x in enumerate(items):
        ident = x.get('id')
        cont = x.get('continent')
        if not isinstance(ident, str) or not ident:
            errors.append(f'entry {idx}: missing stable ID')
        elif ident in ids:
            errors.append(f'entry {idx}: duplicate ID {ident}')
        ids.add(ident)
        if cont not in EXPECTED:
            errors.append(f'{ident}: invalid continent {cont}')
        counts[cont] += 1
        for key in ('name','featureType','locationLabel','photoSearchQuery'):
            if not isinstance(x.get(key), str) or not x.get(key).strip():
                errors.append(f'{ident}: blank {key}')
        a = x.get('anchor', {})
        if a.get('kind') not in ('specific','representative'):
            errors.append(f'{ident}: invalid anchor kind')
        for key, minimum, maximum in (('latitude',-90,90),('longitude',-180,180)):
            value = a.get(key)
            if not isinstance(value,(int,float)) or isinstance(value, bool) or not math.isfinite(value) or not minimum <= value <= maximum:
                errors.append(f'{ident}: invalid anchor {key} = {value}')
        if x.get('photo') is not None:
            photo = x['photo']
            if not isinstance(photo,dict) or not photo.get('localAsset') or not photo.get('sourcePage') or not photo.get('licenseUrl'):
                errors.append(f'{ident}: incomplete photo provenance fields')
    for c in EXPECTED:
        if counts[c] != 25:
            errors.append(f'{c}: {counts[c]} features, expected exactly 25')
    if len(items) != 150:
        errors.append(f'total {len(items)} features, expected exactly 150')
    for c in EXPECTED:
        subset=[x for x in items if x.get('continent') == c and isinstance(x.get('anchor'),dict)]
        for i,a in enumerate(subset):
            for b in subset[i+1:]:
                try: d=haversine_km(a['anchor'], b['anchor'])
                except (ValueError, TypeError, KeyError): continue
                if d < args.close_km:
                    warnings.append(f'{c}: {a["name"]} vs {b["name"]}: {d:.0f} km — check tap target / map zoom')
    print('Continent counts:', ', '.join(f'{c}: {counts[c]}' for c in EXPECTED))
    print('Total entries:',len(items))
    for w in warnings: print('WARN:',w)
    for e in errors: print('ERROR:',e)
    print(f'Validation: {len(errors)} errors, {len(warnings)} proximity warnings.')
    print('NOTE: geographic validity and legal photo rights require independent human/source review.')
    return 1 if errors else 0

if __name__ == '__main__':
    sys.exit(main())
