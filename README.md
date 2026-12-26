# Zeměkvíz

Native SwiftUI geography game for iPhone and iPad, iOS/iPadOS 17+. All interface text is Czech. No network, accounts, advertising SDKs or external application dependencies are required.

## Open and run

1. Open `GeographyQuiz.xcodeproj` in Xcode 15 or newer (verified using Xcode 26.5 and 27.2).
2. Select the shared **GeographyQuiz** scheme and an iPhone or iPad simulator, then Run.
3. For a physical device, choose your development team under Signing & Capabilities and set a unique bundle identifier if required.
4. Select a continent, Capitals, Flags or Country (Země), and a session length. Press START. Answer once, review the feedback and advance manually. The Home button remains visible during play and confirms abandoning a session. Unlimited sessions have a separate finish-and-results button.

Ten questions, Všechny země and unlimited play work for all six regions. Všechny země asks each eligible country once in random order and finishes: 12 questions for South America, 14 for Australia/Oceania, or 197 for All Continents. It works in Capitals, Flags and Country and retains the same finite-session results/replay flow. Twenty distinct questions are available where at least 20 sovereign states exist. South America (12) and Australia/Oceania (14) explicitly disable 20 rather than repeating countries. Changing to either region changes an existing 20 selection to 10.

## Features

- Six continent pools and a combined 197-country pool, including all UN members, Vatican City/Holy See, Palestine, Kosovo and Taiwan.
- Capital and flag modes with four distinct options, exactly one correct choice, and same-continent distractors even in combined play.
- Country mode: offline Natural Earth vector maps, blue target, a searchable alphabetical answer list, explicit Submit, microstate inset/focus, pinch/pan/reset and balanced regional rounds. iPhone is portrait-only. iPad landscape places the map left and controls right, based on available dimensions.
- All 197 offline high-resolution PNG flags preserve their aspect ratios, including Nepal and square flags.
- Injectable seeded randomness, no repeated countries in finite play, complete shuffled cycles without immediate boundary repeats in unlimited play.
- Duplicate-tap protection, manual next question, final-answer review, accurate results and replay.
- Persisted region, mode, question count and capital-mode country-name visibility. Všechny země is a distinct finite-length choice that recomputes its total from the selected region.
- Adaptive layouts, iPad content limits and larger vertically stacked answers, light/dark appearance, Dynamic Type, VoiceOver labels, non-colour answer feedback and Reduce Motion support.

## Pohoří

**Pohoří** includes 178 unique GMBA mountain ranges across six continental catalogs, with Lehká/Střední/Těžká difficulty and 10/20/Všechny/Neomezeně lengths. Tap a wavy polygon to answer immediately, review the result, then press **Další otázka** to continue. Parent systems and nested ranges use separate selectable layers. **Studovat pohoří** opens an independent exploration map with information cards. All maps and study data are offline. [Implementation, sources and focused tests](Documentation/MountainRanges/IMPLEMENTATION.md).

## Státy USA

Identify all 50 US states on an offline Census vector map, with Alaska and Hawaii insets. Tap a state to submit immediately and see the result; zoom and pan allow precise selection of small states. Choose 10, 20, Všechny or Neomezeně. Všechny keeps completed states green and retries missed states until all 50 are found. Results include first-attempt accuracy and total mistakes. This module always uses the USA, independently of the previously selected continent. [Implementation, data sources and preprocessing](Documentation/USStates/IMPLEMENTATION.md).

## Map-tap quizzes

**Moře** includes 90 offline marine polygons: all 65 original seas plus 25 gulfs, bays and channels. Every selectable area inherits the existing striped fill and thicker borders. Americas remains one 18-area selection; Aden and Suez are available on both Africa and Asia maps. The Africa sea-only window now includes the full Mozambique Channel. [Sources, geography and validation](Documentation/SEAS-EXPANSION.md).

Run the shared GeographyQuiz scheme on an iPhone or iPad simulator. In **Země** or **Moře**, choose a region and length, then tap the named area on the map. The next question appears only after you advance. Use the zoom buttons or pinch, drag to pan, and reset to return to the regional view. On iPad in landscape, the map is on the left.

10, 20, and Unlimited show temporary feedback and use the standard question order. The setup has a separate switch to reveal the correct outline after a missed tap, enabled by default. All mode keeps correctly identified areas green by default. Its setup switch can clear the green fill on the next question while the game continues to track completed areas and ignore taps on them. A miss goes to the back of the retry queue. The initial seeded deck is asked once before retries, and the challenge ends when every unique area is correct. Results show accuracy across attempts, mistakes, and completion time. **Kolem světa** still uses the name picker for its map questions. Map-tap sessions record XP and history using the same durable progression system as the other quizzes.

