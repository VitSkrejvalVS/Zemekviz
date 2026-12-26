import XCTest
import UIKit

final class CountryQuizUITests: XCTestCase {
    private var app: XCUIApplication!
    override func setUpWithError() throws {
        continueAfterFailure=false
        app=XCUIApplication()
        XCUIDevice.shared.orientation = .portrait
    }
    private func launch(region: Continent? = nil, seed: UInt64 = 42, finite: Bool = false, dark: Bool = false, narrow: Bool = false) {
        app.launchArguments=["--ui-testing", "--legacy-map-answers","--snapshot-game","--snapshot-country","--quiz-seed",String(seed)]
        if let region { app.launchArguments += ["--snapshot-region",region.rawValue] }
        if finite { app.launchArguments.append("--snapshot-20") }
        app.launchArguments += ["-AppleInterfaceStyle",dark ? "Dark":"Light"]
        if narrow { app.launchArguments.append("--narrow-window") }
        app.launch()
        XCTAssertTrue(app.buttons["country.submit"].waitForExistence(timeout:10))
    }
    private func countries() throws -> [Country] {
        let url=try XCTUnwrap(Bundle(for:Self.self).url(forResource:"countries",withExtension:"json"))
        return try JSONDecoder().decode([Country].self,from:Data(contentsOf:url))
    }
    private func element(_ id: String) -> XCUIElement { app.descendants(matching:.any).matching(identifier:id).firstMatch }
    private func capture(_ name: String) {
        let a=XCTAttachment(screenshot:XCUIScreen.main.screenshot()); a.name=name; a.lifetime = .keepAlways; add(a)
    }
    private func assertLayout(landscape: Bool) {
        let map=app.otherElements.matching(NSPredicate(format:"identifier BEGINSWITH %@","country.map.")).firstMatch
        let action=app.buttons["country.submit"].exists ? app.buttons["country.submit"]:app.buttons["next"]
        XCTAssertTrue(map.exists)
        let settled=NSPredicate { _,_ in
            let m=map.frame, a=action.frame
            return landscape ? m.maxX<=a.minX+2 : m.maxY<=a.minY+2
        }
        expectation(for:settled,evaluatedWith:nil)
        waitForExpectations(timeout:5)
        if landscape { XCTAssertLessThanOrEqual(map.frame.maxX,action.frame.minX+2) }
        else { XCTAssertLessThanOrEqual(map.frame.maxY,action.frame.minY+2) }
        XCTAssertTrue(app.buttons["home"].isHittable)
        XCTAssertTrue(app.windows.firstMatch.frame.contains(action.frame))
    }
    private func mapSearchField() -> XCUIElement {
        let search = app.textFields["country.search"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        return search
    }

    private func chooseMapAnswer(_ text: String) {
        let search = mapSearchField()
        let row = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label == %@", "country.option.", text)).firstMatch
        if !row.isHittable {
            let clear = app.buttons["country.clearSearch"]
            if clear.exists { clear.tap() }
            search.tap()
            search.typeText(text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "cs_CZ")))
        }
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
    }

    private var selectedMapAnswer: String {
        app.staticTexts["country.selection"].label
    }

    private func assertLockedSelection() {
        XCTAssertFalse(app.textFields["country.search"].exists)
        XCTAssertFalse(app.buttons["country.submit"].exists)
        XCTAssertTrue(app.buttons["next"].exists)
    }

    private func tapMenuChoice(_ id: String) {
        let button=app.buttons[id]
        if id.hasPrefix("continent.") && !button.exists {
            tapMenuChoice("region.picker")
        }
        for _ in 0..<10 {
            if button.isHittable && app.windows.firstMatch.frame.insetBy(dx:0,dy:8).contains(button.frame) {
                button.tap(); return
            }
            app.swipeUp()
        }
        XCTFail("Button is not reachable: \(id)")
    }
    func testAllCountriesCountryModeCompletesAndReplays() throws {
        app.launchArguments=["--ui-testing", "--legacy-map-answers"]
        app.launch()
        tapMenuChoice("mode.country")
        tapMenuChoice("continent.southAmerica")
        tapMenuChoice("count.all")
        capture("All countries menu choice")
        tapMenuChoice("start")
        let all=try countries()
        var engine=try QuizEngine(countries:all,settings:GameSettings(continent:.southAmerica,mode:.country,questionCount:GameSettings.allCountriesQuestionCount),seed:42)
        for index in 0..<12 {
            let question=try engine.nextQuestion()
            XCTAssertTrue(app.buttons["country.submit"].waitForExistence(timeout:5))
            XCTAssertEqual(app.staticTexts["progress"].label,"Otázka \(index+1) z 12")
            XCTAssertFalse(app.buttons["finish"].exists)
            XCTAssertTrue(element("country.map.southAmerica").exists)
            chooseMapAnswer(question.subject.nameCs)
            app.buttons["country.submit"].tap()
            XCTAssertEqual(app.staticTexts["score"].label,"Skóre: \(index+1)")
            if index==11 {
                XCTAssertTrue(app.buttons["next"].label.contains("Zobrazit výsledky"))
                capture("All twelve countries final answer")
            }
            app.buttons["next"].tap()
        }
        XCTAssertTrue(app.staticTexts["results.summary"].waitForExistence(timeout:5))
        XCTAssertEqual(app.staticTexts["results.summary"].label,"12 / 12 správně")
        capture("All countries completed results")
        tapMenuChoice("playAgain")
        XCTAssertEqual(app.staticTexts["progress"].label,"Otázka 1 z 12")
        XCTAssertEqual(app.staticTexts["score"].label,"Skóre: 0")
        app.buttons["home"].tap(); app.buttons["Ukončit hru"].tap()
        tapMenuChoice("continent.all")
        tapMenuChoice("start")
        XCTAssertTrue(app.buttons["country.submit"].waitForExistence(timeout:5))
        XCTAssertEqual(app.staticTexts["progress"].label,"Otázka 1 z 197")
        XCTAssertFalse(app.buttons["finish"].exists)
        capture("All 197 countries start")
    }
    func testAllCountriesFlagsModeCompletes() {
        app.launchArguments=["--ui-testing", "--legacy-map-answers"]
        app.launch()
        tapMenuChoice("mode.flags")
        tapMenuChoice("continent.oceania")
        XCTAssertFalse(app.buttons["count.20"].isEnabled)
        tapMenuChoice("count.all")
        tapMenuChoice("start")
        for index in 0..<14 {
            let flag=app.images.matching(NSPredicate(format:"identifier BEGINSWITH %@","question.flag.")).firstMatch
            XCTAssertTrue(flag.waitForExistence(timeout:5))
            XCTAssertEqual(app.staticTexts["progress"].label,"Otázka \(index+1) z 14")
            XCTAssertFalse(app.buttons["finish"].exists)
            let id=String(flag.identifier.split(separator:".").last ?? "")
            tapMenuChoice("answer.\(id)")
            XCTAssertEqual(app.staticTexts["score"].label,"Skóre: \(index+1)")
            if index==13 { XCTAssertTrue(app.buttons["next"].label.contains("Zobrazit výsledky")) }
            tapMenuChoice("next")
        }
        XCTAssertTrue(app.staticTexts["results.summary"].waitForExistence(timeout:5))
        XCTAssertEqual(app.staticTexts["results.summary"].label,"14 / 14 správně")
        capture("All Oceania flags completed results")
    }
    func testLandscapeFlagsAndCapitalsKeepFlagBesideAnswers() throws {
        guard UIDevice.current.userInterfaceIdiom == .pad else { throw XCTSkip("Requires iPad") }
        for mode in [GameMode.flags, .capitals] {
            XCUIDevice.shared.orientation = .landscapeLeft
            app.launchArguments = ["--ui-testing", "--legacy-map-answers", "--snapshot-game", "--snapshot-20"]
            if mode == .flags { app.launchArguments.append("--snapshot-flags") }
            app.launch()
            let flag = app.images.matching(NSPredicate(format: "identifier BEGINSWITH %@", "question.flag.")).firstMatch
            XCTAssertTrue(flag.waitForExistence(timeout: 5))
            let answers = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "answer."))
            XCTAssertEqual(answers.count, 4)
            XCTAssertGreaterThanOrEqual(flag.frame.height, 250)
            XCTAssertLessThan(flag.frame.maxX, answers.firstMatch.frame.minX)
            capture("\(mode.rawValue) landscape maximum text")
            let flagFrame = flag.frame
            let fourth = answers.element(boundBy: 3)
            let answerScroll = app.scrollViews["quiz.landscape.answers"]
            for _ in 0..<5 where !fourth.isHittable { answerScroll.swipeUp() }
            XCTAssertTrue(fourth.isHittable)
            XCTAssertEqual(flag.frame, flagFrame)
            fourth.tap()
            XCTAssertTrue(app.buttons["next"].waitForExistence(timeout: 5))
            let answeredFlagFrame = flag.frame
            answerScroll.swipeUp()
            let feedback = element("feedback")
            XCTAssertTrue(feedback.exists)
            XCTAssertTrue(answerScroll.frame.intersects(feedback.frame))
            XCTAssertEqual(flag.frame, answeredFlagFrame)
            app.buttons["next"].tap()
            XCTAssertEqual(app.staticTexts["progress"].label, "Otázka 2 z 20")
            XCTAssertTrue(answers.firstMatch.isHittable)
            XCUIDevice.shared.orientation = .portrait
            let stacked = NSPredicate { _, _ in
                flag.frame.maxY <= answers.firstMatch.frame.minY
            }
            expectation(for: stacked, evaluatedWith: nil)
            waitForExpectations(timeout: 5)
            XCTAssertEqual(app.staticTexts["progress"].label, "Otázka 2 z 20")
        }
    }

    func testHeaderStaysCompactAtLargeSystemText() {
        launch(finite:true)
        let isPad=app.windows.firstMatch.frame.width>600
        let orientations: [UIDeviceOrientation]=isPad ? [.portrait,.landscapeLeft]:[.portrait]
        for orientation in orientations {
            XCUIDevice.shared.orientation=orientation
            assertLayout(landscape:orientation == .landscapeLeft)
            let window=app.windows.firstMatch.frame
            let progress=app.staticTexts["progress"]
            let score=app.staticTexts["score"]
            let map=app.otherElements.matching(NSPredicate(format:"identifier BEGINSWITH %@","country.map.")).firstMatch
            XCTAssertLessThanOrEqual(progress.frame.height,26)
            XCTAssertLessThanOrEqual(score.frame.height,64,"Score must remain on one compact line")
            XCTAssertGreaterThan(map.frame.height,window.height*0.25,"The header must leave usable height for the map")
            capture("Country largest system text compact header \(orientation.rawValue)")
            app.buttons["home"].tap()
            XCTAssertTrue(app.buttons["Pokračovat ve hře"].waitForExistence(timeout:3))
            app.buttons["Pokračovat ve hře"].tap()
            XCTAssertTrue(app.buttons["country.submit"].exists)
        }
    }
    func testAroundWorldSwitchesQuestionLayoutsAndKeepsProgress() {
        app.launchArguments = ["--ui-testing", "--legacy-map-answers"]
        let isIPad = UIDevice.current.userInterfaceIdiom == .pad
        if isIPad { XCUIDevice.shared.orientation = .landscapeLeft }
        app.launch()
        tapMenuChoice("mode.aroundWorld")
        tapMenuChoice("continent.europe")
        tapMenuChoice("count.10")
        tapMenuChoice("start")

        var modes = Set<String>()
        for index in 1...4 {
            let mode = app.staticTexts["question.mode"]
            XCTAssertTrue(mode.waitForExistence(timeout: 5))
            XCTAssertEqual(app.staticTexts["progress"].label, "Otázka \(index) z 10")
            let title = mode.label
            modes.insert(title)
            if title == "Moře" || title == "Země" {
                assertLayout(landscape: isIPad)
                XCTAssertTrue(element("country.map.europe").exists)
                chooseMapAnswer(title == "Moře" ? "Baltské moře" : "Norsko")
                app.buttons["country.submit"].tap()
                XCTAssertTrue(element("country.feedback").exists)
            } else {
                let answer = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "answer.")).firstMatch
                XCTAssertTrue(answer.waitForExistence(timeout: 5))
                answer.tap()
                XCTAssertTrue(app.buttons["next"].exists)
            }
            app.buttons["next"].tap()
        }
        XCTAssertEqual(modes, ["Hlavní města", "Vlajky", "Země", "Moře"])
        XCTAssertEqual(app.staticTexts["progress"].label, "Otázka 5 z 10")
    }

    func testSeasAmericasMenuAndQuiz() {
        app.launchArguments = ["--ui-testing", "--legacy-map-answers"]
        let isIPad = UIDevice.current.userInterfaceIdiom == .pad
        if isIPad { XCUIDevice.shared.orientation = .landscapeLeft }
        app.launch()
        tapMenuChoice("mode.seas")
        tapMenuChoice("region.picker")
        XCTAssertTrue(app.buttons["continent.america"].label.contains("18 moří"))
        XCTAssertFalse(app.buttons["continent.northAmerica"].exists)
        XCTAssertFalse(app.buttons["continent.southAmerica"].exists)
        tapMenuChoice("continent.america")
        tapMenuChoice("count.all")
        tapMenuChoice("start")

        let submit = app.buttons["country.submit"]
        XCTAssertTrue(submit.waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["progress"].label, "Otázka 1 z 18")
        XCTAssertTrue(element("country.map.northAmerica").exists || element("country.map.southAmerica").exists)
        assertLayout(landscape: isIPad)
        chooseMapAnswer("Argentinské moře")
        XCTAssertTrue(submit.isEnabled)
        submit.tap()
        XCTAssertTrue(element("country.feedback").exists)
        app.buttons["next"].tap()
        XCTAssertEqual(app.staticTexts["progress"].label, "Otázka 2 z 18")
        XCTAssertEqual(app.staticTexts["country.zoomState"].label, "100 %")
    }

    func testSeasMenuAndAnswerFlow() {
        app.launchArguments = ["--ui-testing", "--legacy-map-answers"]
        let isIPad = UIDevice.current.userInterfaceIdiom == .pad
        if isIPad { XCUIDevice.shared.orientation = .landscapeLeft }
        app.launch()
        tapMenuChoice("mode.seas")
        tapMenuChoice("continent.europe")
        tapMenuChoice("count.all")
        XCTAssertTrue(app.buttons["count.all"].label.contains("Všechna moře"))
        tapMenuChoice("start")

        let submit = app.buttons["country.submit"]
        XCTAssertTrue(submit.waitForExistence(timeout: 10))
        XCTAssertFalse(submit.isEnabled)
        XCTAssertEqual(app.staticTexts["question.mode"].label, "Moře")
        XCTAssertTrue(app.staticTexts["Které moře je zvýrazněno na mapě?"].exists)
        XCTAssertEqual(app.staticTexts["progress"].label, "Otázka 1 z 24")
        assertLayout(landscape: isIPad)

        if isIPad {
            let map = element("country.map.europe").frame
            XCTAssertLessThanOrEqual(map.maxX, app.textFields["country.search"].frame.minX + 2)
        }
        let search = mapSearchField()
        search.tap()
        search.typeText("cerne")
        let blackSea = app.buttons["country.option.sea-black-sea"]
        XCTAssertTrue(blackSea.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["country.option.sea-alboran-sea"].exists)
        capture(isIPad ? "Sea search beside map" : "Sea search below map")
        blackSea.tap()
        XCTAssertTrue(submit.isEnabled)
        submit.tap()
        XCTAssertTrue(element("country.feedback").exists)
        app.buttons["next"].tap()
        XCTAssertEqual(app.staticTexts["progress"].label, "Otázka 2 z 24")
        XCTAssertFalse(submit.isEnabled)
        XCTAssertEqual(app.staticTexts["country.zoomState"].label, "100 %")
    }

    func testMapFirstLayoutExpandsAnswersAndResetsForNextQuestion() {
        guard UIDevice.current.userInterfaceIdiom == .phone else { return }
        launch(region: .europe, finite: true)
        let map = element("country.map.europe")
        let initialHeight = map.frame.height
        let toggle = app.buttons["country.expandAnswers"]
        XCTAssertTrue(app.textFields["country.search"].isHittable)
        XCTAssertTrue(app.buttons["country.option.AL"].isHittable)
        XCTAssertEqual(toggle.label, "Rozbalit odpovědi")
        app.buttons["country.zoomIn"].tap()
        toggle.tap()
        XCTAssertEqual(toggle.label, "Zvětšit mapu")
        expectation(for: NSPredicate { _, _ in map.frame.height < initialHeight - 20 }, evaluatedWith: nil)
        waitForExpectations(timeout: 5)
        XCTAssertEqual(app.staticTexts["country.zoomState"].label, "160 %")
        app.buttons["country.option.AL"].tap()
        toggle.tap()
        expectation(for: NSPredicate { _, _ in abs(map.frame.height - initialHeight) < 2 }, evaluatedWith: nil)
        waitForExpectations(timeout: 5)
        XCTAssertTrue(selectedMapAnswer.contains("Albánie"))
        toggle.tap()
        app.buttons["country.submit"].tap()
        app.buttons["next"].tap()
        XCTAssertEqual(toggle.label, "Rozbalit odpovědi")
        XCTAssertEqual(app.staticTexts["country.zoomState"].label, "100 %")
        XCTAssertFalse(app.buttons["country.submit"].isEnabled)
    }

    func testCountrySearchCanClearAndChangeAnUnconfirmedSelection() {
        launch(region: .europe, finite: true)
        if UIDevice.current.userInterfaceIdiom == .pad {
            XCUIDevice.shared.orientation = .landscapeLeft
            assertLayout(landscape: true)
        } else {
            assertLayout(landscape: false)
            let map = element("country.map.europe")
            let firstAnswer = app.buttons["country.option.AL"]
            XCTAssertTrue(firstAnswer.isHittable)
            XCTAssertGreaterThanOrEqual(firstAnswer.frame.minY, map.frame.maxY)
        }
        XCTAssertTrue(app.textFields["country.search"].isHittable)
        let search = mapSearchField()
        search.tap()
        search.typeText("zzzzzz")
        XCTAssertTrue(app.staticTexts["country.noMatches"].exists)
        app.buttons["country.clearSearch"].tap()
        search.tap()
        search.typeText("cesko")
        let czechia = app.buttons["country.option.CZ"]
        XCTAssertTrue(czechia.waitForExistence(timeout: 5))
        czechia.tap()
        XCTAssertTrue(selectedMapAnswer.contains("Česko"))
        XCTAssertEqual(app.staticTexts["score"].label, "Skóre: 0")
        chooseMapAnswer("Norsko")
        XCTAssertTrue(selectedMapAnswer.contains("Norsko"))
        XCTAssertTrue(app.buttons["country.submit"].isEnabled)
        XCTAssertFalse(app.buttons["next"].exists)
    }

    func testCountryModeStartsFromExistingMenu() {
        app.launchArguments=["--ui-testing", "--legacy-map-answers"]
        app.launch()
        tapMenuChoice("mode.country")
        tapMenuChoice("continent.europe")
        tapMenuChoice("count.10")
        tapMenuChoice("start")
        XCTAssertTrue(app.buttons["country.submit"].waitForExistence(timeout:10))
        XCTAssertFalse(app.buttons["country.submit"].isEnabled)
        XCTAssertEqual(app.staticTexts["question.mode"].label,"Země")
        XCTAssertTrue(element("country.map.europe").exists)
        XCTAssertEqual(app.staticTexts["progress"].label,"Otázka 1 z 10")
        capture("Country started from menu")
    }
    func testAllContinentsTwentyQuestionsSwitchAtomically() throws {
        let all=try countries()
        var expected=try QuizEngine(countries:all,settings:GameSettings(mode:.country,questionCount:20),seed:42)
        launch(finite:true)
        var regions=Set<Continent>(); var score=0
        for index in 0..<20 {
            let q=try expected.nextQuestion(); let region=q.subject.continent
            XCTAssertTrue(element("country.map.\(region.rawValue)").waitForExistence(timeout:5))
            XCTAssertEqual(app.staticTexts["country.region"].label,region.title)
            XCTAssertTrue(app.textFields["country.search"].exists)
            XCTAssertFalse(app.staticTexts["country.selection"].exists)
            XCTAssertFalse(app.buttons["country.submit"].isEnabled)
            XCTAssertFalse(element("country.feedback").exists)
            XCTAssertEqual(app.staticTexts["country.zoomState"].label,"100 %")
            if regions.insert(region).inserted { capture("Country \(region.rawValue) portrait") }
            let answer=index%5==0 ? try XCTUnwrap(q.options.first { $0.id != q.correctID }):try XCTUnwrap(q.options.first { $0.id == q.correctID })
            chooseMapAnswer(answer.text)
            XCTAssertTrue(app.buttons["country.submit"].isEnabled)
            app.buttons["country.submit"].tap()
            assertLockedSelection()
            XCTAssertTrue(element("country.feedback").exists)
            if answer.id==q.correctID { score += 1 }
            XCTAssertEqual(app.staticTexts["score"].label,"Skóre: \(score)")
            app.buttons["next"].tap()
        }
        XCTAssertEqual(regions.count,6)
        XCTAssertTrue(app.staticTexts["results.summary"].waitForExistence(timeout:5))
        XCTAssertEqual(app.staticTexts["results.summary"].label,"16 / 20 správně")
        capture("Country all continents results")
    }
    func testPortraitLandscapePreservesSelectionAndSubmittedState() throws {
        let all=try countries()
        var expected=try QuizEngine(countries:all,settings:GameSettings(mode:.country),seed:42)
        let first=try expected.nextQuestion(); let second=try expected.nextQuestion()
        launch()
        assertLayout(landscape:false)
        chooseMapAnswer(first.subject.nameCs)
        app.buttons["country.zoomIn"].tap()
        XCTAssertEqual(app.staticTexts["country.zoomState"].label,"160 %")
        let expectsLandscape=app.windows.firstMatch.frame.width>600
        XCUIDevice.shared.orientation = .landscapeLeft
        assertLayout(landscape:expectsLandscape)
        if expectsLandscape {
            let map=element("country.map.\(first.subject.continent.rawValue)").frame
            XCTAssertLessThanOrEqual(map.maxX, app.textFields["country.search"].frame.minX + 2)
        }
        XCTAssertTrue(selectedMapAnswer.contains(first.subject.nameCs))
        XCTAssertTrue(element("country.map.\(first.subject.continent.rawValue)").exists)
        XCTAssertEqual(app.staticTexts["country.zoomState"].label,"160 %")
        capture(expectsLandscape ? "Country iPad landscape selection":"Country iPhone remains portrait")
        app.buttons["country.submit"].tap()
        XCTAssertEqual(app.staticTexts["score"].label,"Skóre: 1")
        capture("Country rotated submitted")
        XCUIDevice.shared.orientation = .portrait
        assertLayout(landscape:false)
        XCTAssertTrue(app.buttons["next"].exists)
        XCTAssertTrue(element("country.feedback").exists)
        XCTAssertEqual(app.staticTexts["score"].label,"Skóre: 1")
        capture("Country portrait submitted")
        app.buttons["next"].tap()
        XCTAssertTrue(element("country.map.\(second.subject.continent.rawValue)").exists)
        XCTAssertFalse(app.buttons["country.submit"].isEnabled)
        XCTAssertEqual(app.staticTexts["country.zoomState"].label,"100 %")
    }
    func testMicrostateFocusDarkAppearanceAndHome() throws {
        let all=try countries(); var selectedSeed: UInt64?
        for seed in 0..<1000 {
            var e=try QuizEngine(countries:all,settings:GameSettings(continent:.europe,mode:.country),seed:UInt64(seed))
            if try e.nextQuestion().subject.id=="VA" { selectedSeed=UInt64(seed); break }
        }
        launch(region:.europe,seed:try XCTUnwrap(selectedSeed),dark:true)
        XCTAssertTrue(element("country.map.europe").exists)
        XCTAssertFalse(app.buttons["country.submit"].isEnabled)
        capture("Country Vatican contextual inset dark")
        app.buttons["country.focus"].tap()
        capture("Country Vatican focused dark")
        let progress=app.staticTexts["progress"].label
        app.buttons["country.zoomIn"].tap()
        let map=element("country.map.europe")
        let previousZoom=app.staticTexts["country.zoomState"].label
        map.pinch(withScale:1.3,velocity:1)
        XCTAssertNotEqual(app.staticTexts["country.zoomState"].label,previousZoom)
        map.coordinate(withNormalizedOffset:CGVector(dx:0.6,dy:0.6)).press(forDuration:0.1,thenDragTo:map.coordinate(withNormalizedOffset:CGVector(dx:0.7,dy:0.5)))
        XCTAssertEqual(app.staticTexts["progress"].label,progress)
        XCTAssertFalse(app.buttons["country.submit"].isEnabled)
        capture("Country Vatican zoomed and panned dark")
        app.buttons["country.resetMap"].tap()
        XCTAssertEqual(app.staticTexts["country.zoomState"].label,"100 %")
        app.buttons["home"].tap()
        XCTAssertTrue(app.buttons["Ukončit hru"].waitForExistence(timeout:3))
        app.buttons["Ukončit hru"].tap()
        XCTAssertTrue(app.scrollViews["mainMenu"].waitForExistence(timeout:5))
        for _ in 0..<3 where !app.buttons["mode.country"].exists { app.swipeUp() }
        XCTAssertTrue(app.buttons["mode.country"].exists)
    }
    func testNarrowWindowCountryLayout() {
        launch(narrow:true)
        assertLayout(landscape:false)
        capture("Country narrow window")
        XCTAssertTrue(app.textFields["country.search"].exists)
        XCTAssertFalse(app.buttons["country.submit"].isEnabled)
    }
}

