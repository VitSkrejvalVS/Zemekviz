import CoreGraphics
import XCTest
#if SWIFT_PACKAGE
@testable import GeographyQuizCore
#else
@testable import GeographyQuiz
#endif

final class MapTapTests: XCTestCase {
    func testCountryHitTestingUsesGeometryThroughZoomAndPan() throws {
        let countries = try CountryRepository.load()
        let map = try CountryMapRepository.load(countries: countries).region(for: .europe)
        let projection = MapProjection(window: Continent.europe.mapWindow)
        let portugal = try projection.project(.init(longitude: -8, latitude: 39.5))
        let ocean = try projection.project(.init(longitude: -16, latitude: 44))
        let vatican = try XCTUnwrap(map.shape(for: "VA")).largestBounds.center
        let plain = MapViewport(bounds: map.bounds, size: CGSize(width: 800, height: 520))
        XCTAssertEqual(map.hitID(at: plain.screenPoint(portugal), viewport: plain, isSea: false), "PT")
        XCTAssertNil(map.hitID(at: plain.screenPoint(ocean), viewport: plain, isSea: false))
        XCTAssertNil(map.hitID(at: CGPoint(x: -1, y: 100), viewport: plain, isSea: false))

        let zoomed = MapViewport(bounds: map.bounds, size: CGSize(width: 800, height: 520),
                                 zoom: 2, offset: MapPoint(x: 0.12, y: -0.09))
        XCTAssertEqual(map.hitID(at: zoomed.screenPoint(portugal), viewport: zoomed, isSea: false), "PT")
        XCTAssertEqual(map.hitID(at: plain.screenPoint(vatican), viewport: plain, isSea: false), "VA")
    }

    func testSeaLandMaskOverlapAndInternationalDateLine() throws {
        let repository = try SeaMapRepository.load()
        let europe = try repository.region(for: .europe)
        let projection = MapProjection(window: Continent.europe.seaMapWindow)
        let viewport = MapViewport(bounds: europe.bounds, size: CGSize(width: 900, height: 600))
        func hit(_ longitude: Double, _ latitude: Double) throws -> String? {
            let point = try projection.project(.init(longitude: longitude, latitude: latitude))
            return europe.hitID(at: viewport.screenPoint(point), viewport: viewport, isSea: true)
        }
        XCTAssertEqual(try hit(19, 57.3), "sea-baltic-sea")
        XCTAssertNil(try hit(2.35, 48.85))
        let insideAdriatic = try projection.project(.init(longitude: 16, latitude: 43))
        XCTAssertGreaterThan(europe.countryIDs.compactMap { europe.shape(for: $0) }.filter { $0.contains(insideAdriatic) }.count, 1)
        XCTAssertEqual(try hit(16, 43), "sea-adriatic-sea")

        let pacific = try repository.region(for: .northAmerica)
        let pacificView = MapViewport(bounds: pacific.bounds, size: CGSize(width: 900, height: 600))
        let pacificProjection = MapProjection(window: Continent.northAmerica.seaMapWindow)
        let west = try pacificProjection.project(.init(longitude: 179, latitude: 55))
        let east = try pacificProjection.project(.init(longitude: -179, latitude: 55))
        XCTAssertEqual(pacific.hitID(at: pacificView.screenPoint(west), viewport: pacificView, isSea: true), "sea-bering-sea")
        XCTAssertEqual(pacific.hitID(at: pacificView.screenPoint(east), viewport: pacificView, isSea: true), "sea-bering-sea")
    }

    func testFiniteAndUnlimitedFeedbackClearOnAdvance() throws {
        let countries = try CountryRepository.load()
        for length in [10, 20, 0] {
            var session = try QuizSession(countries: countries, settings: .init(continent: .europe, mode: .country, questionCount: length),
                                          seed: 42, mapInteraction: .tapMap)
            var targets: Set<String> = []
            let count = length == 0 ? 47 : length
            for index in 0..<count {
                let question = try XCTUnwrap(session.question)
                XCTAssertEqual(session.mapFeedback?.temporary, nil)
                if length > 0 { XCTAssertTrue(targets.insert(question.correctID).inserted) }
                let other = try XCTUnwrap(question.options.first { $0.id != question.correctID })
                XCTAssertTrue(session.submit(index.isMultiple(of: 2) ? other.id : question.correctID))
                XCTAssertFalse(session.submit(question.correctID))
                XCTAssertEqual(session.mapFeedback?.temporary, index.isMultiple(of: 2) ?
                               .incorrect(selected: other.id, correct: question.correctID) : .correct(question.correctID))
                XCTAssertEqual(session.completedMapIDs, [])
                try session.advance()
            }
            XCTAssertEqual(session.isFinished, length > 0)
        }
    }

    func testAllRetriesMissesAndFinishesAfterUniqueCompletion() throws {
        let countries = try CountryRepository.load()
        var session = try QuizSession(countries: countries, settings: .init(mode: .country, questionCount: -1),
                                      seed: 37, mapInteraction: .tapMap)
        let initial = try XCTUnwrap(session.question)
        let wrong = try XCTUnwrap(initial.options.first { $0.id != initial.correctID })
        XCTAssertTrue(session.submit(wrong.id))
        try session.advance()
        XCTAssertNotEqual(session.question?.correctID, initial.correctID)
        var regions: Set<Continent> = []
        for index in 1...session.questionLimit {
            let question = try XCTUnwrap(session.question)
            regions.insert(question.subject.continent)
            XCTAssertFalse(session.completedMapIDs.contains(question.correctID))
            if let previous = question.options.first(where: { session.completedMapIDs.contains($0.id) }) {
                XCTAssertFalse(session.submit(previous.id))
            }
            XCTAssertTrue(session.submit(question.correctID))
            XCTAssertEqual(session.mapFeedback?.completed.count, index)
            XCTAssertEqual(session.isLastQuestion, index == session.questionLimit)
            if index == session.questionLimit { XCTAssertEqual(question.correctID, initial.correctID) }
            try session.advance()
        }
        XCTAssertGreaterThan(regions.count, 1)
        XCTAssertTrue(session.isFinished)
        XCTAssertEqual(session.result.answered, session.questionLimit + 1)
        XCTAssertEqual(session.result.incorrect, 1)
        XCTAssertNotNil(session.result.elapsedTime)
    }

    func testMixedMapQuestionsKeepTheNamePicker() throws {
        let countries = try CountryRepository.load()
        let seas = try SeaMapRepository.loadCatalog()
        var session = try QuizSession(countries: countries, seas: seas, settings: .init(mode: .aroundWorld, questionCount: 20),
                                      seed: 42, mapInteraction: .tapMap)
        for _ in 0..<20 {
            XCTAssertEqual(session.mapInteraction, .chooseName)
            let question = try XCTUnwrap(session.question)
            XCTAssertTrue(session.submit(question.correctID))
            try session.advance()
        }
        XCTAssertTrue(session.isFinished)
    }
}
