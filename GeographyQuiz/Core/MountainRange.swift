import Foundation

struct MountainRange: Codable, Equatable, Identifiable {
    let id: String
    let geometryID: String
    let sourceID: String
    let nameCs: String
    let nameEn: String
    let regions: [Continent]
    let tier: RiverTier
    let parentID: String?
    let ancestorIDs: [String]
    let sourceParentID: String?
    let hierarchyLevel: Int
    /// Number of selected ancestors; the same layer is used for every question.
    let layer: Int
    let featureType: String
    let sourcePath: String
    let countries: [String]
    let highestPeak: String?
    let highestElevationMeters: Int?
    let descriptionCs: String
    let wikidataID: String?
    let sources: [String]

    func mapRegion(for selection: Continent?) -> Continent? {
        selection.flatMap { regions.contains($0) ? $0 : nil } ?? (selection == nil ? regions.first : nil)
    }
    func matches(region: Continent?, difficulty: RiverDifficulty) -> Bool {
        (region.map { regions.contains($0) } ?? true) && (difficulty == .all || difficulty.rawValue == tier.rawValue)
    }
    func conflicts(with other: Self) -> Bool {
        ancestorIDs.contains(other.id) || other.ancestorIDs.contains(id)
    }
    static func layerTitle(_ layer: Int) -> String {
        layer == 0 ? "Horské systémy" : "Regionální pohoří \(layer)"
    }
    /// A stable antichain, independent of question target and selected difficulty.
    /// Add unrelated ranges as context so deeper layers never reveal a lone target.
    static func selectableLayer(catalog: [Self], region: Continent, layer: Int) -> [Self] {
        let regional = catalog.filter { $0.regions.contains(region) }
        var visible = regional.filter { $0.layer == layer }.sorted { $0.id < $1.id }
        guard !visible.isEmpty else { return [] }
        let context = regional.filter { $0.layer != layer }.sorted {
            let a = abs($0.layer - layer), b = abs($1.layer - layer)
            return a == b ? $0.id < $1.id : a < b
        }
        for range in context where visible.allSatisfy({ !$0.conflicts(with: range) }) {
            visible.append(range)
        }
        return visible.sorted { $0.id < $1.id }
    }
}

extension RiverDifficulty {
    var mountainTitle: String {
        switch self { case .all: return "Vše"; case .easy: return "Lehká"; case .medium: return "Střední"; case .hard: return "Těžká" }
    }
}
