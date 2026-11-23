import XCTest
import CoreGraphics
#if SWIFT_PACKAGE
@testable import GeographyQuizCore
#else
@testable import GeographyQuiz
#endif

final class CountryMapTests: XCTestCase {
    private func countries() throws -> [Country] { try CountryRepository.load() }
    private func repository() throws -> CountryMapRepository { try CountryMapRepository.load(countries: countries()) }

    func testCompleteMapCoverageAndCachedRegionalIdentity() throws {
        let all = try countries(); let repository = try repository()
        XCTAssertEqual(repository.featureCount, 242)
        for region in Continent.playable {
            let map = try repository.region(for: region)
            XCTAssertTrue(map === (try repository.region(for: region)))
            XCTAssertEqual(map.countryIDs, Set(all.filter { $0.continent == region }.map(\.id)))
            for id in map.countryIDs {
                let shape = try XCTUnwrap(map.shape(for: id))
                XCTAssertFalse(shape.path.isEmpty); XCTAssertGreaterThan(shape.area, 0)
                XCTAssertTrue(shape.bounds.isValid); XCTAssertTrue(map.detailBounds(for: id).isValid)
            }
        }
        for id in ["VA", "MC", "SM", "NR", "TV", "KI", "FJ", "XK", "TW"] {
            let country = try XCTUnwrap(all.first { $0.id == id })
            XCTAssertNotNil(try repository.region(for: country.continent).shape(for: id))
        }
        XCTAssertFalse(try repository.region(for: .northAmerica).countryIDs.contains("GL"))
    }
    func testBalancedFiniteGamesAndAtomicQuestionContext() throws {
        let all = try countries(); let maps = try repository()
        for length in [10, 20] {
            var session = try QuizSession(countries: all, settings: GameSettings(mode: .country, questionCount: length), seed: 42)
            var counts: [Continent: Int] = [:]; var seen = Set<String>()
            for index in 0..<length {
                let q = try XCTUnwrap(session.question)
                let context = try CountryQuestionContext(question: q, map: maps.region(for: q.subject.continent))
                XCTAssertEqual(context.region, q.subject.continent)
                XCTAssertEqual(context.countryID, q.correctID)
                XCTAssertTrue(context.map.countryIDs.contains(context.countryID))
                XCTAssertTrue(seen.insert(q.subject.id).inserted)
                let expected = all.filter { $0.continent == context.region }
                XCTAssertEqual(Set(q.options.map(\.id)), Set(expected.map(\.id)))
                XCTAssertEqual(q.options.map(\.text), expected.sorted(by: Country.localizedOrder).map(\.nameCs))
                counts[context.region, default: 0] += 1
                XCTAssertTrue(session.submit(q.correctID)); XCTAssertFalse(session.submit(q.correctID))
                XCTAssertEqual(session.score, index+1)
                try session.advance()
            }
            XCTAssertEqual(counts.count, 6)
            XCTAssertLessThanOrEqual((counts.values.max() ?? 0) - (counts.values.min() ?? 0), 1)
            XCTAssertTrue(session.isFinished); XCTAssertEqual(session.result.answered, length)
        }
        var e = try QuizEngine(countries: all, settings: GameSettings(mode: .country, questionCount: 20), seed: 1)
        let q = try e.nextQuestion()
        let wrongRegion = try XCTUnwrap(Continent.allCases.first { $0 != q.subject.continent })
        XCTAssertThrowsError(try CountryQuestionContext(question: q, map: maps.region(for: wrongRegion)))
    }
    func testUnlimitedBalancedRoundsAndPerRegionCycles() throws {
        let all = try countries()
        var engine = try QuizEngine(countries: all, settings: GameSettings(mode: .country), seed: 19)
        var seen: [Continent: Set<String>] = [:]; var previousID: String?; var previousRegion: Continent?
        for _ in 0..<100 {
            var round = Set<Continent>()
            for _ in 0..<6 {
                let q = try engine.nextQuestion(); let region = q.subject.continent
                XCTAssertNotEqual(q.subject.id, previousID)
                XCTAssertNotEqual(region, previousRegion)
                XCTAssertTrue(round.insert(region).inserted)
                let count = all.filter { $0.continent == region }.count
                if seen[region, default: []].count == count { seen[region] = [] }
                XCTAssertTrue(seen[region, default: []].insert(q.subject.id).inserted)
                previousID = q.subject.id; previousRegion = region
            }
            XCTAssertEqual(round.count, 6)
        }
        var extraRegions = Set<Continent>(); var firstRegions = Set<Continent>()
        for seed in 1...20 {
            var e = try QuizEngine(countries: all, settings: GameSettings(mode: .country, questionCount: 20), seed: UInt64(seed))
            var counts: [Continent: Int] = [:]
            for index in 0..<20 { let q = try e.nextQuestion(); counts[q.subject.continent, default: 0] += 1; if index==0 { firstRegions.insert(q.subject.continent) } }
            extraRegions.formUnion(counts.filter { $0.value == 4 }.keys)
        }
        XCTAssertEqual(extraRegions.count, 6); XCTAssertGreaterThan(firstRegions.count, 3)
    }
    func testSingleRegionCountryGameUsesWholeSortedAnswerPool() throws {
        for region in Continent.playable {
            var s = try QuizSession(countries: countries(), settings: GameSettings(continent: region, mode: .country, questionCount: 10), seed: 24)
            var seen = Set<String>()
            for i in 0..<10 {
                let q = try XCTUnwrap(s.question)
                XCTAssertEqual(q.subject.continent, region); XCTAssertTrue(seen.insert(q.subject.id).inserted)
                XCTAssertEqual(q.options.count, countriesCount(region))
                let answer = i % 2 == 0 ? q.correctID : try XCTUnwrap(q.options.first { $0.id != q.correctID }).id
                XCTAssertTrue(s.submit(answer)); try s.advance()
            }
            XCTAssertEqual(s.result.correct, 5); XCTAssertEqual(s.result.incorrect, 5)
        }
    }
    private func countriesCount(_ region: Continent) -> Int { [Continent.europe:45,.asia:49,.africa:54,.northAmerica:23,.southAmerica:12,.oceania:14][region] ?? 0 }

