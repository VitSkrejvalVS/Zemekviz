# Rivers validation

Playable connected cartographic records: **165 / 380**. Full-content acceptance: **FAIL**.

Natural Earth geometry is cartographically generalized; the anchors are midpoints of the complete connected named mapped chains, not a claim of survey-grade physical headwaters. Unresolved candidates remain excluded.

| Region | Easy | Medium | Hard | Total |
|---|---:|---:|---:|---:|
| europe | 6 | 16 | 14 | 36 |
| asia | 4 | 12 | 12 | 28 |
| africa | 4 | 15 | 7 | 26 |
| northAmerica | 4 | 10 | 16 | 30 |
| southAmerica | 6 | 14 | 6 | 26 |
| oceania | 5 | 6 | 8 | 19 |

## Checks

- Runtime dataset errors: 0.
- Missing candidates: 215; per-ID causes in `RiverSources/manifest.json`.
- Geodesic chainage checked independently by nearest-point minimization against every unsimplified segment (1 m tolerance).
- Collision checks: all six regions, all four filters, 346×220 / 390×500 / 800×550 map sizes, overview and maximum zoom 96.
- Overlapping overview targets are clusters; every included pair must separate at maximum zoom.
- Full 380-content validation deliberately exits nonzero until all quotas are filled.
