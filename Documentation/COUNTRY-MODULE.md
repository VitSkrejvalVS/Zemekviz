# Country blind-map module

Implemented only in the `GeographyQuiz-NewModule` copy. Open `GeographyQuiz.xcodeproj` and use the existing GeographyQuiz scheme. The display name remains Zeměkvíz. No package dependency or map service is required.

## Game and transitions

The existing `QuizEngine`, `QuizSession`, `AppViewModel`, settings, navigation, score and results are shared. Country questions carry the target Country and complete region-specific options, alphabetized with Czech collation. `CountryQuestionContext` pairs this question with the validated immutable regional map. It rejects mismatched target, map or option IDs.

The model stores only the optional answer choice as additional answer state. Submit is unavailable until a valid choice, locks after the first submission, and uses existing session scoring. Next clears selection/feedback and resets the camera. The map, region label and answer list derive from one question snapshot. Rotation only changes layout; question, score, selected answer, submitted state and camera survive.

All Continents 10/20-question games allocate floor(n/6) questions to every region and randomize the remaining slots: 10 gives 2/2/2/2/1/1, 20 gives 4/4/3/3/3/3. Extras and final order are randomized. Unlimited games shuffle one question from every region per round, avoid adjacent same-region round boundaries, and exhaust independent shuffled country pools before reuse. Single-region sessions retain existing no-repeat behavior. The established menu still disables 20 in South America and Oceania because their pools contain only 12 and 14 states.

Všechny země is an additional finite session-length option shared by all three modes. It shuffles the full eligible pool once and resolves a positive session limit from the selected region (197 for All Continents). Complete coverage takes precedence over equal regional quotas in this option. The existing balanced 10/20 and unlimited Country scheduling is unchanged. See ALL-COUNTRIES.md.

## Map coverage and geographic policy

197/197 quiz IDs have actual Natural Earth 1:50m Polygon or MultiPolygon geometry. Counts: Europe 45, Asia 49, Africa 54, North America 23, South America 12, Australia/Oceania 14. Vatican City, Monaco, San Marino, Nauru and Tuvalu are included. The generated JSON report lists each ID, mapping and polygon count.

Stable ISO_A2_EH mapping is used where available, with explicit ADM0_A3 overrides for Australia (AUS), France (FRA), Norway (NOR), Kosovo (KOS). Remaining 45 source features are neutral context, excluded from the answer list. Greenland is context, consistent with the existing sovereign-state inventory. Russia remains Europe; Turkey, Kazakhstan and Cyprus remain Asia under the established metadata. No extra disputed-state questions are introduced.

Natural Earth defaults to de facto borders, including separately drawn context such as Somaliland and Northern Cyprus. This educational map does not assert a new sovereignty policy. Fine border detail reflects Natural Earth's 1:50m cartographic generalization, not cadastral precision.

Lambert azimuthal equal-area projection uses a regional center and one isotropic scale. Longitudes normalize around that center, keeping Fiji and Kiribati together across the date line. Fixed regional frames prevent French overseas territories or Russia's eastern extent from shrinking the principal continent. All original polygons are retained in the resource; only the visible regional frame clips distant parts for display. Neighboring regions remain neutral context inside that frame. Holes use even-odd filling. Actual source borders are drawn without stroking artificial clip edges.

Tiny targets receive a locator ring and a contextual inset using their real geometry; Focus enlarges the largest relevant polygon with neighboring context. The ring is a locator, not a replacement boundary. Pinch, pan, zoom buttons and reset work independently of answers. Pan/zoom are bounded. No target name or country-code identifier is exposed in map accessibility metadata before submission.

## Layout and shared design

iPhone supports portrait only, per the updated request. iPad supports portrait and landscape. Where available width exceeds height, the layout produces map left (55%) / controls right (45%). Portrait uses map above the controls. The searchable alphabetical list sits beside the map in landscape and directly below it in portrait. Search accepts Czech names with or without accents. Submit and Next stay below the controls. A narrow-window debug harness exercises 390×720 content using the real screen.

The existing shared header, PrimaryButton, rounded cards, fonts, semantic surfaces and correct/incorrect colors are reused. The existing accent is teal rather than blue, so the requested blue target is a shared semantic systemBlue token in Palette. Neutral map surfaces/borders are shared semantic tokens and adapt to dark appearance. Feedback has a symbol and text, not color alone; short regional fades respect Reduce Motion.

## Files

- Core/Models.swift: third game mode and Czech ordering.
- Core/QuizEngine.swift: full-region choices and balanced country scheduling.
- Core/MapGeometry.swift: decoder, projection, clipping, cached paths and camera.
- Core/CountryMapRepository.swift: validation, regional cache and question context.
- State/AppViewModel.swift: selection, submission and cached map lifecycle.
- UI/CountryMapView.swift and CountryQuizView.swift: vector Canvas, gestures, inset, searchable answers, responsive composition.
- UI/QuizHeaderView.swift: extracted shared gameplay header; QuizView reuses it.
- UI/RootView.swift, MainMenuView.swift, DesignSystem.swift: mode routing, cards and semantic map tokens.
- App/GeographyQuizApp.swift: DEBUG-only constrained-window validation harness.
- Resources/country-maps.geojson; Scripts/prepare_country_maps.py: offline data and reproducible processing.
- Tests/CountryMapTests.swift; UITests/CountryQuizUITests.swift: geographic, queue, state and native layout journeys.
- Tests/QuizTests.swift: scope four-option assertions to Capitals/Flags; Country has a separate complete answer list.
- UITests/GeographyQuizUITests.swift: use actual visible window bounds for the shared tap helper.
- Package.swift and GeographyQuiz.xcodeproj: source/resource/test membership and family-specific orientation policy.

GeoJSON is decoded once when the first Country game starts. Six immutable regional caches include preprojected CGPaths and are reused across all later questions and sessions within the app process. Selecting a different answer does not change the blue target or rebuild geometry.
