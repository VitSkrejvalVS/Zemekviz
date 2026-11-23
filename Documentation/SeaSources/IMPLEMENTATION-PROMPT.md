# CODEX IMPLEMENTATION TASK — Zeměkvíz: Expand the Moře module to 90 marine areas

**Task type:** Implement in the existing iOS/iPadOS project, not a conceptual proposal. Make the code and bundled data changes, run tests/builds where available, and report exactly what completed or is blocked.

**Baseline inspected:** `Zemekviz-main-4d01f9c.zip` → `Project/` (22 November 2026 snapshot). **First inspect the checkout you are actually working in** and adapt file paths if it differs from that snapshot. Do not overwrite later repository work or assume the snapshot is newer than the checkout.

## Goal and non-goals

Extend the existing **Moře (Seas)** map quiz from **65 unique marine areas to 90**, adding exactly **25** agreed named gulfs, bays, and channels. Preserve the established design, ocean coloring, zoom/pan/reset, continent selection, screen layouts, map-polygon answering, quiz scoring, saved preferences, completion/retry rules, profile statistics, and Around the World behavior.

- The user sees a Czech name of a sea/gulf/bay/channel and identifies its **polygon by tapping water on the map**. **Do not replace polygons with pins or a label-guessing interface.**
- Keep the existing **Moře** title/icon. Do not introduce a new game mode, new menu, photographs, network dependency, or third-party runtime GIS SDK.
- Preserve existing **65 entries, their IDs and geometry**. Change existing geometry only if objectively necessary to remove a documented overlap/invalidity, and add regression tests for it.
- Preserve the currently merged **Americas** selection in the Seas menu (`Continent.seaSelection`). This task is **not** a redesign to separate North and South America. The country/Natural Wonders region selectors are outside scope.
- The result must run **offline**. Network access is allowed **only during developer-time data preparation**.

## Exact catalog to add

The attached `sea_additions_25.csv` is the canonical checklist, including IDs, Czech names, regions and known source-name aliases. It contains **25 unique entries**, not 25 per region. Keep all spelling and IDs stable. If source labels differ, map them to these canonical names rather than exposing the source spelling in the app.

| # | Canonical English name | Czech name (UI) | `regions` | ID |
|---:|---|---|---|---|
| 1 | Gulf of Mexico | Mexický záliv | `northAmerica` | `sea-gulf-of-mexico` |
| 2 | Hudson Bay | Hudsonův záliv | `northAmerica` | `sea-hudson-bay` |
| 3 | Gulf of California | Kalifornský záliv | `northAmerica` | `sea-gulf-of-california` |
| 4 | Gulf of Alaska | Aljašský záliv | `northAmerica` | `sea-gulf-of-alaska` |
| 5 | Baffin Bay | Baffinův záliv | `northAmerica` | `sea-baffin-bay` |
| 6 | Gulf of St. Lawrence | Záliv svatého Vavřince | `northAmerica` | `sea-gulf-of-st-lawrence` |
| 7 | Gulf of Guayaquil | Guayaquilský záliv | `southAmerica` | `sea-gulf-of-guayaquil` |
| 8 | Gulf of Venezuela | Venezuelský záliv | `southAmerica` | `sea-gulf-of-venezuela` |
| 9 | Bay of Biscay | Biskajský záliv | `europe` | `sea-bay-of-biscay` |
| 10 | English Channel | Lamanšský průliv | `europe` | `sea-english-channel` |
| 11 | Gulf of Bothnia | Botnický záliv | `europe` | `sea-gulf-of-bothnia` |
| 12 | Gulf of Finland | Finský záliv | `europe` | `sea-gulf-of-finland` |
| 13 | Gulf of Guinea | Guinejský záliv | `africa` | `sea-gulf-of-guinea` |
| 14 | Gulf of Aden | Adenský záliv | `africa, asia` | `sea-gulf-of-aden` |
| 15 | Mozambique Channel | Mosambický průliv | `africa` | `sea-mozambique-channel` |
| 16 | Gulf of Sidra | Velká Syrta | `africa` | `sea-gulf-of-sidra` |
| 17 | Gulf of Suez | Suezský záliv | `africa, asia` | `sea-gulf-of-suez` |
| 18 | Bay of Bengal | Bengálský záliv | `asia` | `sea-bay-of-bengal` |
| 19 | Persian Gulf | Perský záliv | `asia` | `sea-persian-gulf` |
| 20 | Gulf of Oman | Ománský záliv | `asia` | `sea-gulf-of-oman` |
| 21 | Gulf of Thailand | Thajský záliv | `asia` | `sea-gulf-of-thailand` |
| 22 | Gulf of Tonkin | Tonkinský záliv | `asia` | `sea-gulf-of-tonkin` |
| 23 | Gulf of Carpentaria | Carpentarský záliv | `oceania` | `sea-gulf-of-carpentaria` |
| 24 | Great Australian Bight | Velký australský záliv | `oceania` | `sea-great-australian-bight` |
| 25 | Gulf of Papua | Papuánský záliv | `oceania` | `sea-gulf-of-papua` |