extension CountryQuizUITests {
    func testMapTapCountryLocksARealTapAndClearsFeedbackOnNext() throws {
        guard UIDevice.current.userInterfaceIdiom == .phone else { throw XCTSkip("iPhone map coordinates") }
        XCUIDevice.shared.orientation = .portrait
        app.launchArguments = ["--ui-testing", "--snapshot-game", "--snapshot-country", "--snapshot-region", "europe", "--snapshot-10"]
        app.launch()

        let target = app.staticTexts["mapTap.target"]
        XCTAssertTrue(target.waitForExistence(timeout: 8))
        XCTAssertEqual(target.label, "Spojené království")
        let map = tapMapElement()
        XCTAssertFalse(app.buttons["country.focus"].exists)
        XCTAssertFalse(app.buttons["country.submit"].exists)
        XCTAssertFalse(app.buttons["next"].isEnabled)
        let britain = try countryCoordinate(on: map, longitude: -1.8, latitude: 52.9)
        let nextPosition = map.coordinate(withNormalizedOffset: CGVector(dx: 0.46, dy: 0.56))
        britain.press(forDuration: 0.1, thenDragTo: nextPosition)
        XCTAssertFalse(app.buttons["next"].isEnabled)

        app.buttons["country.zoomIn"].tap()
        XCTAssertTrue(app.staticTexts["country.zoomState"].label.contains("160"))
        map.pinch(withScale: 1.4, velocity: 1)
        XCTAssertFalse(app.buttons["next"].isEnabled)
        XCTAssertNotEqual(app.staticTexts["country.zoomState"].label, "160 %")
        app.buttons["country.resetMap"].tap()
        britain.tap()
        XCTAssertTrue(app.buttons["next"].isEnabled)
        XCTAssertTrue(app.staticTexts["score"].label.contains("1"))
        capture("Country map tap · correct")
        nextPosition.tap()
        XCTAssertTrue(app.staticTexts["score"].label.contains("1"))
        app.buttons["next"].tap()
        XCTAssertFalse(app.buttons["next"].isEnabled)
        XCTAssertFalse(element("mapTap.feedback").exists)
        XCTAssertNotEqual(target.label, "Spojené království")
    }