    func testPolygonHolesDateLineAndProjection() throws {
        let json = #"{"type":"Polygon","coordinates":[[[170,-20],[-170,-20],[-170,0],[170,0],[170,-20]],[[175,-15],[-175,-15],[-175,-5],[175,-5],[175,-15]]]}"#
        let geometry = try JSONDecoder().decode(MapGeometry.self, from: Data(json.utf8))
        XCTAssertEqual(geometry.polygons.count, 1); XCTAssertEqual(geometry.polygons[0].count, 2)
        let projection = MapProjection(region: .oceania)
        let west = try projection.project(MapCoordinate(longitude: 179, latitude: -10))
        let east = try projection.project(MapCoordinate(longitude: -179, latitude: -10))
        XCTAssertLessThan(abs(west.x-east.x), 0.05)
        let shape = try XCTUnwrap(ProjectedMapShape(featureID: "test", geometry: geometry, window: Continent.oceania.mapWindow))
        let inHole = try projection.project(MapCoordinate(longitude: 180, latitude: -10))
        let inLand = try projection.project(MapCoordinate(longitude: 172, latitude: -10))
        XCTAssertFalse(shape.path.contains(CGPoint(x: inHole.x, y: inHole.y), using: .evenOdd))
        XCTAssertTrue(shape.path.contains(CGPoint(x: inLand.x, y: inLand.y), using: .evenOdd))
        XCTAssertLessThan(shape.bounds.width, 0.5)
        let multi = try JSONDecoder().decode(MapGeometry.self, from: Data(#"{"type":"MultiPolygon","coordinates":[[[[1,1],[2,1],[2,2],[1,1]]],[[[3,3],[4,3],[4,4],[3,3]]]]}"#.utf8))
        XCTAssertEqual(multi.polygons.count, 2)
        XCTAssertThrowsError(try JSONDecoder().decode(MapGeometry.self, from: Data(#"{"type":"Point","coordinates":[1,2]}"#.utf8)))
        XCTAssertThrowsError(try JSONDecoder().decode(MapGeometry.self, from: Data(#"{"type":"Polygon","coordinates":[[[0,0],[1,1]]]}"#.utf8)))
        XCTAssertThrowsError(try projection.project(MapCoordinate(longitude: .nan, latitude: 0)))
        XCTAssertThrowsError(try projection.project(MapCoordinate(longitude: 0, latitude: 100)))
    }
    func testMicrostateInsetsAndViewportClipping() throws {
        let repo = try repository(); let europe = try repo.region(for: .europe)
        XCTAssertTrue(europe.needsDetail(for: "VA")); XCTAssertTrue(europe.needsDetail(for: "MC"))
        XCTAssertTrue(try repo.region(for: .oceania).needsDetail(for: "TV"))
        XCTAssertTrue(try repo.region(for: .oceania).needsDetail(for: "KI"))
        XCTAssertFalse(europe.needsDetail(for: "FR"))
        XCTAssertLessThan(europe.detailBounds(for: "VA").width, europe.bounds.width / 100)
        for region in Continent.playable {
            let map = try repo.region(for: region)
            XCTAssertTrue(map.bounds.isValid)
            XCTAssertLessThan(map.bounds.width, 4)
            for shape in map.shapes { XCTAssertTrue(shape.bounds.isValid); XCTAssertTrue(shape.area.isFinite) }
        }
        let oceania = try repo.region(for: .oceania)
        XCTAssertLessThan(try XCTUnwrap(oceania.shape(for: "FJ")).bounds.width, 0.2)
        XCTAssertLessThan(try XCTUnwrap(oceania.shape(for: "KI")).bounds.width, 1.2)
    }
    func testCameraClampsAndResets() {
        var camera = MapCamera()
        camera.zoom(by: 100); XCTAssertEqual(camera.zoom, 16)
        camera.pan(by: MapPoint(x: 100, y: -100)); XCTAssertLessThanOrEqual(abs(camera.offset.x), 7.5)
        camera.zoom(by: 0.0001); XCTAssertEqual(camera.zoom, 1); XCTAssertEqual(camera.offset, .zero)
        camera.zoom(by: 3); camera.pan(by: MapPoint(x: 0.5, y: 0.5)); camera.reset()
        XCTAssertEqual(camera.zoom, 1); XCTAssertEqual(camera.offset, .zero)
        camera.zoom(by: .nan); camera.pan(by: MapPoint(x: .infinity, y: 0)); XCTAssertEqual(camera.offset, .zero)
    }
    func testMissingDuplicateAndInvalidMapDataFailExplicitly() throws {
        XCTAssertThrowsError(try CountryMapRepository(data: Data("{}".utf8), countries: countries()))
        XCTAssertThrowsError(try CountryMapRepository(data: Data(#"{"type":"FeatureCollection","features":[]}"#.utf8), countries: countries()))
        let data = try CountryMapRepository.bundledData()
        var json = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        var features = json["features"] as! [[String: Any]]
        let playableIndex = try XCTUnwrap(features.firstIndex { ($0["properties"] as? [String:Any])?["playable"] as? Bool == true })
        let required = features.remove(at: playableIndex)
        json["features"] = features
        XCTAssertThrowsError(try CountryMapRepository(data: JSONSerialization.data(withJSONObject: json), countries: countries()))
        features.append(required); features.append(required); json["features"] = features
        XCTAssertThrowsError(try CountryMapRepository(data: JSONSerialization.data(withJSONObject: json), countries: countries()))
    }
    @MainActor func testCountryWheelSelectionSubmissionAndAtomicAdvance() async throws {
        let original = GameSettings.restore(); defer { original.save() }
        let model = AppViewModel(profileRepository: MemoryProfileRepository(), mapInteraction: .chooseName); model.settings = GameSettings(mode: .country, questionCount: 20)
        model.start(); XCTAssertNil(model.error); XCTAssertEqual(model.screen, .quiz)
        var regions = Set<Continent>(); var previousContext: CountryQuestionContext?
        for i in 0..<20 {
            let context = try XCTUnwrap(model.countryQuestion)
            regions.insert(context.region)
            if let previousContext, previousContext.region == context.region { XCTAssertTrue(previousContext.map === context.map) }
            XCTAssertNil(model.countrySelection); XCTAssertFalse(model.canSubmitCountry)
            model.selectCountry("invalid"); XCTAssertNil(model.countrySelection)
            model.submitSelectedCountry(); XCTAssertEqual(model.session?.answered, i)
            model.selectCountry(context.countryID); XCTAssertTrue(model.canSubmitCountry)
            XCTAssertEqual(model.countryQuestion?.countryID, context.countryID)
            model.submitSelectedCountry(); model.submitSelectedCountry()
            XCTAssertEqual(model.session?.score, i+1); XCTAssertFalse(model.canSubmitCountry)
            model.selectCountry(context.question.options.first { $0.id != context.countryID }?.id)
            XCTAssertEqual(model.countrySelection, context.countryID)
            model.advance(); XCTAssertNil(model.countrySelection)
            previousContext = context
        }
        XCTAssertEqual(regions.count, 6); XCTAssertEqual(model.screen, .results)
        XCTAssertEqual(model.session?.result.correct, 20)
        model.playAgain(); XCTAssertNil(model.countrySelection); XCTAssertEqual(model.session?.score, 0)
        model.home(); XCTAssertNil(model.session); XCTAssertNil(model.countryQuestion)
    }
}

final class MapAnswerSearchTests: XCTestCase {
    func testSearchIgnoresCzechAccentsCaseAndExtraWhitespace() {
        let options = [
            AnswerOption(id: "black", text: "Černé moře"),
            AnswerOption(id: "red", text: "Rudé moře"),
            AnswerOption(id: "czechia", text: "Česko"),
        ]
        XCTAssertEqual(AnswerOption.matching("  MORE   cerne ", in: options).map(\.id), ["black"])
        XCTAssertEqual(AnswerOption.matching("CES", in: options).map(\.id), ["czechia"])
        XCTAssertEqual(AnswerOption.matching("moře", in: options).map(\.id), ["black", "red"])
        XCTAssertEqual(AnswerOption.matching(" \t ", in: options), options)
        XCTAssertTrue(AnswerOption.matching("nezname", in: options).isEmpty)
    }
}

final class SeaQuizTests: XCTestCase {
    func testNinetySeasAndEveryAdditionHasAMarineHitInEveryAssignedRegion() throws {
        struct Addition: Decodable { let id: String; let nameCs: String; let regions: [Continent]; let coordinate: [Double] }
        struct Reference: Decodable { let originals: [Sea]; let additions: [Addition] }
        #if SWIFT_PACKAGE
        let bundle = Bundle.module
        #else
        let bundle = Bundle(for: Self.self)
        #endif
        let url = try XCTUnwrap(bundle.url(forResource: "reference-seas", withExtension: "json"))
        let reference = try JSONDecoder().decode(Reference.self, from: Data(contentsOf: url))
        let repository = try SeaMapRepository.load()
        XCTAssertEqual(reference.originals.count, 65)
        XCTAssertEqual(reference.additions.count, 25)
        XCTAssertEqual(repository.seas.count, 90)
        XCTAssertEqual(Set(repository.seas.map(\.id)), Set(reference.originals.map(\.id) + reference.additions.map(\.id)))
        for original in reference.originals {
            XCTAssertEqual(repository.seas.first { $0.id == original.id }, original)
        }
        for addition in reference.additions {
            let actual = try XCTUnwrap(repository.seas.first { $0.id == addition.id })
            XCTAssertEqual(actual.nameCs, addition.nameCs)
            XCTAssertEqual(actual.regions, addition.regions)
            for region in addition.regions {
                let map = try repository.region(for: region)
                let projection = MapProjection(window: region.seaMapWindow)
                let point = try projection.project(.init(longitude: addition.coordinate[0], latitude: addition.coordinate[1]))
                for size in [CGSize(width: 346, height: 220), CGSize(width: 390, height: 500), CGSize(width: 1000, height: 550)] {
                    for zoom in [1.0, 4.0, 16.0] {
                        var camera = MapCamera()
                        camera.zoom(by: zoom)
                        let before = MapViewport(bounds: map.bounds, size: size, zoom: camera.zoom)
                        let target = before.screenPoint(point)
                        camera.pan(by: .init(x: (size.width / 2 - target.x) / size.width,
                                             y: (size.height / 2 - target.y) / size.height))
                        let view = MapViewport(bounds: map.bounds, size: size, zoom: camera.zoom, offset: camera.offset)
                        XCTAssertEqual(map.hitID(at: view.screenPoint(point), viewport: view, isSea: true), addition.id,
                                       "\(addition.id), \(region), \(size), zoom \(zoom)")
                    }
                }
            }
        }
        // Southern channel waters were outside the previous Africa sea-only crop.
        let africa = try repository.region(for: .africa)
        let south = try MapProjection(window: Continent.africa.seaMapWindow).project(.init(longitude: 38, latitude: -25))
        XCTAssertEqual(africa.hitID(at: south, isSea: true), "sea-mozambique-channel")
    }

    @MainActor
    func testAmericasShareASeaPoolAndKeepSeparateMaps() throws {
        let model = AppViewModel(profileRepository: MemoryProfileRepository(), mapInteraction: .chooseName)
        let previous = model.settings
        defer { model.settings = previous }
        let americas: Set<Continent> = [.northAmerica, .southAmerica]
        let catalog = try SeaMapRepository.loadCatalog()
        let expected = Set(catalog.filter { !americas.isDisjoint(with: $0.regions) }.map(\.id))
        XCTAssertEqual(expected.count, 18)

        model.settings = GameSettings(continent: .southAmerica, mode: .country, questionCount: -1)
        model.selectMode(.seas)
        XCTAssertEqual(model.settings.continent, .northAmerica)
        XCTAssertEqual(model.poolCount, expected.count)
        XCTAssertTrue(model.canUseCount(10))
        model.start()
        XCTAssertEqual(model.screen, .quiz)
        var seen = Set<String>()
        var seenRegions = Set<Continent>()
        while model.screen == .quiz {
            let context = try XCTUnwrap(model.countryQuestion)
            let target = try XCTUnwrap(catalog.first { $0.id == context.countryID })
            XCTAssertEqual(context.region, target.regions.first)
            seenRegions.insert(context.region)
            XCTAssertTrue(seen.insert(context.countryID).inserted)
            XCTAssertEqual(Set(context.question.options.map(\.id)), expected)
            XCTAssertNotNil(context.map.shape(for: context.countryID))
            model.selectCountry(context.countryID)
            model.submitSelectedCountry()
            model.advance()
        }
        XCTAssertEqual(seen, expected)
        XCTAssertEqual(seenRegions, americas)
        XCTAssertEqual(model.session?.result.correct, expected.count)

        model.home()
        model.selectMode(.country)
        XCTAssertNil(model.settings.continent)
        model.selectContinent(.southAmerica)
        XCTAssertEqual(model.settings.continent, .southAmerica)
    }

    func testSeasFromSourceAuditAppearOnTheirRegionalMaps() throws {
        let maps = try SeaMapRepository.load()
        let expected: [Continent: Set<String>] = [
            .europe: ["sea-alboran-sea"],
            .africa: ["sea-alboran-sea"],
            .asia: [
                "sea-bali-sea", "sea-bo-hai", "sea-bohol-sea", "sea-ceram-sea",
                "sea-east-siberian-sea", "sea-flores-sea", "sea-halmahera-sea", "sea-molucca-sea",
                "sea-samar-sea", "sea-savu-sea", "sea-sibuyan-sea", "sea-visayan-sea",
            ],
            .northAmerica: ["sea-lincoln-sea", "sea-salish-sea"],
            .southAmerica: ["sea-argentine-sea"],
        ]
        for (region, ids) in expected {
            let map = try maps.region(for: region)
            for id in ids {
                XCTAssertNotNil(map.shape(for: id), "\(id) should be playable in \(region)")
            }
        }
    }

    func testAdditionalEuropeanSeasHaveCzechNamesAndHighlights() throws {
        let maps = try SeaMapRepository.load()
        let europe = try maps.region(for: .europe)
        let expected = [
            "sea-celtic-sea": "Keltské moře",
            "sea-ligurian-sea": "Ligurské moře",
            "sea-sea-of-azov": "Azovské moře",
            "sea-sea-of-crete": "Krétské moře",
            "sea-sea-of-marmara": "Marmarské moře",
        ]
        for (id, name) in expected {
            let sea = try XCTUnwrap(maps.seas.first { $0.id == id }, id)
            XCTAssertEqual(sea.nameCs, name)
            XCTAssertEqual(sea.regions.first, .europe)
            XCTAssertNotNil(europe.shape(for: id), name)
        }
        XCTAssertNotNil(try maps.region(for: .asia).shape(for: "sea-sea-of-marmara"))
    }

    func testEverySeaHasAHighlightAndCompleteRegionalChoices() throws {
        let maps = try SeaMapRepository.load()
        for region in Continent.playable {
            let local = Set(maps.seas.filter { $0.regions.contains(region) }.map(\.id))
            XCTAssertGreaterThanOrEqual(local.count, 2)
            let map = try maps.region(for: region)
            XCTAssertEqual(map.countryIDs, local)
            if region == .southAmerica { continue } // Both Americas are covered by the North America selection.
            let expected = Set(maps.seas.filter { $0.mapRegion(for: region) != nil }.map(\.id))
            var session = try QuizSession(countries: [], seas: maps.seas,
                                          settings: GameSettings(continent: region, mode: .seas, questionCount: -1), seed: 42)
            var seen = Set<String>()
            while !session.isFinished {
                let question = try XCTUnwrap(session.question)
                let context = try CountryQuestionContext(question: question, map: maps.region(for: question.subject.continent))
                XCTAssertNotNil(context.map.shape(for: question.correctID))
                XCTAssertTrue(seen.insert(question.correctID).inserted)
                XCTAssertTrue(session.submit(question.correctID))
                try session.advance()
            }
            XCTAssertEqual(seen, expected)
            XCTAssertEqual(session.result.correct, expected.count)
        }
    }

    func testWorldwideSeaLengthsAndRepeatRules() throws {
        let seas = try SeaMapRepository.loadCatalog()
        for length in [10, 20, -1, 0] {
            var session = try QuizSession(countries: [], seas: seas,
                                          settings: GameSettings(mode: .seas, questionCount: length), seed: 17)
            let count = length > 0 ? length : seas.count
            var seen = Set<String>()
            var previous: String?
            for _ in 0..<count {
                let question = try XCTUnwrap(session.question)
                XCTAssertTrue(seen.insert(question.correctID).inserted)
                XCTAssertEqual(Set(question.options.map(\.id)),
                               Set(seas.filter { $0.mapRegion(for: question.subject.continent) != nil }.map(\.id)))
                previous = question.correctID
                XCTAssertTrue(session.submit(question.correctID))
                try session.advance()
            }
            XCTAssertEqual(session.isFinished, length != 0)
            if length == 0 { XCTAssertNotEqual(session.question?.correctID, previous) }
        }
    }

    @MainActor
    func testSwitchingToSmallSeaRegionNormalizesLengthAndCanPlayAgain() throws {
        let model = AppViewModel(profileRepository: MemoryProfileRepository(), mapInteraction: .chooseName)
        let previous = model.settings
        defer { model.settings = previous }
        model.settings = GameSettings(questionCount: 20)
        model.selectMode(.seas)
        model.selectContinent(.africa)
        XCTAssertFalse(model.canUseCount(10))
        XCTAssertEqual(model.settings.questionCount, GameSettings.allCountriesQuestionCount)
        XCTAssertEqual(GameSettings.questionCountTitle(-1, mode: .seas), "Všechna moře")
        model.start()
        XCTAssertEqual(model.screen, .quiz)
        let first = try XCTUnwrap(model.countryQuestion)
        XCTAssertEqual(first.region, .africa)
        model.selectCountry(first.question.correctID)
        model.submitSelectedCountry()
        XCTAssertEqual(model.session?.score, 1)
        model.playAgain()
        XCTAssertNil(model.countrySelection)
        XCTAssertEqual(model.session?.score, 0)
    }
}
