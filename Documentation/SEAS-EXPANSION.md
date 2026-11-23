# Sea expansion — 23 November 2026

Implemented **25 / 25** requested additions on `dev`: **90 / 90** unique marine areas. All original 65 IDs, Czech metadata, region assignments and geometries are unchanged. Rivers, Natural Wonders and country data are preserved.

| Region | Eligible marine areas |
|---|---:|
| Europe | 24 |
| Asia | 36 |
| Africa | 8 |
| North America | 14 |
| South America | 5 |
| Oceania | 10 |

Regional totals include shared areas. Worldwide play contains 90 unique IDs; the merged **Amerika** menu contains 18, with the Caribbean once. Aden and Suez each have one record assigned to both Africa and Asia.

## Sources and licensing

Twenty named additions use the pinned Natural Earth 1:50m marine layer, four use 1:10m, and the Gulf of Venezuela is independently derived from its 1:10m Caribbean coastline. All new geometry uses public-domain Natural Earth coordinates. Exact upstream commit, feature IDs/names, source URLs, uncompressed input hashes and modification notes are recorded per ID in [manifest](SeaSources/manifest.json).

The Gulf of Venezuela follows the published Punta Espada–Punta Macolla entrance convention and a pinned existing coastal arc; [method and geographical limits](SeaSources/VENEZUELA-DERIVATION.md). It is explicitly labeled as derived, with approximately 2.4/3.8 km generalized headland proxies. No copyrighted polygon is traced. The Gulf of Guinea and Great Australian Bight use their named Natural Earth area conventions.

Legacy Celtic/Scotia SeaVoX v19 geometries and BODC (2023), CC BY 4.0 attribution are unchanged and remain linked in the app menu. No IHO v3 / CC BY-NC-SA geometry was used. [Full licensing and offline rebuild](MAPS-LICENSE.md).

| Canonical ID | Czech name | Natural Earth source | Source feature IDs |
|---|---|---|---|
| sea-gulf-of-mexico | Mexický záliv | 50m: Gulf of Mexico | 1159115399 |
| sea-hudson-bay | Hudsonův záliv | 50m: Hudson Bay | 1159115441 |
| sea-gulf-of-california | Kalifornský záliv | 50m: Golfo de California | 1159116479 |
| sea-gulf-of-alaska | Aljašský záliv | 50m: Gulf of Alaska | 1159115503 |
| sea-baffin-bay | Baffinův záliv | 50m: Baffin Bay | 1159115483 |
| sea-gulf-of-st-lawrence | Záliv svatého Vavřince | 50m: Gulf of Saint Lawrence | 1159116715 |
| sea-gulf-of-guayaquil | Guayaquilský záliv | 10m: Golfo de Guayaquil | 1159118151 |
| sea-gulf-of-venezuela | Venezuelský záliv | 10m derived Caribbean coastal arc | 1159115379 |
| sea-bay-of-biscay | Biskajský záliv | 50m: Bay of Biscay | 1159115749 |
| sea-english-channel | Lamanšský průliv | 50m: English Channel | 1159116535 |
| sea-gulf-of-bothnia | Botnický záliv | 50m: Gulf of Bothnia | 1159116589 |
| sea-gulf-of-finland | Finský záliv | 50m: Gulf of Finland | 1159116517 |
| sea-gulf-of-guinea | Guinejský záliv | 50m: Gulf of Guinea | 1159115791 |
| sea-gulf-of-aden | Adenský záliv | 50m: Gulf of Aden | 1159116333 |
| sea-mozambique-channel | Mosambický průliv | 50m: Mozambique Channel | 1159115771 |
| sea-gulf-of-sidra | Velká Syrta | 10m: Gulf of Sidra | 1159118407 |
| sea-gulf-of-suez | Suezský záliv | 10m: Gulf of Suez | 1159119103 |
| sea-bay-of-bengal | Bengálský záliv | 50m: Bay of Bengal | 1159115253 |
| sea-persian-gulf | Perský záliv | 50m: Persian Gulf | 1159115597 |
| sea-gulf-of-oman | Ománský záliv | 50m: Gulf of Oman | 1159116359 |
| sea-gulf-of-thailand | Thajský záliv | 50m: Gulf of Thailand | 1159116123 |
| sea-gulf-of-tonkin | Tonkinský záliv | 50m: Gulf of Tonkin | 1159116787 |
| sea-gulf-of-carpentaria | Carpentarský záliv | 50m: Gulf of Carpentaria | 1159116451 |
| sea-great-australian-bight | Velký australský záliv | 50m: Great Australian Bight | 1159116315 |
| sea-gulf-of-papua | Papuánský záliv | 10m: Gulf of Papua | 1159118329 |

