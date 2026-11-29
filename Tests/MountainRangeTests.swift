import CoreGraphics
import XCTest
#if !SWIFT_PACKAGE
import SwiftUI
#endif
#if SWIFT_PACKAGE
@testable import GeographyQuizCore
#else
@testable import GeographyQuiz
#endif

final class MountainRangeTests: XCTestCase {
    func testCatalogMembershipsHierarchyAndDistinctWorldwidePool() throws {
        let ranges = try MountainRangeRepository.loadCatalog()
        XCTAssertEqual(ranges.count, 178)
        XCTAssertEqual(ranges.reduce(0) { $0 + $1.regions.count }, 180)
        XCTAssertEqual(Continent.allCases.map { r in ranges.filter { $0.regions.contains(r) }.count }, [40, 45, 20, 30, 25, 20])
        let caucasus = try XCTUnwrap(ranges.first { $0.sourceID == "12686" })
        XCTAssertEqual(Set(caucasus.regions), [.europe, .asia])
        let tatras = try XCTUnwrap(ranges.first { $0.sourceID == "12707" })
        XCTAssertEqual(tatras.parentID, "mountain-gmba-11201")
        XCTAssertTrue(tatras.conflicts(with: try XCTUnwrap(ranges.first { $0.id == tatras.parentID })))
        var engine = try QuizEngine(countries: [], mountainRanges: ranges, settings: .init(mode: .mountainRanges, questionCount: -1), seed: 42)
        var seen = Set<String>()
        for _ in 0..<178 { XCTAssertTrue(seen.insert(try engine.nextQuestion().correctID).inserted) }
        XCTAssertEqual(engine.questionLimit, 178)
        var broken = ranges
        broken[0] = broken[1]
        XCTAssertThrowsError(try MountainRangeRepository.decodeCatalog(JSONEncoder().encode(broken)))
    }

    func testAllSelectableLayersAreStableAntichainsWithAlternatives() throws {
        let ranges = try MountainRangeRepository.loadCatalog()
        for region in Continent.allCases {
            for layer in Set(ranges.filter { $0.regions.contains(region) }.map(\.layer)) {
                let visible = MountainRange.selectableLayer(catalog: ranges, region: region, layer: layer)
                XCTAssertGreaterThan(visible.count, 1)
                for first in visible {
                    for second in visible where first.id != second.id { XCTAssertFalse(first.conflicts(with: second)) }
                }
                for target in ranges where target.regions.contains(region) && target.layer == layer {
                    XCTAssertTrue(visible.contains { $0.id == target.id })
                }
            }
        }
    }

    func testDifficultyCountAvailabilityAndFiniteUniqueness() throws {
        let ranges = try MountainRangeRepository.loadCatalog()
        for region in Continent.allCases {
            for difficulty in RiverDifficulty.allCases {
                let eligible = ranges.filter { $0.matches(region: region, difficulty: difficulty) }
                for count in [10, 20] {
                    let settings = GameSettings(continent: region, mode: .mountainRanges, questionCount: count, mountainDifficulty: difficulty)
                    if count > eligible.count {
                        XCTAssertThrowsError(try QuizEngine(countries: [], mountainRanges: ranges, settings: settings, seed: 2))
                    } else {
                        var engine = try QuizEngine(countries: [], mountainRanges: ranges, settings: settings, seed: 2)
                        var seen = Set<String>()
                        for _ in 0..<count {
                            let q = try engine.nextQuestion()
                            XCTAssertTrue(seen.insert(q.correctID).inserted)
                            XCTAssertTrue(eligible.contains { $0.id == q.correctID })
                            XCTAssertGreaterThan(q.options.count, 1)
                            XCTAssertEqual(q.subject.continent, region)
                        }
                    }
                }
            }
        }
    }

    func testEveryBundledRangeIsReachableByExactHitTesting() throws {
        let ranges = try MountainRangeRepository.loadCatalog()
        let land = try CountryMapRepository.load(countries: CountryRepository.load())
        let repository = try MountainRangeRepository.load(ranges: ranges, land: land)
        try repository.validate()
        for range in ranges {
            for region in range.regions {
                let map = try repository.region(region, layer: range.layer)
                let target = try XCTUnwrap(map.shape(for: range.id))
                let b = target.largestBounds
                var reachable = false
                for x in 1..<45 {
                    for y in 1..<45 {
                        let point = MapPoint(x: b.minX + b.width * Double(x)/45, y: b.minY + b.height * Double(y)/45)
                        if map.hitID(at: point, isSea: false) == range.id { reachable = true; break }
                    }
                    if reachable { break }
                }
                XCTAssertTrue(reachable, "\(range.nameCs) / \(region)")
                let viewport = MapViewport(bounds: map.bounds, size: .init(width: 400, height: 500))
                XCTAssertTrue(map.strictPolygonHits)
                XCTAssertNil(map.hitID(at: CGPoint(x: -10, y: -10), viewport: viewport, isSea: false))
            }
        }
    }

