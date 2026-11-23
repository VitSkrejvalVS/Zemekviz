#!/usr/bin/env python3
"""Build the offline sea catalog from Natural Earth and SeaVoX marine polygons."""

import argparse
import csv
import gzip
import hashlib
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PIN = '9380cca83db5f9aef52d5e762765100745f84b27'
INPUT_HASHES = {
    'marine50': '6fe58083e0cc5c7fad9e396970e28a8580bbd8770cfa4d1d7b5a34423e912f97',
    'marine10': '53f865e8ffa966cdd402145c82c5cd14ee7ce974cd0eb9a3f59f03a4cfd2d66c',
    'scotia': '28e2b4224df367072b8d1eb1d1f66ede8bf25a4d03cf18ce0aa7ccab0e0c1475',
    'celtic': '04578119f0918b45dbedd4d339ac4ebbd43df19e753782bb28c630f20c7f8689',
    'argentine': '9bba06f02e890e42b1199a18ebbc49358fdee43d01930ab3aa6075fb7cd5e47d',
}

def source_bytes(path):
    return gzip.decompress(path.read_bytes()) if path.suffix == '.gz' else path.read_bytes()

def source_json(path):
    return json.loads(source_bytes(path))


# The first region supplies the map when playing worldwide.
SEAS = {
    "Adriatic Sea": ("Jaderské moře", "europe"),
    "Aegean Sea": ("Egejské moře", "europe"),
    "Balearic Sea": ("Baleárské moře", "europe"),
    "Baltic Sea": ("Baltské moře", "europe"),
    "Barents Sea": ("Barentsovo moře", "europe"),
    "Black Sea": ("Černé moře", "europe"),
    "Celtic Sea": ("Keltské moře", "europe"),
    "Greenland Sea": ("Grónské moře", "europe"),
    "Ionian Sea": ("Jónské moře", "europe"),
    "Irish Sea": ("Irské moře", "europe"),
    "Ligurian Sea": ("Ligurské moře", "europe"),
    "Mediterranean Sea": ("Středozemní moře", "europe", "africa"),
    "North Sea": ("Severní moře", "europe"),
    "Norwegian Sea": ("Norské moře", "europe"),
    "Sea of Azov": ("Azovské moře", "europe"),
    "Sea of Crete": ("Krétské moře", "europe"),
    "Sea of Marmara": ("Marmarské moře", "europe", "asia"),
    "Tyrrhenian Sea": ("Tyrhénské moře", "europe"),
    "White Sea": ("Bílé moře", "europe"),
    "Andaman Sea": ("Andamanské moře", "asia"),
    "Arabian Sea": ("Arabské moře", "asia"),
    "Bali Sea": ("Balijské moře", "asia"),
    "Bo Hai": ("Moře Po-chaj", "asia"),
    "Bohol Sea": ("Boholské moře", "asia"),
    "Caspian Sea": ("Kaspické moře", "asia"),
    "Celebes Sea": ("Celebeské moře", "asia"),
    "Ceram Sea": ("Seramské moře", "asia"),
    "East China Sea": ("Východočínské moře", "asia"),
    "East Siberian Sea": ("Východosibiřské moře", "asia"),
    "Flores Sea": ("Floreské moře", "asia"),
    "Halmahera Sea": ("Halmaherské moře", "asia"),
    "Java Sea": ("Jávské moře", "asia"),
    "Kara Sea": ("Karské moře", "asia"),
    "Laccadive Sea": ("Lakadivské moře", "asia"),
    "Laptev Sea": ("Moře Laptěvů", "asia"),
    "Molucca Sea": ("Molucké moře", "asia"),
    "Philippine Sea": ("Filipínské moře", "asia"),
    "Samar Sea": ("Samarské moře", "asia"),
    "Savu Sea": ("Sawuské moře", "asia"),
    "Sea of Japan": ("Japonské moře", "asia"),
    "Sea of Okhotsk": ("Ochotské moře", "asia"),
    "Sibuyan Sea": ("Sibuyanské moře", "asia"),
    "South China Sea": ("Jihočínské moře", "asia"),
    "Sulu Sea": ("Suluské moře", "asia"),
    "Visayan Sea": ("Visayské moře", "asia"),
    "Yellow Sea": ("Žluté moře", "asia"),
    "Alboran Sea": ("Alboránské moře", "africa", "europe"),
    "Red Sea": ("Rudé moře", "africa", "asia"),
    "Beaufort Sea": ("Beaufortovo moře", "northAmerica"),
    "Bering Sea": ("Beringovo moře", "northAmerica"),
    "Caribbean Sea": ("Karibské moře", "northAmerica", "southAmerica"),
    "Chukchi Sea": ("Čukotské moře", "northAmerica"),
    "Labrador Sea": ("Labradorské moře", "northAmerica"),
    "Lincoln Sea": ("Lincolnovo moře", "northAmerica"),
    "Salish Sea": ("Sališské moře", "northAmerica"),
    "Sargasso Sea": ("Sargasové moře", "northAmerica"),
    "Argentine Sea": ("Argentinské moře", "southAmerica"),
    "Scotia Sea": ("Moře Scotia", "southAmerica"),
    "Arafura Sea": ("Arafurské moře", "oceania"),
    "Banda Sea": ("Bandské moře", "oceania"),
    "Bismarck Sea": ("Bismarckovo moře", "oceania"),
    "Coral Sea": ("Korálové moře", "oceania"),
    "Solomon Sea": ("Šalomounovo moře", "oceania"),
    "Tasman Sea": ("Tasmanovo moře", "oceania"),
    "Timor Sea": ("Timorské moře", "oceania"),
}