The canvas and hit tests use the same fitted projection, camera, and viewport clipping. Even-odd path containment respects polygon holes and separate islands. Land masks sea hit targets. Where bundled seas overlap, the smaller visible projected area wins, with stable IDs breaking ties. For example, the Irish Sea gets priority in its overlap with the Celtic Sea. Small areas may require substantial zoom. Outlines beyond the current zoomed view can be seen after panning or resetting. The visual map offers VoiceOver direct touch and feedback labels. A nonvisual way to solve geographical taps is outside this prototype.

Run `swift test --filter MapTapTests` for geometry and session rules. The shared Xcode test scheme also includes map-tap UI tests for iPhone and iPad. The checkout uses the local `dev` branch of the existing repository.

## Natural Wonders on dev

**Přírodní divy** adds 150 offline name-to-pin questions: 25 each in Europe, Asia, Africa, North America, South America and Australia/Oceania. Choose 10, 20, All or Unlimited. Existing pin clusters, zoom/pan/reset, transient feedback, All-mode retries and durable XP are shared with Rivers. All Continents focuses on the current question's region. Kolem světa keeps its existing modules.

Photos stay hidden by default on both iPhone and iPad. **Zobrazit fotografii** below the map toggles an aspect-fit photo overlay without changing the map size; tap again to hide it. Map input is blocked while the photo is shown, and the next question hides it. Questions without approved photos have no button or empty space. Every question now has an approved offline image: 148 landscape photographs and two documented satellite images (Blue Hole and Great Sea Reef), approximately 31 MB in total. Credits, copyright notices and exact license versions are available offline under **O datech a zdrojích → Fotografické zdroje**. Commons file descriptions, license evidence and actual thumbnail bytes were reviewed individually; the download validator pins the reviewed image hashes.

Source checks cover 91 anchors at varying evidence levels; 59 remain provisional. All are playable, with pending status retained in the review log. See [implementation and validation report](Documentation/NaturalWonders/IMPLEMENTATION.md), [anchor review](zemekviz_natural_wonders_codex/geo_anchor_review.csv), and [corrections](Documentation/NaturalWonders/anchor-corrections.json). The original pack ZIP and unpacked inputs are retained in the repository. Run `python3 Scripts/validate_natural_wonders_integration.py` and `swift test --filter NaturalWonderTests` to validate.

## Rivers on dev — partial catalog

**Řeky** adds offline blue river centerlines and tappable midpoint pins on the existing continent maps. Choose Vše / Lehké / Střední / Těžké; counts and available lengths use only validated bundled records. Tap a neutral individual pin to answer, or a numbered cluster to zoom. Country/sea controls, immediate feedback, All-mode retries, XP and saved history are retained. Rivers always use pin taps, including when legacy map-answer testing is enabled. Rivers are not included in Kolem světa.

This branch includes **241 mapped rivers out of the requested 380**: Europe 50, Asia 49, Africa 37, North America 46, South America 35, Oceania 24. **All 105 Easy-tier rivers are playable**, including the 75 formerly excluded records in the [original source audit](Documentation/RIVERS-MAJOR-AUDIT.md). Explicit path selections correct source identities, retain mapped centerlines and limit approximate endpoint joins to 2.2 km. Some Medium/Hard tiers still have fewer than ten rivers; unavailable 10/20 lengths are disabled, while All and Unlimited work. The remaining 139 Medium/Hard candidates stay excluded. Natural Earth is generalized cartography; full surveyed source-to-mouth coverage is not claimed. See the [Easy-tier implementation](Documentation/RIVERS-EASY-IMPLEMENTATION.md), [data policy](Documentation/RIVERS-DATA-POLICY.md) and [validation](Documentation/RIVERS-VALIDATION.md).

Run the Python commands in the data policy to reproduce/validate the catalog. Full-content validation intentionally fails until all 380 and the exact original quotas are ready. `--allow-partial` validates the currently playable subset. `swift test` and the shared Xcode scheme include river geometry, pin/cluster, difficulty, scheduling, XP and backward-compatibility regressions. `--ui-testing --snapshot-game --snapshot-rivers --snapshot-region europe` launches a deterministic river screenshot session.

## Player progression

Open **Profil hráče** to edit the local name or emblem, view rank progress, filter statistics and inspect saved answers. Each level L starts at `50 × (L − 1) × L` XP. Level 100 starts at 495,000 XP. Lifetime XP continues to accumulate.

XP is calculated for a segment of Q submitted answers and C correct answers. Base XP is `2Q + 10C` and accuracy XP is `5C²/Q`, rounded half up. A completed segment adds Q XP at 50% accuracy or above. An uninterrupted, timed segment with at least 10 answers and at least 70% accuracy can earn up to 10% of base plus accuracy XP for speed. Unlimited and all-eligible games save full ten-answer checkpoints. The final all-eligible remainder is a completed segment. An early exit or recovered interruption earns half the base plus accuracy XP for the unawarded remainder, rounded half up, if it has at least three submitted answers.

The app writes a versioned profile, session history, and XP ledger together to `Application Support/Zemekviz/profile.json`. Open windows have independent quizzes and share the same serialized profile store. Quiz preferences still use UserDefaults. History starts with this version. The last accepted answer in a finite game saves completion before the player advances to Results. After a relaunch, any open game becomes interrupted and keeps its saved answers and eligible XP. Its wall duration ends at the last saved activity.