**Region assignment details:**

- Gulf of Aden belongs to **both** `africa` and `asia`, because it borders the Arabian Peninsula and the Horn of Africa. Add one record with `regions: ["africa", "asia"]`, not two separate IDs.
- Gulf of Suez likewise can be assigned to **both** `africa` and `asia` if the chosen complete polygon is correctly visible and selectable in both regional sea windows; the intended record is `["africa", "asia"]` and the CSV reflects this. If the map crop creates a true failure, fix the **sea-only** window/camera conservatively and document it; do not silently drop a requested region.
- Other entries receive the `regions` in the CSV. Gulf of Guayaquil and Gulf of Venezuela are `southAmerica`; they should still appear under the existing merged Americas Seas filter.
- Do not add any duplicate of an existing sea. Make certain that similar names are not different source aliases for the same exact feature (e.g., Gulf of Sidra / Gulf of Sirte).
- **Expected:** 65 originals + 25 unique new records = **90 unique feature IDs**. Regional counts will sum to more than 90 due to cross-region entries.

## Existing code touchpoints (verified in the baseline)

1. `GeographyQuiz/Resources/sea-maps.geojson` — the **offline, bundled GeoJSON FeatureCollection** currently has 65 features. Each feature contains `properties: { id, nameCs, regions }` and `geometry` of type `MultiPolygon`. Preserve this format and current stable IDs. All 25 new entries must exist in this file with real polygons, not placeholder bounding boxes.
2. `Scripts/prepare_sea_maps.py` — currently declares the `SEAS` mapping, `DETAILED_SEAS`, reads Natural Earth 1:50m and 1:10m marine GeoJSON, and uses SeaVoX overrides for Celtic and Scotia Sea plus an Argentine Sea derived geometry. Extend this reproducible **build-time** pipeline; do not manually patch the compiled asset as the only source of truth.
3. `GeographyQuiz/Core/Models.swift` — `Sea` has `id`, `nameCs`, `regions`; `Sea.mapRegion(for:mergeAmericas:)` handles region assignment, and `Continent.seaSelection` groups both Americas for Seas. Avoid changing saved enum cases, raw values, or Codable semantics.
4. `GeographyQuiz/Core/CountryMapRepository.swift` — `SeaMapRepository` loads catalog and regional polygons, projects with `Continent.seaMapWindow`, validates unique IDs and Czech names, and makes `CountryMapRegion` objects. In `CountryMapRegion`, **smaller projected selectable polygon area wins** overlaps, with stable ID ties, and land is excluded from sea hits. That overlap logic **already exists**: extend its verification instead of rewriting it blindly.
5. `GeographyQuiz/UI/CountryMapView.swift` and `MapTapQuizView.swift` — present sea polygons and render correct/incorrect/completed feedback. Keep the existing map interactions, land masking, hatching and visual design, including iPad landscape map on the left.
6. `GeographyQuiz/Core/QuizEngine.swift`, `QuizSession.swift`, `GeographyQuiz/State/AppViewModel.swift` — Sea and Around the World game pools, finite 10/20, Unlimited and All semantics, history and results. Do not duplicate an entry in worldwide play because it belongs to two regions. Do not alter timing reference/scoring constants without a justified rules-version change.
7. `Tests/MapTapTests.swift`, `Tests/CountryMapTests.swift`, `Tests/QuizTests.swift`, and (when present) `UITests` — extend test coverage rather than replace existing tests.
8. `Documentation/MAPS-LICENSE.md` — currently identifies Natural Earth sources, source pin/checksums, SeaVoX CC BY 4.0 and how to reproduce the 65-item resource. Update it for all new source polygons and license/provenance details. Consult project `README.md` for build instructions.

## Geometry acquisition and build workflow

