# Codex implementation prompt — Zeměkvíz: Natural Wonders v2

You are working in the existing **Zeměkvíz** iOS/iPadOS project. Implement a new geography quiz module called **Natural Wonders** (Czech: **Přírodní divy**), following the project's existing architecture, current map components, navigation, scoring system, visual design, localization conventions, and gameplay patterns. **Do not redesign the app or replace its map renderer.**

## Inputs supplied with this prompt

- `natural_wonders_catalog.json`: 150 *candidate names* in six regions, 25 per region. Every item has a stable ID, feature type, geographic location label, provisional map anchor, and a search phrase for photography. These are proposed geography contents, **not a claim that every coordinate has already been independently validated**.
- `natural_wonders_review.csv`: human-readable review spreadsheet equivalent.
- `GEOGRAPHIC_VERIFICATION.md` and `geo_anchor_review.csv`: geographic source references and a separate anchor verification checklist.
- `PHOTO_SOURCING_AND_LICENSES.md`: photo sourcing, license verification, and attribution policy.
- `commons_photo_pipeline.py`: optional research and download helper. Requires internet access and a descriptive Wikimedia-compliant User-Agent supplied by the developer.
- `approved_photos.example.json`: approval-file format. It deliberately contains **no pre-approved images**.
- `validate_natural_wonders.py`: catalog count, ID, coordinate, and proximity checks.

## 0. Repository inspection — mandatory before coding

1. Inspect the current project structure and identify the existing quiz modules (especially **Countries, Seas and Rivers** if present), data loading, SwiftUI views, map components, continent selection, question modes, navigation and resource conventions.
2. List the relevant files and write a brief architecture assessment before changes. Do not assume names, paths, or model types from this prompt.
3. Select the smallest change set that extends the existing architecture. Reuse existing map zoom, panning, marker interactions, effects, scoring, answer correctness presentation and UI colors.
4. Observe existing continent names and identifiers, including **Australia + Oceania** and **All Continents**. Map seed IDs to internal IDs at the adapter boundary; do not accidentally create a seventh or duplicate region.
5. Do not break or migrate existing game modes, purchases, scores, settings, or saved progress without explicit need. If the project contains tests, extend them.

## 1. Product requirements

**Player journey:** On the existing setup screen, select the **Natural Wonders / Přírodní divy** module and a continent or All Continents. Choose the currently supported question-count mode (e.g. 10, 20, All, Unlimited) and start. At the top, display the name of a natural feature; on the existing continent-focused map, show selectable pins. The player taps the pin corresponding to that feature. Present correct/incorrect feedback in the current app's visual language and continue as the app normally does.

- The player must identify the feature **from its name**. A photograph is an optional additional visual cue, not the sole question source. If no licensed photo is available, do not show a broken image, spinner, empty gap or incorrect replacement image.
- All 150 entries must be loadable with **no internet connection**. Photos are a build-time optional enhancement, never a condition for playing.
- No more than **25 features per continent**; the supplied catalog has exactly 25 in each of the six existing regions = **150 total**.
- No individual rivers as questions; rivers belong to the separate Rivers module. Lakes, deltas, waterfalls and fjords are allowed here.
- Do not add Antarctica unless the project already has a suitable playable continent and this is approved as a separate scope.
- Preserve the map camera, pin presentation, layout, landscape/portrait behavior and accessibility patterns of the existing app.

## 2. Content policy: iconic physical geography

The intent is **physical geography** rather than a tourist attraction checklist. The catalog deliberately includes the Andes, Pampas, Amazon Rainforest, Brazilian Highlands, Galápagos Islands, Sahara, Himalayan mountain systems, Great Plains, the Outback, the Great Barrier Reef, and representative individual formations.

Use `natural_wonders_catalog.json` as the **authoritative list of questions for this implementation**. Do not silently remove or add features or exceed 25 per continent. You may fix clearly erroneous coordinates, spelling and region classification; **record corrections in a review log**. If an entry is objectively impossible or has unresolved geographical ambiguity, mark it for review and retain a safe fallback without crashing.