DETAILED_SEAS = {
    "Alboran Sea", "Bali Sea", "Bohol Sea", "East Siberian Sea", "Flores Sea",
    "Halmahera Sea", "Ligurian Sea", "Lincoln Sea", "Salish Sea", "Samar Sea",
    "Savu Sea", "Sea of Azov", "Sea of Crete", "Sea of Marmara", "Sibuyan Sea",
    "Visayan Sea",
}


def polygon_coordinates(geometry, name):
    if geometry["type"] == "Polygon":
        return [geometry["coordinates"]]
    if geometry["type"] == "MultiPolygon":
        return geometry["coordinates"]
    raise ValueError(f"Unexpected geometry for {name}")


def natural_earth_polygons(source, names):
    polygons = {name: [] for name in names}
    for feature in source_json(source)["features"]:
        name = feature["properties"]["name"]
        if name not in polygons:
            continue
        polygons[name].extend(polygon_coordinates(feature["geometry"], name))
    return polygons


def seavox_polygons(source, name, mrgid):
    feature, = source_json(source)["features"]
    geometry = feature["geometry"]
    if feature["properties"]["mrgid_sr"] != mrgid or geometry["type"] != "MultiPolygon":
        raise ValueError(f"Unexpected SeaVoX feature for {name}")
    return geometry["coordinates"]

def venezuela_polygons(features):
    """Named-headland closure of the pinned Caribbean coastal arc, not a bounding box."""
    feature, = [f for f in features if f['properties']['name'] == 'Caribbean Sea']
    geometry = feature['geometry']
    if geometry['type'] != 'Polygon':
        raise ValueError('Caribbean source changed; review Venezuela derivation')
    coast = geometry['coordinates'][0][116:158]
    if coast[0] != [-70.202815, 12.098383] or coast[-1] != [-71.137332, 12.046526]:
        raise ValueError('Venezuela headland vertices changed')
    # No source holes intersect this coastal arc; islands are also masked by the land renderer.
    return [[coast + [coast[0]]]]

