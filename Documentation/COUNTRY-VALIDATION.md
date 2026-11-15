# Country module validation — 2026-11-10

## Environment and scope

Xcode 27.2 (27B52), iOS SDK 27.2, iOS/iPadOS 26.5 simulators: iPhone 17 Pro and iPad Pro 11-inch M5. Deployment target remains iOS/iPadOS 17. All implementation is in GeographyQuiz-NewModule. A full SHA-256 comparison confirms all 644 original-project files remain unchanged.

The latest orientation request supersedes the initial brief: iPhone is portrait-only; iPad retains portrait, upside-down and both landscape orientations. Debug and Release generated Info.plists use separate iPhone/iPad orientation lists.

## Automated logic and data checks

19 XCTest core tests pass with zero failures: nine new map/country tests and ten existing regression tests. Production core/state line coverage is 90.92% (521/573), function coverage 91.01%; new map repository line coverage 98.55%, geometry 93.75%, engine/session 100%.

The map coverage audit passes: 197 required, 197 mapped, zero missing, extra playable or duplicate IDs; all six regions render. Polygon and MultiPolygon decoding, holes, date-line adjacency, tiny country geometry, explicit invalid-data failures, camera limits, 10/20 balanced allocations, 100 unlimited six-region rounds, region pool exhaustion, correct/incorrect score, repeat submission, wheel neutrality/locking, replay and atomic transitions are covered. Regional cache reference identity is tested.

The reproducible data script verifies the pinned upstream SHA-256 and reproduces the bundled SHA-256. Full map source/licence/coverage details are in MAPS-LICENSE.md and map-coverage-report.json.

## Build results

Debug simulator build, native test build and optimized Release simulator build all succeed. The final Debug and Release Info.plists were inspected: iPhone supports portrait only; iPad retains both landscape orientations. No signing is required for these simulator builds.

## Native UI journeys

The full 20-question All Continents iPhone journey visits all six regions, verifies region-specific map identity, neutral wheel, Submit disabled, feedback cleared and zoom reset on every question, then submits 16 correct and 4 incorrect answers and confirms the shared 16/20 results screen. It swipes the submitted wheel to verify the selection remains locked.

Native orientation tests preserve question, answer, score and zoom across attempted iPhone rotation (app stays portrait) and actual iPad rotation (map left, controls right). The visible map and action frames are asserted after layout settles. iPad portrait and 390×720 constrained content are checked. Menu selection starts the real Country screen. Dark iPhone Vatican tests exercise inset/focus, native pinch, zoom/pan/reset and Home confirmation without changing or submitting the answer.

Existing Capitals and Flags native journeys cover finite correct/incorrect feedback and results, unlimited progression/results/replay, Home cancel/exit and full-width Next hit testing. Screenshots are retained in Screenshots/Country; text summaries are stored beside this report.

Final targeted native runs pass: three iPhone journeys, six iPad acceptance/regression journeys, and a final full-screen iPad rotation capture. The 20-question acceptance and narrow iPhone journeys also pass. An earlier broad iPhone invocation failed its rotation assertion. The final test checks the app’s actual window dimensions rather than the runner’s device idiom and passes in a fresh targeted build. `country-native-test-results.txt` records the exact per-test results and which run supersedes that failure.

## Practical verification limits

- Narrow iPad testing uses a DEBUG-only constrained real-view frame, not an actual Stage Manager/Split View drag. Physical iPad multitasking resizing remains a manual check.
- No physical iPhone/iPad signing or installation was performed. iOS 17 minimum runtime was not available for simulator execution.
- Natural Earth 1:50m has generalized cartographic outlines; the original source is preserved at its native topology and tiny states use a real-geometry inset/focus rather than invented borders.
- Country names and visible interface follow the existing Czech-only app; English mode metadata is Country.
- Canvas rendering/gestures were inspected in native simulator captures, not benchmarked on older physical hardware. There are no runtime map downloads, services or dependencies.

## iPad landscape wheel refinement

The country wheel is centered vertically and horizontally in the right-hand panel. Country text uses a 28-point Dynamic Type-scaled medium font in landscape, with a taller wheel and scrolling fallback for limited height. The existing portrait font is inherited. Submit/Next stays at the bottom. A before-change native assertion measured wheel center y=230 instead of screen center y=417; the updated center-position assertion passes. Two iPad checks (rotation/selection/submission and narrow layout), one iPhone portrait regression and the Release build pass. Evidence: Screenshots/Country/iPad-landscape-centered-wheel.png.

## System Dynamic Type and header refinement

Actual system font-size tests and the shared-header fix are recorded in DYNAMIC-TYPE.md. Maximum-size header checks pass on iPhone and in both iPad orientations. The question counter remains compact, other header typography has bounded scaling, and Menu retains its accessible hit target. Separate wheel-row, map-control and menu count-button issues at extreme sizes are explicitly documented as remaining work.

## Finite Všechny země option

22 core tests pass with 91.00% core/state line coverage. Native iPhone coverage completes all 12 South American map questions, verifies results/replay and a 197-question All Continents start. Native iPad coverage completes all 14 Oceania flag questions. Debug/test and Release simulator builds pass. Exact results and screenshots are retained in all-countries-*.txt and Screenshots/AllCountries. Details: ALL-COUNTRIES.md.
