import Foundation

final class RiverRepository {
    private struct Collection: Decodable {
        struct Feature: Decodable {
            struct Properties: Decodable { let id: String }
            let type: String
            let properties: Properties
            let geometry: RiverLineGeometry
        }
        let type: String
        let features: [Feature]
    }
    let rivers: [River]
    private let features: [String: RiverLineGeometry]
    private let land: CountryMapRepository
    private var regions: [Continent: RiverMapRegion] = [:]
    private static func data(_ name: String, extension ext: String) throws -> Data {
        #if SWIFT_PACKAGE
        let bundle = Bundle.module
        #else
        let bundle = Bundle.main
        #endif
        guard let url = bundle.url(forResource: name, withExtension: ext) else { throw RiverDataError.invalid("soubor \(name)") }
        return try Data(contentsOf: url)
    }
    static func loadCatalog() throws -> [River] {
        let rivers = try JSONDecoder().decode([River].self, from: data("rivers", extension: "json"))
        guard !rivers.isEmpty, Set(rivers.map(\.id)).count == rivers.count,
              Set(rivers.map(\.nameCs)).count == rivers.count, Set(rivers.map(\.sourceID)).count == rivers.count else {
            throw RiverDataError.invalid("duplicitní nebo prázdný katalog")
        }
        for river in rivers {
            guard river.id.hasPrefix("river-"), river.geometryID == river.id,
                  !river.nameCs.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  river.license == "Public domain", !river.sources.isEmpty, !river.sourceFeatures.isEmpty,
                  river.dataVersion == 1, river.mainstemLengthMeters.isFinite, river.mainstemLengthMeters > 0,
                  river.pin.coordinate.count == 2,
                  river.pin.coordinate.allSatisfy(\.isFinite),
                  (-180...180).contains(river.pin.coordinate[0]), (-90...90).contains(river.pin.coordinate[1]),
                  (0.35...0.65).contains(river.pin.fractionAlongMainstem),
                  river.pin.fractionAlongMainstem == 0.5 || (river.pin.manuallyAdjusted && river.pin.overrideReason?.isEmpty == false) else {
                throw RiverDataError.invalid(river.id)
            }
        }
        return rivers
    }
    static func load(countries: [Country]) throws -> RiverRepository {
        try RiverRepository(rivers: loadCatalog(), geometryData: data("river-maps", extension: "geojson"),
                            land: CountryMapRepository.load(countries: countries))
    }
    init(rivers: [River], geometryData: Data, land: CountryMapRepository) throws {
        let collection = try JSONDecoder().decode(Collection.self, from: geometryData)
        guard collection.type == "FeatureCollection", collection.features.allSatisfy({ $0.type == "Feature" }),
              Set(collection.features.map { $0.properties.id }).count == collection.features.count,
              Set(collection.features.map { $0.properties.id }) == Set(rivers.map(\.geometryID)) else {
            throw RiverDataError.invalid("katalog neodpovídá geometrii")
        }
        self.rivers = rivers; self.land = land
        features = Dictionary(uniqueKeysWithValues: collection.features.map { ($0.properties.id, $0.geometry) })
    }
    func region(for region: Continent) throws -> RiverMapRegion {
        if let cached = regions[region] { return cached }
        let projection = MapProjection(region: region)
        let base = try land.region(for: region)
        let projected = try rivers.filter { $0.continent == region }.map { river in
            guard let geometry = features[river.geometryID] else { throw RiverDataError.invalid(river.id) }
            let coordinate = MapCoordinate(longitude: river.pin.coordinate[0], latitude: river.pin.coordinate[1])
            let pin = try projection.project(coordinate)
            let path = try geometry.projected(in: region.mapWindow)
            guard base.clipPath.contains(pin.cgPoint), !path.isEmpty else { throw RiverDataError.invalid("neviditelná řeka \(river.id)") }
            return ProjectedRiver(river: river, path: path, pin: pin)
        }
        let map = RiverMapRegion(region: region, land: base, rivers: projected)
        regions[region] = map
        return map
    }
    func validate(eligible: [River]) throws {
        for region in Set(eligible.map(\.continent)) {
            let map = try self.region(for: region)
            let actual = Set(map.rivers.map(\.id))
            guard eligible.filter({ $0.continent == region }).allSatisfy({ actual.contains($0.id) }) else {
                throw RiverDataError.invalid("chybějící pin")
            }
        }
    }
}
struct RiverQuestionContext {
    let question: QuizQuestion
    let map: RiverMapRegion
    let eligibleIDs: Set<String>
    var region: Continent { map.region }
    init(question: QuizQuestion, map: RiverMapRegion, difficulty: RiverDifficulty) throws {
        let eligible = Set(map.rivers.filter { difficulty.includes($0.river) }.map(\.id))
        guard question.mode == .rivers, question.subject.continent == map.region,
              eligible == Set(question.options.map(\.id)), eligible.contains(question.correctID),
              question.correctID == question.subject.id else { throw RiverDataError.invalid("otázka a piny se liší") }
        self.question = question; self.map = map; eligibleIDs = eligible
    }
}
