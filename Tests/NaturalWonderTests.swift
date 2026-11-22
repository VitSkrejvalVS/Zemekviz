import CoreGraphics
#if canImport(UIKit)
import UIKit
#endif
import XCTest
#if SWIFT_PACKAGE
@testable import GeographyQuizCore
#else
@testable import GeographyQuiz
#endif

final class NaturalWonderTests: XCTestCase {
    func testCatalogRegionsQuestionsAndPinReachability() throws {
        let countries = try CountryRepository.load(), wonders = try NaturalWonderRepository.loadCatalog()
        XCTAssertEqual(wonders.count, 150)
        XCTAssertEqual(Set(wonders.map(\.id)).count, 150)
        let repository = try NaturalWonderRepository.load(countries: countries)
        try repository.validate(selection: nil)
        for region in Continent.playable {
            let map = try repository.region(for: region)
            XCTAssertEqual(map.wonders.count, 25)
            let ids = Set(map.pins.map(\.id)), size = CGSize(width: 346, height: 350)
            let overview = MapViewport(bounds: map.land.bounds, size: size)
            let groups = MapPinLayout.groups(pins: map.pins, eligibleIDs: ids, viewport: overview)
            XCTAssertEqual(Set(groups.flatMap { $0.members.map(\.id) }), ids, region.rawValue)
            XCTAssertNil(MapPinLayout.hit(at: CGPoint(x: 340, y: 20), groups: groups, size: size))
            for pin in map.pins {
                let initial = MapViewport(bounds: map.land.bounds, size: size, zoom: 96)
                let point = initial.screenPoint(pin.pin)
                let centered = MapViewport(bounds: map.land.bounds, size: size, zoom: 96,
                    offset: MapPoint(x: (size.width / 2 - point.x) / size.width, y: (size.height / 2 - point.y) / size.height))
                let expanded = MapPinLayout.groups(pins: map.pins, eligibleIDs: ids, viewport: centered)
                let single = try XCTUnwrap(expanded.first { $0.members.count == 1 && $0.members[0].id == pin.id }, pin.id)
                XCTAssertEqual(MapPinLayout.hit(at: single.point, groups: expanded, size: size)?.id, pin.id)
            }
            var session = try QuizSession(countries: countries, wonders: wonders,
                settings: GameSettings(continent: region, mode: .naturalWonders, questionCount: -1), seed: 42)
            var seen = Set<String>()
            for _ in 0..<25 {
                let question = try XCTUnwrap(session.question)
                let context = try NaturalWonderQuestionContext(question: question, map: map)
                XCTAssertEqual(context.eligibleIDs, ids)
                XCTAssertTrue(seen.insert(question.correctID).inserted)
                XCTAssertTrue(session.submit(question.correctID))
                try session.advance()
            }
            XCTAssertTrue(session.isFinished)
            XCTAssertEqual(session.completedMapIDs, ids)
        }
    }

    func testWorldBalanceFiniteUnlimitedAndTransientFeedback() throws {
        let countries = try CountryRepository.load(), wonders = try NaturalWonderRepository.loadCatalog()
        for count in [10, 20, -1, 0] {
            let settings = GameSettings(mode: .naturalWonders, questionCount: count)
            var session = try QuizSession(countries: countries, wonders: wonders, settings: settings, seed: 17)
            var twin = try QuizSession(countries: countries, wonders: wonders, settings: settings, seed: 17)
            var seen = Set<String>(), regions: [Continent: Int] = [:], previous: String?
            for _ in 0..<(count == 0 ? 180 : session.questionLimit) {
                let question = try XCTUnwrap(session.question)
                XCTAssertEqual(question, twin.question)
                XCTAssertNotEqual(question.correctID, previous)
                if count != 0 { XCTAssertTrue(seen.insert(question.correctID).inserted) }
                regions[question.subject.continent, default: 0] += 1
                previous = question.correctID
                XCTAssertEqual(session.mapInteraction, .tapMap)
                XCTAssertTrue(session.submit(question.correctID))
                XCTAssertFalse(session.submit(question.correctID))
                XCTAssertTrue(twin.submit(question.correctID))
                try session.advance(); try twin.advance()
                if !session.isFinished { XCTAssertNil(session.mapFeedback?.temporary) }
                if count != -1 { XCTAssertTrue(session.completedMapIDs.isEmpty) }
            }
            if count != 0 {
                XCTAssertTrue(session.isFinished)
                XCTAssertLessThanOrEqual((regions.values.max() ?? 0) - (regions.values.min() ?? 0), 1)
            } else { XCTAssertFalse(session.isFinished) }
            if count == -1 { XCTAssertEqual(seen.count, 150) }
        }
    }