**Step A — audit actual repo.** Confirm 65 original unique IDs and no catalog collisions. Check existing projected sea windows (Europe, Asia, Africa, North America, South America, Oceania) and the exact test/build commands available. Report any differences from this snapshot, but continue implementation.

**Step B — reuse legally appropriate, high-quality marine polygons.**

Priority order:

1. **Natural Earth** public-domain marine polygons from the exact pinned data version referenced by `Documentation/MAPS-LICENSE.md` (prefer 1:50m; use 1:10m if a feature needs detail). Match canonical English names against source attributes and aliases in CSV. Some requested bays/gulfs may be absent; do not assume all 25 appear.
2. **SeaVoX v19 (BODC)** sea-area geometries, licensed **CC BY 4.0**, where the particular area is genuinely represented; retain attribution, author/dataset, version, URL/DOI and any modifications, and respect download/service terms.
3. For still-unavailable shapes, use other genuinely reusable **commercially compatible** public-domain/CC BY/CC0 geospatial datasets, or a **documented, independently derived, geographically defensible outline** from such sources. Any derived polygon must explain its source and methodology. Do not draw rectangles/ellipses, paste arbitrary rough coordinates, or label speculative outlines as accurate.

**Very important:** The downloadable **IHO Sea Areas v3** dataset on Marine Regions is marked **CC BY-NC-SA 4.0**. *Do not incorporate those polygons into the app* as a fallback without an appropriate separate license/permission, because the app might be monetized. It is a reference for geographic names only where its terms allow; it is not interchangeable with the CC BY 4.0 **SeaVoX v19** dataset. Verify the license at the actual source, not merely the host domain.

Useful source/reference links:

- Natural Earth 1:50m physical marine areas: https://www.naturalearthdata.com/downloads/50m-physical-vectors/
- Natural Earth 1:10m physical marine areas: https://www.naturalearthdata.com/downloads/10m-physical-vectors/
- Natural Earth terms (public domain): https://www.naturalearthdata.com/about/terms-of-use/
- Existing repo's pinned Natural Earth source/commit: `Documentation/MAPS-LICENSE.md`.
- Marine Regions downloads index: https://www.marineregions.org/downloads.php
- **SeaVoX v19 (CC BY 4.0)** publication and DOI: https://doi.org/10.14284/590 ; https://marineinfo.org/imis?dasid=8194&module=dataset
- SeaVoX v19 download license page: https://www.marineregions.org/download_file.php?name=SeaVoX_sea_areas_polygons_v19.zip
- **IHO v3 (CC BY-NC-SA 4.0 — NOT approved for this task):** https://www.marineregions.org/download_file.php?name=World_Seas_IHO_v3.zip

If HTTP/download access fails, check for existing pinned files in the repo and local cache; make an honest attempt. **Do not report success or silently synthesize geometry if any requested polygon remains unsourced.** Finish all feasible work and list unresolved features with reasons. Never use an absent geometry ID to create a crash or a misleading playable quiz target.

**Step C — geometry processing.**

- Add a structured, deterministic source manifest for each newly added polygon (canonical ID, provider, dataset, original source name/ID, upstream URL, dataset version, license, original checksum if downloaded, modification/derivation notes). Store in `Documentation/` or a script-owned manifest. Preserve existing license docs.
- Keep source WGS84 GeoJSON coordinate order **[longitude, latitude]**, valid rings, holes, separated fragments and antimeridian-safe handling. Normalize to a standard `MultiPolygon` before writing.
- Remove land overlap *at hit-testing/render time as the current code does*; if you need to clip actual polygons, use documented land source and avoid destroying islands, inlets or valid bay waters.
- Do not invent open-sea boundaries. For features with inherently conventional limits (e.g., Gulf of Guinea, Great Australian Bight), follow a named authoritative polygon/source and record the convention. If no valid source exists, flag it for review rather than guessing.
- Beware polygons that are completely nested in larger existing seas, or overlap newly inserted features. Keep original boundaries when possible; maintain consistent **smallest selectable region first** ordering across tap hit-testing and drawing. Avoid transparent or completely unreachable answers.
- Make any required data-fetch/rebuild script idempotent; use pinned URLs/checksums where possible and a local offline rebuild path. Fail clearly on missing inputs. Preserve existing `prepare_sea_maps.py` CLI where practical; if additional data arguments are necessary, document them and provide a repeatable command.
- Optimize the final GeoJSON for offline loading (reasonable geometry detail, no unnecessary metadata or huge uncompressed shapes), but do **not** remove important coastal details or water channels. Do not rewrite existing 65 shapes unless necessary.

