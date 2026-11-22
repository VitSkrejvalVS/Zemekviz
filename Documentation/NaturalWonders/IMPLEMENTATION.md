# Natural Wonders — dev implementation, 2026-11-22

## Checkpoint and scope

Before changing the app, dev was checkpointed and pushed as **55617fc** (application tree from **0411777**). The supplied `zemekviz_natural_wonders_codex_pack.zip` was moved from Downloads into this repository and unpacked as `zemekviz_natural_wonders_codex/`. Main is unchanged. The initial assessment is in [ARCHITECTURE.md](ARCHITECTURE.md).

## Application integration

- `NaturalWonder.swift` / `NaturalWonderRepository.swift`: validated offline catalog, lazy cached continent maps and one stable-ID pin per feature. North/south American seed identifiers are adapted to the existing application identifiers. All original 150 IDs and memberships are retained; Czech names are supplied separately from canonical English names.
- `Models.swift`, `QuizEngine.swift`, `QuizSession.swift`, `AppViewModel.swift`: existing selector, regional/balanced world pools, 10/20/All/Unlimited, answer locking, transient feedback, All-mode completion/retries, guarded submission and durable XP/history. Kolem světa retains its original explicit allowlist. Existing saves and settings decode without migration. Dataset metadata is versioned; pin speed bonuses remain uncalibrated rather than borrowing list-selection timing.
- `MapPinLayout.swift` and `PinMapView.swift`: existing river clustering/renderer extracted and shared, retaining the RiverMapRegion delegation API, 44-point targets, camera, drag/pinch/double-tap protection, map controls and colors. Rivers keep their paths; wonders supply pins only. Close groups zoom on activation and never submit a cluster ID. Every feature is independently reachable at the existing maximum zoom.
- `MapTapQuizView.swift`: existing phone/tablet layouts. Optional photos start hidden. The button **below the map on iPhone and iPad** toggles an aspect-fit overlay inside the existing map frame. Showing it does not resize the map; map input and map accessibility elements are suppressed while open. A second tap hides it, and changing the question resets it. No photo means no button or gap. No runtime image download exists.
- `MainMenuView.swift` / `WonderPhotoCreditsView.swift`: offline photo credits under **O datech a zdrojích → Fotografické zdroje**. Original URLs are optional outbound links.
- Explicit Xcode source/resource entries and SwiftPM resources are updated. Unit and UI regression tests cover the module and shared map behavior.

## Catalog and geographic evidence

| Existing region | Playable | Source checks recorded | Pending anchors |
|---|---:|---:|---:|
| Europe | 25 | 16 | 9 |
| Asia | 25 | 16 | 9 |
| Africa | 25 | 13 | 12 |
| North America | 25 | 17 | 8 |
| South America | 25 | 20 | 5 |
| Australia + Oceania | 25 | 9 | 16 |
| All Continents | **150** | **91** | **59** |

“Source checks” does **not** mean 91 independently surveyed or authoritatively verified coordinates. Evidence levels are explicit in `geo-evidence.json` and the per-ID `geo_anchor_review.csv`:

- 63 anchors lie within matching generalized Natural Earth physical polygons, including the corrected Greenland glaciated area.
- 8 specific points are within 2 km of matching Natural Earth landmark/elevation points.
- 18 specific anchors cross-match named Wikimedia coordinates within 2 km. Wikipedia/Wikidata can share provenance, so independent authoritative review remains outstanding.
- Cape of Good Hope was corrected using named coordinate references, with SANParks distinguishing it from Cape Point; this is also a cross-check, not a survey.
- To Sua was corrected to the location in the Samoa Tourism Authority listing's embedded map.
- **59 anchors remain pending**, retaining provisional seed locations and detailed source-distance/ambiguity notes. Broad reference points are not treated as proof that an anchor lies within a feature.

Corrections recorded in [anchor-corrections.json](anchor-corrections.json):

| Feature | Supplied (latitude, longitude) | Bundled (latitude, longitude) | Reason |
|---|---|---|---|
| Greenland ice sheet | 72, −42 | 72, −46 | In-feature representative point inside the existing North America window, confirmed against glaciated-area geometry; map window unchanged. |
| Cape of Good Hope | −34.357, 18.497 | −34.358055555556, 18.471944444444 | Supplied anchor represented Cape Point, a distinct headland. |
| To Sua Ocean Trench | −14, −171.43 | −14.04392, −171.56229 | Official Samoa tourism map locates the feature beside Lotofaga on Upolu's south coast. |

Examples needing continued editorial review: Torres del Paine's representative point; the Pitons identity lookup redirects to a disambiguation page; some summit and coast coordinates differ from Wikimedia (including Mount Kenya and the Twelve Apostles). No blind coordinate replacement was applied. The original seed inventory remains untouched.

The six supplied proximity warnings, and other nearby groups such as Southern Alps/Aoraki, use existing pin clustering rather than artificial geographic offsets. Core tests verify all 150 pins occur in default-zoom groups at a narrow phone size and can be reached individually at maximum zoom. Oceania uses the existing date-line-aware projection; positive and negative longitude equivalence is tested.

Natural Earth archive versions, URLs and SHA-256 hashes are in `natural-earth-sources.json`. These generalized boundaries are cartographic evidence, not authoritative feature extents. Wikimedia identities/coordinates and disambiguation flags are cached in `wikimedia-geography.json`. To Sua's official listing/map query is recorded in `official-anchor-evidence.json`.