## Code and data

- Extended `Scripts/prepare_sea_maps.py`: canonical CSV/alias matching, exact source fingerprint checks, plain/gzip offline inputs, the documented Venezuela derivation, complete 90-ID validation and deterministic per-addition provenance.
- Regenerated `GeographyQuiz/Resources/sea-maps.geojson`: valid nonempty MultiPolygons, retained rings/holes, no edits to the original 65. The asset grows from 919,698 to 1,064,211 bytes. Compressed developer inputs are outside app resources.
- Existing polygon answering and smaller-projected-area hit/drawing priority are unchanged. Every new area automatically uses the existing fixed-screen-spacing striped fill and 2-point sea borders, including correct/wrong/completed states. No pins, new mode, UI menu or runtime GIS/network dependency was added.
- The Africa **sea-only** window extends from 12°S to 30°S, with projection center latitude 10°, so the complete Mozambique Channel is visible. Country and Natural Wonders windows are unchanged. Existing zoom/pan/reset and iPad landscape map-left layout remain. Narrow gulfs such as Suez can require zoom/pan.
- Dataset ID advances to `map-focus-countries-seas-rivers-wonders-v6`; saved enum values, old history/configuration decoding, scoring rules and timing constants are unchanged.
- `Tests/reference-seas.json` preserves independent original geometry fingerprints and the exact canonical 25 additions with marine tap samples. It is registered in Swift Package, native unit and UI test bundles; it is not an app resource. Sea and Around the World expectations were updated to the new pools.

## Validation actually run

| Command / journey | Result |
|---|---|
| `python3 Scripts/validate_data.py` | PASS: country/flag/capital regression audit |
| `/tmp/zemekviz-river-tools/bin/python Scripts/validate_sea_data.py` | PASS: 90 unique IDs, all 25 valid polygons and marine samples, all 65 original fingerprints, provenance/input checksums, 18 merged Americas IDs |
| `python3 -m unittest discover -s Scripts -p test_sea_preparation.py` | PASS: 3 tests; byte-identical offline replay, fingerprint failure before overwrite, missing geometry/invalid canonical metadata and changed-headland rejection |
| `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test --scratch-path /tmp/zemekviz-seas-core` | PASS: all 88 portable tests |
| Xcode `test -only-testing:GeographyQuizTests` (in the combined initial iPhone test command) | PASS: all 92 native unit tests, including stripe spacing and actual marine hit testing |
| Expansion UI journey, six regions, iPhone portrait and iPad landscape | PASS: light and actual system dark appearances, zoom/pan, correct/wrong polygon feedback, completed/pending rendering |
| Existing Sea/Around the World UI regressions | PASS: 8 iPhone UI tests including expansion journey, both Sea menu flows, merged Americas, mixed layouts, XP results, land masking, completed-highlight and reveal preferences |
| Xcode Release build, generic iOS device, `CODE_SIGNING_ALLOWED=NO` | PASS |

The actual Swift `CountryMapRegion.hitID` is tested for every addition in every assigned region (27 assignments) at 346×220, 390×500 and 1000×550, with reachable camera states at zoom 1, 4 and 16. Original marine-interior, Irish/Celtic overlap, Baltic, land-mask, international-date-line, country, 10/20/Unlimited/All, retry/completion, mixed-mode, profile and XP tests pass.

Native commands (run from the repository root):

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
xcodebuild -project GeographyQuiz.xcodeproj -scheme GeographyQuiz \
  -destination 'platform=iOS Simulator,id=2F13F0D6-2C01-4DBE-991D-22ABC36C7BD8' \
  -derivedDataPath /tmp/zemekviz-wonders-ios \
  -only-testing:GeographyQuizTests \
  -only-testing:GeographyQuizUITests/CountryQuizUITests/testExpandedSeaStripesAndPolygonFeedbackAcrossRegions test

