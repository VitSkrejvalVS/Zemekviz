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

final class MapTapTests: XCTestCase {
#if !SWIFT_PACKAGE
    func testSeaStripeSpacingStaysConstantThroughZoomAndPan() {
        for size in [CGSize(width: 390, height: 500), CGSize(width: 1000, height: 600)] {
            for zoom in [1.0, 4.0, 96.0] {
                let viewport = MapViewport(bounds: MapBounds(minX: -1, minY: -1, maxX: 1, maxY: 1),
                                           size: size, zoom: zoom, offset: MapPoint(x: 0.2, y: -0.1))
                let stripes = CountryMapView.seaStripes(in: viewport).applying(
                    CGAffineTransform(a: viewport.scale, b: 0, c: 0, d: viewport.scale,
                                      tx: viewport.origin.x, ty: viewport.origin.y))
                var starts: [CGPoint] = []
                stripes.forEach { element in
                    if case .move(to: let point) = element { starts.append(point) }
                    if case .line(to: let point) = element {
                        XCTAssertEqual(point.y, size.height, accuracy: 0.001)
                        XCTAssertEqual(point.x - starts.last!.x, size.height, accuracy: 0.001)
                    }
                }
                XCTAssertGreaterThan(starts.count, 1)
                XCTAssertEqual(starts.first!.x, -size.height, accuracy: 0.001)
                XCTAssertGreaterThanOrEqual(starts.last!.x, size.width - 10.001)
                for (previous, next) in zip(starts, starts.dropFirst()) {
                    XCTAssertEqual(next.x - previous.x, 10, accuracy: 0.001)
                    XCTAssertEqual(next.y, 0, accuracy: 0.001)
                }
            }
        }
    }
#endif

    func testCompletedAreaHighlightPreferenceRestoresFromOlderSavedSettingsAndPersistsOff() throws {
        let name = "MapCompletedHighlightTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let old = #"{"mode":"seas","continent":"europe","questionCount":20,"showCountryName":false}"#
        defaults.set(Data(old.utf8), forKey: "gameSettings")
        var settings = GameSettings.restore(from: defaults)
        XCTAssertTrue(settings.keepCompletedMapAreasHighlighted)
        XCTAssertEqual(settings.mode, .seas)
        XCTAssertEqual(settings.continent, .europe)
        XCTAssertEqual(settings.questionCount, 20)
        XCTAssertFalse(settings.showCountryName)

        settings.keepCompletedMapAreasHighlighted = false
        settings.save(to: defaults)
        XCTAssertEqual(GameSettings.restore(from: defaults), settings)
    }

    func testSavedRevealPreferenceSurvivesTheNewCompletedAreaSetting() throws {
        let saved = #"{"mode":"country","questionCount":-1,"showCountryName":true,"showMapAnswerAfterMiss":false}"#
        var settings = try JSONDecoder().decode(GameSettings.self, from: Data(saved.utf8))
        XCTAssertFalse(settings.showMapAnswerAfterMiss)
        XCTAssertTrue(settings.keepCompletedMapAreasHighlighted)
        settings.keepCompletedMapAreasHighlighted = false
        settings.showMapAnswerAfterMiss = true
        let roundTrip = try JSONDecoder().decode(GameSettings.self, from: JSONEncoder().encode(settings))
        XCTAssertTrue(roundTrip.showMapAnswerAfterMiss)
        XCTAssertFalse(roundTrip.keepCompletedMapAreasHighlighted)
    }

    func testWrongAnswerRevealCanBeOffWhileCompletedAreasStayGreen() throws {
        let countries = try CountryRepository.load()
        var session = try QuizSession(countries: countries,
                                      settings: .init(continent: .europe, mode: .country, questionCount: -1,
                                                      showMapAnswerAfterMiss: false),
                                      seed: 42, mapInteraction: .tapMap)
        let first = try XCTUnwrap(session.question)
        XCTAssertTrue(session.submit(first.correctID))
        try session.advance()
        XCTAssertEqual(session.mapFeedback?.completed, [first.correctID])
        let next = try XCTUnwrap(session.question)
        let wrong = try XCTUnwrap(next.options.first { $0.id != next.correctID && $0.id != first.correctID })
        XCTAssertTrue(session.submit(wrong.id))
        XCTAssertEqual(session.mapFeedback?.temporary, .incorrect(selected: wrong.id, correct: nil))
        XCTAssertEqual(session.mapFeedback?.completed, [first.correctID])
    }

