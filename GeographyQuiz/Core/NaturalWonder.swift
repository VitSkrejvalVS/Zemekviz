import Foundation

struct NaturalWonder: Codable, Identifiable, Equatable {
    struct Anchor: Codable, Equatable {
        let latitude: Double
        let longitude: Double
        let kind: String
    }
    struct Review: Codable, Equatable {
        let status: String
        let sources: [String]
        let notes: String
    }
    struct Photo: Codable, Equatable {
        let localAsset: String
        let workTitle: String
        let attribution: String?
        let author: String
        let sourcePage: String
        let licenseName: String
        let licenseUrl: String
        let changes: String
        let sha256: String
    }
    let id: String
    let continent: Continent
    let name: String
    let nameCs: String
    let featureType: String
    let locationLabel: String
    let anchor: Anchor
    let geoReview: Review
    let photo: Photo?
}

enum NaturalWonderError: LocalizedError {
    case invalidCatalog, invisible(String)
    var errorDescription: String? {
        switch self {
        case .invalidCatalog: return "Databázi přírodních divů se nepodařilo ověřit."
        case .invisible(let id): return "Přírodní div \(id) nelze zobrazit na mapě."
        }
    }
}