## Photographs and licenses

The Commons discovery helper was run with a descriptive project User-Agent/contact and throttling across all 150 features. Machine candidates are research only; discovery is not approval.

**Bundled: 1 / pending: 149 / rejected candidates: 1.** The rejected candidate belongs to a pending feature, so these are not three disjoint feature counts. The Carpathian candidate's window frame obscured an otherwise licensed landscape; it was not bundled. The remaining candidates have not had individual subject/license review and must not be treated as approved.

Approved Alps photograph:

- Work: **Julian Alps with Prisojnik and Razor**; author **Michael Gäbler**.
- [Original Commons file](https://commons.wikimedia.org/wiki/File:Julian_Alps_with_Prisojnik_and_Razor.jpg), [CC BY 3.0 Unported](https://creativecommons.org/licenses/by/3.0/).
- Visually reviewed, recognizable Julian Alps near Kranjska Gora/Lake Jasna, Slovenia; a representative Alps landscape.
- 960 × 508 JPEG; exact contribution **228,944 bytes**. Wikimedia thumbnail resize; no crop or additional image modification. Aspect-fit in app.
- SHA-256 `95461842473e21d1802292c2d76dd88667fd1fb69642f2a06c5d97550f79c1ba`.
- Trace: `approved_photos.json` → `sourced_photos/photo_attributions.json` → `natural-wonders.json` → `wonder-photo-europe-alps.imageset`. The validator checks approval flags, file identity, author/title/license, byte equality, hash and absence of unapproved wonder assets.
- Offline credits include the work, author, resize/no-crop notice, named license/version and source/license links. No generic Wikimedia attribution replaces the author's credit.

## Reproduction and validation

Offline adaptation and media/inventory audit (Python standard library):

```sh
python3 Scripts/prepare_natural_wonders.py
python3 Scripts/validate_natural_wonders_integration.py
python3 zemekviz_natural_wonders_codex/validate_natural_wonders.py zemekviz_natural_wonders_codex/natural_wonders_catalog.json
```

For refreshing Natural Earth evidence, install `Scripts/requirements-natural-wonders.txt` in a virtual environment, download exactly the archives listed in `natural-earth-sources.json`, verify their hashes, then run `prepare_natural_wonders.py --source-dir <archive-directory>`. Without that option the adapter reuses cached evidence. To refresh Wikimedia research, run `research_natural_wonders.py` with network access, then manually review identity/disambiguation matches before treating them as geographic evidence.

Photo discovery/download uses the supplied helper and a descriptive Wikimedia-compliant `--user-agent`. Add individual approvals only after original-source license and actual-subject review. Download checks are followed by the independent integration validator; only approved JPEG assets enter the app catalog.

Validated with `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`:

- `swift test --scratch-path /tmp/zemekviz-wonders-core`: **87 tests passed**, including the explicit negative/positive-longitude wrapping test.
- Xcode Debug simulator `test -only-testing:GeographyQuizTests`: **89 tests passed** on iPhone 18 Pro / iOS 27.2, and **89 passed** on iPad Pro 11-inch M5 / iPadOS 26.5. After adding the explicit dateline test, a focused native `-only-testing:GeographyQuizTests/NaturalWonderTests` run passed **all 6** tests.
- Three new UI journeys passed on **both** devices: photo toggle/frame preservation/input lock/reset/missing-photo fallback; selector, offline author/license credits and accessibility XXXL; all six regional overviews/cluster expansion with alternating light/dark appearance. iPad landscape verifies map-left layout. Screenshots are attached to the test result bundles.
- Existing iPhone country-map tap/lock/next, sea wrong-answer/land rejection, and Rivers difficulty/pin/cluster/drag/pinch/double-tap journeys passed.
- `xcodebuild ... -configuration Release -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build`: **BUILD SUCCEEDED** with the final resources and UI.
- Original pack validator: **0 errors, 6 proximity warnings**. Independent integration validator: **PASS** for exact seed membership/counts, coordinate bounds, correction records, approval/attribution matching, hashes and absence of unapproved photo assets.
- GIS adapter ran successfully against the four recorded Natural Earth archives. Cached offline adapter then regenerated the same runtime catalog and passed the independent validator.
- Initial UI test assertions were corrected to wait for asynchronous zoom updates and to locate the native SwiftUI license link by identifier; final reruns pass. No unresolved test failures remain.

Logs/results remain in `/tmp/zemekviz-wonders-*.log` and the `Logs/Test` directories of `/tmp/zemekviz-wonders-ios` and `/tmp/zemekviz-wonders-ipad`. Final native focused/country regression: `/tmp/zemekviz-wonders-last-check.log`. These are local build artifacts, not part of the application bundle.

## Remaining limits

59 anchors require feature-level geographic review; 19 other points have coordinate cross-checks rather than independent authoritative verification. Some Natural Earth feature boundaries are deliberately generalized. All 150 remain playable as requested, with the evidence status retained rather than claiming complete validation. 149 features have no approved photo. Additional sourcing requires individual visual and rights review.

Physical-device installation and hardware timing calibration were not part of this update. Simulator checks do not establish real-device touch performance or minimum-iOS-version behavior. No production signing/App Store distribution was performed.
