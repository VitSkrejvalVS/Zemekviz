# Zeměkvíz — Rivers module: worldwide system design

**Scope:** Existing iOS/iPadOS `Zemekviz-main-4d01f9c.zip` codebase, 22 November 2026. **Status:** Design only, not implemented or simulator-tested. The accompanying `Zemekviz_Rivers_380_candidates.csv` is a *provisional editorial candidate inventory*, not validated playable GIS data.

## 1. Product requirements

- Add **Řeky** as a new `GameMode.rivers` for the app's six playable continents (Europe, Asia, Africa, North America, South America, Australia/Oceania), plus **Všechny kontinenty**. Antarctica is deliberately not in the current `Continent` enum.
- **380 curated targets**: Europe 80 (20 easy / 30 medium / 30 hard); Asia 90 (25 / 35 / 30); Africa 60 (15 / 25 / 20); North America 70 (20 / 25 / 25); South America 50 (15 / 20 / 15); Oceania 30 (10 / 10 / 10). Totals: 105 easy / 145 medium / 130 hard.
- Question: display Czech river name in existing serif heading. Instruction: **„Klepněte na řeku na mapě.“**. Players answer by tapping **a pin**, not a river polyline. No confirmation button; first valid pin tap submits immediately, consistent with current `MapTapQuizView`.
- Every selectable river has exactly one geographical pin on its mapped **mainstem**, ordinarily at **50% of cumulative geodesic source-to-mouth length**. In dense areas prefer an alternative point within 45–55%; allow a documented exception in 35–65% only if necessary. The actual fraction, coordinates and curation reason are stored in the dataset. Never use bounding-box center or mean of endpoint coordinates.
- Rivers are drawn in **bright blue on dark maps, darker blue on light maps**. Add a river-specific adaptive palette token, without changing country/sea colors, typography, background, border, map controls, overall layout or screen transitions.
- All questions use existing **10 / 20 / Bez limitu / Všechny** choices. A river difficulty selector **Vše / Lehké / Střední / Těžké** appears *only when Rivers is selected*, using the menu's established compact picker styling. `Všechny` means all eligible rivers under the current region + difficulty filter.
- All six regions use their existing continent projections; `Všechny kontinenty` selects questions worldwide but shows the relevant continent view per question, as country map questions currently do.

## 2. Verified code architecture and extension points

| Existing code | Finding | Change |
|---|---|---|
| `GeographyQuiz/Core/Models.swift` | `GameMode` cases capitals, flags, country, seas, aroundWorld. `QuizSubject` country / sea. `GameSettings.questionCountChoices` `[10,20,0,-1]`. Custom decoder for saved settings. | Add `rivers`, `.river(River)`, `RiverDifficulty`, optional-backward-compatible difficulty field, titles, icons and labels; don't change existing serialization meanings. |
| `Core/MapGeometry.swift` | `MapProjection` Lambert azimuthal equal-area, `MapCamera`, `MapViewport`, six `Continent.mapWindow`s. Existing `MapGeometry` is **polygon-only**. | Reuse projection/camera/viewport. Create new *line geometry* decoder and a polyline clipping/projection pipeline. Don't use polygon clipping for open river lines. |
| `Core/CountryMapRepository.swift` | `CountryMapRepository` / `SeaMapRepository` prepare region paths; `CountryQuestionContext` validates polygon-target answers. | Keep both intact; add `RiverRepository`, `RiverMapRegion`, and `RiverQuestionContext`. Reuse the country land base from the existing repository. |
| `UI/CountryMapView.swift` | SwiftUI Canvas, land/water/border palette, map clipping, `DragGesture`/`SpatialTapGesture`/`MagnifyGesture`, zoom/reset buttons and zoom state. Existing tap hit test is polygon-based. | Add `RiverMapView` with the **same viewport gestures, frame, controls and land/water drawing**; draw river line paths plus screen-space pin layer. Hit-test pins by distance in screen points, not polygon containment. Avoid regressing existing maps. |
| `UI/MapTapQuizView.swift` | Reuses header, map, prompt, response, progress and next button; the map branch is currently hardwired to `CountryQuestionContext`/`CountryMapView`. | Share existing layout and controls; route river questions to `RiverQuestionContext` / `RiverMapView`. |
| `Core/QuizEngine.swift` | Builds map questions from eligible subjects; `MixedQuizEngine` has a four-mode allowlist. | Add river pool/filter/generator; use consistent `question.options` IDs for only the eligible pinned rivers. Consider mixed-mode inclusion in phase 2 after long-session regression checks. |
| `Core/QuizSession.swift` | Map-tap answers submit immediately, `MapTapFeedback` provides correct/incorrect/completed, `All` retries missed targets, and duplicate completed taps are ignored. | Use existing behavior unchanged for rivers; apply completed-state colors to river pins/lines. |
| `State/AppViewModel.swift` | Loads map repositories on start; derives `countryQuestion`, count labels, `submitMapTap`. | Add lazy river map load, river question context, count/filter labels, and pin ID submission under the same guarded acceptance path. |
| `State/ProgressionCoordinator.swift`, `Core/Progression/` | Records real `QuizQuestion.mode`, subject ID/region, durable attempts, XP, and stats. The timing references classify existing maps as `.searchableList`. | Extend `.rivers` into records and catalog dataset version; add accurate map-tap timing reference for Rivers without inadvertently changing existing historical records. Consider a separate interaction value/version for all map-tap modes. |
| `Package.swift`, `.xcodeproj` | Core+State portable companion package; packaged GeoJSON; Xcode project explicitly tracks files. | Register all new Swift files/resources in both build systems, add core tests and validation tool. |

