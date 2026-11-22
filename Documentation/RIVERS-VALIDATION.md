# Rivers validation

Playable connected cartographic records: **241 / 380**. Full-content acceptance: **FAIL**.

Natural Earth geometry is cartographically generalized. All Easy-tier candidates are included using explicit reviewed path selections and documented approximate endpoint joins where needed; see `RiverSources/editorial-mainstems.json`. Anchors describe mapped extents, not surveyed physical headwaters. Unresolved Medium/Hard candidates remain excluded.

| Region | Easy | Medium | Hard | Total |
|---|---:|---:|---:|---:|
| europe | 20 | 16 | 14 | 50 |
| asia | 25 | 12 | 12 | 49 |
| africa | 15 | 15 | 7 | 37 |
| northAmerica | 20 | 10 | 16 | 46 |
| southAmerica | 15 | 14 | 6 | 35 |
| oceania | 10 | 6 | 8 | 24 |

## Checks

- Runtime dataset errors: 0.
- Missing candidates: 139; per-ID causes in `RiverSources/manifest.json`.
- Geodesic chainage checked independently by nearest-point minimization against every unsimplified segment (1 m tolerance).
- Collision checks: all six regions, all four filters, 346×220 / 390×500 / 800×550 map sizes, overview and maximum zoom 96.
- Overlapping overview targets are clusters; every included pair must separate at maximum zoom.
- Full 380-content validation deliberately exits nonzero until all quotas are filled.