    func testAllModeRetriesAcrossLayersAndKeepsFirstAttemptStatistics() throws {
        let ranges = try MountainRangeRepository.loadCatalog()
        var session = try QuizSession(countries: [], mountainRanges: ranges,
            settings: .init(continent: .europe, mode: .mountainRanges, questionCount: -1), seed: 12)
        let first = try XCTUnwrap(session.question)
        let wrong = try XCTUnwrap(first.options.first { $0.id != first.correctID })
        XCTAssertTrue(session.submit(wrong.id))
        XCTAssertFalse(session.submit(first.correctID))
        try session.advance()
        while !session.isFinished {
            let q = try XCTUnwrap(session.question)
            XCTAssertTrue(session.submit(q.correctID))
            try session.advance()
        }
        XCTAssertEqual(session.completedMapIDs.count, 40)
        XCTAssertEqual(session.answered, 41)
        XCTAssertEqual(session.result.incorrect, 1)
        XCTAssertEqual(session.firstAttemptCorrect, 39)
        XCTAssertEqual(session.firstAttemptAccuracy, 98)
    }

    func testUnlimitedAvoidsAdjacentRepeatsAndClearsFeedback() throws {
        let ranges = try MountainRangeRepository.loadCatalog()
        var session = try QuizSession(countries: [], mountainRanges: ranges,
            settings: .init(continent: .africa, mode: .mountainRanges, questionCount: 0), seed: 12)
        var previous: String?
        for _ in 0..<65 {
            let q = try XCTUnwrap(session.question)
            XCTAssertNotEqual(q.correctID, previous)
            previous = q.correctID
            XCTAssertTrue(session.submit(q.correctID))
            try session.advance()
            XCTAssertNil(session.mapFeedback?.temporary)
            XCTAssertTrue(session.completedMapIDs.isEmpty)
        }
        XCTAssertFalse(session.isFinished)
        session.finish()
        XCTAssertTrue(session.isFinished)
    }

    func testCompletedRangeCanBeTappedWrongAndRestoresCompletionAfterLayerSwitch() throws {
        let ranges = try MountainRangeRepository.loadCatalog()
        var session = try QuizSession(countries: [], mountainRanges: ranges,
            settings: .init(continent: .europe, mode: .mountainRanges, questionCount: -1), seed: 42)
        let first = try XCTUnwrap(session.question)
        XCTAssertTrue(session.submit(first.correctID))
        try session.advance()
        var tested = false
        for _ in 0..<39 {
            let q = try XCTUnwrap(session.question)
            if q.options.contains(where: { $0.id == first.correctID }) && q.correctID != first.correctID {
                XCTAssertTrue(session.submit(first.correctID))
                XCTAssertEqual(session.mapFeedback?.temporary, .incorrect(selected: first.correctID, correct: q.correctID))
                XCTAssertTrue(session.completedMapIDs.contains(first.correctID))
                try session.advance()
                XCTAssertNil(session.mapFeedback?.temporary)
                XCTAssertTrue(session.mapFeedback?.completed.contains(first.correctID) == true)
                tested = true
                break
            }
            XCTAssertTrue(session.submit(q.correctID))
            try session.advance()
        }
        XCTAssertTrue(tested)
    }

    @MainActor func testFinalAnswerWaitsForResultsButtonAndPersistsDifficulty() throws {
        let model = AppViewModel(profileRepository: MemoryProfileRepository())
        model.selectMode(.mountainRanges)
        model.selectContinent(.europe)
        model.selectMountainDifficulty(.easy)
        model.settings.questionCount = 10
        model.start()
        for sequence in 1...10 {
            let q = try XCTUnwrap(model.session?.question)
            model.submitMapTap(q.correctID, questionID: q.id)
            XCTAssertEqual(model.screen, .quiz)
            XCTAssertEqual(model.session?.question?.id, q.id)
            XCTAssertEqual(model.session?.answered, sequence)
            XCTAssertNotNil(model.session?.selectedID)
            if sequence == 10 { XCTAssertTrue(model.session?.isLastQuestion == true) }
            model.advance()
        }
        XCTAssertEqual(model.screen, .results)
        XCTAssertEqual(model.session?.score, 10)
        XCTAssertEqual(model.recordedRun?.status, .completed)
        XCTAssertEqual(model.recordedRun?.attempts.count, 10)
        XCTAssertEqual(model.recordedRun?.configuration.mountainDifficulty, .easy)
        XCTAssertEqual(model.recordedRun?.configuration.datasetID, "gmba-v2-standard-mountains-v1")
    }

