# Review notes for the next Zeměkvíz build

Prepared for version 1.0, build 2. Not yet entered into App Store Connect. These notes describe current source; attach a recording from the actual replacement build if requested.

## Notes for Review (English)

Zeměkvíz is a Czech-language offline geography quiz for iPhone and iPad. No account, login, subscription, in-app purchase, advertising, or network connection is required to play. Questions, maps, and optional Natural Wonders photos are bundled. Profile settings, results, history, answer times, statistics, and XP are stored on the device. There is no remote feature configuration or reviewer-specific content.

All features are reached through the normal menu. Scroll vertically on smaller displays.

1. On the main screen select one of the nine topic buttons: Hlavní města (capitals), Vlajky (flags), Země (countries), Státy USA (US states), Moře (seas), Řeky (rivers), Přírodní divy (natural wonders), Pohoří (mountain ranges), or Kolem světa (mixed capitals/flags/countries/seas).
2. Select Oblast (region), where offered, and Délka (session length). Rivers and Mountain Ranges also offer difficulty selections. Státy USA always uses the 50 US states, including Alaska and Hawaii in insets. Press Hrát kvíz to start.
3. Capitals and Flags use answer buttons. Map topics accept a tap on the answer and immediately show feedback. Use Další otázka (next question) or Zobrazit výsledky (show results) when offered. Maps support zoom and pan. Normal hints/options are available to all users from the menu.
4. Přírodní divy has a Zobrazit fotografii (show photo) toggle during play. Images are bundled and optional. This is a visible quiz aid, not a feature activated after review. Mountain Ranges has no photo function.
5. Select Pohoří in the main menu to reveal Studovat pohoří (study mountain ranges). This opens the bundled study catalogue, details, and maps without starting a quiz.
6. Profil (top of the main screen) opens the local profile, XP/level, Přehled (overview), Statistiky (statistics), Historie (history), and Hodnosti (ranks). Upravit profil changes the optional local display name and avatar. A history row opens answer details. Return with Menu.
7. O datech a zdrojích (data and sources), near the bottom of the main menu, expands source/license information and photo credits. These external attribution links are optional and require connectivity.
8. Zásady ochrany soukromí (privacy policy), at the bottom of the main menu, opens the full policy offline. Hotovo closes it. This app has a local profile, not a server account; the policy explains removal of local data through iOS/iPadOS Delete App and the separate handling of system backups and voluntary TestFlight feedback.

Changes from build 1 include US States, Mountain Ranges and its study catalogue, immediate answer feedback followed by an explicit next-question control in those modules, an offline privacy policy, and removal of test-only launch-argument behavior from Release builds. Mac destinations are disabled in Xcode. Apple silicon Mac availability must also be disabled in App Store Connect before resubmission.

## Metadata still requiring App Store Connect action

Do not change App Store Connect until the owner authorizes it.

- Policy URL: https://vitskrejvalvs.github.io/Zemekviz/ . After verifying that the page is publicly reachable, enter it in TestFlight Test Information and App Privacy when authorized. The canonical policy is `GeographyQuiz/Resources/PrivacyPolicy.txt`; keep `docs/index.html` synchronized when editing it. Contact: vitekskrejval@icloud.com.
- Complete App Privacy for the actual replacement binary. Source contains no analytics/advertising SDKs or runtime upload paths; local-only game/profile storage does not itself constitute off-device collection. Voluntary support contact and TestFlight diagnostics must be assessed using Apple's definitions and actual handling.
- Disable “Make this app available” under iPhone and iPad Apps on Apple Silicon Macs. Xcode's destination setting does not by itself change App Store availability.
- Copy the reviewed walkthrough above into beta review notes, confirm the reviewer can reach every feature, and use the new build number 2 for the next upload.
- Keep the existing 5.6 clarification conversation open; these changes do not identify or prove the cause of the rejected build's allegation.
