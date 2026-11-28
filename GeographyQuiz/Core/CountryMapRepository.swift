import Foundation
import CoreGraphics

private struct MapFeatureCollection: Decodable {
    let type: String
    let features: [MapFeature]
}
private struct MapFeature: Decodable {
    let type: String
    let properties: MapProperties
    let geometry: MapGeometry
}
private struct MapProperties: Decodable {
    let id: String
    let region: Continent?
    let playable: Bool
}
/// Immutable reference instance: regional paths are projected and cached once.
final class CountryMapRegion {
    let region: Continent
    let bounds: MapBounds
    let clipPath: CGPath
    let shapes: [ProjectedMapShape]
    let countryIDs: Set<String>
    let answerIDs: Set<String>
    private let index: [String: ProjectedMapShape]
    let selectableShapes: [ProjectedMapShape]
    private static let islandNationIDs: Set<String> = [
        "AG", "AU", "BB", "BH", "BN", "BS", "CU", "CV", "CY", "DM", "DO", "FJ", "FM", "GB", "GD",
        "HT", "ID", "IE", "IS", "JM", "JP", "KI", "KM", "KN", "LC", "LK", "MG", "MH", "MT", "MU",
        "MV", "NR", "NZ", "PG", "PH", "PW", "SB", "SC", "SG", "ST", "TL", "TO", "TT", "TV", "TW",
        "VC", "VU", "WS"
    ]
    let strictPolygonHits: Bool
    private static let smallIslandTapTolerance = 30.0
    init(region: Continent, countryIDs: Set<String>, shapes: [ProjectedMapShape],
                     targets: [ProjectedMapShape] = [], window: MapWindow? = nil, answerIDs: Set<String>? = nil, projectedBounds: MapBounds? = nil, strictPolygonHits: Bool = false) {
        self.strictPolygonHits = strictPolygonHits
        self.region=region; self.countryIDs=countryIDs; self.shapes=shapes
        self.answerIDs = answerIDs ?? countryIDs
        let projection = MapProjection(window: window ?? region.mapWindow)
        bounds = projectedBounds ?? projection.defaultBounds
        if let projectedBounds {
            clipPath = CGPath(rect: CGRect(x: projectedBounds.minX, y: projectedBounds.minY, width: projectedBounds.width, height: projectedBounds.height), transform: nil)
        } else { clipPath = projection.windowPath }
        index = Dictionary(uniqueKeysWithValues: (shapes + targets).map { ($0.id, $0) })
        // More specific shapes win where two marine regions (or enclaves) overlap.
        selectableShapes = (targets.isEmpty ? shapes : targets).filter { countryIDs.contains($0.id) }
            .sorted { $0.area == $1.area ? $0.id < $1.id : $0.area < $1.area }
    }
    func shape(for id: String) -> ProjectedMapShape? { countryIDs.contains(id) ? index[id] : nil }
    func hitID(at point: CGPoint, viewport: MapViewport, isSea: Bool) -> String? {
        guard let point = viewport.projectedPoint(point) else { return nil }
        if let exact = hitID(at: point, isSea: isSea) { return exact }
        guard !strictPolygonHits, !isSea, clipPath.contains(point.cgPoint),
              !shapes.contains(where: { $0.contains(point) }) else { return nil }
        let tolerance = Self.smallIslandTapTolerance / viewport.scale
        var nearest: (id: String, distance: Double)?
        for shape in selectableShapes {
            let box = shape.bounds
            let envelope = CGRect(x: box.minX, y: box.minY, width: box.width, height: box.height)
                .insetBy(dx: -tolerance, dy: -tolerance)
            guard envelope.contains(point.cgPoint) else { continue }
            // Island nations include the water between islands; highlights keep the original coastline.
            let includesWater = Self.islandNationIDs.contains(shape.id)
            let distance = shape.squaredCoastDistance(to: point,
                maximumPolygonSize: includesWater ? .infinity : 44 / viewport.scale)
            guard distance.isFinite, includesWater || distance <= tolerance * tolerance else { continue }
            // Resolve overlapping targets by coast distance, with stable area/ID order for exact ties.
            if distance < (nearest?.distance ?? .infinity) { nearest = (shape.id, distance) }
        }
        return nearest?.id
    }

