import CoreGraphics
import XCTest
#if SWIFT_PACKAGE
@testable import GeographyQuizCore
#else
@testable import GeographyQuiz
#endif

final class USStateTests: XCTestCase {
    func testCatalogAndOfflineMapContainExactlyFiftyStates() throws {
        let states = try USStateRepository.loadCatalog()
        XCTAssertEqual(states.count, 50)
        XCTAssertEqual(Set(states.map(\.usps)), USStateRepository.abbreviations)
        XCTAssertEqual(states.first { $0.usps == "AK" }?.nameCs, "Aljaška")
        XCTAssertEqual(states.first { $0.usps == "CA" }?.capital, "Sacramento")
        let map = try USStateRepository.load(states: states).map
        XCTAssertEqual(map.countryIDs, Set(states.map(\.id)))
        XCTAssertEqual(map.selectableShapes.count, 50)
        XCTAssertTrue(map.strictPolygonHits)
        for shape in map.shapes {
            XCTAssertGreaterThan(shape.area, 0, shape.id)
            XCTAssertGreaterThanOrEqual(shape.bounds.minX, map.bounds.minX)
            XCTAssertLessThanOrEqual(shape.bounds.maxY, map.bounds.maxY)
        }
        let alaska = try XCTUnwrap(map.shape(for: "US-AK"))
        let hawaii = try XCTUnwrap(map.shape(for: "US-HI"))
        XCTAssertLessThan(alaska.bounds.maxX, hawaii.bounds.minX)
        XCTAssertGreaterThan(alaska.bounds.minY, 0.1)
        XCTAssertGreaterThan(hawaii.bounds.minY, 0.1)
    }

    func testCatalogRejectsDuplicatesAndSettingsRestoreIgnoresStaleContinent() throws {
        let states = try USStateRepository.loadCatalog()
        var duplicated = states
        duplicated[0] = duplicated[1]
        XCTAssertThrowsError(try USStateRepository.decodeCatalog(JSONEncoder().encode(duplicated)))
        let name = "USStateSettings.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        GameSettings(continent: .asia, mode: .usStates, questionCount: -1).save(to: defaults)
        let settings = GameSettings.restore(from: defaults)
        XCTAssertNil(settings.continent)
        XCTAssertEqual(settings.mode, .usStates)
        XCTAssertEqual(settings.questionCount, -1)
    }

    func testFixedCountsIgnoreContinentAndNeverRepeat() throws {
        let states = try USStateRepository.loadCatalog()
        for count in [10, 20, 50] {
            for continent in Continent.allCases {
                var session = try QuizSession(countries: [], usStates: states,
                    settings: .init(continent: continent, mode: .usStates, questionCount: count == 50 ? -1 : count), seed: 12)
                XCTAssertNil(session.settings.continent)
                XCTAssertEqual(session.mapInteraction, .tapMap)
                XCTAssertEqual(session.questionLimit, count)
                var seen = Set<String>()
                while !session.isFinished {
                    let q = try XCTUnwrap(session.question)
                    XCTAssertTrue(seen.insert(q.correctID).inserted)
                    XCTAssertEqual(q.options.count, 50)
                    XCTAssertTrue(session.submit(q.correctID))
                    XCTAssertFalse(session.submit(q.correctID))
                    try session.advance()
                    if !session.isFinished { XCTAssertNil(session.mapFeedback?.temporary) }
                }
                XCTAssertEqual(session.answered, count)
                XCTAssertEqual(session.score, count)
                if count != 50 { XCTAssertTrue(session.completedMapIDs.isEmpty) }
            }
        }
    }

    func testAllModeRetriesMissesAndPreservesFirstAttemptAccuracy() throws {
        let states = try USStateRepository.loadCatalog()
        var session = try QuizSession(countries: [], usStates: states,
            settings: .init(mode: .usStates, questionCount: -1, showMapAnswerAfterMiss: false, keepCompletedMapAreasHighlighted: false), seed: 42)
        let first = try XCTUnwrap(session.question)
        XCTAssertTrue(session.submit(first.correctID))
        try session.advance()
        let missed = try XCTUnwrap(session.question)
        // A completed state remains selectable as a wrong answer and keeps its green fill.
        XCTAssertTrue(session.submit(first.correctID))
        XCTAssertEqual(session.mapFeedback?.completed, [first.correctID])
        XCTAssertEqual(session.mapFeedback?.temporary, .incorrect(selected: first.correctID, correct: missed.correctID))
        try session.advance()
        while !session.isFinished {
            let q = try XCTUnwrap(session.question)
            XCTAssertTrue(session.submit(q.correctID))
            try session.advance()
        }
        XCTAssertEqual(session.completedMapIDs.count, 50)
        XCTAssertEqual(session.answered, 51)
        XCTAssertEqual(session.result.incorrect, 1)
        XCTAssertEqual(session.firstAttemptAccuracy, 98)
        XCTAssertEqual(session.firstAttemptCorrect, 49)
    }

