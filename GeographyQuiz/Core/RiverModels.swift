import Foundation

enum RiverTier: String, Codable, CaseIterable { case easy, medium, hard }
enum RiverDifficulty: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
    case all, easy, medium, hard
    var id: String { rawValue }
    var title: String {
        switch self { case .all: return "Vše"; case .easy: return "Lehké"; case .medium: return "Střední"; case .hard: return "Těžké" }
    }
    func includes(_ river: River) -> Bool { self == .all || rawValue == river.tier.rawValue }
}
struct River: Codable, Identifiable, Equatable {
    struct Pin: Codable, Equatable {
        let coordinate: [Double]
        let fractionAlongMainstem: Double
        let manuallyAdjusted: Bool
        let overrideReason: String?
    }
    let id: String
    let nameCs: String
    let nameEn: String
    let aliases: [String]
    let continent: Continent
    let tier: RiverTier
    let geometryID: String
    let dataVersion: Int
    let sourceID: String
    let sourceFeatures: [String]
    let sources: [String]
    let license: String
    let mainstemLengthMeters: Double
    let pin: Pin
    let notes: String
}
enum RiverDataError: LocalizedError {
    case invalid(String)
    var errorDescription: String? {
        if case .invalid(let detail) = self { return "Data řek nejsou připravena pro hru: \(detail)." }
        return nil
    }
}