    func hitID(at point: MapPoint, isSea: Bool) -> String? {
        guard clipPath.contains(point.cgPoint),
              !isSea || !shapes.contains(where: { $0.contains(point) }) else { return nil }
        return selectableShapes.first(where: { $0.contains(point) })?.id
    }

    func detailBounds(for id: String) -> MapBounds { (index[id]?.largestBounds ?? bounds).expanded(by:0.9) }
    func needsDetail(for id: String) -> Bool {
        guard let s=index[id] else { return false }
        return s.area/(bounds.width*bounds.height) < 0.0006 || min(s.bounds.width/bounds.width,s.bounds.height/bounds.height)<0.012
    }
}
final class CountryMapRepository {
    let featureCount: Int
    private let regions: [Continent: CountryMapRegion]
    static func bundledData(named name: String) throws -> Data {
        #if SWIFT_PACKAGE
        let bundle=Bundle.module
        #else
        let bundle=Bundle.main
        #endif
        guard let url=bundle.url(forResource:name,withExtension:"geojson") else { throw CountryMapError.missingResource }
        return try Data(contentsOf:url)
    }
    static func bundledData() throws -> Data { try bundledData(named: "country-maps") }
    static func load(countries: [Country]) throws -> CountryMapRepository { try CountryMapRepository(data:bundledData(),countries:countries) }
    init(data: Data, countries: [Country]) throws {
        guard !countries.isEmpty, Set(countries.map(\.id)).count==countries.count else { throw CountryMapError.invalidGeometry("metadata států") }
        let collection=try JSONDecoder().decode(MapFeatureCollection.self,from:data)
        guard collection.type=="FeatureCollection" else { throw CountryMapError.invalidGeometry("kolekce") }
        var ids=Set<String>(); let expected=Set(countries.map(\.id))
        let metadata=Dictionary(uniqueKeysWithValues:countries.map { ($0.id,$0) })
        for f in collection.features {
            guard f.type=="Feature", !f.properties.id.isEmpty else { throw CountryMapError.invalidGeometry("objekt mapy") }
            guard ids.insert(f.properties.id).inserted else { throw CountryMapError.duplicateID(f.properties.id) }
            if f.properties.playable {
                guard let c=metadata[f.properties.id], c.continent==f.properties.region else { throw CountryMapError.contextMismatch }
            }
        }
        let actual=Set(collection.features.filter { $0.properties.playable }.map { $0.properties.id })
        guard actual==expected else { throw CountryMapError.missingCountries(Array(expected.subtracting(actual)).sorted()) }
        var prepared: [Continent: CountryMapRegion]=[:]
        for region in Continent.playable {
            let eligible=Set(countries.filter { $0.continent==region }.map(\.id))
            var shapes: [ProjectedMapShape]=[]
            for f in collection.features {
                if let shape=try ProjectedMapShape(featureID:f.properties.id,geometry:f.geometry,window:region.mapWindow) { shapes.append(shape) }
            }
            let shapeIDs=Set(shapes.map(\.id))
            for id in eligible where !shapeIDs.contains(id) { throw CountryMapError.unrenderable(id) }
            prepared[region]=CountryMapRegion(region:region,countryIDs:eligible,shapes:shapes)
        }
        regions=prepared; featureCount=collection.features.count
    }
    func region(for continent: Continent) throws -> CountryMapRegion {
        guard let result=regions[continent] else { throw CountryMapError.invalidGeometry("region") }
        return result
    }
}
final class SeaMapRepository {
    private struct Feature: Decodable {
        let properties: Sea
        let geometry: MapGeometry
    }
    private struct Collection: Decodable {
        let type: String
        let features: [Feature]
    }
    let seas: [Sea]
    private let regions: [Continent: CountryMapRegion]