def additions(collections, rows):
    if len(rows) != 25 or len({r['id'] for r in rows}) != 25 or len({r['name_cs'] for r in rows}) != 25:
        raise ValueError('Expected 25 distinct canonical additions')
    features, manifest = [], []
    for row in rows:
        regions = row['regions'].split(';')
        if not row['id'].startswith('sea-') or not row['name_cs'].strip() or len(set(regions))!=len(regions) or not set(regions)<={'europe','asia','africa','northAmerica','southAmerica','oceania'}:
            raise ValueError('Invalid canonical sea metadata: '+row['id'])
        names = {row['name_en'], *[s.strip() for s in row['source_name_aliases'].split(';')]}
        selected, scale = [], None
        for resolution in ['50m', '10m']:
            selected = [f for f in collections[resolution] if any(f['properties'].get(k) in names for k in ['name', 'name_en', 'label'])]
            if selected:
                scale = resolution
                break
        derived = row['id'] == 'sea-gulf-of-venezuela'
        if derived:
            scale = '10m'
            selected = [f for f in collections[scale] if f['properties']['name'] == 'Caribbean Sea']
            polygons = venezuela_polygons(collections[scale])
        else:
            if not selected:
                raise ValueError('Missing licensed marine polygon: ' + row['name_en'])
            polygons = [p for f in selected for p in polygon_coordinates(f['geometry'], row['name_en'])]
        if not polygons:
            raise ValueError('Empty polygon: ' + row['id'])
        features.append(dict(type='Feature', properties=dict(id=row['id'], nameCs=row['name_cs'], regions=regions),
                             geometry=dict(type='MultiPolygon', coordinates=polygons)))
        manifest.append(dict(id=row['id'], nameCs=row['name_cs'], regions=regions,
            provider='Natural Earth', dataset=f'{scale} Geography Marine Polygons', version=PIN,
            sourceNames=sorted({f['properties']['name'] for f in selected}),
            sourceIDs=sorted({str(f['properties']['ne_id']) for f in selected}),
            url=f'https://raw.githubusercontent.com/nvkelso/natural-earth-vector/{PIN}/geojson/ne_{scale}_geography_marine_polys.geojson',
            license='Public domain', sourceSHA256=INPUT_HASHES['marine50' if scale=='50m' else 'marine10'],
            modifications=('Derived Caribbean coastal arc vertices 116–157, closed across the natural entrance Punta Macolla–Punta Espada; generalized headland snaps approximately 2.4/3.8 km. See VENEZUELA-DERIVATION.md. No copyrighted polygon is traced.' if derived else 'All source polygons, rings and holes retained; normalized to MultiPolygon; canonical Czech metadata added.')))
    return features, manifest


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help="Natural Earth 1:50m marine GeoJSON")
    parser.add_argument("scotia", type=Path, help="SeaVoX v19 GeoJSON for MRGID 24034")
    parser.add_argument("output", type=Path)
    parser.add_argument("--detailed-source", type=Path, required=True, help="Natural Earth 1:10m marine GeoJSON")
    parser.add_argument("--celtic", type=Path, required=True, help="SeaVoX v19 GeoJSON for MRGID 24208")
    parser.add_argument("--argentine", type=Path, required=True, help="Geometry from prepare_argentine_sea.py")
    parser.add_argument("--additions", type=Path, default=ROOT/'Documentation/SeaSources/additions.csv')
    parser.add_argument("--manifest", type=Path, default=ROOT/'Documentation/SeaSources/manifest.json')
    args = parser.parse_args()
    for key,path in [('marine50',args.source),('marine10',args.detailed_source),('scotia',args.scotia),('celtic',args.celtic),('argentine',args.argentine)]:
        if hashlib.sha256(source_bytes(path)).hexdigest() != INPUT_HASHES[key]:
            raise ValueError('Source checksum changed; review before rebuilding: '+str(path))

    polygons = natural_earth_polygons(args.source, SEAS.keys() - DETAILED_SEAS)
    polygons.update(natural_earth_polygons(args.detailed_source, DETAILED_SEAS))
    # Natural Earth's Scotia Sea geometry covers only a small patch of water.
    polygons["Scotia Sea"] = seavox_polygons(args.scotia, "Scotia Sea", "24034")
    polygons["Celtic Sea"] = seavox_polygons(args.celtic, "Celtic Sea", "24208")
    polygons["Argentine Sea"] = polygon_coordinates(source_json(args.argentine), "Argentine Sea")

    features = []
    for name, (czech, *regions) in SEAS.items():
        if not polygons[name]:
            raise ValueError(f"Missing sea: {name}")
        features.append({
            "type": "Feature",
            "properties": {
                "id": "sea-" + re.sub(r"[^a-z]+", "-", name.lower()).strip("-"),
                "nameCs": czech,
                "regions": regions,
            },
            "geometry": {"type": "MultiPolygon", "coordinates": polygons[name]},
        })
    with args.additions.open(encoding='utf-8', newline='') as stream:
        rows = list(csv.DictReader(stream))
    added, provenance = additions({'50m': source_json(args.source)['features'], '10m': source_json(args.detailed_source)['features']}, rows)
    features.extend(added)
    if len(features)!=90 or len({f['properties']['id'] for f in features})!=90 or len({f['properties']['nameCs'] for f in features})!=90:
        raise ValueError('Expected 90 unique marine IDs and Czech names')
    args.output.write_text(json.dumps({"type": "FeatureCollection", "features": features},
                                     ensure_ascii=False, separators=(",", ":")) + "\n")
    args.manifest.write_text(json.dumps(dict(additions=provenance, inputs=INPUT_HASHES,
        catalogSHA256=hashlib.sha256(args.output.read_bytes()).hexdigest()),ensure_ascii=False,indent=2)+'\n')


if __name__ == "__main__":
    main()
