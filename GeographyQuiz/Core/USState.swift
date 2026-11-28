import Foundation

struct USState: Codable, Equatable, Identifiable {
    let id: String
    let iso3166_2: String
    let usps: String
    let nameCs: String
    let nameEn: String
    let capital: String
    let nickname: String
    let areaKm2: Double
    /// ISO 8601 calendar date; original states use Constitution ratification dates.
    let admissionDate: String
}