# Set the simulator appearance explicitly; the old AppleInterfaceStyle launch flag is ignored by UIKit.
xcrun simctl ui 2F13F0D6-2C01-4DBE-991D-22ABC36C7BD8 appearance dark
xcodebuild -project GeographyQuiz.xcodeproj -scheme GeographyQuiz \
  -destination 'platform=iOS Simulator,id=2F13F0D6-2C01-4DBE-991D-22ABC36C7BD8' \
  -derivedDataPath /tmp/zemekviz-wonders-ios \
  -only-testing:GeographyQuizUITests/CountryQuizUITests/testExpandedSeaStripesAndPolygonFeedbackAcrossRegions test

xcodebuild -project GeographyQuiz.xcodeproj -scheme GeographyQuiz \
  -configuration Release -destination generic/platform=iOS \
  -derivedDataPath /tmp/zemekviz-wonders-release CODE_SIGNING_ALLOWED=NO build
```

The focused UI regression command (after explicitly setting iPhone appearance to light):

```sh
xcodebuild -project GeographyQuiz.xcodeproj -scheme GeographyQuiz \
  -destination 'platform=iOS Simulator,id=2F13F0D6-2C01-4DBE-991D-22ABC36C7BD8' \
  -derivedDataPath /tmp/zemekviz-wonders-ios \
  -only-testing:GeographyQuizUITests/CountryQuizUITests/testExpandedSeaStripesAndPolygonFeedbackAcrossRegions \
  -only-testing:GeographyQuizUITests/CountryQuizUITests/testSeasAmericasMenuAndQuiz \
  -only-testing:GeographyQuizUITests/CountryQuizUITests/testSeasMenuAndAnswerFlow \
  -only-testing:GeographyQuizUITests/CountryQuizUITests/testAroundWorldSwitchesQuestionLayoutsAndKeepsProgress \
  -only-testing:GeographyQuizUITests/CountryQuizUITests/testMapTapSeaResultsShowEarnedXP \
  -only-testing:GeographyQuizUITests/CountryQuizUITests/testMapTapSeaIgnoresLandAndShowsWrongWaterAnswer \
  -only-testing:GeographyQuizUITests/CountryQuizUITests/testMapTapCompletedHighlightsCanBeTurnedOffFromTheMenu \
  -only-testing:GeographyQuizUITests/CountryQuizUITests/testMapTapRevealCanBeTurnedOffFromTheMenu test
```

iPad light runs used `A7E3DD9C-C111-4040-8EE9-3D86488AE859` (iPadOS 26.5). Its appearance API intermittently returned unknown/interrupted results, so the final full dark run used `89A626DD-BC61-48FC-9811-4EB7C8593778` (iPadOS 27.2), explicitly confirmed dark before the run. All six cases passed. iPhone used iOS 27.2. Logs are `/tmp/seas-expansion-*.log`; native result bundles are under the corresponding derived-data `Logs/Test/` folders.

Actual captures: [iPhone Suez stripes](Screenshots/SeaExpansion/iphone-suez-stripes.png), [iPhone Venezuela dark stripes](Screenshots/SeaExpansion/iphone-venezuela-stripes-dark.png), [iPad Mozambique](Screenshots/SeaExpansion/ipad-mozambique-stripes.png), [iPad completed/pending](Screenshots/SeaExpansion/ipad-completed-and-pending.png), [iPad actual dark stripes](Screenshots/SeaExpansion/ipad-mozambique-stripes-dark.png).

## Device installation

The signed Release update was installed on the previously paired iPad and iPhone, retaining the existing bundle identifier and local application data. Its bundled marine asset was checked byte-for-byte against the validated 90-area resource. The existing development provisioning profile expires **24 November 2026 at 18:50 CET**. Physical gameplay was not exercised.

## Blockers and limits

No missing requested IDs, unreachable representative marine targets or unresolved source-license blockers remain. Venezuela is a documented, generalized coastal derivation rather than a published named authoritative polygon. Natural Earth coastlines/conventional marine-area limits are generalized; this is an educational map, not navigation data. Physical-device gameplay, iOS 17 runtime behavior and a manual assistive-technology audit were not verified by these simulator tests.
