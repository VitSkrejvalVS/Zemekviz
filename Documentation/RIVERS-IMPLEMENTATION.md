# Rivers implementation report — 22 November 2026

## Status

Implemented in the existing app on **dev**, based on commit `4d01f9c`. **This is not the completed 380-river release.** It now contains 241 playable mapped courses and 139 excluded Medium/Hard candidates, with all 105 original Easy-tier rivers included. Original candidate IDs, regions and tiers are preserved. Main is unchanged; physical-device updates are described in the follow-ups below.

## Easy-tier follow-up

All 75 audited Easy candidates are now included using explicit source-path recipes and documented endpoint approximations below 2.2 km. No 90 km Paraná connector is needed: the mapped interior join resolves it. All 166 previously playable records and geometries remain unchanged. [Full decisions, selected extents and verification](RIVERS-EASY-IMPLEMENTATION.md). The original implementation verification table below is retained as historical evidence.

## Amazonka follow-up

Amazonka is playable in South America, Easy / All, using the continuous 675-vertex main channel of Natural Earth feature `1159116655`. Two short parallel source reaches previously caused the strict all-reaches importer to reject it. The explicit selection preserves every vertex of the main channel and adds no approximate connections. Its mapped 3,050 km extent omits Andean headwaters and the Atlantic estuary; its pin describes that mapped extent. The source IDs, endpoints and vertex count are guarded in the preparation tool. The Amazonka follow-up introduced dataset version 4; this Easy-tier follow-up uses version 5. Saved historical configurations remain readable. Follow-up verification: 87 portable Swift tests and 6 Python tests passed; the independent 166-river data audit reported zero errors; the new Amazonka pin UI test passed on iPhone and iPad simulators; the unsigned iOS Release build passed. All 165 previous catalog records and geometries are unchanged. The resulting app was installed on the paired iPad. The verification table below records the original Rivers implementation. See the [major-river audit](RIVERS-MAJOR-AUDIT.md) for the other 75 then-excluded Easy-tier candidates, all included by the subsequent follow-up.

## What works

- Offline Řeky topic on all six existing continent maps and All Continents, with Vše / Lehké / Střední / Těžké filtering.
- Existing map layout, serif question title, colors and controls, with separate theme-aware blue river strokes, fixed-size neutral pins and immediate answers.
- Deterministic screen-space clusters; cluster taps zoom without answering. Native accessible pin buttons have 44-point circular targets; map controls reject covered pins. Drag, pinch and double-tap guards are tested.
- Eligible options exactly match eligible regional pins; current filters affect counts, questions and available lengths. Oversized 10/20 pools are disabled. Worldwide scheduling reuses the existing regional balancing.
- All-mode unique completion and retries, temporary green/red feedback, optional correction, completed-highlight preferences, results, durable XP and history.
- Backward-compatible old preferences and session configurations. River difficulty is saved per new run. Dataset version 5, timing reference version 2, distinct pinTap timing category with no uncalibrated speed reference.
- Kolem světa retains its original four-mode allowlist. Rivers are **not** in mixed mode.

## Actual playable counts

These counts describe exported records that passed identity, connectivity, geodesic pin, projection and reachability checks. They do not certify survey-grade physical headwaters or complete the editorial 380-river requirement.

| Region | Easy | Medium | Hard | Total | Required |
|---|---:|---:|---:|---:|---:|
| europe | 20 | 16 | 14 | 50 | 80 |
| asia | 25 | 12 | 12 | 49 | 90 |
| africa | 15 | 15 | 7 | 37 | 60 |
| northAmerica | 20 | 10 | 16 | 46 | 70 |
| southAmerica | 15 | 14 | 6 | 35 | 50 |
| oceania | 10 | 6 | 8 | 24 | 30 |
| **Total** | **105** | **73** | **63** | **241** | **380** |

## Sources and limits

Natural Earth base/Europe/North America version 5.0.0 and Australia archive version 5.0.0-pre9, public domain; 143 cached Czech entity labels from Wikidata, CC0. The other 98 labels use authored exonyms/local proper names. Exact source URLs, archive versions/hashes, feature identities, aliases and label checksum are versioned. See [data policy](RIVERS-DATA-POLICY.md).