No native Apple MapKit dependency, server, network call, or screen redesign is needed.

## 3. Region targets

| Region | Easy | Medium | Hard | Total | Design policy |
|---|---:|---:|---:|---:|---|
| Europe | 20 | 30 | 30 | **80** | Pan-European spread: west/east/north/south/central; well known rivers alongside regional tributaries |
| Asia | 25 | 35 | 30 | **90** | Large geographic area, Siberian basins, East and South Asia, Central Asia, Middle East |
| Africa | 15 | 25 | 20 | **60** | Great basins, Sahel, eastern/southern Africa, regional river systems |
| North America | 20 | 25 | 25 | **70** | US, Canada, Mexico and Central America; don't overconcentrate along Mississippi basin |
| South America | 15 | 20 | 15 | **50** | Amazon tributaries, Paraná–Paraguay, Orinoco, Pacific watersheds, southern temperate rivers |
| Australia & Oceania | 10 | 10 | 10 | **30** | Australia, New Zealand and Papua New Guinea; account for intermittent Australian systems |
| **Total** | **105** | **145** | **130** | **380** | Each canonical river is in exactly one primary continent |

Rivers are classified **geographically**, not by the app's country-assignment convention (e.g. Siberian rivers are Asian despite Russia being classified as Europe in country quizzes). Transregional rivers have a unique primary river region and optionally `displayRegions`/alternate map configurations, without duplicate IDs in worldwide sessions. The app's `seaSelection` America merging must **not** be inherited by rivers.

## 4. Dataset architecture

### 4.1 Files

- `GeographyQuiz/Resources/rivers.json`: small metadata catalog (ID, Czech/English names, aliases, primary continent, difficulty, primary-basin note, mainstem length, source provenance and geometry ID).
- `GeographyQuiz/Resources/river-maps.geojson`: one feature per canonical named river, with a geodesically ordered `LineString` for the main source-to-mouth course. Where unavoidable, preserve an ordered, explicitly joined `MultiLineString` and verify connected mainstem order. Do not use every tributary as part of one river's midpoint calculation.
- Optional `river-pins.json`: extracted, immutable `[id, longitude, latitude, fraction, overridden, reason]`; alternatively pin fields may be in the GeoJSON feature properties. The pin coordinate is generated and visually reviewed **offline at build time**, not recalculated during quiz sessions.
- `Scripts/prepare_river_maps.py`: source normalization, name/basin curation, antimeridian handling, line merge/orientation, projection checks, geodesic midpoint, collision detection, simplification and export.
- `Scripts/validate_river_data.py`: coverage and geometrical integrity report matching a separately curated inventory (`Tests/reference-rivers.json`), similar to the current country validation approach.
- `Documentation/RIVERS-DATA-POLICY.md`: source URLs/versions, geometry/name provenance, license and local naming conventions.