**Step D — tap and display validation.**

The current hit behavior favors smaller overlapping regions. Confirm that every one of the 25 additions has at least one **visible, tappable marine interior point** on its regional map at a user-reachable zoom/pan state. Assert that tapping each chosen representative point returns **that area's ID**, not the enclosing sea, and that land points still return nil. Check both region assignments for Gulf of Aden and Gulf of Suez. Ensure the polygon can be found on an iPhone-sized map after zooming/panning; when a narrow area requires large zoom, use the existing map tools rather than changing the whole UI.

Test high-risk cases:

- Gulf of Finland & Gulf of Bothnia vs **Baltic Sea**;
- Gulf of Tonkin and Gulf of Thailand vs **South China Sea**;
- English Channel vs **North Sea / Celtic Sea** where geometries meet;
- Gulf of Suez vs **Red Sea**;
- Gulf of Aden vs **Arabian Sea** / Red Sea vicinity;
- Gulf of Mexico vs **Caribbean Sea**;
- Gulf of California along a narrow coast, Great Australian Bight along the southern Australian coastline;
- overlap-sensitive existing **Irish Sea vs Celtic Sea** must still pass;
- source polygons around international date line and coastal masking must not regress.

If any polygon is technically present but unreachable because smaller areas cover it completely, revise geometry/interaction deterministically and document it (never return arbitrary target IDs regardless of actual tapped water). Check hit-test priorities, neutral fill, correct fill, wrong fill and completed fill in **All** mode.

## Acceptance tests (mandatory)

1. Exactly **90 unique marine IDs** in `sea-maps.geojson`: 65 pre-existing + all 25 new ID values from the CSV. No duplicate IDs or duplicate `nameCs`; all new geometry features valid `MultiPolygon` and nonempty after projection.
2. Verify each new feature has at least one valid **marine** point that resolves correctly for each region to which it is assigned. This should test `CountryMapRegion.hitID` in Swift, not merely geographic containment in Python. Add deterministic sampled or hand-picked test coordinates; document them alongside the dataset so failures can be diagnosed.
3. Ensure all existing features still load and that current sea tests and country tests pass. Run the explicit overlap cases above; check normal map coloring/highlights, 10 / 20 / Unlimited / All, retry-after-wrong-answer, and completion with overlapping subareas.
4. Verify **merged Americas** Sea menu contains both northern and southern additions without duplicates; worldwide mode contains exactly 90 unique eligible areas (provided all have geometry). Around the World questions use correct displayed regional maps and stable IDs.
5. Validate `SeaMapRepository.loadCatalog()`, `SeaMapRepository.load()`, catalog counts/menu limits, `QuizEngine` seeded questions and `MixedQuizEngine` integration. Avoid slowing startup or causing unreasonable memory growth.
6. Run actual commands when available from `Project/`: `python3 Scripts/validate_data.py`, `swift test`, plus `xcodebuild -project GeographyQuiz.xcodeproj -scheme GeographyQuiz -destination 'platform=iOS Simulator,name=<installed-device>' test` (adapt to installed simulators). Verify Xcode resource membership; preserve iPhone and iPad layout, accessibility, light/dark mode. If Mac/Xcode is unavailable, do not falsely claim an iOS build passed; perform available dataset/static tests and explain limitations.
7. Update `Documentation/MAPS-LICENSE.md` with exact source versions, license declarations, attribution/notice, checksums and reproducible commands; update `README.md` module count only where relevant. Do **not** add downloaded or derived map sources without their provenance.

## Completion report format

At the end, provide:

- **Implemented:** number of added IDs / 25, total catalog size / 90, and per-region counts after the change.
- **Sources:** Natural Earth / SeaVoX / other, license and data locations for each of the 25, plus where provenance is recorded.
- **Code and data changed:** changed files and whether map hit-testing needed adjustment.
- **Validation:** exact test/build commands with pass/fail results, and any UI/zoom limitations.
- **Blockers:** precise names and reasons of any areas for which legitimate geometry could not be obtained. **Never claim the task is complete if fewer than 25 playable additions have been verified.**

Proceed with implementation without asking questions unless a blocker makes a policy or legal decision unavoidable. Prefer a complete tested change over a partial design document, while openly reporting unavoidable external-source limitations.
