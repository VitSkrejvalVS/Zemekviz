#!/usr/bin/env python3
"""Build the offline sea catalog from Natural Earth and SeaVoX marine polygons."""

import argparse
import json
import re
from pathlib import Path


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
    for feature in json.loads(source.read_text())["features"]:
        name = feature["properties"]["name"]
        if name not in polygons:
            continue
        polygons[name].extend(polygon_coordinates(feature["geometry"], name))
    return polygons


def seavox_polygons(source, name, mrgid):
    feature, = json.loads(source.read_text())["features"]
    geometry = feature["geometry"]
    if feature["properties"]["mrgid_sr"] != mrgid or geometry["type"] != "MultiPolygon":
        raise ValueError(f"Unexpected SeaVoX feature for {name}")
    return geometry["coordinates"]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help="Natural Earth 1:50m marine GeoJSON")
    parser.add_argument("scotia", type=Path, help="SeaVoX v19 GeoJSON for MRGID 24034")
    parser.add_argument("output", type=Path)
    parser.add_argument("--detailed-source", type=Path, required=True, help="Natural Earth 1:10m marine GeoJSON")
    parser.add_argument("--celtic", type=Path, required=True, help="SeaVoX v19 GeoJSON for MRGID 24208")
    parser.add_argument("--argentine", type=Path, required=True, help="Geometry from prepare_argentine_sea.py")
    args = parser.parse_args()

    polygons = natural_earth_polygons(args.source, SEAS.keys() - DETAILED_SEAS)
    polygons.update(natural_earth_polygons(args.detailed_source, DETAILED_SEAS))
    # Natural Earth's Scotia Sea geometry covers only a small patch of water.
    polygons["Scotia Sea"] = seavox_polygons(args.scotia, "Scotia Sea", "24034")
    polygons["Celtic Sea"] = seavox_polygons(args.celtic, "Celtic Sea", "24208")
    polygons["Argentine Sea"] = polygon_coordinates(json.loads(args.argentine.read_text()), "Argentine Sea")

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
    args.output.write_text(json.dumps({"type": "FeatureCollection", "features": features},
                                     ensure_ascii=False, separators=(",", ":")) + "\n")


if __name__ == "__main__":
    main()
