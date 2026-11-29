import XCTest
import CoreGraphics

final class MountainRangeUITests: XCTestCase {
    private func ranges() throws -> [MountainRange] {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "mountain-ranges", withExtension: "json"))
        return try JSONDecoder().decode([MountainRange].self, from: Data(contentsOf: url))
    }
    private func tap(_ id: String, region: Continent, on map: XCUIElement) throws {
        struct Feature: Decodable {
            struct Properties: Decodable { let id: String }
            let properties: Properties
            let geometry: MapGeometry
        }
        struct Collection: Decodable { let features: [Feature] }
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "mountain-maps", withExtension: "geojson"))
        let collection = try JSONDecoder().decode(Collection.self, from: Data(contentsOf: url))
        let geometry = try XCTUnwrap(collection.features.first { $0.properties.id == id }?.geometry)
        let shape = try XCTUnwrap(try ProjectedMapShape(featureID: id, geometry: geometry, window: region.mapWindow))
        let b = shape.largestBounds
        let viewport = MapViewport(bounds: MapProjection(region: region).defaultBounds, size: map.frame.size)
        // Use the deepest interior, not a subpixel sliver near a terrain boundary.
        var best: (point: CGPoint, clearance: Double)?
        for x in 1..<40 {
            for y in 1..<40 {
                let p = MapPoint(x: b.minX + b.width * Double(x)/40, y: b.minY + b.height * Double(y)/40)
                if shape.contains(p), MapProjection(region: region).windowPath.contains(p.cgPoint) {
                    let point = viewport.screenPoint(p)
                    if point.y < 62 && point.x > map.frame.width - 170 { continue }
                    let clearance = shape.squaredCoastDistance(to: p)
                    if clearance > (best?.clearance ?? -1) { best = (point, clearance) }
                }
            }
        }
        if let best {
            map.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: best.point.x, dy: best.point.y)).tap()
            return
        }
        XCTFail("No tappable interior for \(id)")
    }
    private func launch() -> XCUIApplication {
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing"]
        app.launch()
        let mode = app.buttons["mode.mountainRanges"]
        XCTAssertTrue(mode.waitForExistence(timeout: 10))
        mode.tap()
        return app
    }
    func testMountainModuleMenuDifficultyAndStudy() throws {
        let app = launch()
        XCTAssertTrue(app.buttons["mountains.difficulty"].exists)
        let study = app.buttons["mountains.study"]
        if !study.isHittable { app.swipeUp() }
        study.tap()
        XCTAssertTrue(app.otherElements["mountains.study.screen"].waitForExistence(timeout: 20))
        let map = app.otherElements["mapTap.map"]
        XCTAssertTrue(map.exists)
        XCTAssertFalse(app.buttons["next"].exists)
        XCTAssertTrue(app.buttons["mountains.study.layer"].exists)
        let catalog = try ranges()
        let first = try XCTUnwrap(MountainRange.selectableLayer(catalog: catalog, region: .europe, layer: 0).first)
        try tap(first.id, region: .europe, on: map)
        XCTAssertTrue(app.staticTexts["mountains.study.name"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["mountains.study.name"].label, first.nameCs)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "Mountain study card and waves"; attachment.lifetime = .keepAlways; add(attachment)
        app.buttons["mountains.study.home"].tap()
        XCTAssertTrue(app.buttons["mode.mountainRanges"].waitForExistence(timeout: 5))
    }
    func testSingleTapFeedbackWaitsForNextAndLandscapeWorks() throws {
        let app = launch()
        defer { XCUIDevice.shared.orientation = .portrait }
        app.buttons["region.picker"].tap()
        app.buttons["continent.europe"].tap()
        app.buttons["count.10"].tap()
        let start = app.buttons["start"]
        if !start.isHittable { app.swipeUp() }
        start.tap()
        let map = app.otherElements["mapTap.map"]
        XCTAssertTrue(map.waitForExistence(timeout: 20))
        XCTAssertFalse(app.buttons["next"].exists)
        XCTAssertFalse(app.buttons["usStates.confirm"].exists)
        XCTAssertTrue(app.staticTexts["Najdi na mapě pohoří"].exists)
        let catalog = try ranges()
        var engine = try QuizEngine(countries: [], mountainRanges: catalog,
                                   settings: .init(continent: .europe, mode: .mountainRanges, questionCount: 10), seed: 42)
        let first = try engine.nextQuestion(), second = try engine.nextQuestion()
        XCTAssertEqual(app.staticTexts["mapTap.target"].label, first.subject.nameCs)
        let wrong = try XCTUnwrap(first.options.first { $0.id != first.correctID })
        try tap(wrong.id, region: .europe, on: map)
        let feedback = app.descendants(matching: .any).matching(identifier: "mapTap.feedback").firstMatch
        XCTAssertTrue(feedback.exists)
        XCTAssertTrue(feedback.label.contains(first.subject.nameCs))
        let next = app.buttons["next"]
        XCTAssertTrue(next.waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["mapTap.target"].label, first.subject.nameCs)
        XCTAssertTrue(next.isEnabled)
        next.tap()
        let changed = NSPredicate { _, _ in app.staticTexts["mapTap.target"].label == second.subject.nameCs }
        expectation(for: changed, evaluatedWith: nil)
        waitForExpectations(timeout: 6)
        XCTAssertFalse(feedback.exists)
        XCTAssertFalse(next.exists)
        if app.windows.firstMatch.frame.width > 700 {
            XCUIDevice.shared.orientation = .landscapeLeft
            let landscape = NSPredicate { _, _ in app.windows.firstMatch.frame.width > app.windows.firstMatch.frame.height }
            expectation(for: landscape, evaluatedWith: nil); waitForExpectations(timeout: 10)
            XCTAssertTrue(app.buttons["home"].isHittable)
            XCTAssertTrue(app.buttons["country.zoomIn"].isHittable)
        }
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "Mountain quiz waves"; attachment.lifetime = .keepAlways; add(attachment)
    }
}
