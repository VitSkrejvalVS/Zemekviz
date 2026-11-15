#!/usr/bin/env python3
"""Approximate the Argentine Sea from public-domain Natural Earth depth contours."""

import argparse
import json
from pathlib import Path

from shapely import get_parts, make_valid, union_all
from shapely.geometry import Polygon, mapping, shape


# Limit the shelf to the Río de la Plata and Burdwood Bank, on the Atlantic
# side of Tierra del Fuego. The depth contours supply the actual shelf edge.
REGION = Polygon([
    (-70, -35), (-50, -35), (-50, -55.8), (-66.5, -55.8), (-66.5, -54.9), (-70, -54.9),
])


def clipped_depth(path, depth):
    parts = []
    for feature in json.loads(path.read_text())["features"]:
        if feature["properties"]["depth"] != depth:
            raise ValueError(f"Expected the {depth} m Natural Earth depth layer")
        for polygon in get_parts(shape(feature["geometry"])):
            if not polygon.is_empty and polygon.envelope.intersects(REGION):
                parts.append(make_valid(polygon).intersection(REGION))
    return union_all(parts)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("coast", type=Path, help="Natural Earth 0 m bathymetry")
    parser.add_argument("depth", type=Path, help="Natural Earth 200 m bathymetry")
    parser.add_argument("output", type=Path)
    args = parser.parse_args()

    shelf = clipped_depth(args.coast, 0).difference(clipped_depth(args.depth, 200))
    # Keep the main shelf and Burdwood Bank, dropping disconnected slivers.
    shelf = union_all([part for part in get_parts(shelf) if part.area >= 1])
    if shelf.is_empty:
        raise ValueError("Could not derive the Argentine continental shelf")
    geometry = shelf.simplify(0.015, preserve_topology=True)
    args.output.write_text(json.dumps(mapping(geometry), separators=(",", ":")) + "\n")


if __name__ == "__main__":
    main()
