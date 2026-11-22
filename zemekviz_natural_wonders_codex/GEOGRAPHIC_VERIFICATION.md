# Geographic verification: map anchors and feature names

The supplied 150 points are **provisional, hand-selected, representative anchors**. They provide a starting point for implementing pin-based gameplay, **not** independently checked feature centroids or authoritative coordinates. Specific summits/landmarks are intended as point locations; large regions are single game markers chosen somewhere within a representative part of the region.

## Reliable resources

| Source | Link | Best use |
|---|---|---|
| Natural Earth physical datasets | https://www.naturalearthdata.com/downloads/10m-physical-vectors/ | Mountain peaks, reefs, lakes, major physical features, global context; public-domain data |
| Natural Earth terms | https://www.naturalearthdata.com/about/terms-of-use/ | Verify data licensing |
| Wikidata Query Service | https://query.wikidata.org/ | Search geographical entities and inspect coordinate location (P625), with additional verification |
| Wikidata query help | https://www.wikidata.org/wiki/Wikidata:SPARQL_query_service | Official coordinate query and export guidance |
| UNESCO World Heritage list | https://whc.unesco.org/en/list/ | Identify and verify specific listed natural sites and recognized boundaries |
| UNESCO Natural World Heritage | https://whc.unesco.org/en/natural-world-heritage | Nature-based site reference material |
| OpenStreetMap Nominatim usage policy | https://operations.osmfoundation.org/policies/nominatim/ | Rules if using selective public geocoding: max 1 request/s, appropriate client identification, cache, no heavy batch use |

## Audit method for Codex

1. Load `natural_wonders_catalog.json`; keep its IDs stable.
2. First check the feature name and continent assignment. Broad cross-border features are not 'owned' by a single country; their `locationLabel` is explanatory, not a strict polygon.
3. For `anchor.kind = specific`: verify the actual point using an authoritative source or two reputable cross-references; do not blindly trust a search engine's first answer. Check that the point is located at the summit, fall, caldera, coastal formation, etc., rather than its nearby visitor center.
4. For `anchor.kind = representative`: determine an **in-feature, usable point**. A bounding box's midpoint can be in the sea or outside an irregular natural area. Favor visibly central/recognizable portions and adjust to avoid tap collisions where defensible.
5. Visualize all 25 markers together for each continent at app's intended gameplay zoom. Review pairs closer than ~80 km (the validator warns about these) and solve overlap in UI, *not* by moving one point outside the feature.
6. Verify location behavior across the antimeridian and the islands of Oceania. Treat Hawaiian islands as geographically Oceania and administratively part of the United States, consistent with the catalog.
7. Record the specific source URL, date, reviewer, corrected coordinate, and reason for every change in a review log. Do not silently alter catalog membership.
8. Do not mass-query public OSM Nominatim for all features: its public service has access limitations. Prefer an existing in-repo map dataset, Natural Earth, Wikidata, and selective independent verification.

## Known proximity warnings (not errors)

These were detected programmatically from the supplied coordinates and must be tested on actual iPhone/iPad map zoom:

- Africa: Table Mountain ↔ Cape of Good Hope (~45 km)
- North America: Sierra Nevada Mountains ↔ Yosemite Valley (~33 km)
- South America: Guiana Highlands ↔ Mount Roraima (~31 km)
- South America: Torres del Paine ↔ Perito Moreno Glacier (~52 km)
- Oceania: Uluru ↔ Kata Tjuta (~31 km)
- Oceania: Tongariro Volcanic Plateau ↔ Lake Taupō (~43 km)

An anchor distance alone is not sufficient to determine whether tap targets collide: it depends on map zoom, marker size, camera and hitboxes. Use live map screenshots or simulator checks, and test both orientations.

## Data review deliverable

`geo_anchor_review.csv` is provided with all proposed coordinates and a `pending` state. Codex should update verification status, reviewed coordinate, source URL and correction notes as the check proceeds. If a feature remains unverified, preserve it as an explicitly flagged candidate in the report rather than claiming that its latitude/longitude is authoritative.