Keep stable IDs independent from names, translations, and ordering. Adapt the schema to the existing model, preserving at least:

- stable `id`
- continent/region identifier
- canonical English display name, with Czech localization if the project supports it
- `featureType`
- label indicating location/area (internal or post-answer UI, as compatible with current design)
- a valid latitude + longitude **anchor point** for map selection
- optional photo metadata and local asset filename

## 3. Map pin rules — critical

**One and only one answerable pin per natural feature.** This module does not need full polygons, overlays, terrain tracing or region outlines. It should fit within the existing map-pin selection architecture.

- **Specific features** (summits, waterfalls, rock formations) use the actual geographically appropriate coordinates where possible.
- **Large or elongated features** (Andes, Alps, Sahara, Pampas, Amazon Rainforest, etc.) use a **recognizable representative point within the feature**, roughly central to a meaningful section and preferably on land. A bounding-box midpoint is not automatically acceptable.
- `anchor.kind` in the seed is `specific` or `representative`. **The seed coordinates are starting points only.** Validate the locations using `GEOGRAPHIC_VERIFICATION.md` before shipping and document fixes in `geo_anchor_review.csv`.
- Test that the marker is visible and tappable at the map's default zoom for the selected continent; do not assume that two nearby points will be individually tappable.
- Implement an unobtrusive solution for close pairs such as Uluru/Kata Tjuta, Lake Taupō/Tongariro, Southern Alps/Aoraki, Table Mountain/Cape of Good Hope, and Torres del Paine/Perito Moreno. Options: existing marker clustering, touch disambiguation, local camera zoom when necessary, or a small selection overlay. Prefer reuse over new map interaction design.
- The map must support locations on both sides of the **International Date Line** in Oceania (Fiji/Samoa/Polynesia, etc.) without jumping to the wrong longitude.
- The region filter determines the marker set. In All Continents, avoid rendering all 150 distant pins in a way that makes tap targets impossible; follow current app's globe/camera strategy and focus on the current question's region.
- Incorrect tap: clearly indicate the tapped wrong pin and the correct pin according to existing patterns; don't make the player infer which was correct.
- Selection correctness must be based on **stable feature ID**, never string matching, fuzzy coordinates or duplicate names.

## 4. Question-count modes and progress

Match existing app semantics precisely, including selection of 10, 20, All, and Unlimited if these modes exist. Apply the prior Zeměkvíz convention that **permanent correct-answer map highlighting is reserved for All mode**, if the repo currently implements that behavior. For pin-based natural features, if no permanent overlay exists, do not invent large permanent map overlays; minimal pin state is enough. For standard finite modes, clear transient correctness effects on the next question. For Unlimited, avoid immediate repetition when possible.

Respect the existing replay/retry rules, counters, sounds/haptics, game completion and session result UI. Never show more questions in All mode than the actual selected set (25 for a continent, 150 for All Continents), unless current game semantics explicitly require retries. Ensure game state does not get stuck when a set is exhausted.

## 5. Optional photographs — lawful sourcing and offline app assets

**Attempt to source photographs if the Codex environment has authorized web access.** Preferred source: **Wikimedia Commons**; secondary discovery: **Openverse**, with every image verified on the original host. Do not use ordinary Google/Bing image results as permission to copy. The instructions and official sources are in `PHOTO_SOURCING_AND_LICENSES.md`.

Workflow:

