import XCTest

final class USStateQuizUITests: XCTestCase {
    func testUSStateSingleTapFeedbackZoomAndNext() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "-AppleInterfaceStyle", "Dark"]
        XCUIDevice.shared.orientation = .portrait
        defer { XCUIDevice.shared.orientation = .portrait }
        app.launch()
        let mode = app.buttons["mode.usStates"]
        XCTAssertTrue(mode.waitForExistence(timeout: 10))
        mode.tap()
        XCTAssertFalse(app.buttons["region.picker"].exists)
        app.buttons["count.10"].tap()
        app.buttons["start"].tap()
        let next = app.buttons["next"]
        XCTAssertTrue(app.otherElements["mapTap.map"].waitForExistence(timeout: 10))
        XCTAssertFalse(next.exists)
        XCTAssertFalse(app.buttons["usStates.confirm"].exists)
        let map = app.otherElements["mapTap.map"]
        let feedback = app.descendants(matching: .any).matching(identifier: "mapTap.feedback").firstMatch
        XCTAssertTrue(map.exists)
        XCTAssertTrue(app.staticTexts["Najdi na mapě stát"].exists)
        // Background, pan and zoom must never submit an answer.
        map.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.01)).tap()
        map.swipeLeft()
        app.buttons["country.zoomIn"].tap()
        XCTAssertFalse(next.exists)
        XCTAssertFalse(feedback.exists)
        app.buttons["country.resetMap"].tap()
        // One mainland tap displays feedback immediately.
        map.coordinate(withNormalizedOffset: CGVector(dx: 0.55, dy: 0.42)).tap()
        XCTAssertTrue(feedback.waitForExistence(timeout: 5))
        XCTAssertTrue(next.isEnabled)
        let firstFeedback = feedback.label
        map.coordinate(withNormalizedOffset: CGVector(dx: 0.65, dy: 0.43)).tap()
        XCTAssertEqual(feedback.label, firstFeedback)
        next.tap()
        XCTAssertFalse(next.exists)
        XCTAssertFalse(feedback.exists)
        if app.windows.firstMatch.frame.width > 700 {
            let target = app.staticTexts["mapTap.target"].label
            XCUIDevice.shared.orientation = .landscapeLeft
            let landscape = NSPredicate { _, _ in
                map.frame.maxX <= app.staticTexts["mapTap.target"].frame.minX + 2 && app.windows.firstMatch.frame.width > app.windows.firstMatch.frame.height
            }
            expectation(for: landscape, evaluatedWith: nil)
            waitForExpectations(timeout: 10)
            XCTAssertEqual(app.staticTexts["mapTap.target"].label, target)
            XCTAssertFalse(next.exists)
        }
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "US States single tap feedback"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