Active answer time excludes feedback and time away from the app. Initial per-question speed references are provisional and configurable in `TimingReferences`: Flags 6 s, Capitals 8 s, Country 18 s, Seas 16 s. Mixed games use the actual question type and Seas statistics use the displayed map. Changing quiz content, generation rules, or timing references requires updating the corresponding version for comparable personal records.

The data model reserves a separate Speed Run style and timing policy, with seeded set comparison by accuracy and then continuous elapsed time. Public leaderboard verification and Speed Run gameplay are outside this release.

## Code map

- `GeographyQuiz/Core`: Codable models, JSON repository, question strategies, seeded engine and value-type session rules. No UI dependency.
- `GeographyQuiz/State`: main-actor view model owns navigation, preferences and session lifecycle and is included in the portable test target.
- `GeographyQuiz/UI`: SwiftUI screens and reusable components render that state.
- `GeographyQuiz/Resources`: local database and compiled flag asset catalog. Original SVG sources are retained in `Documentation/FlagSources`.
- `Tests`: rule tests and separately enumerated reference inventory.
- `UITests`: native XCTest UI journeys including both answer outcomes, finite results, unlimited finish, replay, home confirmation and country-name visibility.
- `Scripts/validate_data.py`: independent coverage and flag audit, producing JSON and Markdown reports.
- `Documentation/DATA-POLICY.md`: classifications, special capitals and source trail.

Capitals and Flags use `QuestionStrategy` for four-option questions. Country supplies the complete regional answer pool and balanced scheduling. All modes share scoring, answer locking, session progression, results and navigation.

## Validation

From this directory:

```sh
python3 Scripts/validate_data.py
swift test --enable-code-coverage
xcodebuild -project GeographyQuiz.xcodeproj -scheme GeographyQuiz \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' test
```

Use any installed simulator name. If command-line tools point to the standalone tools, prefix Swift/Xcode commands with `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`. The Swift package is a companion for portable core tests; the app itself opens directly through the Xcode project without package installation or a project generator.

See `Documentation/COUNTRY-MODULE.md` for map architecture, provenance, geometry policy and modified files; `Documentation/COUNTRY-VALIDATION.md` records the new module verification. `Documentation/ALL-COUNTRIES.md` describes the finite Všechny země option and its tests. Earlier validation is retained in `Documentation/VALIDATION.md`; `Documentation/coverage-report.md` lists exact per-region inventory coverage. Simulator screenshots are in `Documentation/Screenshots`. Real system text-size tests, the bounded shared header and remaining extreme-size issues are documented in `Documentation/DYNAMIC-TYPE.md`.

## Data and licensing

The independent inventory is 45 Europe, 49 Asia, 54 Africa, 23 North America, 12 South America and 14 Australia/Oceania. Countries have exactly one continent. North America includes Central America and the Caribbean; South America includes Guyana and Suriname. Territories are excluded.

Read `Documentation/DATA-POLICY.md` for Russia, Turkey, Caucasus, Cyprus, disputed status and complex capital conventions. The dataset is a dated snapshot; future capital or flag changes require an offline resource update and a new audit.

Country metadata attribution: mledoze/countries, ODbL 1.0. Adapted database remains ODbL 1.0. Flags: hampusborgos/country-flags (upstream public-domain statement). Licence texts and source attribution are included under `Documentation`, and credits are accessible from the menu. Map geometry: Natural Earth 1:50m Admin 0 Countries, public domain; pinned source, checksums and reproducible preparation are documented in `Documentation/MAPS-LICENSE.md`. Application code was created for this project. The approved app icon and generation notes are included in `Documentation/Branding`.

## Distribution

The project is ready for local builds and simulator use. App Store distribution requires your Apple signing team, provisioning, store listing and submission. No distribution credentials are embedded.

## Privacy and App Review

The full Czech privacy policy is bundled in `GeographyQuiz/Resources/PrivacyPolicy.txt` and opens offline from **Zásady ochrany soukromí** at the bottom of the main menu. The public policy is hosted at https://vitskrejvalvs.github.io/Zemekviz/; contact: vitekskrejval@icloud.com. Keep `docs/index.html` synchronized with the bundled policy.

The iOS app targets iPhone and iPad; Mac Catalyst and Designed for iPad on Mac destinations are disabled. App Store Connect availability is a separate setting. Prepared review notes and the remaining metadata steps are in `Documentation/AppReview/REVIEW-NOTES.md`. No App Store Connect changes were made for this update.

## License

The original application source code is licensed under the Apache License, Version 2.0. See [LICENSE](LICENSE).

Bundled data, illustrations, flags, maps, and other third-party materials retain their respective licenses and attribution requirements; the code license does not replace those terms. See the data and licensing section above and the license and attribution notices under `Documentation/`.