    func testOceaniaIslandNearMissesSelectTheExpectedNation() throws {
        let orientations: [UIDeviceOrientation] = UIDevice.current.userInterfaceIdiom == .pad
            ? [.portrait, .landscapeLeft] : [.portrait]
        for orientation in orientations {
            XCUIDevice.shared.orientation = orientation
            app.launchArguments = ["--ui-testing", "--snapshot-game", "--snapshot-country", "--snapshot-region", "oceania", "--snapshot-10"]
            app.launch()
            XCTAssertTrue(app.staticTexts["mapTap.target"].waitForExistence(timeout: 8))
            let map = tapMapElement()
            for (name, longitude, latitude) in [("Nauru", 166.94, -0.52), ("Tuvalu", 179.2, -8.5), ("Palau", 134.6, 7.5), ("Mikronésie", 150.0, 8.0)] {
                let projection = MapProjection(window: Continent.oceania.mapWindow)
                let point = try projection.project(.init(longitude: longitude, latitude: latitude))
                let local = MapViewport(bounds: projection.defaultBounds, size: map.frame.size).screenPoint(point)
                let offset = name == "Tuvalu" ? CGVector(dx: local.x, dy: local.y - 8)
                    : CGVector(dx: local.x - 16, dy: local.y)
                map.coordinate(withNormalizedOffset: .zero).withOffset(offset).tap()
                assertNextBecomesEnabled(name)
                XCTAssertTrue(element("mapTap.feedback").label.contains(name), "\(name): \(element("mapTap.feedback").label)")
                app.buttons["next"].tap()
                XCTAssertFalse(app.buttons["next"].isEnabled)
            }
            capture("Oceania island tap tolerance · \(orientation.rawValue)")
        }
    }