    private static func loadFeatures() throws -> [Feature] {
        let data = try CountryMapRepository.bundledData(named: "sea-maps")
        let collection = try JSONDecoder().decode(Collection.self, from: data)
        let seas = collection.features.map(\.properties)
        guard collection.type == "FeatureCollection",
              Set(seas.map(\.id)).count == seas.count,
              Set(seas.map(\.nameCs)).count == seas.count,
              seas.allSatisfy({ $0.id.hasPrefix("sea-") && !$0.nameCs.isEmpty && !$0.regions.isEmpty }),
              Continent.playable.allSatisfy({ region in seas.filter { $0.regions.contains(region) }.count >= 2 }) else {
            throw CountryMapError.invalidGeometry("katalog moří")
        }
        return collection.features
    }

    static func loadCatalog() throws -> [Sea] { try loadFeatures().map(\.properties) }

    static func load() throws -> SeaMapRepository {
        let features = try loadFeatures()
        let land = try JSONDecoder().decode(MapFeatureCollection.self, from: CountryMapRepository.bundledData())
        return try SeaMapRepository(features: features, land: land.features)
    }

    private init(features: [Feature], land: [MapFeature]) throws {
        seas = features.map(\.properties)
        var maps: [Continent: CountryMapRegion] = [:]
        for region in Continent.playable {
            let window = region.seaMapWindow
            let shapes = try land.compactMap {
                try ProjectedMapShape(featureID: $0.properties.id, geometry: $0.geometry, window: window)
            }
            let targets = try features.filter { $0.properties.regions.contains(region) }.map { feature in
                let id = feature.properties.id
                guard let shape = try ProjectedMapShape(featureID: id, geometry: feature.geometry, window: window) else {
                    throw CountryMapError.unrenderable(id)
                }
                return shape
            }
            let answerIDs = Set(seas.filter { $0.mapRegion(for: region) != nil }.map(\.id))
            maps[region] = CountryMapRegion(region: region, countryIDs: Set(targets.map(\.id)), shapes: shapes,
                                            targets: targets, window: window, answerIDs: answerIDs)
        }
        regions = maps
    }

    func region(for continent: Continent) throws -> CountryMapRegion {
        guard let map = regions[continent] else { throw CountryMapError.invalidGeometry("region") }
        return map
    }
}

extension Continent {
    var seaMapWindow: MapWindow {
        switch self {
        case .europe: return MapWindow(west: -36, east: 73, south: 27, north: 85, centerLongitude: 18, centerLatitude: 55)
        case .asia: return MapWindow(west: 27, east: 184, south: -14, north: 84, centerLongitude: 105, centerLatitude: 35)
        case .africa: return MapWindow(west: -22, east: 56, south: -30, north: 47, centerLongitude: 17, centerLatitude: 10)
        case .northAmerica: return MapWindow(west: -202, east: -35, south: 2, north: 86, centerLongitude: -120, centerLatitude: 44)
        case .southAmerica: return MapWindow(west: -97, east: -23, south: -67, north: 27, centerLongitude: -60, centerLatitude: -20)
        case .oceania: return MapWindow(west: 108, east: 187, south: -55, north: 10, centerLongitude: 148, centerLatitude: -23)
        }
    }
}

/// The map, highlight and complete answer pool come from this single snapshot.
struct CountryQuestionContext {
    let question: QuizQuestion
    let map: CountryMapRegion
    var region: Continent { question.subject.continent }
    var countryID: String { question.subject.id }
    init(question: QuizQuestion, map: CountryMapRegion) throws {
        guard question.subject.continent==map.region, map.countryIDs.contains(question.correctID),
              Set(question.options.map(\.id))==map.answerIDs, question.correctID==question.subject.id else { throw CountryMapError.contextMismatch }
        self.question=question; self.map=map
    }
}
