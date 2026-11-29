# Pohoří — Mountain Ranges

The `mountainRanges` module adds 178 unique ranges with 180 continental
memberships: Europe 40 (10/15/15), Asia 45 (15/15/15), Africa 20 (6/7/7), North
America 30 (10/10/10), South America 25 (7/9/9), Australia/Oceania 20 (6/7/7).
Caucasus and Ural share one ID each between Europe and Asia; worldwide questions
use each range only once. Czech is the main UI language.

## Shared architecture

The module extends QuizSubject, GameMode, QuizEngine and QuizSession. The existing
CountryMapRegion, ProjectedMapShape, CountryQuestionContext, CountryMapView,
MapCamera and MapViewport provide projection, cached paths, polygon/hole hit
testing, pinch, pan, zoom controls and reset. Existing countries provide land,
water and borders. No new map renderer or separate game engine was introduced.

RiverDifficulty is reused for a separate persisted `mountainDifficulty` preference.
Counts reflect region and difficulty. Unavailable 10/20 lengths are disabled;
changing filters normalizes an unavailable length to 10 or Všechny. Difficulty
filters question targets, while same-layer distractors retain their geography.
Existing saved preferences decode without the new field. The mountain difficulty
and `gmba-v2-standard-mountains-v1` dataset ID are saved in durable run history.

There was no existing study screen, information-card framework, automatic
transition timing or 3D globe implementation. A lightweight MountainStudyView
reuses the map canvas and catalog. It creates neither quiz sessions nor XP/answer
records. Existing modules retain their existing manual question progression.

## Gameplay and timing

A single valid polygon tap submits immediately. The existing session submission
and durable progression path prevent duplicate score, answer and XP writes.
Background taps do nothing; mountain hit tests use exact polygons without the
country renderer's island-water tolerance. Drag is exclusive with tap, pinch is
separate, and controls sit above the canvas. There is no double-tap zoom gesture.

Feedback stays visible until the player presses **Další otázka**, matching the
Country/Sea flow. For Mountain Ranges and US States, that button appears after a
valid answer; the final answer shows **Zobrazit výsledky**. Further taps cannot
change the accepted answer. There are no automatic question transitions or
transition timers. Scene changes and the exit alert preserve the current answer.
Correct/incorrect haptics, accessible feedback text and existing success/error
colours are reused. Unlimited games retain an explicit finish action.

10/20 shuffle unique targets and clear temporary feedback. Všechny uses the
shared fresh-deck/retry queue until every unique target is completed. Completion
IDs survive layer/continent switches. A completed range can be tapped incorrectly:
it turns temporarily red, then returns to green. Neomezeně shuffles successive
pools without adjacent repeats and retains existing checkpoint statistics.
Results show both accuracy over attempts and first-attempt accuracy. Persisted
attempt history permits firstAttemptAccuracy and incorrectAttempts derivation.

## Hierarchy and ambiguity

Each range retains its GMBA source ID, full selected-ancestor chain, immediate
source parent, nearest catalog parent, source hierarchy level and geometry ID.
Catalog children can be derived by parentID. A primary layer equals the number
of selected ancestors (0, 1 or 2). Each continental layer is a stable antichain:
parents and their descendants never compete for a tap. Unrelated ranges from
other levels supplement it as plausible alternatives. Layer composition depends
on continent and level, never on the question's correct answer or difficulty.
Every range remains in its primary layer, with at least two visible alternatives.

Overlaps between unrelated geometries use the shared deterministic smallest-area,
then ID priority. Correct answers receive no hit-test preference. Native tests
verify that every catalog range has a reachable interior on each assigned map.
Study mode offers the same layers, freely switchable without restarting.

## Waves and appearance

MountainWavePattern makes smooth cubic approximations of sinusoidal lines in
screen coordinates: -25° orientation, 22 pt wavelength, 2.4 pt amplitude, 10 pt
spacing and 1.1 pt strokes. The screen path is cached for up to four viewport
sizes and transformed by the inverse map transform. Zoom and pan preserve visible
spacing and thickness. Even-odd clipping retains holes and multipolygons.

The default adaptive ochre is #AE8B62 / #C8A77A over an 8% tint. Land/country
borders remain visible underneath. Feedback recolours waves and outlines using
shared green/red tokens, retaining the pattern. Study selection uses the shared
blue map colour. Seas continue using their original straight diagonal stripes.

## Provenance and reproduction