    func testRejectsMalformedCoordinatesIDsAndUnlicensedPhoto() throws {
        let data = try JSONEncoder().encode(NaturalWonderRepository.loadCatalog())
        let original = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [[String: Any]])
        for mutation in 0..<4 {
            var rows = original
            switch mutation {
            case 0: rows[1]["id"] = rows[0]["id"]
            case 1: rows[0]["anchor"] = ["latitude": 91, "longitude": 10, "kind": "specific"]
            case 2: rows[0]["continent"] = "antarctica"
            default:
                var photo = try XCTUnwrap(rows[0]["photo"] as? [String: Any])
                photo["licenseUrl"] = "https://example.com/unknown"
                rows[0]["photo"] = photo
            }
            XCTAssertThrowsError(try NaturalWonderRepository.decode(JSONSerialization.data(withJSONObject: rows)))
        }
        XCTAssertEqual(try NaturalWonderRepository.decode(data).filter { $0.photo != nil }.count, 150)
        var withoutPhotos = original
        for index in withoutPhotos.indices { withoutPhotos[index]["photo"] = NSNull() }
        let missing = try NaturalWonderRepository.decode(JSONSerialization.data(withJSONObject: withoutPhotos))
        XCTAssertTrue(missing.allSatisfy { $0.photo == nil })
        var engine = try QuizEngine(countries: CountryRepository.load(), wonders: missing,
            settings: GameSettings(continent: .europe, mode: .naturalWonders, questionCount: 10), seed: 0)
        guard case .wonder(let wonder) = try engine.nextQuestion().subject else { return XCTFail("Wrong subject") }
        XCTAssertNil(wonder.photo)
    }

    @MainActor
    func testMenuAllRetryGuardedSubmissionAndDurableXP() throws {
        let defaults = UserDefaults.standard, previous = defaults.object(forKey: "gameSettings")
        defer { defaults.set(previous, forKey: "gameSettings") }
        let store = MemoryProfileRepository(), model = AppViewModel(profileRepository: store)
        model.selectMode(.naturalWonders); model.selectContinent(.oceania)
        XCTAssertTrue(model.canUseCount(10)); XCTAssertTrue(model.canUseCount(20))
        XCTAssertTrue(model.canUseCount(-1)); XCTAssertTrue(model.canUseCount(0))
        model.settings.questionCount = -1; model.start()
        XCTAssertEqual(model.session?.questionLimit, 25)
        for index in 0...25 {
            let question = try XCTUnwrap(model.session?.question)
            XCTAssertEqual(model.wonderQuestion?.eligibleIDs.count, 25)
            model.questionPresented(question.id)
            model.submitMapTap("unknown", questionID: question.id)
            model.submitMapTap(question.correctID, questionID: question.id + 1)
            XCTAssertNil(model.session?.selectedID)
            let answer = index == 0 ? try XCTUnwrap(question.options.first { $0.id != question.correctID }?.id) : question.correctID
            model.submitMapTap(answer, questionID: question.id)
            model.submitMapTap(answer, questionID: question.id)
            XCTAssertEqual(model.session?.answered, index + 1)
            if index == 0 {
                XCTAssertEqual(model.session?.mapFeedback?.temporary, .incorrect(selected: answer, correct: question.correctID))
                XCTAssertEqual(model.session?.completedMapIDs.count, 0)
            }
            model.advance()
        }
        XCTAssertEqual(model.screen, .results)
        XCTAssertEqual(model.recordedRun?.status, .completed)
        XCTAssertEqual(model.recordedRun?.attempts.count, 26)
        XCTAssertTrue(model.recordedRun?.attempts.allSatisfy { $0.mode == .naturalWonders && $0.referenceMs == nil } == true)
        XCTAssertGreaterThan(try XCTUnwrap(store.load()).lifetimeXP, 0)
        XCTAssertEqual(try ProgressionCoordinator(repository: store).state.lifetimeXP, model.profileState?.lifetimeXP)
    }

    func testOceaniaDateLineUsesSameProjectedPosition() throws {
        let wonders = try NaturalWonderRepository.loadCatalog().filter { $0.continent == .oceania }
        XCTAssertTrue(wonders.contains { $0.anchor.longitude < 0 })
        XCTAssertTrue(wonders.contains { $0.anchor.longitude > 0 })
        let projection = MapProjection(region: .oceania)
        for wonder in wonders where wonder.anchor.longitude < 0 {
            let a = try projection.project(.init(longitude: wonder.anchor.longitude, latitude: wonder.anchor.latitude))
            let b = try projection.project(.init(longitude: wonder.anchor.longitude + 360, latitude: wonder.anchor.latitude))
            XCTAssertEqual(a.x, b.x, accuracy: 0.000000001)
            XCTAssertEqual(a.y, b.y, accuracy: 0.000000001)
        }
    }

    #if canImport(UIKit)
    func testEveryWonderPhotoLoadsFromTheAppAssetCatalog() throws {
        for wonder in try NaturalWonderRepository.loadCatalog() {
            let photo = try XCTUnwrap(wonder.photo, wonder.id)
            XCTAssertNotNil(UIImage(named: photo.localAsset), wonder.id)
        }
    }
    #endif

    func testOptionalPhotoFixture() throws {
        var engine = try QuizEngine(countries: CountryRepository.load(), wonders: NaturalWonderRepository.loadCatalog(),
            settings: GameSettings(continent: .europe, mode: .naturalWonders, questionCount: 10), seed: 0)
        let question = try engine.nextQuestion()
        XCTAssertEqual(question.correctID, "europe-alps")
        guard case .wonder(let wonder) = question.subject else { return XCTFail("Wrong subject") }
        XCTAssertEqual(wonder.photo?.localAsset, "wonder-photo-europe-alps")
        XCTAssertNotEqual(try engine.nextQuestion().correctID, question.correctID)
    }
}