    func testIslandGroupWaterTapsAcrossContinents() throws {
        XCUIDevice.shared.orientation = UIDevice.current.userInterfaceIdiom == .pad ? .landscapeLeft : .portrait
        let examples: [(String, String, Double, Double)] = [
            ("europe", "Spojené království", -2, 59.5), ("africa", "Kapverdy", -24, 16),
            ("asia", "Indonésie", 110, -4.5), ("northAmerica", "Antigua a Barbuda", -61.8, 17.35)
        ]
        for (region, name, longitude, latitude) in examples {
            app.launchArguments = ["--ui-testing", "--snapshot-game", "--snapshot-country", "--snapshot-region", region, "--snapshot-10"]
            app.launch()
            XCTAssertTrue(app.staticTexts["mapTap.target"].waitForExistence(timeout: 8))
            let map = tapMapElement()
            let continent = try XCTUnwrap(Continent(rawValue: region))
            let projection = MapProjection(window: continent.mapWindow)
            let point = try projection.project(.init(longitude: longitude, latitude: latitude))
            let local = MapViewport(bounds: projection.defaultBounds, size: map.frame.size).screenPoint(point)
            map.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: local.x, dy: local.y)).tap()
            assertNextBecomesEnabled(name)
            XCTAssertTrue(element("mapTap.feedback").label.contains(name), "\(name): \(element("mapTap.feedback").label)")
        }
    }

    func testWonderPhotoOverlayToggleAndNextQuestion() {
        if UIDevice.current.userInterfaceIdiom == .pad { XCUIDevice.shared.orientation = .landscapeLeft }
        app.launchArguments = ["--ui-testing", "--snapshot-game", "--snapshot-wonders", "--snapshot-region", "europe", "--snapshot-10", "--quiz-seed", "0"]
        app.launch()
        XCTAssertTrue(app.staticTexts["mapTap.target"].waitForExistence(timeout: 8))
        XCTAssertEqual(app.staticTexts["mapTap.target"].label, "Alpy")
        let map = element("wonder.map"), toggle = app.buttons["wonder.photoToggle"]
        XCTAssertTrue(toggle.isHittable)
        XCTAssertFalse(element("wonder.photo").exists)
        XCTAssertGreaterThanOrEqual(toggle.frame.minY, map.frame.maxY - 1)
        if UIDevice.current.userInterfaceIdiom == .pad {
            XCTAssertLessThan(map.frame.midX, app.staticTexts["mapTap.target"].frame.midX)
        }
        let originalFrame = map.frame
        toggle.tap()
        XCTAssertTrue(element("wonder.photo").waitForExistence(timeout: 3))
        let photoFrame = element("wonder.photo").frame
        XCTAssertEqual(photoFrame.width, originalFrame.width, accuracy: 1)
        XCTAssertEqual(photoFrame.height, originalFrame.height, accuracy: 1)
        XCTAssertEqual(toggle.value as? String, "Zobrazená")
        element("wonder.photo").tap()
        XCTAssertFalse(app.buttons["next"].isEnabled)
        capture("Natural wonders · optional photo overlay")
        toggle.tap()
        XCTAssertFalse(element("wonder.photo").exists)
        XCTAssertEqual(map.frame, originalFrame)
        XCTAssertEqual(toggle.value as? String, "Skrytá")
        let pins = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND NOT identifier CONTAINS %@", "wonder.pin.", ","))
        for _ in 0..<5 where pins.count == 0 {
            app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND identifier CONTAINS %@", "wonder.pin.", ",")).firstMatch.tap()
        }
        XCTAssertTrue(pins.firstMatch.waitForExistence(timeout: 3))
        pins.firstMatch.tap()
        let submitted = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: app.buttons["next"])
        XCTAssertEqual(XCTWaiter.wait(for: [submitted], timeout: 3), .completed)
        toggle.tap()
        XCTAssertTrue(element("wonder.photo").exists)
        app.buttons["next"].tap()
        XCTAssertFalse(element("wonder.photo").exists)
        XCTAssertTrue(app.buttons["wonder.photoToggle"].exists)
        XCTAssertEqual(app.buttons["wonder.photoToggle"].value as? String, "Skrytá")
        XCTAssertFalse(app.buttons["next"].isEnabled)
        capture("Natural wonders · next photo starts hidden")
    }

    func testWonderMenuCreditsAndAccessibleText() {
        app.launchArguments = ["--ui-testing"]
        app.launch()
        tapMenuChoice("mode.naturalWonders")
        tapMenuChoice("continent.europe")
        tapMenuChoice("count.10")
        tapMenuChoice("start")
        XCTAssertTrue(app.staticTexts["mapTap.target"].waitForExistence(timeout: 8))
        XCTAssertTrue(element("wonder.map").exists)
        app.terminate()
        app.launchArguments = ["--ui-testing"]
        app.launch()
        let sources = app.buttons["O datech a zdrojích"]
        for _ in 0..<8 where !sources.isHittable { app.swipeUp() }
        XCTAssertTrue(sources.isHittable)
        sources.tap()
        let credits = element("wonder.creditsDisclosure")
        for _ in 0..<8 where !credits.isHittable { app.swipeUp() }
        XCTAssertTrue(credits.isHittable)
        credits.tap()
        let author = app.staticTexts["Autor: Michael Gäbler"]
        XCTAssertTrue(author.waitForExistence(timeout: 5))
        let license = app.buttons["wonder.license.europe-alps"].firstMatch
        // Short drags: a full swipe can jump past a single credit in this long list.
        let visible = app.windows.firstMatch.frame.insetBy(dx: 0, dy: 100)
        for _ in 0..<12 where !visible.contains(license.frame) {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)))
        }
        XCTAssertGreaterThanOrEqual(license.frame.height, 44)
        XCTAssertTrue(visible.contains(license.frame))
        XCTAssertEqual(license.label, "CC BY 3.0")
        capture("Natural wonders · offline photo credits")
        // isHittable is unreliable inside this long list, so check that a real tap opens the licence.
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: license.frame.midX, dy: license.frame.midY)).tap()
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        XCTAssertTrue(safari.wait(for: .runningForeground, timeout: 15))
        safari.terminate()
        app.terminate()
        app.launchArguments = ["--ui-testing", "--snapshot-game", "--snapshot-wonders", "--snapshot-region", "europe", "--quiz-seed", "0",
                               "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        XCTAssertTrue(app.staticTexts["mapTap.target"].waitForExistence(timeout: 8))
        XCTAssertFalse(element("wonder.photo").exists)
        XCTAssertTrue(element("wonder.map").exists)
        let toggle = app.buttons["wonder.photoToggle"]
        for _ in 0..<5 where !toggle.isHittable { app.swipeUp() }
        XCTAssertTrue(toggle.isHittable)
        toggle.tap()
        XCTAssertTrue(element("wonder.photo").exists)
        capture("Natural wonders · accessibility text photo overlay")
    }

    func testWonderScreenshotsAllRegionsAndClusters() {
        if UIDevice.current.userInterfaceIdiom == .pad { XCUIDevice.shared.orientation = .landscapeLeft }
        for (index, region) in Continent.playable.enumerated() {
            app.launchArguments = ["--ui-testing", "--snapshot-game", "--snapshot-wonders", "--snapshot-region", region.rawValue,
                                   "-AppleInterfaceStyle", index.isMultiple(of: 2) ? "Light" : "Dark"]
            app.launch()
            XCTAssertTrue(app.staticTexts["mapTap.target"].waitForExistence(timeout: 8))
            let map = element("wonder.map")
            XCTAssertTrue(map.exists)
            XCTAssertFalse(app.buttons["next"].isEnabled)
            XCTAssertTrue(app.buttons["wonder.photoToggle"].isHittable)
            app.buttons["wonder.photoToggle"].tap()
            XCTAssertTrue(element("wonder.photo").waitForExistence(timeout: 3))
            capture("Natural wonders · \(region.rawValue) · photo")
            app.buttons["wonder.photoToggle"].tap()
            capture("Natural wonders · \(region.rawValue) · overview")
            let clusters = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND identifier CONTAINS %@", "wonder.pin.", ","))
            if clusters.count > 0 {
                clusters.firstMatch.tap()
                XCTAssertFalse(app.buttons["next"].isEnabled)
                let zoomed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", "100 %"), object: app.staticTexts["country.zoomState"])
                XCTAssertEqual(XCTWaiter.wait(for: [zoomed], timeout: 3), .completed)
            }
            capture("Natural wonders · \(region.rawValue) · expanded")
        }
    }

    func testExpandedSeaStripesAndPolygonFeedbackAcrossRegions() throws {
        struct Place: Decodable {
            let id: String; let nameCs: String; let regions: [Continent]; let coordinate: [Double]
            var sea: Sea { Sea(id: id, nameCs: nameCs, regions: regions) }
        }
        struct Reference: Decodable { let originals: [Sea]; let additions: [Place]; let windows: [String: [Double]] }
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "reference-seas", withExtension: "json"))
        let reference = try JSONDecoder().decode(Reference.self, from: Data(contentsOf: url))
        let catalog = reference.originals + reference.additions.map(\.sea)
        let cases: [(String, Continent)] = [("sea-bay-of-biscay", .europe), ("sea-gulf-of-suez", .asia),
            ("sea-mozambique-channel", .africa), ("sea-hudson-bay", .northAmerica),
            ("sea-gulf-of-venezuela", .southAmerica), ("sea-gulf-of-papua", .oceania)]
        if UIDevice.current.userInterfaceIdiom == .pad { XCUIDevice.shared.orientation = .landscapeLeft }
        // Set the simulator appearance with simctl; UIKit ignores the macOS AppleInterfaceStyle launch flag.
        let dark = UIScreen.main.traitCollection.userInterfaceStyle == .dark
        for (id, region) in cases {
            let place = try XCTUnwrap(reference.additions.first { $0.id == id })
            let selection = region.seaSelection
            var matchingSeed: UInt64?
            for seed in 0..<2000 {
                var engine = try QuizEngine(countries: [], seas: catalog,
                    settings: GameSettings(continent: selection, mode: .seas, questionCount: -1), seed: UInt64(seed))
                if try engine.nextQuestion().correctID == id { matchingSeed = UInt64(seed); break }
            }
            let seed = try XCTUnwrap(matchingSeed)
            app.launchArguments = ["--ui-testing", "--snapshot-game", "--snapshot-seas", "--snapshot-all",
                "--snapshot-region", selection.rawValue, "--quiz-seed", String(seed)]
            app.launch()
            XCTAssertTrue(app.staticTexts["mapTap.target"].waitForExistence(timeout: 8))
            XCTAssertEqual(app.staticTexts["mapTap.target"].label, place.nameCs)
            let bounds = try XCTUnwrap(reference.windows[region.rawValue])
            let projection = MapProjection(window: MapWindow(west: bounds[0], east: bounds[1], south: bounds[2], north: bounds[3],
                centerLongitude: bounds[4], centerLatitude: bounds[5]))
            let projected = try projection.project(.init(longitude: place.coordinate[0], latitude: place.coordinate[1]))
            func focusMap() -> (XCUIElement, MapViewport) {
                let map = tapMapElement()
                app.buttons["country.zoomIn"].tap()
                var camera = MapCamera(); camera.zoom(by: 1.6)
                let before = MapViewport(bounds: projection.defaultBounds, size: map.frame.size, zoom: camera.zoom)
                let p = before.screenPoint(projected)
                camera.pan(by: .init(x: (map.frame.width / 2 - p.x) / map.frame.width,
                                     y: (map.frame.height / 2 - p.y) / map.frame.height))
                let steps = max(1, Int(ceil(max(abs(camera.offset.x), abs(camera.offset.y)) / 0.2)))
                for _ in 0..<steps {
                    map.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 0.05,
                        thenDragTo: map.coordinate(withNormalizedOffset: CGVector(dx: 0.5 + camera.offset.x / Double(steps),
                                                                                 dy: 0.5 + camera.offset.y / Double(steps))))
                }
                return (map, MapViewport(bounds: projection.defaultBounds, size: map.frame.size, zoom: camera.zoom, offset: camera.offset))
            }
            var (map, view) = focusMap()
            if UIDevice.current.userInterfaceIdiom == .pad {
                XCTAssertLessThan(map.frame.midX, app.staticTexts["mapTap.target"].frame.midX)
            }
            capture("Expanded seas · \(region.rawValue) · \(dark ? "dark" : "light") · stripes")
            if region == .europe && !dark {
                let other = try XCTUnwrap(reference.additions.first { $0.id == "sea-english-channel" })
                let wrong = view.screenPoint(try projection.project(.init(longitude: other.coordinate[0], latitude: other.coordinate[1])))
                map.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: wrong.x, dy: wrong.y)).tap()
                XCTAssertTrue(element("mapTap.feedback").waitForExistence(timeout: 3))
                XCTAssertTrue(app.staticTexts["score"].label.contains("0"))
                capture("Expanded seas · wrong polygon")
                app.terminate(); app.launch()
                XCTAssertTrue(app.staticTexts["mapTap.target"].waitForExistence(timeout: 8))
                (map, view) = focusMap()
            }
            let point = view.screenPoint(projected)
            map.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: point.x, dy: point.y)).tap()
            XCTAssertTrue(element("mapTap.feedback").waitForExistence(timeout: 3))
            XCTAssertTrue(app.staticTexts["score"].label.contains("1"))
            capture("Expanded seas · \(region.rawValue) · correct")
            if region == .europe {
                app.buttons["next"].tap()
                XCTAssertFalse(app.buttons["next"].isEnabled)
                capture("Expanded seas · completed and pending polygons")
            }
            app.terminate()
        }
    }

    func testAmazonPinCanBeReachedAndSubmitted() {
        app.launchArguments = ["--ui-testing", "--snapshot-game", "--snapshot-rivers", "--snapshot-region", "southAmerica"]
        app.launch()
        XCTAssertTrue(app.staticTexts["mapTap.target"].waitForExistence(timeout: 8))
        for _ in 0..<8 {
            let pin = app.buttons["river.pin.river-amazon"]
            if pin.waitForExistence(timeout: 1) && pin.isHittable {
                pin.tap()
                XCTAssertTrue(element("mapTap.feedback").waitForExistence(timeout: 3))
                XCTAssertTrue(app.buttons["next"].isEnabled)
                capture("Amazonka · playable main channel")
                return
            }
            let cluster = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND identifier CONTAINS %@ AND identifier CONTAINS %@", "river.pin.", "river-amazon", ",")).firstMatch
            XCTAssertTrue(cluster.waitForExistence(timeout: 3))
            let oldID = cluster.identifier
            cluster.tap()
            let previousCluster = app.buttons.matching(NSPredicate(format: "identifier == %@", oldID)).firstMatch
            let changed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: previousCluster)
            XCTAssertEqual(XCTWaiter.wait(for: [changed], timeout: 3), .completed)
        }
        XCTFail("Amazonka pin did not separate from its cluster")
    }

    func testRiversDifficultyMenuAndImmediatePinFeedback() {
        app.launchArguments = ["--ui-testing"]
        app.launch()
        tapMenuChoice("mode.rivers")
        let difficulty = element("river.difficulty")
        XCTAssertTrue(difficulty.waitForExistence(timeout: 5))
        difficulty.tap()
        app.buttons["river.difficulty.easy"].tap()
        XCTAssertTrue(difficulty.value as? String == "Lehké")
        tapMenuChoice("mode.capitals")
        XCTAssertFalse(element("river.difficulty").exists)
        tapMenuChoice("mode.rivers")
        XCTAssertEqual(element("river.difficulty").value as? String, "Lehké")

        app.terminate()
        app.launchArguments = ["--ui-testing", "--snapshot-game", "--snapshot-rivers", "--snapshot-region", "europe"]
        app.launch()
        let target = app.staticTexts["mapTap.target"]
        XCTAssertTrue(target.waitForExistence(timeout: 8))
        let map = element("river.map")
        XCTAssertTrue(map.exists)
        XCTAssertTrue(app.staticTexts["Klepněte na řeku na mapě."].exists)
        XCTAssertFalse(app.buttons["next"].isEnabled)
        map.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.05)).tap()
        XCTAssertFalse(app.buttons["next"].isEnabled)
        let clusters = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND identifier CONTAINS %@", "river.pin.", ","))
        XCTAssertGreaterThan(clusters.count, 0)
        clusters.firstMatch.tap()
        XCTAssertFalse(app.buttons["next"].isEnabled)
        let zoomChanged = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", "100 %"), object: app.staticTexts["country.zoomState"])
        XCTAssertEqual(XCTWaiter.wait(for: [zoomChanged], timeout: 3), .completed)
        let pins = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND NOT identifier CONTAINS %@", "river.pin.", ","))
        XCTAssertTrue(pins.firstMatch.waitForExistence(timeout: 5))
        pins.firstMatch.doubleTap()
        XCTAssertFalse(app.buttons["next"].isEnabled)
        map.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.05, thenDragTo: map.coordinate(withNormalizedOffset: CGVector(dx: 0.55, dy: 0.5)))
        XCTAssertFalse(app.buttons["next"].isEnabled)
        map.pinch(withScale: 1.2, velocity: 1)
        XCTAssertFalse(app.buttons["next"].isEnabled)
        XCTAssertTrue(pins.firstMatch.waitForExistence(timeout: 5))
        pins.firstMatch.tap()
        let submitted = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: app.buttons["next"])
        XCTAssertEqual(XCTWaiter.wait(for: [submitted], timeout: 3), .completed)
        XCTAssertTrue(app.descendants(matching: .any)["mapTap.feedback"].exists)
        capture("Rivers · immediate pin feedback")
    }

    func testRiverLargeTextAndResultsXP() {
        app.launchArguments = ["--ui-testing", "--snapshot-results", "--snapshot-rivers", "--snapshot-region", "europe"]
        app.launch()
        XCTAssertTrue(element("resultsScreen").waitForExistence(timeout: 8))
        let xp = app.staticTexts["results.earnedXP"]
        for _ in 0..<4 where !xp.isHittable { app.swipeUp() }
        XCTAssertEqual(xp.label, "+142 XP")
        capture("Rivers · saved XP results")
        app.terminate()
        app.launchArguments = ["--ui-testing", "--snapshot-game", "--snapshot-rivers", "--snapshot-region", "europe",
                               "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        XCTAssertTrue(app.staticTexts["mapTap.target"].waitForExistence(timeout: 8))
        XCTAssertTrue(element("river.map").exists)
        XCTAssertFalse(app.buttons["next"].isEnabled)
        capture("Rivers · accessibility text size")
    }

    func testRiverScreenshotsAllRegions() {
        if UIDevice.current.userInterfaceIdiom == .pad { XCUIDevice.shared.orientation = .landscapeLeft }
        for region in Continent.playable {
            app.launchArguments = ["--ui-testing", "--snapshot-game", "--snapshot-rivers", "--snapshot-region", region.rawValue, "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryL"]
            app.launch()
            XCTAssertTrue(app.staticTexts["mapTap.target"].waitForExistence(timeout: 8))
            XCTAssertTrue(element("river.map").exists)
            if UIDevice.current.userInterfaceIdiom == .pad {
                XCTAssertLessThan(element("river.map").frame.midX, app.staticTexts["mapTap.target"].frame.midX)
            }
            capture("Rivers · \(region.rawValue) · overview")
            for _ in 0..<3 { app.buttons["country.zoomIn"].tap() }
            capture("Rivers · \(region.rawValue) · zoomed")
        }
    }

    func testMapTapSeaResultsShowEarnedXP() {
        app.launchArguments = ["--ui-testing", "--snapshot-results", "--snapshot-seas", "--snapshot-region", "europe"]
        app.launch()
        let results = app.descendants(matching: .any)["resultsScreen"].firstMatch
        XCTAssertTrue(results.waitForExistence(timeout: 8))
        let xp = app.staticTexts["results.earnedXP"]
        for _ in 0..<4 where !xp.isHittable { app.swipeUp() }
        XCTAssertTrue(xp.exists)
        XCTAssertEqual(xp.label, "+142 XP")
        capture("Seas map tap · earned XP")
    }

    func testMapTapSeaIgnoresLandAndShowsWrongWaterAnswer() throws {
        guard UIDevice.current.userInterfaceIdiom == .phone else { throw XCTSkip("iPhone map coordinates") }
        XCUIDevice.shared.orientation = .portrait
        struct Reference: Decodable { let originals: [Sea]; let additions: [Sea] }
        let fixture = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "reference-seas", withExtension: "json"))
        let reference = try JSONDecoder().decode(Reference.self, from: Data(contentsOf: fixture))
        var matchingSeed: UInt64?
        for value in 0..<2000 {
            var engine = try QuizEngine(countries: [], seas: reference.originals + reference.additions,
                settings: GameSettings(continent: .europe, mode: .seas, questionCount: 10), seed: UInt64(value))
            if try engine.nextQuestion().correctID == "sea-alboran-sea" { matchingSeed = UInt64(value); break }
        }
        let seed = try XCTUnwrap(matchingSeed)
        app.launchArguments = ["--ui-testing", "--snapshot-game", "--snapshot-seas", "--snapshot-region", "europe", "--snapshot-10", "--quiz-seed", String(seed)]
        app.launch()

        let target = app.staticTexts["mapTap.target"]
        XCTAssertTrue(target.waitForExistence(timeout: 8))
        XCTAssertEqual(target.label, "Alboránské moře")
        let map = tapMapElement()
        map.coordinate(withNormalizedOffset: CGVector(dx: 0.39, dy: 0.545)).tap() // France
        XCTAssertFalse(app.buttons["next"].isEnabled)
        map.coordinate(withNormalizedOffset: CGVector(dx: 0.51, dy: 0.49)).tap() // Baltic Sea
        XCTAssertTrue(app.buttons["next"].isEnabled)
        XCTAssertTrue(app.staticTexts["score"].label.contains("0"))
        XCTAssertEqual(element("mapTap.feedback").label, "Nesprávně. Vybráno: Baltské moře")
        capture("Seas map tap · wrong")
        app.buttons["next"].tap()
        XCTAssertFalse(app.buttons["next"].isEnabled)
        XCTAssertNotEqual(target.label, "Alboránské moře")
    }

    func testMapTapCompletedHighlightsCanBeTurnedOffFromTheMenu() throws {
        guard UIDevice.current.userInterfaceIdiom == .phone else { throw XCTSkip("iPhone map coordinates") }
        app.launchArguments = ["--ui-testing"]
        app.launch()
        tapMenuChoice("mode.country")
        tapMenuChoice("continent.europe")
        tapMenuChoice("count.all")

        let toggle = app.switches["settings.keepCompletedMapAreasHighlighted"]
        for _ in 0..<6 {
            let visible = app.windows.firstMatch.frame.insetBy(dx: 0, dy: 16)
            if toggle.isHittable && visible.contains(toggle.frame) { break }
            app.swipeUp()
        }
        XCTAssertTrue(toggle.isHittable)
        XCTAssertEqual(toggle.value as? String, "1")
        toggle.tap()
        if toggle.value as? String == "1" {
            toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.91, dy: 0.5)).tap()
        }
        XCTAssertEqual(toggle.value as? String, "0")
        tapMenuChoice("start")
        XCTAssertEqual(app.staticTexts["mapTap.target"].label, "Spojené království")
        let map = tapMapElement()
        let britain = try countryCoordinate(on: map, longitude: -1.8, latitude: 52.9)
        britain.tap()
        XCTAssertTrue(app.buttons["next"].isEnabled)
        XCTAssertTrue(app.staticTexts["Správně! Spojené království"].exists)
        capture("Completed highlights off · correct feedback")
        app.buttons["next"].tap()
        XCTAssertFalse(app.buttons["next"].isEnabled)
        XCTAssertFalse(app.staticTexts["Správně! Spojené království"].exists)
        XCTAssertTrue(app.staticTexts["progress"].label.contains("1 z 45"))
        capture("Completed highlights off · next question")
        britain.tap()
        XCTAssertFalse(app.buttons["next"].isEnabled)
    }

    func testMapTapRevealCanBeTurnedOffFromTheMenu() throws {
        guard UIDevice.current.userInterfaceIdiom == .phone else { throw XCTSkip("iPhone map coordinates") }
        app.launchArguments = ["--ui-testing"]
        app.launch()
        tapMenuChoice("mode.country")
        tapMenuChoice("continent.europe")
        tapMenuChoice("count.10")

        let toggle = app.switches["settings.showMapAnswerAfterMiss"]
        for _ in 0..<6 {
            let visible = app.windows.firstMatch.frame.insetBy(dx: 0, dy: 16)
            if toggle.isHittable && visible.contains(toggle.frame) { break }
            app.swipeUp()
        }
        XCTAssertTrue(toggle.isHittable)
        XCTAssertEqual(toggle.value as? String, "1")
        toggle.tap()
        if toggle.value as? String == "1" {
            toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.91, dy: 0.5)).tap()
        }
        XCTAssertEqual(toggle.value as? String, "0")
        capture("Map answer reveal turned off")
        tapMenuChoice("start")
        XCTAssertEqual(app.staticTexts["mapTap.target"].label, "Spojené království")
        let map = tapMapElement()
        try countryCoordinate(on: map, longitude: 2.4, latitude: 46.6).tap()
        XCTAssertTrue(app.buttons["next"].isEnabled)
        XCTAssertEqual(element("mapTap.feedback").label, "Nesprávně. Vybráno: Francie")
    }

    func testMapTapIPadKeepsMapLeftInLandscape() throws {
        guard UIDevice.current.userInterfaceIdiom == .pad else { throw XCTSkip("iPad layout") }
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        app.launchArguments = ["--ui-testing", "--snapshot-game", "--snapshot-country", "--snapshot-region", "europe", "--snapshot-all"]
        app.launch()
        let target = app.staticTexts["mapTap.target"]
        XCTAssertTrue(target.waitForExistence(timeout: 8))
        let map = tapMapElement()
        XCTAssertLessThan(map.frame.maxX, target.frame.minX)
        XCTAssertGreaterThan(map.frame.height, 250)
        XCTAssertTrue(app.staticTexts["progress"].label.contains("0"))
        capture("Country map tap · iPad landscape")
    }

    private func countryCoordinate(on map: XCUIElement, longitude: Double, latitude: Double) throws -> XCUICoordinate {
        let projection = MapProjection(window: Continent.europe.mapWindow)
        let point = try projection.project(MapCoordinate(longitude: longitude, latitude: latitude))
        let size = map.frame.size
        let local = MapViewport(bounds: projection.defaultBounds, size: size).screenPoint(point)
        return map.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: local.x, dy: local.y))
    }

    /// The first tap after a cold launch can take a moment to reach the accessibility tree.
    private func assertNextBecomesEnabled(_ message: String) {
        let enabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: app.buttons["next"])
        XCTAssertEqual(XCTWaiter.wait(for: [enabled], timeout: 5), .completed, message)
    }

    private func tapMapElement() -> XCUIElement {
        let map = app.descendants(matching: .any).matching(identifier: "mapTap.map").firstMatch
        XCTAssertTrue(map.waitForExistence(timeout: 5))
        return map
    }
}