    func testUnlimitedDoesNotRepeatImmediatelyAndClearsFeedback() throws {
        let states = try USStateRepository.loadCatalog()
        var session = try QuizSession(countries: [], usStates: states, settings: .init(mode: .usStates, questionCount: 0), seed: 42)
        var previous: String?
        for _ in 0..<152 {
            let q = try XCTUnwrap(session.question)
            XCTAssertNotEqual(previous, q.correctID)
            XCTAssertTrue(session.submit(q.correctID))
            previous = q.correctID
            try session.advance()
            XCTAssertNil(session.mapFeedback?.temporary)
            XCTAssertTrue(session.mapFeedback?.completed.isEmpty == true)
        }
        XCTAssertFalse(session.isFinished)
        session.finish()
        XCTAssertTrue(session.isFinished)
        XCTAssertEqual(session.answered, 152)
    }

    func testSmallStatesAndInsetsHaveExactSelectableInteriorsAndFitAllLayouts() throws {
        let map = try USStateRepository.load(states: USStateRepository.loadCatalog()).map
        for code in ["RI", "DE", "CT", "NJ", "MA", "NH", "VT", "AK", "HI"] {
            let shape = try XCTUnwrap(map.shape(for: "US-" + code))
            let box = shape.largestBounds
            var interior: MapPoint?
            for x in 1..<30 {
                for y in 1..<30 {
                    let p = MapPoint(x: box.minX + box.width * Double(x)/30, y: box.minY + box.height * Double(y)/30)
                    if shape.contains(p) { interior = p; break }
                }
                if interior != nil { break }
            }
            let point = try XCTUnwrap(interior, code)
            for size in [CGSize(width: 350, height: 240), CGSize(width: 650, height: 800), CGSize(width: 700, height: 450)] {
                let viewport = MapViewport(bounds: map.bounds, size: size)
                XCTAssertEqual(map.hitID(at: viewport.screenPoint(point), viewport: viewport, isSea: false), shape.id)
                for shape in map.shapes {
                    let min = viewport.screenPoint(MapPoint(x: shape.bounds.minX, y: shape.bounds.minY))
                    let max = viewport.screenPoint(MapPoint(x: shape.bounds.maxX, y: shape.bounds.maxY))
                    XCTAssertGreaterThanOrEqual(min.x, 0); XCTAssertGreaterThanOrEqual(min.y, 0)
                    XCTAssertLessThanOrEqual(max.x, size.width); XCTAssertLessThanOrEqual(max.y, size.height)
                }
            }
        }
        let viewport = MapViewport(bounds: map.bounds, size: CGSize(width: 400, height: 400))
        XCTAssertNil(map.hitID(at: CGPoint(x: 1, y: 1), viewport: viewport, isSea: false))
    }

    @MainActor func testSingleTapSubmitsImmediatelyAndLocksUntilNextQuestion() throws {
        let model = AppViewModel(profileRepository: MemoryProfileRepository())
        model.selectContinent(.asia)
        model.selectMode(.usStates)
        model.settings.questionCount = 10
        XCTAssertEqual(model.poolCount, 50)
        XCTAssertNil(model.settings.continent)
        XCTAssertFalse(model.showsMapTapSettings)
        model.start()
        XCTAssertEqual(model.screen, .quiz)
        XCTAssertEqual(model.recordedRun?.configuration.regionTitle, "USA")
        XCTAssertEqual(model.recordedRun?.configuration.datasetID, "us-states-census2024-v1")
        let q = try XCTUnwrap(model.session?.question)
        XCTAssertFalse(model.canSubmitCountry)
        model.submitMapTap("invalid", questionID: q.id)
        model.submitMapTap(q.correctID, questionID: q.id + 1)
        XCTAssertEqual(model.session?.answered, 0)
        model.submitMapTap(q.correctID, questionID: q.id)
        XCTAssertEqual(model.session?.score, 1)
        XCTAssertEqual(model.session?.mapFeedback?.temporary, .correct(q.correctID))
        XCTAssertEqual(model.recordedRun?.firstAttemptAccuracy, 100)
        XCTAssertEqual(model.recordedRun?.incorrectAttempts, 0)
        let wrong = try XCTUnwrap(q.options.first { $0.id != q.correctID })
        model.submitMapTap(wrong.id, questionID: q.id)
        XCTAssertEqual(model.session?.answered, 1)
        XCTAssertEqual(model.session?.selectedID, q.correctID)
        model.advance()
        XCTAssertNil(model.session?.selectedID)
        XCTAssertNil(model.session?.mapFeedback?.temporary)
        let next = try XCTUnwrap(model.session?.question)
        let nextWrong = try XCTUnwrap(next.options.first { $0.id != next.correctID })
        model.submitMapTap(nextWrong.id, questionID: next.id)
        XCTAssertEqual(model.session?.mapFeedback?.temporary, .incorrect(selected: nextWrong.id, correct: next.correctID))
        XCTAssertEqual(model.recordedRun?.incorrectAttempts, 1)
    }
}