All exported pins use WGS84 geodesic fraction **0.5** of the complete connected named mapped chain, before projection or clipping, with **zero overrides** and no simplification. There are no invented source/mouth coordinates. The added Easy-tier courses use explicit path selections and capped short approximate endpoint joins; automatic matching remains strict. Natural Earth is generalized cartography and may omit physical headwaters; full hydrological/source-to-mouth and Czech editorial review remains outstanding.

Full content is blocked by source coverage and unresolved editorial identity/topology, not by Swift build failures. The 139 excluded Medium/Hard records remain in the original inventory and the rejection manifest. No substitutions were made merely to fill quotas. Per-record causes are in [manifest](RiverSources/manifest.json); all counts, missing IDs and all-region/all-filter collision simulations are in [validation](RIVERS-VALIDATION.md) and [JSON](river-validation.json).

## Verification actually run

| Check | Result |
|---|---|
| `swift test --scratch-path /tmp/zemekviz-rivers-baseline` | 81 portable tests passed |
| Xcode `test -only-testing:GeographyQuizTests` | 84 iOS unit tests passed; strengthened RiverTests and independent reference resource checked again afterward |
| Xcode `test -only-testing:GeographyQuizUITests` on iPhone | 33 tests, 3 iPad-only skips, 0 failures; those 3 passed separately on iPad |
| Extra river results/large-text UI journey | Passed; all 34 current UI test methods covered across device runs |
| River screenshot journey | All six regions, light/dark, overview/zoom, iPhone portrait and iPad landscape; map-left layout assertions passed |
| Xcode `build -configuration Release -destination generic/platform=iOS Simulator` | Passed |
| `python -m unittest discover -s Scripts -p test_river_data.py` | 5 geodesic/stitching tests passed |
| `python Scripts/validate_river_data.py --allow-partial` | Passed, 165 exported records, no geometry/pin/provenance/collision errors |
| `python Scripts/validate_river_data.py` | Intentionally **failed**, 165/380, 215 missing candidate IDs |
| Repeated source export | Catalog, geometry and manifest SHA-256 hashes unchanged |

Commands use `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`. Native runs used the installed iOS 26.5 and 27.2 simulators. Python GIS commands use the isolated `/tmp/zemekviz-river-tools/bin/python` environment created from `Scripts/requirements-rivers.txt`. Full command variants and simulator IDs are in the task logs under `/tmp/zemekviz-rivers-*.log`; test result bundles are under the corresponding `/tmp/zemekviz-rivers-*/Logs/Test/` directories.

## Files and artifacts

- New core: `RiverModels.swift`, `RiverGeometry.swift`, `RiverRepository.swift`; rendering: `RiverMapView.swift`.
- Updated shared models, engine/session, view model, map-tap screen/menu, isolated river palette, results/profile labels, progression configuration/timing, Package.swift and Xcode source/resource registrations.
- Bundled `rivers.json` and `river-maps.geojson`; reproducible preparation/independent validation and synthetic tests under `Scripts/`.
- `Tests/RiverTests.swift`, independent 380-ID `reference-rivers.json`, updated all-mode legacy coverage and river UI journeys.
- Original supplied design and candidate CSV preserved under `Documentation/RiverSources/`.
- Eight representative actual simulator screenshots are committed under `Documentation/Screenshots/Rivers/`. Full light/dark screenshot exports are in `/tmp/zemekviz-rivers-qa-iphone-light`, `/tmp/zemekviz-rivers-qa-iphone-dark`, `/tmp/zemekviz-rivers-qa-ipad-light`, and `/tmp/zemekviz-rivers-qa-ipad-dark-final`.

## Not checked / remaining work

- Exact 380-river quotas remain unfulfilled; do not promote this as the full river release.
- Follow-up builds were installed on the paired iPad; physical gameplay was not verified while it was locked. iOS 17 runtime testing, manual VoiceOver/Switch Control/keyboard sessions, hydrological field validation and exhaustive Czech editorial review were not performed.
- Accessible native button actions, target sizing and large text were exercised by UI automation; this is not a substitute for a manual assistive-technology audit.
- Source reach direction is retained by length-weighted source orientation. It is not independently certified hydrological flow direction; 50% pin position is invariant to reversing a chain.
