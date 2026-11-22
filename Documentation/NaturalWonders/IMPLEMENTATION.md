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

**Updated photo coverage: 150 / 150 approved and bundled, 0 pending feature images.** This replaces the initial one-photo implementation. There are **148 landscape photographs and two unlabelled satellite images**, for the Great Blue Hole and Fiji’s Great Sea Reef. Satellite imagery is recorded explicitly in the evidence and credits; it is not represented as a ground photograph or an annotated diagram. The original names, anchors and gameplay remain unchanged.

Every selected file's original Commons description/licensing section and actual local image were reviewed by Codex. This is AI visual/source review, not a claim of a human legal sign-off. Fifteen explicitly reviewed candidates were rejected, including maps, a visitor sign, a motel sign, intrusive watermarks, weak landscape cues, a wrong-country reef, and ambiguous author/date/license fields. Other unselected discovery results are unapproved research candidates. The rejected list and accepted IDs are in [photo-review.json](photo-review.json).

[PhotoSources/review-evidence.json](PhotoSources/review-evidence.json) records the source page/revision/timestamp, review method, subject basis, original description checksum and reviewed image checksum for each of the 150 entries. The approved download workflow rechecks current metadata and refuses image bytes that differ from the visually reviewed SHA-256. The independent validator checks approval flags, source, author/title/license/custom attribution, byte equality and hashes, and refuses missing approved images or extra unapproved assets.

Licenses are retained per image: CC0; CC BY 1.0, 2.0, 2.5, 3.0 and 4.0; CC BY-SA 2.0, 3.0 and 4.0; and the single NASA public-domain image with explicit reviewed rights evidence. Earlier Commons HTTP/deed URLs are normalized to the same canonical license, without accepting NC/ND or arbitrary hosts. For ShareAlike images, the distributed thumbnails retain their exact stated license. No crop, recolor, text overlay or other image adaptation was made by this project; images render aspect-fit. Plain reusable image copies and attribution are also retained in the repository, without additional restrictions on their reuse. A collection does not claim to relicense the individual photographs as application code.

Custom attribution fields (including photographer websites, copyright notices, named photographers behind institutional accounts, and the Copernicus data notice) are carried into the offline credit view. Every record includes a source link and exact license/version link. No generic Wikimedia credit replaces the photographer's credit. NASA's Great Sea Reef image is credited to Norman Kuring / NASA Ocean Color Team, with the original NASA article and media-use guidance recorded as evidence. The Blue Hole image credits Monja Šebela / Sentinel Hub and retains its modified Copernicus Sentinel data notice.

Credits remain under **O datech a zdrojích → Fotografické zdroje**. All images are optional in the model, and a dedicated test strips the photos to verify that missing media still permits gameplay. The released catalog has an image for every question. The show/hide button remains below the map on both iPhone and iPad; images start hidden and never shrink the map when toggled.

**Exact bundled image bytes: 30,965,719** (about 29.53 MiB), under the 35 MB target. Each of the six regions has all 25 image cues. License counts: 12 CC0; 1 CC BY 1.0, 17 CC BY 2.0, 1 CC BY 2.5, 14 CC BY 3.0, 15 CC BY 4.0; 6 CC BY-SA 2.0, 30 CC BY-SA 3.0, 53 CC BY-SA 4.0; 1 reviewed NASA public-domain image. No image bytes were altered after visual review. Final validation results follow below.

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

## Complete-photo update validation

- `python3 Scripts/test_natural_wonder_photo_pipeline.py`: **3 tests passed**, including rejection of NC/ND/false-host URLs, canonicalization of legitimate older/deed URLs, preservation of custom attribution and refusal of changed thumbnail bytes.
- `python3 Scripts/prepare_natural_wonders.py` and `python3 Scripts/validate_natural_wonders_integration.py`: **150 approved / 0 pending, 30,965,719 exact bundled bytes**, matching source approval, file-page evidence, attribution, hash, asset catalog and review-CSV records.
- `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test --scratch-path /tmp/zemekviz-wonders-core`: **87 tests passed**, including missing-photo model/gameplay fallback.
- Native iPhone 18 Pro / iOS 27.2: **91 unit tests passed**, including loading **every one of the 150 images** through `UIImage(named:)` from the built app asset catalog; all **3 Natural Wonders UI journeys passed**.
- Native iPad Pro 11-inch M5 / iPadOS 26.5: all **7 focused Natural Wonders unit tests** and the same **3 UI journeys passed**. These check the below-map toggle, unchanged map frame, blocked map taps while the image is open, hidden state on the next question, offline author/license credits, accessibility XXXL and image display in all six regions. Landscape retains the map-left layout.
- Final unsigned Release iOS build: **BUILD SUCCEEDED** with the complete image catalog.
- Logs: `/tmp/nw-photos-core.log`, `/tmp/nw-photos-iphone.log`, `/tmp/nw-photos-ipad.log`, `/tmp/nw-photos-release.log`. Screenshots are attached to the Xcode test result bundles in the corresponding derived-data directories.

## Remaining limits

59 anchors require feature-level geographic review; 19 other points have coordinate cross-checks rather than independent authoritative verification. Some Natural Earth feature boundaries are deliberately generalized. All 150 remain playable as requested, with the evidence status retained rather than claiming complete validation. All 150 entries now have approved image cues; the two satellite images are contextual views rather than close landscape photographs. Future image replacements still require individual visual and rights review.

The complete-photo Release build was signed with the existing matching development identity/profile and installed over the existing app on the connected **iPad Pro 12.9-inch (4th generation)**. Device installation succeeded and the signed bundle contains all 150 image records. Remote launch was blocked by iOS because the iPad was locked; the user must unlock it and open the installed app. No uninstall or profile-data reset was performed, and repository signing settings were not changed. Automatic Xcode signing lacked an account/profile; the already valid embedded provisioning profile was reused instead.

That existing development profile expires **2026-11-24 at 18:50 CET (17:50 UTC)**; the installed development app needs re-signing/renewal after expiry. Hardware touch/timing calibration and hands-on physical-device UI inspection were not performed. The UI/photo behavior was verified on iPhone and iPad simulators; minimum-iOS-version behavior and App Store distribution were not checked.