    @MainActor func testBothAreaModulesEvaluateImmediatelyAndWaitForManualNext() async throws {
        for mode in [GameMode.mountainRanges, .usStates] {
            let model = AppViewModel(profileRepository: MemoryProfileRepository())
            model.selectMode(mode)
            model.selectContinent(.europe)
            model.selectMountainDifficulty(.all)
            model.settings.questionCount = 10
            model.start()
            XCTAssertNil(model.error)
            let first = try XCTUnwrap(model.session?.question)
            model.submitMapTap("invalid", questionID: first.id)
            XCTAssertEqual(model.session?.answered, 0)
            model.submitMapTap(first.correctID, questionID: first.id)
            let wrong = try XCTUnwrap(first.options.first { $0.id != first.correctID })
            model.submitMapTap(wrong.id, questionID: first.id)
            XCTAssertEqual(model.session?.answered, 1)
            XCTAssertEqual(model.session?.mapFeedback?.temporary, .correct(first.correctID))
            XCTAssertEqual(model.recordedRun?.attempts.count, 1)
            // Longer than either former automatic transition interval.
            try await Task.sleep(for: .milliseconds(1700))
            XCTAssertEqual(model.session?.question?.id, first.id)
            XCTAssertEqual(model.session?.selectedID, first.correctID)
            model.advance()
            XCTAssertEqual(model.session?.question?.id, 2)
            XCTAssertNil(model.session?.selectedID)
            model.submitMapTap(first.correctID, questionID: first.id)
            XCTAssertEqual(model.session?.answered, 1)
            model.home()
            XCTAssertEqual(model.screen, .menu)
            XCTAssertNil(model.session)
        }
    }

    @MainActor func testStudyDoesNotCreateAttemptOrAwardXPAndDifficultyNormalizesCount() throws {
        let model = AppViewModel(profileRepository: MemoryProfileRepository())
        model.selectMode(.mountainRanges)
        model.selectContinent(.africa)
        model.settings.questionCount = 20
        model.selectMountainDifficulty(.easy)
        XCTAssertEqual(model.poolCount, 6)
        XCTAssertFalse(model.canUseCount(10))
        XCTAssertFalse(model.canUseCount(20))
        XCTAssertEqual(model.settings.questionCount, -1)
        model.openMountainStudy()
        XCTAssertEqual(model.screen, .mountainStudy)
        for region in Continent.allCases {
            for layer in Set(model.mountainRanges.filter { $0.regions.contains(region) }.map(\.layer)) {
                let context = try XCTUnwrap(model.mountainStudyContext(region: region, layer: layer))
                XCTAssertEqual(context.map.countryIDs, Set(MountainRange.selectableLayer(catalog: model.mountainRanges, region: region, layer: layer).map(\.id)))
            }
        }
        XCTAssertNil(model.session)
        XCTAssertNil(model.recordedRun)
    }

    @MainActor func testFeedbackSurvivesBackgroundUntilNextQuestion() throws {
        let model = AppViewModel(profileRepository: MemoryProfileRepository())
        model.selectMode(.mountainRanges)
        model.selectContinent(.europe)
        model.selectMountainDifficulty(.all)
        model.settings.questionCount = 10
        model.start()
        let q = try XCTUnwrap(model.session?.question)
        model.submitMapTap(q.correctID, questionID: q.id)
        model.sceneFocusChanged(active: false)
        model.sceneFocusChanged(active: true)
        XCTAssertEqual(model.session?.question?.id, q.id)
        XCTAssertEqual(model.session?.mapFeedback?.temporary, .correct(q.correctID))
        model.advance()
        XCTAssertEqual(model.session?.question?.id, 2)
        XCTAssertNil(model.session?.mapFeedback?.temporary)
        model.home()
    }

    #if !SWIFT_PACKAGE
    func testWavePatternKeepsScreenGeometryThroughZoomAndPan() {
        let size = CGSize(width: 800, height: 500)
        func points(_ path: Path) -> [CGPoint] {
            var result: [CGPoint] = []
            path.forEach { element in
                switch element {
                case .move(let p), .line(let p): result.append(p)
                case .curve(let p, let a, let b): result += [p, a, b]
                case .quadCurve(let p, let c): result += [p, c]
                case .closeSubpath: break
                }
            }
            return result
        }
        let expected = points(MountainWavePattern.screenPath(size: size))
        XCTAssertGreaterThan(expected.count, 100)
        for zoom in [1.0, 4.0, 96.0] {
            let viewport = MapViewport(bounds: .init(minX: -1, minY: -1, maxX: 1, maxY: 1), size: size, zoom: zoom, offset: .init(x: 0.2, y: -0.1))
            let transformed = MountainWavePattern.path(in: viewport).applying(.init(a: viewport.scale, b: 0, c: 0, d: viewport.scale, tx: viewport.origin.x, ty: viewport.origin.y))
            let actual = points(transformed)
            XCTAssertEqual(actual.count, expected.count)
            for (a, b) in zip(actual, expected) {
                XCTAssertEqual(a.x, b.x, accuracy: 0.01)
                XCTAssertEqual(a.y, b.y, accuracy: 0.01)
            }
        }
    }
    #endif
}
