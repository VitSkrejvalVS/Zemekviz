import Foundation

/// Bundled catalog and already projected Census polygons use the shared map renderer.
final class USStateRepository {
    let map: CountryMapRegion
    private struct Collection: Decodable { let features: [Feature] }
    private struct Feature: Decodable {
        let id: String
        let polygons: [[[[Double]]]]
    }
    static let abbreviations = Set("AL AK AZ AR CA CO CT DE FL GA HI ID IL IN IA KS KY LA ME MD MA MI MN MS MO MT NE NV NH NJ NM NY NC ND OH OK OR PA RI SC SD TN TX UT VT VA WA WV WI WY".split(separator: " ").map(String.init))

    private static func data(_ name: String) throws -> Data {
        #if SWIFT_PACKAGE
        let bundle = Bundle.module
        #else
        let bundle = Bundle.main
        #endif
        guard let url = bundle.url(forResource: name, withExtension: "json") else { throw CountryMapError.missingResource }
        return try Data(contentsOf: url)
    }
    static func loadCatalog() throws -> [USState] {
        try decodeCatalog(data("us-states"))
    }
    static func decodeCatalog(_ data: Data) throws -> [USState] {
        let states = try JSONDecoder().decode([USState].self, from: data)
        guard states.count == 50, Set(states.map(\.usps)) == abbreviations,
              states.allSatisfy({ $0.id == "US-" + $0.usps && $0.iso3166_2 == $0.id &&
                  !$0.nameCs.isEmpty && !$0.nameEn.isEmpty && !$0.capital.isEmpty && !$0.nickname.isEmpty &&
                  $0.areaKm2.isFinite && $0.areaKm2 > 0 && $0.admissionDate.count == 10 }) else {
            throw CountryMapError.invalidGeometry("katalog států USA")
        }
        return states
    }
    static func load(states: [USState]) throws -> USStateRepository {
        try USStateRepository(data: data("us-state-maps"), states: states)
    }
    init(data: Data, states: [USState]) throws {
        let features = try JSONDecoder().decode(Collection.self, from: data).features
        let ids = Set(features.map(\.id))
        let expected = Set(Self.abbreviations.map { "US-" + $0 })
        guard features.count == 50, ids == expected, Set(states.map(\.id)) == expected, states.count == 50 else {
            throw CountryMapError.contextMismatch
        }
        let shapes = try features.map { try ProjectedMapShape(featureID: $0.id, projectedPolygons: $0.polygons) }
        guard let bounds = MapBounds.enclosing(shapes.flatMap {
            [MapPoint(x: $0.bounds.minX, y: $0.bounds.minY), MapPoint(x: $0.bounds.maxX, y: $0.bounds.maxY)]
        }) else { throw CountryMapError.invalidGeometry("rozsah USA") }
        map = CountryMapRegion(region: .northAmerica, countryIDs: ids, shapes: shapes,
                               projectedBounds: bounds.expanded(by: 0.03), strictPolygonHits: true)
    }
}

extension QuizSessionRecord {
    /// Derived from persisted attempts, including completion-mode retries.
    var firstAttemptAccuracy: Int {
        var seen = Set<String>()
        let first = attempts.filter { seen.insert("\($0.mode.rawValue):\($0.subjectID)").inserted }
        return first.isEmpty ? 0 : Int((100 * Double(first.filter(\.isCorrect).count) / Double(first.count)).rounded())
    }
    var incorrectAttempts: Int { attempts.count - correct }
}