    func testTurningOffCompletedHighlightsPreservesCurrentFeedbackAndProgress() throws {
        let countries = try CountryRepository.load()
        let seas = try SeaMapRepository.loadCatalog()
        for mode in [GameMode.country, .seas] {
            var session = try QuizSession(countries: countries, seas: seas,
                                          settings: .init(continent: .europe, mode: mode, questionCount: -1,
                                                          keepCompletedMapAreasHighlighted: false),
                                          seed: 42, mapInteraction: .tapMap)
            let first = try XCTUnwrap(session.question)
            XCTAssertTrue(session.submit(first.correctID))
            XCTAssertEqual(session.mapFeedback?.temporary, .correct(first.correctID))
            try session.advance()
            XCTAssertNil(session.mapFeedback?.temporary)
            XCTAssertEqual(session.mapFeedback?.completed, [])
            XCTAssertEqual(session.completedMapIDs, [first.correctID])
            XCTAssertFalse(session.submit(first.correctID))

            let next = try XCTUnwrap(session.question)
            let wrong = try XCTUnwrap(next.options.first { $0.id != next.correctID && $0.id != first.correctID })
            XCTAssertTrue(session.submit(wrong.id))
            XCTAssertEqual(session.mapFeedback?.temporary, .incorrect(selected: wrong.id, correct: next.correctID))
            XCTAssertEqual(session.mapFeedback?.completed, [])
            XCTAssertEqual(session.completedMapIDs, [first.correctID])
            XCTAssertEqual(session.result.incorrect, 1)
            try session.advance()
            XCTAssertNil(session.mapFeedback?.temporary)
            XCTAssertEqual(session.mapFeedback?.completed, [])
            XCTAssertEqual(session.completedMapIDs, [first.correctID])
        }
    }

    func testPinchKeepsItsOffCentreAnchorAtTheSameScreenPosition() throws {
        let bounds = MapBounds(minX: -1, minY: -1, maxX: 1, maxY: 1)
        for size in [CGSize(width: 390, height: 500), CGSize(width: 800, height: 550)] {
            var camera = MapCamera()
            camera.zoom(by: 2)
            camera.pan(by: MapPoint(x: 0.15, y: -0.1))
            let anchor = CGPoint(x: size.width * 0.27, y: size.height * 0.61)
            let before = MapViewport(bounds: bounds, size: size, zoom: camera.zoom, offset: camera.offset)
            let point = try XCTUnwrap(before.projectedPoint(anchor))
            for factor in [1.7, 0.8] {
                camera.zoom(by: factor, around: anchor, bounds: bounds, size: size, maximum: 96)
                let after = MapViewport(bounds: bounds, size: size, zoom: camera.zoom, offset: camera.offset)
                XCTAssertEqual(after.screenPoint(point).x, anchor.x, accuracy: 0.001)
                XCTAssertEqual(after.screenPoint(point).y, anchor.y, accuracy: 0.001)
            }
            camera.zoom(by: 0.001, around: anchor, bounds: bounds, size: size, maximum: 96)
            XCTAssertEqual(camera.zoom, 1)
            XCTAssertEqual(camera.offset, .zero)
        }
    }

    func testSmallIslandTapToleranceUsesScreenPointsAndPreservesTheOutline() throws {
        let countries = try CountryRepository.load()
        let map = try CountryMapRepository.load(countries: countries).region(for: .europe)
        let malta = try XCTUnwrap(map.shape(for: "MT"))
        let originalPath = malta.path
        let size = CGSize(width: 390, height: 500)
        for zoom in [1.0, 2.0] {
            let viewport = MapViewport(bounds: map.bounds, size: size, zoom: zoom)
            let edge = viewport.screenPoint(MapPoint(x: malta.bounds.center.x, y: malta.bounds.maxY))
            let near = CGPoint(x: edge.x, y: edge.y + 6)
            XCTAssertNil(map.hitID(at: try XCTUnwrap(viewport.projectedPoint(near)), isSea: false))
            XCTAssertEqual(map.hitID(at: near, viewport: viewport, isSea: false), "MT")
            XCTAssertNotEqual(map.hitID(at: CGPoint(x: edge.x, y: edge.y + 40), viewport: viewport, isSea: false), "MT")
        }
        XCTAssertEqual(malta.path, originalPath)
        let projection = MapProjection(window: Continent.europe.mapWindow)
        let france = try projection.project(.init(longitude: 2.4, latitude: 46.6))
        let viewport = MapViewport(bounds: map.bounds, size: size)
        XCTAssertEqual(map.hitID(at: viewport.screenPoint(france), viewport: viewport, isSea: false), "FR")
    }