1. Inspect whether the current repo already has an image asset and attribution pipeline; prefer it if suitable.
2. Search for a **correct, recognizable photograph of the actual feature**. For broad regions, choose a representative and geographically verified landscape. A similarly named feature in another country is unacceptable.
3. Prioritize **CC0** or **clearly verified public domain**; then **CC BY**. CC BY-SA is possible only when every attribution/share-alike requirement for distributed or adapted copies is satisfied. Reject NC, ND, editorial-only, no-redistribution, unknown, contradictory, and unverifiable rights.
4. For each potential image, independently inspect its file description, actual subject, author, license name/version, license URL, original file page, attribution instructions and modification requirements. Machine metadata alone is insufficient when incomplete or inconsistent.
5. **Do not falsely claim that a download was verified.** If web access is unavailable, API calls fail, or the license/subject is unclear, leave the entry's `photo` as `null` and record it as pending for review.
6. Use `commons_photo_pipeline.py discover` to create a machine-readable candidates file; manually inspect and populate `approved_photos.json`; then `commons_photo_pipeline.py download` to download only approved items. The script rechecks metadata and writes the image attribution manifest. You may use an equivalent implementation in the project's own tooling; keep the same safeguards.
7. Package legally sourced photos as offline app assets. Prefer suitable thumbnails rather than multi-megabyte original photographs. Suggested target is ~960 px long side and ~100–250 KB/photo when practical. Keep the combined image contribution preferably **under ~35 MB**, with no arbitrary compression that makes images unreadable.
8. Preserve a traceable file -> entry ID -> author -> original URL -> license/version -> license URL -> changes attribution record. Provide an accessible **Photo Credits / Fotografické zdroje** screen or another clear in-app credits mechanism consistent with the UI. Credits must be usable offline; URLs can open online when connectivity exists.
9. A photo placed in a question must not inadvertently reveal a pinned location label or the answer from its filename. Do not load photo URLs at runtime if packaged assets are available.
10. Never commit licensed media if its provenance cannot be demonstrated in the manifest. Never replace original attribution/licensing with an invented generic 'Wikimedia Commons' credit.

No image is bundled in the supplied resources. This task includes the sourcing workflow but **does not imply the 150 images have already been sourced or approved**.

## 6. Integration and UX

- Add the new mode in the existing module selector with iconography and terminology consistent with the app.
- Preserve current screen design and full-screen map interactions. Make photo presentation compact and optional (question header/card area as existing design permits).
- Ensure localized labels in Czech and English where the app already provides localization; avoid introducing hardcoded English UI strings into a Czech-language build.
- Reuse caching, images, and data loading patterns from the project. Images should not block game start, question display, or tapping.
- Include accessibility labels for pins and photo credits, and keep interactive hit areas practical for iPhone and iPad.
- Do not add external hosting, API keys, user accounts, new recurring costs or runtime Wikimedia dependencies just to play this quiz.

## 7. Data and image validation

Before implementing, run `python3 validate_natural_wonders.py natural_wonders_catalog.json`; warnings about nearby pins are **review items**, not automatic rejection. Once integrated, add suitable automated tests for:

- JSON loads and all items have unique, nonempty IDs.
- There are 25 features in each of six canonical regions; All Continents has 150.
- All coordinates are within valid latitude/longitude bounds and assigned to an intended geographic area.
- Every question has exactly one correct pin and no duplicate answer IDs.
- All finite session modes have well-defined behavior at exhaustion.
- Tapping a correct/wrong pin produces the expected state transitions.
- Missing photos do not break question rendering.
- Every bundled photo has a valid local file and matching attribution record; no unapproved images get packaged.
- Map positions on or across the dateline are displayed correctly.
- Existing quiz modules and layouts still work.

## 8. Expected implementation and report

Implement the working module in the existing repository, including assets/data integration and all code changes needed for a playable quiz. Run all available relevant builds and tests. If Xcode or network access is unavailable, state exactly what could not be run and don't describe it as tested.

Finish with a concise completion report covering:

1. Architecture/files changed and integration point.
2. Build/test commands and results.
3. Number of playable entries in each region.
4. Geo anchor corrections, ambiguities and close-pin solutions.
5. Photo stats: sourced & credited / pending / rejected, including exact size of downloaded assets.
6. All required photo licenses and where attribution appears in the app.
7. Remaining manual review work and known limitations.

**Do not stop after writing a design document. Implement the feature**, within the limits of available tool access, while preserving the existing Zeměkvíz design.