### 4.2 Swift entities (conceptual signatures, not copied from app)

```swift
enum RiverDifficulty: String, Codable, CaseIterable {
    case all, easy, medium, hard
}

struct River: Codable, Identifiable, Equatable {
    let id: String                   // e.g. "river-danube"
    let nameCs: String               // "Dunaj"
    let nameEn: String               // "Danube"
    let continent: Continent         // .europe
    let difficulty: RiverTier        // .easy/.medium/.hard
    let aliases: [String]
    let mapFeatureID: String
    let pin: RiverPin
    let sourceID: String
}

struct RiverPin: Codable, Equatable {
    let longitude: Double
    let latitude: Double
    let fractionAlongMainstem: Double // normally 0.5
    let manuallyAdjusted: Bool
}

struct RiverLineGeometry: Decodable {
    let paths: [[MapCoordinate]]    // accept LineString/MultiLineString
}

struct ProjectedRiver {
    let id: String
    let polylinePaths: [CGPath]
    let pinProjected: MapPoint
}
```

`RiverDifficulty.all` is a **filter**, not an individual river tier; use separate `RiverTier` (`easy`, `medium`, `hard`) for persisted river records.

### 4.3 Metadata and geometry invariants

1. Exactly 380 unique canonical river IDs, and exactly the quotas above, after validation.
2. Each record has a nonblank Czech question name; aliases are metadata for lookup/search, not additional quiz answers.
3. Every record has drawable geometry and exactly one pin on its named mainstem; pin-to-line geodesic distance below tolerance (e.g. 100 m at source resolution, preferably zero when interpolated on the line).
4. Canonical line has a documented source-to-mouth orientation and a nonzero computed length. Prefer a single complete, ordered course instead of a loose network of tributaries.
5. Pin chainage fraction default 0.50; 0.45–0.55 for common visual adjustments; 0.35–0.65 for rare documented exceptions; no arbitrary point in a bounding box.
6. Every pin is inside the region map window, projects without failure, and is not masked behind fixed map controls at the intended zoom. Flag pins that require extraordinary zoom to distinguish from neighbors.
7. No repeated/aliased named river becomes a second record unless genuinely distinct geographical rivers. Disambiguate e.g. South American and North American Colorado, Australian Fitzroy rivers.
8. For worldwide `All`, every river ID appears once as a unique content target, with retries handled as current map mode semantics require.

## 5. Midpoint and adjustment policy

Compute midpoint in geodesic kilometers **before** any per-continent projection, path simplification or clipping. Let the ordered mainstem vertices be `p0 ... pn`; calculate WGS84 geodesic distance `d(i)` for each adjacent pair, sum `D = Σ d(i)`, locate the segment crossing `0.5*D`, and geodesically interpolate along that segment. Persist the resulting WGS84 coordinate and measured fraction. For an alternative anchor, sample candidate chainage fractions at a deterministic interval within 0.45–0.55, then (if necessary) 0.35–0.65. Choose the closest-to-midpoint candidate that is unambiguously selectable from other eligible pins and stays visible in its assigned map. Publish the final fraction and override explanation. Check **all four difficulty filtering contexts**, not only the river's tier.

For multipart source data, first identify and stitch the mainstem. Do not include unnamed side branches in the total. For rivers whose 50% point is hidden outside the assigned map region, resolve editorially: either choose an appropriate primary region where the middle is visible, or store a `regionalPin` based on that region's visible portion with an explicit documented exception. Avoid sliding a pin off the river just to make the layout convenient.

## 6. Display and interactions

