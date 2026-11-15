# Validation record

Date: 8 November 2026. Initial builds used Xcode 26.5 (17F42) and iOS Simulator SDK/runtime 26.5. Latest Menu regressions used Xcode 27.2 (27B52), SDK 27.2 and the iOS 26.5 runtime. Deployment target: iOS/iPadOS 17.0. No signing credentials or external runtime dependencies are required for the simulator builds.

## Completed checks

| Check | Result |
|---|---|
| Independent inventory and flag audit | PASS: 197 expected and actual records; no missing/unexpected IDs, duplicate IDs, missing PNG assets or invalid capital fields |
| Continent membership | PASS: exact independently maintained ID sets for all six continents |
| Original flag aspect ratios | PASS: 1200-pixel PNGs checked against retained SVG view boxes |
| Swift package unit/integration tests | PASS: 10 tests, 0 failures |
| Core and navigation line coverage | 89.95% (170/189 instrumented lines) |
| Question engine line coverage | 100% |
| Session rules line coverage | 100% |
| Navigation/preferences view-model line coverage | 93.33% |
| Native app Debug build | BUILD SUCCEEDED, arm64 and x86_64 simulator |
| Native app Release build, including latest Menu fix | BUILD SUCCEEDED |
| Native unit and UI test target compilation | TEST BUILD SUCCEEDED |
| iPhone 17 Pro simulator | App installed and launched; menu, Nepal flag aspect ratio, incorrect/correct answer feedback and pinned Next control visually inspected |
| iPad Pro 11-inch (M5) simulator | App installed and launched; Oceania flag choices, light/dark appearance and latest vertically stacked answer layout visually inspected |
| Xcode project and privacy manifest syntax | PASS, plutil |

The final portable suite has ten executable tests. A UIKit-only asset-loading test is additionally included in the native test target and is not counted as a portable test. The eight UI test journeys include an iPad-specific assertion for large, vertically stacked answer frames.

## What the portable tests establish

- Exact independent country inventories, unique IDs, Czech names, capital fields and consistent asset identifiers.
- Both question modes across every one of the 197 countries, exactly four unique options, one correct option, four randomized correct-answer positions and same-continent distractors.
- Rejection of ambiguous capital pools, invalid JSON, duplicate records and invalid settings.
- Finite sessions of 10 and 20 where mathematically possible, with no country repetition and correct final results.
- Rejection of 20-question South American/Oceanian sessions rather than silently repeating countries.
- Complete repeated South American cycles and an unlimited Oceania session lasting beyond three initial pools, with no immediate boundary repeats.
- Invalid/repeated tap rejection, score correctness, manual finish, answer counting, new-game reset and deterministic randomness.
- Saved preferences, continent changes, automatic count correction, navigation to/from gameplay and results, replay and error recovery.

Detailed output: `core-test-results.txt`, `test-coverage.txt`, `coverage-report.md`, and `coverage-report.json`.

## Native XCTest execution status

An initial `xcodebuild test` attempt compiled both test targets but could not execute the simulator tests. Xcode repeatedly reported `DTServiceHubClient failed to bless service hub` / inability to connect to `com.apple.instruments.deviceservice.lockdown`. `DevToolsSecurity -status` reported Developer Mode disabled on this Mac. The stalled run was stopped; it is not reported as a passing native test run. No system security settings were changed.

The native UIKit asset-loading test and broader UI suite did not complete in the initial environment. Their compilation passed. Later focused Menu UI tests executed successfully on both iPhone and iPad; see the latest verification below. Portable rule/navigation tests, resource auditing, actual app builds, simulator launches and visual checks were completed independently. The screenshots are real simulator captures; debug screenshot launch arguments use the real engine and session transitions, not mock questions or fabricated results.

The remaining automated UI journeys, device rotation, every Dynamic Type size and physical-device behavior still require validation. Only iOS 26.5 simulator runtimes were available; iOS 17 is the configured minimum, not a separately exercised runtime.

## Latest iPad refinement

All four answers use one vertical stack in portrait and landscape. On a regular-width iPad, each answer has a minimum height of 104 points, 22-point text at the default Dynamic Type setting and a larger answer badge. The flag grows to 300 points high. The menu remains pinned at the top and Next remains pinned at the bottom after answering. `Screenshots/iPad-stacked-answers.png` shows the final layout with real answer feedback. An obsolete two-column screenshot was removed.

## Data policy and distribution

The coverage audit validates against the specified 193 UN members + two observer states + Kosovo + Taiwan inventory. Classification and special capital conventions are documented in DATA-POLICY.md. Complex cases are explicit; structural validation does not imply universal agreement on disputed political designations.

South America has 12 eligible countries and Oceania 14. Their 20-question option is disabled to preserve the strict no-repeat requirement; 10 and unlimited are available for both. All other regions and the combined pool support 20.

App Store submission, physical-device provisioning and signing were not performed. Those require the owner's Apple developer team and distribution setup.

## iPhone fourth-answer visibility correction