    func testOceaniaIslandTapTargetsAllowFingerSizedNearMisses() throws {
        let countries = try CountryRepository.load()
        let map = try CountryMapRepository.load(countries: countries).region(for: .oceania)
        for size in [CGSize(width: 390, height: 500), CGSize(width: 650, height: 650), CGSize(width: 1000, height: 600)] {
            let viewport = MapViewport(bounds: map.bounds, size: size)
            for id in ["FJ", "FM", "KI", "MH", "NR", "PW", "TO", "TV", "VU", "WS"] {
                let shape = try XCTUnwrap(map.shape(for: id))
                let westward = id == "NR" || id == "PW"
                let edge = viewport.screenPoint(MapPoint(x: westward ? shape.largestBounds.minX : shape.largestBounds.maxX,
                                                        y: shape.largestBounds.center.y))
                let near = id == "TV"
                    ? CGPoint(x: viewport.screenPoint(shape.bounds.center).x,
                              y: viewport.screenPoint(MapPoint(x: shape.bounds.center.x, y: shape.bounds.minY)).y - 16)
                    : CGPoint(x: edge.x + (westward ? -16 : 16), y: edge.y)
                XCTAssertEqual(map.hitID(at: near, viewport: viewport, isSea: false), id, "\(id), \(size)")
            }
        }
    }

    func testMicronesiaIncludesWaterBetweenItsIslandsWithoutChangingTheCoastline() throws {
        let countries = try CountryRepository.load()
        let map = try CountryMapRepository.load(countries: countries).region(for: .oceania)
        let micronesia = try XCTUnwrap(map.shape(for: "FM"))
        let coastline = micronesia.path
        let projection = MapProjection(window: Continent.oceania.mapWindow)
        for size in [CGSize(width: 390, height: 500), CGSize(width: 650, height: 650), CGSize(width: 1000, height: 600)] {
            for zoom in [1.0, 4.0] {
                for coordinate in [(142.0, 8.0), (146.0, 7.5), (155.0, 7.0), (160.5, 6.0)] {
                    let point = try projection.project(.init(longitude: coordinate.0, latitude: coordinate.1))
                    let fitted = MapViewport(bounds: map.bounds, size: size, zoom: zoom)
                    let center = fitted.screenPoint(point)
                    let viewport = MapViewport(bounds: map.bounds, size: size, zoom: zoom,
                                               offset: MapPoint(x: (size.width / 2 - center.x) / size.width,
                                                                y: (size.height / 2 - center.y) / size.height))
                    XCTAssertFalse(micronesia.contains(point))
                    XCTAssertNil(map.hitID(at: point, isSea: false))
                    XCTAssertEqual(map.hitID(at: viewport.screenPoint(point), viewport: viewport, isSea: false), "FM",
                                   "\(coordinate), \(size), zoom \(zoom)")
                }
            }
        }
        XCTAssertEqual(micronesia.path, coastline)
        let viewport = MapViewport(bounds: map.bounds, size: CGSize(width: 1000, height: 600))
        let openOcean = try projection.project(.init(longitude: 145, latitude: 20))
        XCTAssertNil(map.hitID(at: viewport.screenPoint(openOcean), viewport: viewport, isSea: false))
        let palau = try projection.project(.init(longitude: 134.6, latitude: 7.5))
        XCTAssertEqual(map.hitID(at: viewport.screenPoint(palau), viewport: viewport, isSea: false), "PW")
    }