- Existing `CountryMapView` water and land colors, border drawing, map frame, zoom controls, gesture behavior, card spacing and header remain visually unchanged.
- Suggested new adaptive token: `Palette.mapRiver = adaptive(0x1E6592, 0x39B8FF)` (light, dark respectively). Tune with contrast tests on `Palette.mapLand` and `Palette.mapWater` but don't replace existing `Palette.mapHighlight` globally.
- Draw river polylines above land and existing country borders, using fixed screen-space stroke width by multiplying by `1 / viewport.scale`. Example neutral 2px at normal zoom, 2–3px selected, avoiding very thick lines as user zooms in.
- Draw **one pin per eligible river**. Pins remain fixed at dataset anchor coordinates; their symbols retain constant screen size during zoom. Visual shape and border follow current rounded/icon conventions.
- Draw all river lines for the region as neutral geography context, but only show **selectable pins for the current difficulty pool**. This avoids accidental submission of an ineligible river; the question and options set must match visible/selectable pins.
- At overview zoom, crowded pins form **deterministic clusters**; tapping a cluster only zooms into it and never submits an answer. All member pins become individually tappable as zoom increases. Clustering must be independent of correct answer ID and must never hide a target permanently. No special highlight of the currently asked river before answering.
- Pin hit test: transform each pin with `MapViewport.screenPoint(_:)`, select nearest point inside a visible 22pt radial hit zone (44pt diameter). For close pins, force an expand/zoom cluster to prevent ambiguous 44pt targets. Respect map control overlays and avoid submitting when a drag or pinch is recognized.
- VoiceOver: expose pins as accessible actions with river names, but not as a visual text label that gives away the answer. Ensure Switch Control and keyboard accessibility, Dynamic Type and Reduce Motion.
- After correct answer: selected pin and target river line turn `Palette.correct`. After a wrong answer: selected pin/line turn `Palette.incorrect` and, if `showMapAnswerAfterMiss`, the correct pin/line turn `Palette.correct`; use the existing feedback area and Next Question button. Before submission all eligible pins must look alike.
- All-eligible mode: successful rivers are added to `completedMapIDs`; they cannot be submitted again. `keepCompletedMapAreasHighlighted` controls whether completed line/pin remain green. Incorrect rivers are retried later, with existing completion logic. For 10/20/unlimited, completed highlighting is temporary as it is in existing map modes.
- When a new question falls in a different continent, reset `MapCamera`, matching the existing `MapTapQuizView` region change behavior. Within the same region, **retain camera** between questions so the user can explore, matching current behavior.

## 7. Difficulty and game lengths

`RiverDifficulty` added to `GameSettings` with `decodeIfPresent` and fallback `.all` so older saved preferences still load. Filter by continent first, then difficulty; never repeat a question to manufacture a 20-question pool. 20 is disabled if available count < 20 (e.g. Oceania easy/medium/hard have exactly 10 each; Africa easy has 15; South America easy and hard have 15). `Všechny` enumerates every eligible river exactly once, with existing map-tap retries after mistakes. Unlimited repopulates deterministically shuffled eligible rivers and avoids immediately repeating the same river.

For `Všechny kontinenty`, use balanced regional sampling for finite/unlimited runs; the current country `refillBalancedPool` is a useful pattern. In global `Všechny`, consume the entire 380-target pool, not an artificially balanced sample. Preserve deterministic seeds and the stored actual `QuizQuestion.mode`.

Consider integration into `Kolem světa` after river stand-alone and completion regressions are validated. The current `MixedQuizEngine` explicitly enumerates four submodes, so adding `rivers` changes its total available-question pool and potentially produces much longer All sessions. If included, label the new total accurately and keep one canonical target per mode and ID.

## 8. Data sources and licenses

**Preferred initial geometry:** Natural Earth 1:10m Rivers and Lake Centerlines plus supplementary Europe and North America datasets. Its public-domain terms align with the existing land-map source, and its generalized geometry suits this map scale; however, named coverage and split river segments need manual verification. See https://www.naturalearthdata.com/downloads/10m-physical-vectors/10m-rivers-lake-centerlines/ and https://www.naturalearthdata.com/about/terms-of-use/.

For gaps, consider **OpenStreetMap waterway** geometry, but avoid silently mixing it into the shipped derivative dataset without reviewing ODbL attribution, share-alike and database-reuse obligations. HydroRIVERS can support routing/flow analysis but consists primarily of unnamed reaches and has separate licensing; it is not a ready-made 380-name quiz catalog. Store per-river provenance, license and source version. All public/source material is used at **build time only**. The app itself remains offline.

## 9. Implementation phases