The compact-width question layout now uses a height-adaptive flag (100–170 points), smaller question typography and tighter spacing. Compact answer cards retain a minimum height of 56 points. The Next button is a separate sibling below the ScrollView rather than an inset over its container, so it reserves its own space and cannot overlay answer content. Large text and long answers can still scroll inside the remaining space.

The iPhone 17 Pro screenshot was refreshed after submitting a real answer. All four choices, the feedback and Next button are visible together. The iPad's 104-point vertically stacked answer cards remain unchanged. Debug app and all test targets compiled successfully (`TEST BUILD SUCCEEDED`); Release build also succeeded. The fourth-answer UI regression checks that the fourth answer lies fully above Next after submission. It subsequently passed in a focused native iPhone run, as recorded below.

## Compact gameplay top bar

The current game mode title (Hlavní města or Vlajky) now appears in the top information bar, above the compact progress counter. Finite sessions show `3 / 10` or `3 / 20`; unlimited sessions show the current number only. VoiceOver retains the full Czech question-progress description. The former mode heading above the flag was removed. The updated app build succeeded.

## iPhone Menu confirmation fix — automated verification

The reported iPhone failure was reproduced by a native XCTest tap: Menu existed and received a tap, but the exit confirmation did not appear. The header now renders one explicit layout branch with one Menu button instead of measuring multiple interactive branches in ViewThatFits. The button has a minimum 44-point hit area and explicit capsule content shape. Exit confirmation is a screen-level alert attached outside GeometryReader's content closure. An explicit accessibility container also preserves the child identifiers for automation.

The same real tap journey passed on iPhone 17 Pro and iPad Pro 11-inch (M5): open Menu before answering, cancel and remain in the game, answer, open Menu and exit, start a fresh session, then exit before answering. Both selected test runs finished with `TEST SUCCEEDED`, one test and zero failures each. Logs are included as `iphone-menu-test-results.txt` and `ipad-menu-test-results.txt`.

An additional combined native-unit/multi-destination attempt stalled during runner startup and was stopped; it is not counted as a passing run. Individual focused UI runs succeeded. No system security settings were changed.

The native iPhone fourth-answer visibility regression also passed after this fix (one test, zero failures). It asserts that the complete fourth option lies above Next and inside the screen after answering. See `iphone-answer-visibility-test-results.txt`.

The final Release build with this Menu fix completed with `BUILD SUCCEEDED` under Xcode 27.2.

## iPhone dark appearance — tested and refined

A focused native XCTest journey ran on iPhone 17 Pro with the simulator and app in dark appearance. It exercised the menu, a wrong answer, correct-answer reveal, all answers locked after submission, the fourth answer remaining fully above Next, next-question progression, a correct answer and score increment, manual results (1/2 correct), replay resetting the score, Menu cancellation and exit.

The baseline functional journey passed, but screenshot review found dim teal text on the finish action, results Menu link and exit confirmation's Cancel action. The app's inherited tint now uses Palette.highlight, which resolves to a brighter mint in dark appearance. Filled primary actions retain their explicit fill and foreground colors.

After the tint correction, the full journey passed again: one test, zero failures, `TEST SUCCEEDED`. Six screenshots were captured and visually reviewed for the menu, question, incorrect feedback, correct feedback, results and exit confirmation. The fourth answer remains visible. The final Release build finished with `BUILD SUCCEEDED`.

Evidence: `iphone-dark-theme-test-results.txt` and `Screenshots/iPhone-dark-*.png`. Earlier discovery attempts executed zero tests and were not counted; the reported passing run executed the complete journey. This check covers standard text size and portrait layout on this simulator, not every possible device and accessibility setting.

## Approved Zeměkvíz branding

The user previewed and approved the simplified teal, mint and off-white globe/question-pin icon before integration. The approved master is retained in Documentation/Branding. Its 1024 × 1024 production PNG was checked to be opaque, and Xcode compiled the app-icon catalog for iPhone and iPad successfully.

The user-visible app name is Zeměkvíz in both Debug and Release configurations and the menu footer. Generated Info.plist files were inspected and confirmed CFBundleDisplayName = Zeměkvíz. Debug and Release builds both completed with BUILD SUCCEEDED, and the iPhone and iPad simulator installations were updated.

## Full-width Next button interaction

A native iPad test reproduced the reported problem: a tap at 5% of the visible Next button's width did not advance the question. The shared PrimaryButton now places its background inside the Button label and defines the full rounded rectangle as the interaction content shape after applying the full-width frame and padding.

The same iPad test then passed at four positions away from the label: left (5%, 50%), right (95%, 50%), upper interior (20%, 15%) and lower interior (80%, 85%). Each tap advanced the question. The visible layout is unchanged. This shared component also gives START and replay their full visible tap areas. Native test evidence is in `ipad-next-hitarea-test-results.txt`.

The same four-position Next-button test also passed on iPhone 17 Pro (one test, zero failures), with evidence in `iphone-next-hitarea-test-results.txt`. The Release build completed with BUILD SUCCEEDED after the fix. Re-run the project from Xcode to install the update on a physical device.