    func testIslandNationsAcrossContinentsIncludeWaterBetweenIslands() throws {
        let countries = try CountryRepository.load()
        let repository = try CountryMapRepository.load(countries: countries)
        let examples: [(String, Double, Double)] = [
            ("GB", -2, 59.5), ("CV", -24, 16), ("ST", 6.9, 0.9), ("KM", 43.8, -11.9),
            ("JP", 129, 29), ("ID", 110, -4.5), ("TT", -60.9, 10.95), ("AG", -61.8, 17.35),
            ("BS", -76, 24), ("NZ", 174, -40), ("KI", 180, -4)
        ]
        for (id, longitude, latitude) in examples {
            let country = try XCTUnwrap(countries.first { $0.id == id })
            let map = try repository.region(for: country.continent)
            let shape = try XCTUnwrap(map.shape(for: id))
            let point = try MapProjection(window: country.continent.mapWindow).project(.init(longitude: longitude, latitude: latitude))
            XCTAssertFalse(shape.contains(point), id)
            for size in [CGSize(width: 390, height: 500), CGSize(width: 1000, height: 600)] {
                let fitted = MapViewport(bounds: map.bounds, size: size, zoom: 8)
                let center = fitted.screenPoint(point)
                let viewport = MapViewport(bounds: map.bounds, size: size, zoom: 8,
                                           offset: MapPoint(x: (size.width / 2 - center.x) / size.width,
                                                            y: (size.height / 2 - center.y) / size.height))
                XCTAssertEqual(map.hitID(at: viewport.screenPoint(point), viewport: viewport, isSea: false), id, "\(id), \(size)")
            }
            XCTAssertFalse(shape.contains(point), "Tap assistance must not fill the rendered coastline")
        }
    }

    func testOverlappingArchipelagoEnvelopesChooseTheNearestCoast() throws {
        let countries = try CountryRepository.load().filter { ["FM", "KI"].contains($0.id) }
        func feature(_ id: String, islands: [(Double, Double)], side: Double) -> [String: Any] {
            let polygons = islands.map { x, y in
                [[[x, y], [x + side, y], [x + side, y + side], [x, y + side], [x, y]]]
            }
            return ["type": "Feature", "properties": ["id": id, "region": "oceania", "playable": true],
                    "geometry": ["type": "MultiPolygon", "coordinates": polygons]]
        }
        let data = try JSONSerialization.data(withJSONObject: ["type": "FeatureCollection", "features": [
            feature("FM", islands: [(140, 8), (160, 8)], side: 0.2),
            feature("KI", islands: [(150, 2), (150, 14)], side: 0.4)
        ]])
        let map = try CountryMapRepository(data: data, countries: countries).region(for: .oceania)
        let projection = MapProjection(window: Continent.oceania.mapWindow)
        let size = CGSize(width: 1000, height: 600)
        // Both envelopes cover the first point, but KI is nearer despite FM sorting first by area.
        for (longitude, expected) in [(150.1, "KI"), (140.1, "FM")] {
            let point = try projection.project(.init(longitude: longitude, latitude: 8.1))
            let fitted = MapViewport(bounds: map.bounds, size: size, zoom: 8)
            let center = fitted.screenPoint(point)
            let viewport = MapViewport(bounds: map.bounds, size: size, zoom: 8,
                                       offset: MapPoint(x: (size.width / 2 - center.x) / size.width,
                                                        y: (size.height / 2 - center.y) / size.height))
            XCTAssertEqual(map.hitID(at: viewport.screenPoint(point), viewport: viewport, isSea: false), expected)
        }
    }

    func testSmallIslandToleranceExtendsToThirtyScreenPoints() throws {
        let countries = try CountryRepository.load()
        let map = try CountryMapRepository.load(countries: countries).region(for: .oceania)
        let nauru = try XCTUnwrap(map.shape(for: "NR"))
        for size in [CGSize(width: 390, height: 500), CGSize(width: 1000, height: 600)] {
            let fitted = MapViewport(bounds: map.bounds, size: size, zoom: 4)
            let center = fitted.screenPoint(nauru.bounds.center)
            let viewport = MapViewport(bounds: map.bounds, size: size, zoom: 4,
                                       offset: MapPoint(x: (size.width / 2 - center.x) / size.width,
                                                        y: (size.height / 2 - center.y) / size.height))
            let edge = viewport.screenPoint(MapPoint(x: nauru.bounds.center.x, y: nauru.bounds.maxY))
            XCTAssertEqual(map.hitID(at: CGPoint(x: edge.x, y: edge.y + 28), viewport: viewport, isSea: false), "NR")
            XCTAssertNotEqual(map.hitID(at: CGPoint(x: edge.x, y: edge.y + 40), viewport: viewport, isSea: false), "NR")
        }
    }