1. **Dataset contract and editorial inventory:** agree 380 IDs, region/difficulty budgets, Czech names, accepted main course for disputed river systems; introduce a separate validated registry. The attached candidate CSV is a starting point, not yet authoritative data.
2. **Geometry preparation:** acquire allowed source geometry; stitch named mainstems; compute geodesic length and midpoint; ensure correct continent placement; simplify for mobile rendering and export bundled GeoJSON. Run reproducible validation.
3. **Core models and quiz:** add river types/mode/difficulty; repository; build-test playable pools; question selection, seed/retry/count rules and backward-compatible settings.
4. **Map rendering:** add line projection + clipper; cached paths per region; draw on existing land map; pin overlay and accurate screen-space hit tests; deterministic clustering; feedback.
5. **UI integration:** reuse `MapTapQuizView` header/prompt/controls and `MainMenuView` styling; update menu counts/filters, world routing and results labels. No broad UI redesign.
6. **Progression integration:** score and record attempts with `mode: .rivers`, correct continent and IDs; update dataset/timing reference versions as needed; keep existing history compatible.
7. **Quality assurance:** tests on each continent and difficulty; simulator checks for dark/light, iPhone/iPad (landscape map on left), pin collisions, zoom/pan, answer feedback, `All` retries, history/XP, long 380-target sessions and all legacy modes. Only then enable Rivers in `Kolem světa` if desired.

## 10. Acceptance criteria

- [ ] 380 unique, verified, named and drawable river records with exact 80/90/60/70/50/30 regional distribution and tier quotas.
- [ ] The pin for every river lies on the named mainstem at or near the 50%-by-length position; all exceptions documented and checked.
- [ ] Pin coordinates are deterministic across restarts, zoom levels, device sizes and themes.
- [ ] Pin targets remain actionable: clusters zoom, isolated pins submit once, drag/pinch never submit, VoiceOver can access alternatives.
- [ ] Lines are darker blue in light mode and brighter blue in dark mode; all original land/border/UI visuals retain established styling.
- [ ] Correct/incorrect/optional correct-location feedback matches current map game, with All-mode completed targets and retry queue behavior preserved.
- [ ] Four question-count choices work without fabricating enough rivers to fill oversized pools; old `UserDefaults` settings still decode.
- [ ] Selecting all continents always uses the appropriate existing continent map and never double-counts a transcontinental river.
- [ ] New file references and GeoJSON resources are registered in Xcode and `Package.swift` and tested with `swift test`/`xcodebuild` on macOS.
- [ ] Country, Sea, Flags, Capitals, Around the World, profile stats/history, and existing test suite behave as before.

## Appendix A: preliminary 380-name candidate inventory

**Editorial-only list:** Names below are candidates requiring source geometry, Czech localization, mainstem definition, classification and licensing review before being marked playable. Certain candidates share a basin or alternative names; use unique IDs and source-to-mouth conventions. The CSV companion contains machine-readable draft IDs and statuses.

### Europe

**Easy (20):** Danube, Rhine, Volga, Dnieper, Don, Elbe, Oder, Vistula, Seine, Thames, Loire, Rhône, Po, Ebro, Tiber, Tagus, Douro, Neva, Ural, Tisza.

**Medium (30):** Meuse, Moselle, Main, Neckar, Inn, Isar, Lech, Weser, Ems, Scheldt, Garonne, Dordogne, Saône, Drava, Sava, Morava, Vltava, Neman, Daugava, Dniester, Prut, Western Bug, Southern Bug, Guadalquivir, Guadiana, Arno, Adige, Neretva, Maritsa, Váh.

**Hard (30):** Sázava, Berounka, Ohře, Jizera, Lužnice, Svratka, Oka, Kama, Desna, Kuban, Torne, Kemijoki, Oulujoki, Kymijoki, Kokemäenjoki, Glomma, Drammenselva, Göta älv, Klarälven, Lule älv, Ume älv, Piave, Adda, Ticino, Mincio, Isonzo, Bosna, Vrbas, Una, Aliakmon.

### Asia

**Easy (25):** Yangtze, Yellow River, Mekong, Ganges, Brahmaputra, Indus, Tigris, Euphrates, Ob, Irtysh, Yenisei, Lena, Amur, Pearl River, Salween, Irrawaddy, Chao Phraya, Jordan, Amu Darya, Syr Darya, Tarim, Songhua, Kolyma, Godavari, Krishna.

