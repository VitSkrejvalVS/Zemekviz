# Státy USA

`usStates` adds Czech map identification of exactly 50 US states. It reuses
QuizEngine, QuizSession, CountryQuestionContext, CountryMapRegion, CountryMapView,
MapTapQuizView, results and the existing durable progression/XP pipeline.
The existing application has no separate study mode or achievement subsystem.

A single state tap submits the answer and displays feedback immediately. Further
taps cannot change the submitted answer; **Další otázka** appears after the answer
and advances when pressed. Taps use exact polygon containment;
background taps do nothing. Drag and tap are exclusive gestures; pinch retains the
shared camera behavior. Zoom reaches 96× for small northeastern states. Reset and
next question fit the entire mainland plus both insets. Map labels expose no
answers. The shared semantic light/dark palette is used; correct/incorrect answers
also have text and success/error haptics.

The module ignores stored continent and river settings. It hides region and map
hint preferences, since correct-answer reveal and persistent completed areas in
Všechny are required behavior. 10/20 use unique shuffled states, Všechny uses all
50 plus a retry queue, and Neomezeně shuffles successive pools without adjacent
repeats. A completed state can be selected incorrectly later but remains green.
All attempts use the existing score/history/XP pipeline. First-attempt accuracy
is displayed separately and can also be derived from persisted history using
QuizSessionRecord.firstAttemptAccuracy; incorrectAttempts includes every retry.

## Data and reproduction

Boundaries: [US Census Bureau Cartographic Boundary Files](https://www.census.gov/geographies/mapping-files/time-series/geo/cartographic-boundary.html),
2024 states, 1:5,000,000, public domain US government work. Exact source URL and
SHA-256 are in source-manifest.json. No Census endorsement is implied.

Run from the repository root with Python 3.9+:

```sh
python3 -m venv /tmp/zemekviz-us-states
/tmp/zemekviz-us-states/bin/pip install pyshp==2.3.1
/tmp/zemekviz-us-states/bin/python Scripts/prepare_us_states.py
# Or import a previously downloaded source:
/tmp/zemekviz-us-states/bin/python Scripts/prepare_us_states.py --source /path/to/cb_2024_us_state_5m.zip
```

The script filters by the reviewed 50-state editorial catalog, excluding DC and
all territories. It retains every source polygon/ring, including islands and
holes, with no extra independent simplification that might break shared borders.
It projects once using the same spherical Lambert azimuthal equal-area equations
as MapProjection. Mainland center is (-96,38), Alaska (-154,64), Hawaii
(-157,20.5). Each inset has one independent isotropic scale and translation;
Alaska and Hawaii are consequently not to mainland scale. Projected coordinates
are rounded to nine decimals. The runtime builds cached CGPaths directly, without
projection. Data is bundled as JSON and needs no gameplay network access.

Stable IDs/ISO codes are US-XX, with separate USPS abbreviations. Czech names and
capitals follow the supplied specification; English names and total area
(ALAND + AWATER, m² converted to km²) come from the Census source attributes.
Nicknames are common English names; editorial spellings may include “The”.
Reference: [USDA state abbreviations and symbols](https://www.nass.usda.gov/Publications/AgCensus/2022/Online_Resources/Census_of_Horticulture_Specialties/hortic_2_008_008.pdf).
Admission dates follow [Congressional Research Service R47747](https://www.congress.gov/crs_external_products/R/PDF/R47747/R47747.3.pdf).
The first 13 dates denote Constitution ratification, rather than later admission.
Editorial metadata is in catalog-editorial.csv and regenerated into us-states.json.

## Focused validation

Only USStateTests and USStateQuizUITests are in scope for this change; no full app
regression run. The focused suite covers catalog/map membership, every supported
length, stale continent isolation, retry accounting, persistent completion,
unlimited repetition, strict hit testing and initial fit at phone/tablet sizes,
single-tap submission, duplicate-tap protection and progression. The UI journey checks the menu, prompt,
map taps, immediate feedback, gestures and next-question reset.

Validated on 2026-11-28: iOS simulator app build succeeded; all seven USStateTests
passed; USStateQuizUITests passed on iPhone 18 Pro and iPad Pro 13-inch (M5), with
iPad rotation to landscape and dark appearance checked. The Census preparation
script was rerun successfully against the pinned archive. Whitespace checks passed.

To run only the module tests:

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild \
  -project GeographyQuiz.xcodeproj -scheme GeographyQuiz \
  -destination 'platform=iOS Simulator,name=iPad Pro 13-inch (M5)' \
  -only-testing:GeographyQuizTests/USStateTests \
  -only-testing:GeographyQuizUITests/USStateQuizUITests test
```
