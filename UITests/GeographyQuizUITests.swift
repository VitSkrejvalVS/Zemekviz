import XCTest
import UIKit

final class GeographyQuizUITests: XCTestCase {
    var app: XCUIApplication!
    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["--ui-testing"]
        app.launch()
    }
    func tap(_ identifier: String) {
        let button = app.buttons[identifier]
        if identifier.hasPrefix("continent.") && !button.exists {
            tap("region.picker")
        }
        for _ in 0..<8 {
            let visibleArea = app.windows.firstMatch.frame
            if button.isHittable && visibleArea.contains(button.frame) { button.tap(); return }
            app.swipeUp()
        }
        XCTFail("Button not hittable: \(identifier)")
    }
    func testPrivacyPolicyAvailableOffline() {
        tap("privacy.open")
        let policy = app.staticTexts["privacy.content"]
        XCTAssertTrue(policy.waitForExistence(timeout: 5))
        XCTAssertTrue(policy.label.contains("Zeměkvíz – zásady ochrany soukromí"))
        XCTAssertTrue(policy.label.contains("Odstranit aplikaci"))
        XCTAssertTrue(policy.label.contains("TestFlight"))
        tap("privacy.close")
        XCTAssertTrue(app.scrollViews["mainMenu"].exists)
    }
    func testReleaseIgnoresTestingArgumentsForProfileStorage() throws {
        #if DEBUG
        throw XCTSkip("Checks production launch behavior in the Release configuration.")
        #else
        app.terminate()
        app.launchArguments = ["--ui-testing", "--snapshot-game", "--snapshot-results"]
        app.launch()
        tap("profile.open")
        let originalName = app.staticTexts["profile.name"].label
        let savedName = "Release-" + UUID().uuidString.prefix(8)
        tap("profile.edit")
        let field = app.textFields["profile.edit.name"]
        field.tap()
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: originalName.count) + savedName)
        tap("profile.edit.save")
        app.terminate()
        app.launch()
        tap("profile.open")
        XCTAssertEqual(app.staticTexts["profile.name"].label, savedName)
        tap("profile.edit")
        let restoredField = app.textFields["profile.edit.name"]
        restoredField.tap()
        restoredField.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: savedName.count) + originalName)
        tap("profile.edit.save")
        #endif
    }
    func testUnlimitedGameplayAndResults() {
        tap("mode.flags"); tap("start")
        XCTAssertFalse(app.staticTexts["question.countryName"].exists)
        XCTAssertFalse(app.buttons["next"].exists)
        let answer = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'answer.'")).firstMatch
        XCTAssertTrue(answer.waitForExistence(timeout: 5)); answer.tap()
        XCTAssertTrue(app.otherElements["quizScreen"].exists)
        XCTAssertFalse(answer.isEnabled)
        tap("next")
        XCTAssertTrue(app.staticTexts["progress"].label.contains("2"))
        tap("finish")
        XCTAssertTrue(app.staticTexts["results.summary"].label.contains("/ 1"))
        tap("playAgain")
        XCTAssertTrue(app.staticTexts["score"].label.contains("0"))
        tap("home")
        app.buttons["Pokračovat ve hře"].tap()
        XCTAssertTrue(app.buttons["home"].exists)
        tap("home"); app.buttons["Ukončit hru"].tap()
        XCTAssertTrue(app.scrollViews["mainMenu"].waitForExistence(timeout: 5))
    }
    func testProfileEditingXPAndHistory() {
        tap("profile.open")
        XCTAssertEqual(app.staticTexts["profile.name"].label, "Cestovatel")
        tap("profile.edit")
        let name = app.textFields["profile.edit.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: "Cestovatel".count) + "Jana")
        tap("profile.edit.save")
        XCTAssertEqual(app.staticTexts["profile.name"].label, "Jana")
        tap("profile.home")

        tap("mode.flags")
        tap("start")
        for _ in 0..<3 {
            let flag = app.images.matching(NSPredicate(format: "identifier BEGINSWITH 'question.flag.'")).firstMatch
            XCTAssertTrue(flag.waitForExistence(timeout: 5))
            let countryID = String(flag.identifier.split(separator: ".").last!)
            tap("answer.\(countryID)")
            tap("next")
        }
        tap("finish")
        XCTAssertTrue(app.staticTexts["results.summary"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["results.summary"].label, "3 / 3 správně")
        let xp = app.descendants(matching: .any).matching(identifier: "results.xp").firstMatch
        for _ in 0..<5 where !xp.isHittable { app.swipeUp() }
        XCTAssertEqual(xp.value as? String, "+26 XP")

        app.swipeDown(velocity: .fast)
        app.swipeDown(velocity: .fast)
        tap("results.home")
        tap("profile.open")
        XCTAssertTrue(app.staticTexts["profile.level"].label.contains("26 XP"))
        tap("Historie")
        tap("profile.history.run")
        XCTAssertTrue(app.staticTexts["Ukončeno hráčem"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.navigationBars["Vlajky"].exists)
    }

    func testTenQuestionsCorrectAndIncorrectFeedback() throws {
        tap("count.10"); tap("start")
        let data = try Data(contentsOf: Bundle(for: Self.self).url(forResource: "countries", withExtension: "json")!)
        let countries = try JSONSerialization.jsonObject(with: data) as! [[String: Any]]
        for i in 0..<10 {
            let flag = app.images.matching(NSPredicate(format: "identifier BEGINSWITH 'question.flag.'")).firstMatch
            XCTAssertTrue(flag.waitForExistence(timeout: 5))
            let id = String(flag.identifier.split(separator: ".").last!)
            XCTAssertTrue(countries.contains { $0["id"] as? String == id })
            if i % 2 == 0 { tap("answer.\(id)") }
            else {
                let wrong = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'answer.' AND identifier != %@", "answer.\(id)")).firstMatch
                if !wrong.isHittable { app.swipeUp() }
                wrong.tap()
            }
            XCTAssertTrue(app.buttons["answer.\(id)"].value as? String == "Správná odpověď")
            tap("next")
        }
        XCTAssertEqual(app.staticTexts["results.summary"].label, "5 / 10 správně")
        let time = app.descendants(matching: .any).matching(identifier: "results.elapsed").firstMatch
        XCTAssertTrue(time.exists)
        XCTAssertNotNil(time.label.range(of: #"[0-9]+:[0-9]{2}"#, options: .regularExpression))
        tap("results.home")
        XCTAssertTrue(app.scrollViews["mainMenu"].waitForExistence(timeout: 5))
    }
    func testOceaniaAndCountryNameVisibility() {
        setCountryNameVisibility(false)
        tap("continent.oceania")
        let twenty = app.buttons["count.20"]
        for _ in 0..<4 where !twenty.exists { app.swipeUp() }
        XCTAssertTrue(twenty.exists)
        XCTAssertFalse(twenty.isEnabled)
        tap("start")
        XCTAssertFalse(app.staticTexts["question.countryName"].exists)
        tap("home"); app.buttons["Ukončit hru"].tap()
        setCountryNameVisibility(true)
        tap("start")
        XCTAssertTrue(app.staticTexts["question.countryName"].exists)
    }

    private func setCountryNameVisibility(_ enabled: Bool) {
        let toggle = app.switches["settings.showCountryName"]
        for _ in 0..<4 {
            let visible = app.windows.firstMatch.frame.insetBy(dx: 0, dy: 24)
            if toggle.isHittable && visible.contains(toggle.frame) { break }
            app.swipeUp()
        }
        let value = enabled ? "1" : "0"
        if toggle.value as? String != value { toggle.tap() }
        if toggle.value as? String != value {
            toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.91, dy: 0.5)).tap()
        }
        XCTAssertEqual(toggle.value as? String, value)
    }

    func testIPadAnswersAreLargeAndVerticallyStacked() throws {
        guard UIDevice.current.userInterfaceIdiom == .pad else { throw XCTSkip("Kontrola rozvržení pro iPad") }
        tap("mode.flags"); tap("start")
        let answers = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'answer.'"))
        XCTAssertEqual(answers.count, 4)
        for index in 0..<4 {
            let frame = answers.element(boundBy: index).frame
            XCTAssertGreaterThanOrEqual(frame.height, 100)
            if index > 0 {
                let previous = answers.element(boundBy: index - 1).frame
                XCTAssertGreaterThanOrEqual(frame.minY, previous.maxY)
                XCTAssertEqual(frame.minX, previous.minX, accuracy: 1)
            }
        }
    }

    func testIPhoneFourthAnswerRemainsVisibleAfterAnswering() throws {
        guard UIDevice.current.userInterfaceIdiom == .phone else { throw XCTSkip("Kontrola rozvržení pro iPhone") }
        app.terminate()
        app.launchArguments = ["--ui-testing", "--snapshot-game"]
        app.launch()
        let answers = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'answer.'"))
        XCTAssertEqual(answers.count, 4)
        answers.element(boundBy: 0).tap()
        let fourth = answers.element(boundBy: 3)
        let next = app.buttons["next"]
        XCTAssertTrue(next.waitForExistence(timeout: 5))
        XCTAssertFalse(fourth.label.isEmpty)
        XCTAssertGreaterThanOrEqual(fourth.frame.minY, app.buttons["home"].frame.maxY)
        XCTAssertLessThanOrEqual(fourth.frame.maxY, next.frame.minY - 8)
        XCTAssertTrue(app.windows.firstMatch.frame.contains(fourth.frame))
    }

    func testMenuConfirmsCancelAndExitBeforeAndAfterAnswer() throws {
        app.terminate()
        app.launchArguments = ["--ui-testing", "--snapshot-game"]
        app.launch()
        let home = app.buttons["Hlavní menu"]
        XCTAssertTrue(home.waitForExistence(timeout: 5))
        home.tap()
        let cancel = app.buttons["Pokračovat ve hře"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 3))
        let confirmation = XCTAttachment(screenshot: app.screenshot())
        confirmation.name = "Menu exit confirmation"
        confirmation.lifetime = .keepAlways
        add(confirmation)
        cancel.tap()
        XCTAssertTrue(home.isHittable)
        let answer = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'answer.'")).firstMatch
        answer.tap()
        home.tap()
        let exit = app.buttons["Ukončit hru"]
        XCTAssertTrue(exit.waitForExistence(timeout: 3))
        exit.tap()
        XCTAssertTrue(app.scrollViews["mainMenu"].waitForExistence(timeout: 5))
        tap("start")
        XCTAssertTrue(home.waitForExistence(timeout: 5))
        home.tap()
        XCTAssertTrue(exit.waitForExistence(timeout: 3))
        exit.tap()
        XCTAssertTrue(app.scrollViews["mainMenu"].waitForExistence(timeout: 5))
    }

    private func captureDarkAppearance(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testDarkThemeGameplayResultsAndMenu() {
        app.terminate()
        app.launchArguments = ["--ui-testing", "-AppleInterfaceStyle", "Dark"]
        app.launch()
        captureDarkAppearance("iPhone dark main menu")
        tap("start")
        let flags = app.images.matching(NSPredicate(format: "identifier BEGINSWITH 'question.flag.'"))
        XCTAssertTrue(flags.firstMatch.waitForExistence(timeout: 5))
        let firstID = String(flags.firstMatch.identifier.split(separator: ".").last!)
        let answers = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'answer.'"))
        XCTAssertEqual(answers.count, 4)
        XCTAssertFalse(app.buttons["next"].exists)
        captureDarkAppearance("iPhone dark question")
        let wrong = answers.matching(NSPredicate(format: "identifier != %@", "answer.\(firstID)")).firstMatch
        wrong.tap()
        XCTAssertEqual(app.buttons["answer.\(firstID)"].value as? String, "Správná odpověď")
        XCTAssertEqual(wrong.value as? String, "Vaše odpověď, nesprávně")
        for index in 0..<4 { XCTAssertFalse(answers.element(boundBy: index).isEnabled) }
        let fourth = answers.element(boundBy: 3)
        XCTAssertTrue(app.windows.firstMatch.frame.contains(fourth.frame))
        XCTAssertLessThanOrEqual(fourth.frame.maxY, app.buttons["next"].frame.minY - 8)
        captureDarkAppearance("iPhone dark incorrect feedback")
        tap("next")
        let secondID = String(flags.firstMatch.identifier.split(separator: ".").last!)
        tap("answer.\(secondID)")
        XCTAssertEqual(app.staticTexts["score"].label, "Skóre: 1")
        captureDarkAppearance("iPhone dark correct feedback")
        tap("finish")
        XCTAssertTrue(app.staticTexts["results.summary"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["results.summary"].label, "1 / 2 správně")
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "results.elapsed").firstMatch.exists)
        captureDarkAppearance("iPhone dark results")
        tap("playAgain")
        XCTAssertEqual(app.staticTexts["score"].label, "Skóre: 0")
        tap("home")
        XCTAssertTrue(app.buttons["Pokračovat ve hře"].waitForExistence(timeout: 3))
        captureDarkAppearance("iPhone dark exit confirmation")
        app.buttons["Pokračovat ve hře"].tap()
        XCTAssertTrue(app.buttons["home"].isHittable)
        tap("home")
        app.buttons["Ukončit hru"].tap()
        XCTAssertTrue(app.scrollViews["mainMenu"].waitForExistence(timeout: 5))
    }

    func testNextButtonRespondsAcrossItsFullArea() {
        app.terminate()
        app.launchArguments = ["--ui-testing", "--snapshot-game"]
        app.launch()
        let progress = app.staticTexts["progress"]
        XCTAssertTrue(progress.waitForExistence(timeout: 5))
        let offsets = [CGVector(dx: 0.05, dy: 0.5), CGVector(dx: 0.95, dy: 0.5),
                       CGVector(dx: 0.2, dy: 0.15), CGVector(dx: 0.8, dy: 0.85)]
        for offset in offsets {
            let answers = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'answer.'"))
            answers.firstMatch.tap()
            let next = app.buttons["next"]
            XCTAssertTrue(next.waitForExistence(timeout: 3))
            XCTAssertGreaterThan(next.frame.width, app.windows.firstMatch.frame.width * 0.65)
            let previous = progress.label
            next.coordinate(withNormalizedOffset: offset).tap()
            let advanced = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", previous), object: progress)
            XCTAssertEqual(XCTWaiter.wait(for: [advanced], timeout: 3), .completed,
                           "Next did not respond at \(offset)")
        }
    }

}