    func testNearbyIslandTargetsPreferTheCloserCoastAndExactLand() throws {
        let countries = try CountryRepository.load()
        let map = try CountryMapRepository.load(countries: countries).region(for: .oceania)
        let viewport = MapViewport(bounds: map.bounds, size: CGSize(width: 390, height: 500))
        let projection = MapProjection(window: Continent.oceania.mapWindow)
        let nauru = viewport.screenPoint(try projection.project(.init(longitude: 166.94, latitude: -0.52)))
        XCTAssertEqual(map.hitID(at: nauru, viewport: viewport, isSea: false), "NR")
        // At this scale, moving east puts the tap closer to Kiribati's Banaba island.
        XCTAssertEqual(map.hitID(at: CGPoint(x: nauru.x + 16, y: nauru.y), viewport: viewport, isSea: false), "KI")
        let tuvalu = try XCTUnwrap(map.shape(for: "TV"))
        let westOfTuvalu = viewport.screenPoint(MapPoint(x: tuvalu.bounds.minX, y: tuvalu.bounds.center.y))
        XCTAssertEqual(map.hitID(at: CGPoint(x: westOfTuvalu.x - 16, y: westOfTuvalu.y), viewport: viewport, isSea: false), "FJ")
    }

    func testSmallerAustralianIslandsGetAssistanceThroughZoomAndPan() throws {
        let countries = try CountryRepository.load()
        let map = try CountryMapRepository.load(countries: countries).region(for: .oceania)
        let australia = try XCTUnwrap(map.shape(for: "AU"))
        let originalPath = australia.path
        let projection = MapProjection(window: Continent.oceania.mapWindow)
        let kangarooIsland = try projection.project(.init(longitude: 137.4, latitude: -35.8))
        let island = try XCTUnwrap(australia.tapPolygons.first { $0.path.contains(kangarooIsland.cgPoint) })
        for size in [CGSize(width: 650, height: 650), CGSize(width: 1000, height: 600)] {
            for zoom in [1.0, 2.0] {
                let fitted = MapViewport(bounds: map.bounds, size: size, zoom: zoom)
                let center = fitted.screenPoint(island.bounds.center)
                let viewport = MapViewport(bounds: map.bounds, size: size, zoom: zoom,
                                           offset: MapPoint(x: (size.width / 2 - center.x) / size.width,
                                                            y: (size.height / 2 - center.y) / size.height))
                let edge = viewport.screenPoint(MapPoint(x: island.bounds.center.x, y: island.bounds.maxY))
                let near = CGPoint(x: edge.x, y: edge.y + 16)
                XCTAssertNil(map.hitID(at: try XCTUnwrap(viewport.projectedPoint(near)), isSea: false))
                XCTAssertEqual(map.hitID(at: near, viewport: viewport, isSea: false), "AU")
                let outside = viewport.screenPoint(MapPoint(x: australia.bounds.center.x, y: australia.bounds.maxY))
                XCTAssertNotEqual(map.hitID(at: CGPoint(x: outside.x, y: outside.y + 45), viewport: viewport, isSea: false), "AU")
            }
        }
        XCTAssertEqual(australia.path, originalPath)
    }

    func testScatteredIslandCountryGetsTapToleranceWithoutFillingTheSea() throws {
        let countries = try CountryRepository.load()
        let map = try CountryMapRepository.load(countries: countries).region(for: .oceania)
        let fiji = try XCTUnwrap(map.shape(for: "FJ"))
        let viewport = MapViewport(bounds: map.bounds, size: CGSize(width: 390, height: 500))
        let center = viewport.screenPoint(fiji.largestBounds.center)
        var assistedPoint: CGPoint?
        search: for dx in -15...15 {
            for dy in -15...15 {
                let point = CGPoint(x: center.x + Double(dx), y: center.y + Double(dy))
                guard let projected = viewport.projectedPoint(point),
                      map.hitID(at: projected, isSea: false) == nil else { continue }
                if map.hitID(at: point, viewport: viewport, isSea: false) == "FJ" {
                    assistedPoint = point
                    break search
                }
            }
        }
        let assisted = try XCTUnwrap(assistedPoint)
        XCTAssertFalse(fiji.contains(try XCTUnwrap(viewport.projectedPoint(assisted))))
    }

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
        let overlap = try projection.project(.init(longitude: -6.36231, latitude: 51.7449))
        let matches = europe.selectableShapes.filter { $0.contains(overlap) }
        XCTAssertEqual(Set(matches.map(\.id)), ["sea-celtic-sea", "sea-irish-sea"])
        XCTAssertEqual(try hit(-6.36231, 51.7449), "sea-irish-sea")