The source is the **GMBA Mountain Inventory v2.0 standard, all levels (2022)**,
[DOI 10.48601/earthenv-t9k2-1407](https://doi.org/10.48601/earthenv-t9k2-1407),
[official repository](https://github.com/GMBA-biodiversity/Inventory),
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).

Attribution: Snethlage MA, Geschke J, Ranipeta A, et al. (2022). *A hierarchical
inventory of the world's mountains for global comparative mountain science.*
Scientific Data 9, 149. [Publication](https://doi.org/10.1038/s41597-022-01256-y).
The source-manifest.json records the download URL, pinned archive SHA-256,
license, counts and modifications. No GMBA endorsement is implied.

```sh
python3 -m venv /tmp/zemekviz-mountains
/tmp/zemekviz-mountains/bin/pip install pyshp==2.3.1 shapely==2.0.7
/tmp/zemekviz-mountains/bin/python Scripts/prepare_mountain_ranges.py
# Or supply the reviewed archive without downloading it again:
/tmp/zemekviz-mountains/bin/python Scripts/prepare_mountain_ranges.py \
  --source /path/to/GMBA_Inventory_v2.0_standard.zip
```

selection.csv maps explicit reviewed GMBA IDs to Czech names, regions and tiers;
there is no fuzzy matching in the production pipeline. The script imports source
hierarchy, extracts polygons/holes, unwraps antimeridian rings, clips/shifts them
back to [-180,180], repairs invalid topology, and simplifies at 0.004 degrees
with topology preservation. Coordinates are rounded to six decimals and checked
again for valid topology. All retained source components and holes participate.
Audit entries include source and processed areas and polygon counts. Maximum
observed area difference is approximately 2.5%; most ranges are below 1%.
Boundaries represent approximate mountain terrain, not administrative limits.

The output uses the existing WGS84 GeoJSON format. Regional paths are projected
once and cached at runtime, using the application's established continent windows
and Lambert azimuthal equal-area projection. No data is fetched during gameplay
or study. The full source archive is not bundled; the app bundles the selected
catalog, roughly 18 MB of map data, and study metadata.

## Editorial decisions

- GMBA standard has no separate Jizera Mountains, Jeseníky or Orlické Mountains
  polygon at the requested granularity. These candidates were replaced with
  Moravian-Silesian Beskids (Moravskoslezské Beskydy), Eastern Sudetes (Jesenická
  oblast), and Central Sudetes (Orlická oblast). The regional polygons are not
  labelled as the smaller original candidates.
- Darling Range is absent from the standard inventory, so Mount Lofty Ranges is
  used instead. No broader GMBA extent or fabricated polygon substitutes for it.
- “Beskids” is resolved specifically to Western Beskids (Západní Beskydy), with
  Moravian-Silesian Beskids retained as a distinct descendant.
- Mitumba is explicitly the southern source range. Cordillera Real denotes
  Bolivia; White Mountains denotes New Hampshire; Serra Geral denotes the
  southern coastal range, not its homonym in Geraizinhos. Sierra Nevada is
  separately named for Spain and the USA.
- New Guinea ranges use Oceania, following the application rather than GMBA's
  source grouping under Eurasia. Ural/Caucasus retain both requested memberships.
- Systems, ranges and highlands are distinguished in metadata and the study card.
  No individual peak substitutes for a range.

## Educational metadata

GMBA provides source names, country lists and hierarchy. Optional facts come from
GMBA-linked Wikidata entities (CC0); evidence URLs and selected factual values are
in metadata-evidence.json. Czech names are editorially reviewed against that
source, retaining useful conventional names and disambiguation. Missing optional
peak or elevation fields remain absent. Currently 122 ranges have a highest-peak
label and 104 an unambiguous elevation in metres. Some country labels retain
source English names. Study cards contain text and the interactive map.

```sh
# Optional network refresh of factual evidence (respect upstream rate limits):
/tmp/zemekviz-mountains/bin/python Scripts/research_mountain_metadata.py
# Offline extraction from a prior local evidence cache:
/tmp/zemekviz-mountains/bin/python Scripts/research_mountain_metadata.py --offline
# Rebuild after refreshing evidence:
/tmp/zemekviz-mountains/bin/python Scripts/prepare_mountain_ranges.py --source /path/to/inventory.zip
```

## Focused validation

Only MountainRangeTests and MountainRangeUITests are run for this implementation.
They cover catalog counts, global de-duplication, difficulty and count filtering,
finite uniqueness, hierarchy antichains, every range's exact hit accessibility,
retry completion, unlimited repetition, manual next/results progression, duplicate/stale input,
background feedback preservation, study isolation, all study layers and constant
screen-space wave geometry through zoom/pan. Native journeys exercise study
selection/cards, one-tap feedback, manual advancement and iPad landscape.

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild \
  -project GeographyQuiz.xcodeproj -scheme GeographyQuiz \
  -destination 'platform=iOS Simulator,name=iPad Pro 13-inch (M5)' \
  -only-testing:GeographyQuizTests/MountainRangeTests \
  -only-testing:GeographyQuizUITests/MountainRangeUITests test
```

Validation on 2026-11-28: 12 MountainRangeTests passed on iPhone; native study and
quiz journeys passed on iPhone 18 Pro and iPad Pro 13-inch (M5), including iPad
landscape. The module data validator passed for all 178 geometries. Wave screen geometry is checked to 0.01 pt (below one pixel),
allowing SwiftUI Path's internal floating-point precision. No whole-app regression
suite was executed. Shared all-mode test fixtures now supply the new catalogs;
those unrelated suites were not run.

On 2026-11-29, Mountain Ranges and US States were aligned to immediate tap
evaluation with an explicit Next/Results button. The mountain timer was removed.
Only those two modules were tested: 19 unit cases and three native UI journeys,
including retained feedback, duplicate/stale tap protection and manual advancement.