**Medium (35):** Narmada, Tapti, Mahanadi, Kaveri, Yamuna, Chambal, Gandak, Kosi, Sutlej, Beas, Chenab, Jhelum, Ravi, Kura, Aras, Orontes, Litani, Sakarya, Kızılırmak, Seyhan, Ceyhan, Tumen, Ussuri, Zeya, Bureya, Angara, Selenga, Aldan, Vilyuy, Khatanga, Yana, Indigirka, Han River (Korea), Nakdong, Red River (Vietnam).

**Hard (30):** Se Kong, Se San, Nam Ou, Nam Khan, Nam Ngum, Ping, Nan, Yom, Wang, Mae Klong, Sittaung, Chindwin, Myitnge, Shweli, Barak, Teesta, Damodar, Ghaghara, Betwa, Ken, Sabarmati, Periyar, Vaigai, Tungabhadra, Bhima, Penna, Shilka, Argun, Onon, Ili.

### Africa

**Easy (15):** Nile, Congo, Niger, Zambezi, Orange, Limpopo, Senegal, Gambia, Volta, Benue, Ubangi, Okavango, White Nile, Blue Nile, Kasai.

**Medium (25):** Chari, Logone, Ogooué, Kwango, Lualaba, Sankuru, Sangha, Lomami, Ruvuma, Rufiji, Tana (Kenya), Omo, Awash, Juba, Shabelle, Kagera, Ruzizi, Luangwa, Kafue, Save (Zimbabwe–Mozambique), Kunene, Komadugu Yobe, Comoé, Bandama, Pra.

**Hard (20):** Kouilou-Niari, Draa, Sebou, Moulouya, Medjerda, Chelif, Mono, Ouémé, Sassandra, Cavally, Ankobra, Birim, Black Volta, White Volta, Ruki, Aruwimi, Itimbiri, Lindi, Lukuga, Malagarasi.

### North America

**Easy (20):** Mississippi, Missouri, Colorado River, Rio Grande, Columbia, Yukon, Mackenzie, St. Lawrence, Ohio, Arkansas River, Tennessee River, Snake, Hudson, Fraser, Sacramento, San Joaquin, Nelson, Saskatchewan, Peace, Platte.

**Medium (25):** Red River of the North, Red River of the South, Canadian River, Brazos, Pecos, Gila, Green River (Colorado tributary), Gunnison, Klamath, Willamette, Deschutes, Spokane, Kootenay, Athabasca, Liard, Slave River, Ottawa, Susquehanna, Delaware, Usumacinta, Grijalva, Papaloapan, Balsas, Lerma, Pánuco.

**Hard (25):** Connecticut River, Merrimack, Kennebec, Penobscot, Saint John River, Allegheny, Monongahela, Kanawha, Wabash, Illinois River, Cumberland, Kentucky River, James River (Virginia), Potomac, Rappahannock, Chattahoochee, Apalachicola, Flint River (Georgia), Suwannee, Ocmulgee, Oconee, Neuse, Cape Fear, Roanoke, Santiago River (Mexico).

### South America

**Easy (15):** Amazon, Paraná, Orinoco, São Francisco, Uruguay, Paraguay, Magdalena, Madeira, Rio Negro (Amazon), Tocantins, Araguaia, Tapajós, Xingu, Purús, Mamoré.

**Medium (20):** Juruá, Japurá / Caquetá, Putumayo / Içá, Ucayali, Marañón, Napo, Guaporé, Beni, Pilcomayo, Bermejo, Salado del Norte, Colorado River (Argentina), Río Negro (Argentina), Santa Cruz River (Argentina), Essequibo, Branco, Caroní, Meta, Guaviare, Apure.

**Hard (15):** Casiquiare, Caura, Ventuari, Inírida, Atrato, Cauca, Patía, Sinú, Chubut, Limay, Neuquén, Tietê, Iguaçu, Paraíba do Sul, Parnaíba.

### Australia & Oceania

**Easy (10):** Murray, Darling, Murrumbidgee, Waikato, Clutha / Mata-Au, Fly, Sepik, Fitzroy River (Queensland), Burdekin, Snowy River.

**Medium (10):** Lachlan, Macquarie River, Goulburn, Cooper Creek, Flinders River, Ord River, Ramu, Purari, Whanganui, Waitaki.

**Hard (10):** Condamine, Balonne, Barcoo, Diamantina, Daly, Roper, Markham, Kikori, Waimakariri, Rangitata.