        let pacific = try repository.region(for: .northAmerica)
        let pacificView = MapViewport(bounds: pacific.bounds, size: CGSize(width: 900, height: 600))
        let pacificProjection = MapProjection(window: Continent.northAmerica.seaMapWindow)
        let west = try pacificProjection.project(.init(longitude: 179, latitude: 55))
        let east = try pacificProjection.project(.init(longitude: -179, latitude: 55))
        XCTAssertEqual(pacific.hitID(at: pacificView.screenPoint(west), viewport: pacificView, isSea: true), "sea-bering-sea")
        XCTAssertEqual(pacific.hitID(at: pacificView.screenPoint(east), viewport: pacificView, isSea: true), "sea-bering-sea")
    }

    func testMultiPolygonHitTestingRespectsHolesAndSeparateIslands() throws {
        let json = #"{"type":"MultiPolygon","coordinates":[[[[1,1],[5,1],[5,5],[1,5],[1,1]],[[2,2],[4,2],[4,4],[2,4],[2,2]]],[[[6,1],[8,1],[8,3],[6,3],[6,1]]]]}"#
        let window = MapWindow(west: 0, east: 10, south: 0, north: 10, centerLongitude: 5, centerLatitude: 5)
        let geometry = try JSONDecoder().decode(MapGeometry.self, from: Data(json.utf8))
        let shape = try XCTUnwrap(ProjectedMapShape(featureID: "test", geometry: geometry, window: window))
        let projection = MapProjection(window: window)
        func contains(_ lon: Double, _ lat: Double) throws -> Bool {
            shape.contains(try projection.project(.init(longitude: lon, latitude: lat)))
        }
        XCTAssertTrue(try contains(1.5, 1.5))
        XCTAssertFalse(try contains(3, 3))
        XCTAssertFalse(try contains(5.5, 2))
        XCTAssertTrue(try contains(7, 2))
    }

    func testEverySeaHasAWaterHitInItsQuestionRegion() throws {
        let repository = try SeaMapRepository.load()
        for region in Continent.playable {
            let map = try repository.region(for: region)
            for shape in map.selectableShapes {
                let bounds = shape.bounds
                var found = false
                search: for row in 1..<48 {
                    let y = bounds.minY + bounds.height * Double(row) / 48
                    for column in 1..<48 {
                        let x = bounds.minX + bounds.width * Double(column) / 48
                        let point = MapPoint(x: x, y: y)
                        if shape.contains(point) && map.hitID(at: point, isSea: true) == shape.id {
                            found = true
                            break search
                        }
                    }
                }
                XCTAssertTrue(found, "\(region.rawValue), \(shape.id)")
            }
        }
    }

    func testEveryCountryHasAHitInItsQuestionRegion() throws {
        let countries = try CountryRepository.load()
        let repository = try CountryMapRepository.load(countries: countries)
        for country in countries {
            let map = try repository.region(for: country.continent)
            let shape = try XCTUnwrap(map.shape(for: country.id))
            let bounds = shape.largestBounds
            var found = false
            search: for row in 1..<16 {
                let y = bounds.minY + bounds.height * Double(row) / 16
                for column in 1..<16 {
                    let x = bounds.minX + bounds.width * Double(column) / 16
                    if map.hitID(at: MapPoint(x: x, y: y), isSea: false) == country.id {
                        let viewport = MapViewport(bounds: map.bounds, size: CGSize(width: 1000, height: 600))
                        XCTAssertEqual(map.hitID(at: viewport.screenPoint(MapPoint(x: x, y: y)),
                                                 viewport: viewport, isSea: false), country.id)
                        found = true
                        break search
                    }
                }
            }
            XCTAssertTrue(found, country.id)
        }
    }

    func testAllSeasCompletesTheCombinedAmericasWithoutDuplicateCredit() throws {
        let countries = try CountryRepository.load()
        let seas = try SeaMapRepository.loadCatalog()
        let expected = Set(seas.filter { $0.mapRegion(for: .northAmerica) != nil }.map(\.id))
        var session = try QuizSession(countries: countries, seas: seas,
                                      settings: .init(continent: .northAmerica, mode: .seas, questionCount: -1),
                                      seed: 42, mapInteraction: .tapMap)
        XCTAssertEqual(session.questionLimit, expected.count)
        let first = try XCTUnwrap(session.question)
        let map = try SeaMapRepository.load().region(for: first.subject.continent)
        let other = try XCTUnwrap(map.selectableShapes.first { $0.id != first.correctID })
        XCTAssertTrue(session.submit(other.id))
        try session.advance()
        var visited: Set<Continent> = []
        for _ in expected {
            let question = try XCTUnwrap(session.question)
            visited.insert(question.subject.continent)
            XCTAssertTrue(session.submit(question.correctID))
            try session.advance()
        }
        XCTAssertEqual(visited, [.northAmerica, .southAmerica])
        XCTAssertEqual(session.completedMapIDs, expected)
        XCTAssertEqual(session.result.answered, expected.count + 1)
        XCTAssertEqual(session.result.incorrect, 1)
        XCTAssertTrue(session.isFinished)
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

    @MainActor
    func testMapTapQuizzesPersistXPAndReplayStartsASeparateRun() throws {
        let defaults = UserDefaults.standard
        let old = defaults.object(forKey: "gameSettings")
        defer { defaults.set(old, forKey: "gameSettings") }
        for mode in [GameMode.seas, .country] {
            for length in [10, 0, -1] {
                let repository = MemoryProfileRepository()
                let model = AppViewModel(profileRepository: repository)
                model.settings = .init(continent: .europe, mode: mode, questionCount: length)
                model.start()
                let runID = try XCTUnwrap(model.recordedRun?.id)
                let limit = try XCTUnwrap(model.session?.questionLimit)
                let attempts = length == 0 ? 13 : limit + (length == -1 ? 1 : 0)
                for index in 0..<attempts {
                    let context = try XCTUnwrap(model.countryQuestion)
                    let question = context.question
                    model.questionPresented(question.id)
                    model.submitMapTap(question.correctID, questionID: question.id + 1)
                    XCTAssertNil(model.session?.selectedID)
                    let answer = index == 0
                        ? try XCTUnwrap(question.options.first { $0.id != question.correctID && context.map.countryIDs.contains($0.id) }?.id)
                        : question.correctID
                    model.submitMapTap(answer, questionID: question.id)
                    model.submitMapTap(answer, questionID: question.id)
                    XCTAssertEqual(model.recordedRun?.attempts.count, index + 1)
                    if length == -1 && index + 1 == limit {
                        XCTAssertEqual(model.recordedRun?.status, .inProgress)
                    }
                    model.advance()
                    XCTAssertNil(model.error)
                }
                if length == 0 { model.finish() }
                XCTAssertEqual(model.screen, .results)
                XCTAssertEqual(model.recordedRun?.status, length == 0 ? .endedByUser : .completed)
                let saved = try XCTUnwrap(repository.load())
                XCTAssertGreaterThan(saved.lifetimeXP, 0)
                XCTAssertEqual(model.profileState?.lifetimeXP, saved.lifetimeXP)
                XCTAssertEqual(model.recordedRun?.endingLifetimeXP, saved.lifetimeXP)
                XCTAssertEqual(model.recordedAwards.map(\.breakdown.total).reduce(0, +), saved.lifetimeXP)
                model.playAgain()
                XCTAssertNotEqual(model.recordedRun?.id, runID)
                XCTAssertEqual(model.session?.completedMapIDs, [])
                model.home()
                XCTAssertEqual(try repository.load()?.sessions.count, 2)
                XCTAssertEqual(try repository.load()?.lifetimeXP, saved.lifetimeXP)
            }
        }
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
