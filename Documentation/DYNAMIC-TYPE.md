# System text-size check — 2026-11-10

Tested with the real simulator system setting, using `simctl ui <device> content_size`, rather than a SwiftUI preview-only override. Devices: iPhone 17 Pro (portrait, dark appearance) and iPad Pro 11-inch M5 (portrait and landscape, light appearance), iOS/iPadOS 26.5.

Initial setting on both devices: `large`. Visual checks used `extra-extra-extra-large` (largest standard), `accessibility-medium` (first accessibility category) and `accessibility-extra-extra-extra-large` (largest accessibility category). Both devices were restored to `large` and the settings read back after testing.

## Findings and implemented header fix

At maximum accessibility size the old iPhone header wrapped Menu and Score across multiple lines; the score element was 203.3 points tall. The oversized mode and counter further reduced map space.

The shared QuizHeaderView now bounds navigation/status typography to the largest standard category (`xxxLarge`). The question counter is capped at the normal `large` category. Score stays on one line. On narrow screens at XXL text sizes and above, Menu shows its house icon with a minimum 44-point hit target and the existing VoiceOver label. The layout still renders exactly one active Menu button, with a two-row fallback for very narrow available widths.

The change applies to Country, Capitals and Flags through their shared header. Question text, answers and the rest of the screen retain the full system Dynamic Type category.

Native checks at maximum accessibility size verify a counter no taller than 26 points, a score no taller than 64 points, a map at least one quarter of the window height, an action button inside the window and a working Menu confirmation/cancel action. These pass on iPhone and in both iPad orientations. A Release simulator build succeeds. Before/after images are in Screenshots/DynamicType.

## Remaining accessibility work

This is a header fix, not a complete accessibility-layout pass. At extreme accessibility sizes:

- The native country wheel's large row text can overlap because its row spacing does not grow sufficiently.
- The question instruction may occupy the initial scroll viewport on iPhone, requiring scrolling to reach the wheel.
- Map zoom/focus symbols and detail/status labels grow beyond their intended control sizes.
- The menu's fixed-height question-count choices can wrap awkwardly at increased text sizes.

These findings remain open. The screenshots document visual behavior; successful header checks do not establish that the entire app is usable at every accessibility size.
