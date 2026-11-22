import CoreGraphics
import XCTest
#if SWIFT_PACKAGE
@testable import GeographyQuizCore
#else
@testable import GeographyQuiz
#endif

final class RiverTests: XCTestCase {
    func testOldPreferencesAndDifficultyRoundTrip() throws {
        let old = Data(#"{"mode":"seas","questionCount":20,"showCountryName":false}"#.utf8)
        var settings = try JSONDecoder().decode(GameSettings.self, from: old)
        XCTAssertEqual(settings.riverDifficulty, .all)
        settings.riverDifficulty = .hard
        XCTAssertEqual(try JSONDecoder().decode(GameSettings.self, from: JSONEncoder().encode(settings)), settings)
        let countries = try CountryRepository.load()
        let seas = try SeaMapRepository.loadCatalog()
        var a = try QuizEngine(countries: countries, seas: seas, settings: settings, seed: 9)
        settings.riverDifficulty = .all
        var b = try QuizEngine(countries: countries, seas: seas, settings: settings, seed: 9)
        XCTAssertEqual(try a.nextQuestion(), try b.nextQuestion())
    }

    func testLegacySessionConfigurationStillDecodes() throws {
        let old = Data(#"{"mode":"seas","selectedRegion":"europe","length":10,"questionLimit":10,"showsCountryName":null,"style":"standard","timingPolicy":"activeAnswers","rulesVersion":1,"datasetID":"map-focus-countries-seas-v1","xpPolicyVersion":1,"referenceVersion":1}"#.utf8)
        let configuration = try JSONDecoder().decode(RunConfiguration.self, from: old)
        XCTAssertNil(configuration.riverDifficulty)
        XCTAssertEqual(configuration.datasetID, "map-focus-countries-seas-v1")
        XCTAssertEqual(configuration.referenceVersion, 1)
        XCTAssertEqual(TimingReferences.initial.milliseconds(mode: .seas, region: .europe), 16000)
        XCTAssertNil(TimingReferences.initial.milliseconds(mode: .rivers, region: .europe))
    }

    func testCatalogCountsAndEveryEligiblePinMatchesItsQuestion() throws {
        let rivers = try RiverRepository.loadCatalog()
        struct Reference: Decodable { let id: String; let continent: Continent; let tier: RiverTier }
        #if SWIFT_PACKAGE
        let bundle = Bundle.module
        #else
        let bundle = Bundle(for: Self.self)
        #endif
        let url = try XCTUnwrap(bundle.url(forResource: "reference-rivers", withExtension: "json"))
        let reference = try JSONDecoder().decode([Reference].self, from: Data(contentsOf: url))
        XCTAssertEqual(reference.count, 380)
        XCTAssertEqual(Set(reference.map(\.id)).count, 380)
        for river in rivers {
            let expected = try XCTUnwrap(reference.first { $0.id == river.id })
            XCTAssertEqual(expected.continent, river.continent)
            XCTAssertEqual(expected.tier, river.tier)
        }
        let countries = try CountryRepository.load()
        let repository = try RiverRepository.load(countries: countries)
        // Partial release inventory; the separate full-content validator still requires 380.
        let counts: [Continent: [Int]] = [.europe: [20,16,14], .asia: [25,12,12], .africa: [15,15,7],
            .northAmerica: [20,10,16], .southAmerica: [15,14,6], .oceania: [10,6,8]]
        XCTAssertEqual(rivers.count, 241)
        XCTAssertEqual(Set(rivers.filter { $0.tier == .easy }.map(\.id)),
                       Set(reference.filter { $0.tier == .easy }.map(\.id)))
        let amazon = try XCTUnwrap(rivers.first { $0.id == "river-amazon" })
        XCTAssertEqual(amazon.nameCs, "Amazonka")
        XCTAssertEqual(amazon.continent, .southAmerica)
        XCTAssertEqual(amazon.tier, .easy)
        XCTAssertGreaterThan(amazon.mainstemLengthMeters, 3_000_000)
        for region in Continent.playable {
            for (index,tier) in RiverTier.allCases.enumerated() {
                XCTAssertEqual(rivers.filter { $0.continent == region && $0.tier == tier }.count, counts[region]![index])
            }
            for difficulty in RiverDifficulty.allCases {
                let settings = GameSettings(continent: region, mode: .rivers, questionCount: -1, riverDifficulty: difficulty)
                let eligible = rivers.filter { $0.continent == region && difficulty.includes($0) }
                var session = try QuizSession(countries: countries, rivers: rivers, settings: settings, seed: 42)
                XCTAssertEqual(session.questionLimit, eligible.count)
                XCTAssertEqual(session.mapInteraction, .tapMap)
                let map = try repository.region(for: region)
                var visited = Set<String>()
                for _ in eligible {
                    let question = try XCTUnwrap(session.question)
                    let context = try RiverQuestionContext(question: question, map: map, difficulty: difficulty)
                    XCTAssertEqual(context.eligibleIDs, Set(eligible.map(\.id)))
                    XCTAssertTrue(visited.insert(question.correctID).inserted)
                    XCTAssertTrue(session.submit(question.correctID))
                    try session.advance()
                }
                XCTAssertTrue(session.isFinished)
            }
        }
    }

    func testWorldwideBalancedFiniteAllAndUnlimitedRepeatRules() throws {
        let countries = try CountryRepository.load(), rivers = try RiverRepository.loadCatalog()
        for count in [10,20,0,-1] {
            let settings = GameSettings(mode: .rivers, questionCount: count)
            var a = try QuizSession(countries: countries, rivers: rivers, settings: settings, seed: 17)
            var b = try QuizSession(countries: countries, rivers: rivers, settings: settings, seed: 17)
            var visited = Set<String>(), regions: [Continent:Int] = [:], previous: String?
            for _ in 0..<(count == 0 ? 180 : a.questionLimit) {
                let q = try XCTUnwrap(a.question)
                XCTAssertEqual(q,b.question)
                XCTAssertNotEqual(q.correctID,previous)
                if count != 0 { XCTAssertTrue(visited.insert(q.correctID).inserted) }
                regions[q.subject.continent,default:0] += 1
                previous=q.correctID
                XCTAssertTrue(a.submit(q.correctID));XCTAssertTrue(b.submit(q.correctID))
                try a.advance();try b.advance()
            }
            if count == 10 || count == 20 {
                XCTAssertEqual(regions.count,6)
                XCTAssertLessThanOrEqual(regions.values.max()! - regions.values.min()!,1)
            }
            if count == -1 { XCTAssertEqual(visited,Set(rivers.map(\.id))) }
        }
    }

    func testOpenLineClippingDatelineAndMalformedMultipart() throws {
        func line(_ json: String) throws -> RiverLineGeometry {
            try JSONDecoder().decode(RiverLineGeometry.self, from: Data(json.utf8))
        }
        let crossing = try line(#"{"type":"LineString","coordinates":[[179,10],[-179,10]]}"#)
        let path = try crossing.projected(in: Continent.oceania.mapWindow)
        XCTAssertFalse(path.isEmpty)
        var closed=false
        path.applyWithBlock { if $0.pointee.type == .closeSubpath { closed=true } }
        XCTAssertFalse(closed)
        let window=MapWindow(west:0,east:1,south:0,north:1,centerLongitude:0.5,centerLatitude:0.5)
        let edge=try line(#"{"type":"LineString","coordinates":[[-1,0.5],[2,0.5]]}"#).projected(in:window)
        XCTAssertFalse(edge.isEmpty)
        XCTAssertThrowsError(try line(#"{"type":"MultiLineString","coordinates":[[[0,0],[1,1]],[[2,2],[3,3]]]}"#))
        XCTAssertThrowsError(try line(#"{"type":"LineString","coordinates":[[0,0],[0,0]]}"#))
        XCTAssertThrowsError(try line(#"{"type":"Polygon","coordinates":[[[0,0],[1,1],[0,0]]]}"#))
    }

    func testClustersOnlyExposeIndividualIDsWhenSeparatedAndRespectControls() throws {
        let repository = try RiverRepository.load(countries: CountryRepository.load())
        for region in Continent.playable {
            let map = try repository.region(for:region)
            let ids=Set(map.rivers.map(\.id))
            let size=CGSize(width:390,height:500)
            let overview=MapViewport(bounds:map.land.bounds,size:size)
            let groups=map.groups(eligibleIDs:ids,viewport:overview)
            XCTAssertEqual(Set(groups.flatMap { $0.members.map(\.id) }),ids)
            XCTAssertTrue(groups.contains { $0.members.count>1 })
            for group in groups {
                if let hit=map.hit(at:group.point,groups:groups,size:size) { XCTAssertEqual(hit.id,group.id) }
            }
            XCTAssertNil(map.hit(at:CGPoint(x:380,y:20),groups:groups,size:size))
            XCTAssertNil(map.hit(at:CGPoint(x:380,y:490),groups:groups,size:size))
            XCTAssertNil(map.hit(at:CGPoint(x:-1,y:100),groups:groups,size:size))
            for river in map.rivers {
                let centered=MapViewport(bounds:map.land.bounds,size:size,zoom:96)
                let point=centered.screenPoint(river.pin)
                let zoomed=MapViewport(bounds:map.land.bounds,size:size,zoom:96,
                    offset:MapPoint(x:(size.width/2-point.x)/size.width,y:(size.height/2-point.y)/size.height))
                let expanded=map.groups(eligibleIDs:ids,viewport:zoomed)
                let individual = try XCTUnwrap(expanded.first { $0.members.count==1 && $0.members[0].id==river.id }, river.id)
                XCTAssertEqual(map.hit(at: individual.point, groups: expanded, size: size)?.members.first?.id, river.id)
            }
        }
    }

    @MainActor
    func testRiverMenuCountsSubmissionRetryXPAndDifficultyPersistence() throws {
        let defaults=UserDefaults.standard,previous=defaults.object(forKey:"gameSettings")
        defer { defaults.set(previous,forKey:"gameSettings") }
        let store=MemoryProfileRepository(),model=AppViewModel(profileRepository:store,mapInteraction:.chooseName)
        model.selectMode(.rivers)
        model.selectContinent(.oceania)
        model.selectRiverDifficulty(.easy)
        XCTAssertTrue(model.canUseCount(10));XCTAssertFalse(model.canUseCount(20))
        XCTAssertTrue(model.canUseCount(-1));XCTAssertTrue(model.canUseCount(0))
        model.selectMode(.seas);model.selectMode(.rivers)
        XCTAssertEqual(model.settings.riverDifficulty,.easy)
        model.settings.questionCount = -1
        model.start()
        XCTAssertEqual(model.session?.mapInteraction,.tapMap)
        let limit=try XCTUnwrap(model.session?.questionLimit)
        for index in 0...limit {
            let question=try XCTUnwrap(model.session?.question)
            model.questionPresented(question.id)
            model.submitMapTap("river-invalid",questionID:question.id)
            model.submitMapTap(question.correctID,questionID:question.id+1)
            XCTAssertNil(model.session?.selectedID)
            let answer=index==0 ? try XCTUnwrap(question.options.first { $0.id != question.correctID }?.id) : question.correctID
            model.submitMapTap(answer,questionID:question.id)
            model.submitMapTap(answer,questionID:question.id)
            XCTAssertEqual(model.session?.answered,index+1)
            model.advance()
        }
        XCTAssertEqual(model.screen,.results)
        XCTAssertEqual(model.recordedRun?.status,.completed)
        XCTAssertEqual(model.recordedRun?.configuration.riverDifficulty,.easy)
        XCTAssertTrue(model.recordedRun?.attempts.allSatisfy { $0.mode == .rivers && $0.region == .oceania && $0.referenceMs == nil } == true)
        XCTAssertGreaterThan(try XCTUnwrap(store.load()).lifetimeXP,0)
        let reloaded=try ProgressionCoordinator(repository:store)
        XCTAssertEqual(reloaded.state.lifetimeXP,model.profileState?.lifetimeXP)
        XCTAssertEqual(reloaded.state.sessions.last?.configuration.riverDifficulty,.easy)
    }
}
