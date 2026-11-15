import Foundation

enum CountryRepository {
    static func load() throws -> [Country] {
        #if SWIFT_PACKAGE
        let bundle = Bundle.module
        #else
        let bundle = Bundle.main
        #endif
        guard let url = bundle.url(forResource: "countries", withExtension: "json") else { throw QuizError.invalidData }
        return try decode(Data(contentsOf: url))
    }
    static func decode(_ data: Data) throws -> [Country] {
        let countries = try JSONDecoder().decode([Country].self, from: data)
        guard Set(countries.map(\.id)).count == countries.count,
              !countries.isEmpty,
              countries.allSatisfy({ !$0.capital.isEmpty && !$0.nameCs.isEmpty && $0.flagAsset == $0.id }) else { throw QuizError.invalidData }
        return countries
    }
}
