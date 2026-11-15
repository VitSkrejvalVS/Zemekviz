# Všechny země — finite complete-country sessions

Added alongside 10, 20 and Neomezeně in the session-length selector. Available in Capitals, Flags and Country. The menu uses four columns on regular-width iPad, two on iPhone/compact widths, and one at accessibility text sizes. Choice labels can grow vertically instead of being clipped.

Each eligible country is asked exactly once in randomized order. The final submitted answer remains visible until the user presses Zobrazit výsledky, then the existing results screen opens. There is no wrap into another country cycle. The early finish button remains exclusive to Unlimited. Replay starts a fresh full-country session in the same selected region.

| Region | Questions |
|---|---:|
| Europe | 45 |
| Asia | 49 |
| Africa | 54 |
| North America | 23 |
| South America | 12 |
| Australia/Oceania | 14 |
| All Continents | 197 |

All Continents in Country mode keeps switching regional maps and wheel options with the active question. Its full 197-country queue reflects the real country counts, rather than the equal-region quota used for 10/20-question sessions. Existing 10/20 balancing and Unlimited regional rounds retain their behavior. South America and Oceania still disable 20, while Všechny země remains available for their actual 12/14 countries.

## State and compatibility

GameSettings uses the named allCountriesQuestionCount constant (-1) for this choice, keeping the existing integer-based persisted settings compatible. The saved choice remains -1 when the region changes; a resolved positive QuizSession.questionLimit is computed from the engine's eligible pool at Start. A saved length of 197 is not substituted into settings. Header totals, the legacy progress bar, last-question behavior and results use this resolved limit. Zero retains its existing Unlimited meaning.

Modified areas: Core/Models.swift (choices, labels, persistence validation), QuizEngine.swift (resolved limit and full-pool selection), QuizSession.swift (finite stopping rule), State/AppViewModel.swift (choice availability), UI/MainMenuView.swift (four choices/layout), QuizHeaderView.swift, QuizView.swift and CountryQuizView.swift (resolved totals and Unlimited-only finish control). Regression coverage is in Tests/QuizTests.swift and UITests/CountryQuizUITests.swift.

## Validation

22 core tests pass with zero failures and 91.00% production core/state line coverage. The three new tests cover every region plus All Continents in all three quiz types, exact country-set equality, no duplicate targets, no skipping unanswered questions, correct/incorrect score, duplicate-submission rejection, finite last-question/results behavior, no cycling after completion, persisted choice, region changes and replay.

Native journeys exercise choosing Všechny země from the real menu, finishing all 12 South American map questions, replaying with the same length and starting a 197-question All Continents map session. A second journey finishes all 14 Oceania flag questions while 20 remains unavailable. Simulator screenshots and exact executed-test results are saved beside this document. The full 197-question exhaustion is verified in core tests; native UI testing does not manually step through all 197 questions.

The implementation is confined to GeographyQuiz-NewModule; the original 644-file GeographyQuiz project remains unchanged. The existing extreme-size Dynamic Type findings in DYNAMIC-TYPE.md are separate from this session-length addition.
