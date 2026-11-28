import Foundation

final class MountainRangeRepository {
    private struct Feature: Decodable {
        struct Properties: Decodable { let id: String }
        let properties: Properties
        let geometry: MapGeometry
    }
    private struct Collection: Decodable { let type: String; let features: [Feature] }
    private struct Key: Hashable { let region: Continent; let layer: Int }
    let ranges: [MountainRange]
    private let features: [String: MapGeometry]
    private let land: CountryMapRepository
    private var maps: [Key: CountryMapRegion] = [:]

    static func loadCatalog() throws -> [MountainRange] {
        #if SWIFT_PACKAGE
        let bundle = Bundle.module
        #else
        let bundle = Bundle.main
        #endif
        guard let url = bundle.url(forResource: "mountain-ranges", withExtension: "json") else { throw CountryMapError.missingResource }
        return try decodeCatalog(Data(contentsOf: url))
    }
    static func decodeCatalog(_ data: Data) throws -> [MountainRange] {
        let ranges = try JSONDecoder().decode([MountainRange].self, from: data)
        let ids = Set(ranges.map(\.id))
        guard !ranges.isEmpty, ids.count == ranges.count, Set(ranges.map(\.sourceID)).count == ranges.count else {
            throw CountryMapError.invalidGeometry("katalog pohoří")
        }
        let index = Dictionary(uniqueKeysWithValues: ranges.map { ($0.id, $0) })
        for range in ranges {
            guard range.id == "mountain-gmba-" + range.sourceID, range.geometryID == range.id,
                  !range.nameCs.isEmpty, !range.nameEn.isEmpty, !range.regions.isEmpty,
                  Set(range.regions).count == range.regions.count,
                  range.hierarchyLevel > 0, range.layer == range.ancestorIDs.count,
                  !range.ancestorIDs.contains(range.id), Set(range.ancestorIDs).count == range.ancestorIDs.count,
                  range.ancestorIDs.allSatisfy(ids.contains), range.parentID == range.ancestorIDs.last else {
                throw CountryMapError.invalidGeometry(range.id)
            }
            for (position, ancestorID) in range.ancestorIDs.enumerated() {
                guard index[ancestorID]?.ancestorIDs == Array(range.ancestorIDs.prefix(position)) else {
                    throw CountryMapError.invalidGeometry("hierarchie " + range.id)
                }
            }
            if let elevation = range.highestElevationMeters, elevation <= 0 { throw CountryMapError.invalidGeometry(range.id) }
        }
        return ranges
    }
    static func load(ranges: [MountainRange], land: CountryMapRepository) throws -> MountainRangeRepository {
        try MountainRangeRepository(ranges: ranges, data: CountryMapRepository.bundledData(named: "mountain-maps"), land: land)
    }
    init(ranges: [MountainRange], data: Data, land: CountryMapRepository) throws {
        let collection = try JSONDecoder().decode(Collection.self, from: data)
        let ids = Set(collection.features.map { $0.properties.id })
        guard collection.type == "FeatureCollection", ids.count == collection.features.count,
              ids == Set(ranges.map(\.geometryID)) else { throw CountryMapError.contextMismatch }
        self.ranges = ranges; self.land = land
        features = Dictionary(uniqueKeysWithValues: collection.features.map { ($0.properties.id, $0.geometry) })
    }
    func region(_ region: Continent, layer: Int) throws -> CountryMapRegion {
        let key = Key(region: region, layer: layer)
        if let map = maps[key] { return map }
        let visible = MountainRange.selectableLayer(catalog: ranges, region: region, layer: layer)
        guard visible.count >= 2 else { throw CountryMapError.invalidGeometry("vrstva pohoří bez alternativ") }
        let targets = try visible.map { range -> ProjectedMapShape in
            guard let geometry = features[range.id],
                  let shape = try ProjectedMapShape(featureID: range.id, geometry: geometry, window: region.mapWindow) else {
                throw CountryMapError.unrenderable(range.id)
            }
            return shape
        }
        let base = try land.region(for: region)
        let map = CountryMapRegion(region: region, countryIDs: Set(visible.map(\.id)), shapes: base.shapes,
                                   targets: targets, strictPolygonHits: true)
        maps[key] = map
        return map
    }
    func context(for question: QuizQuestion) throws -> CountryQuestionContext {
        guard case .mountainRange(let range, let region) = question.subject else { throw CountryMapError.contextMismatch }
        return try CountryQuestionContext(question: question, map: self.region(region, layer: range.layer))
    }
    func studyContext(region: Continent, layer: Int) throws -> CountryQuestionContext {
        let visible = MountainRange.selectableLayer(catalog: ranges, region: region, layer: layer)
        guard let first = visible.first(where: { $0.layer == layer }) else { throw CountryMapError.contextMismatch }
        let question = QuizQuestion(id: 0, mode: .mountainRanges, subject: .mountainRange(first, region),
                                    options: visible.map { .init(id: $0.id, text: $0.nameCs) }, correctID: first.id)
        return try context(for: question)
    }
    func validate() throws {
        for region in Continent.playable {
            for layer in Set(ranges.filter { $0.regions.contains(region) }.map(\.layer)) {
                _ = try self.region(region, layer: layer)
            }
        }
    }
}
