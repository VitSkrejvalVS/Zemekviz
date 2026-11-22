import Foundation

final class NaturalWonderMapRegion {
    let land: CountryMapRegion
    let wonders: [NaturalWonder]
    let pins: [MapPinTarget]
    var region: Continent { land.region }
    init(land: CountryMapRegion, wonders: [NaturalWonder]) throws {
        self.land = land; self.wonders = wonders
        let projection = MapProjection(region: land.region)
        pins = try wonders.map { wonder in
            let pin = try projection.project(.init(longitude: wonder.anchor.longitude, latitude: wonder.anchor.latitude))
            guard land.clipPath.contains(pin.cgPoint) else { throw NaturalWonderError.invisible(wonder.id) }
            return MapPinTarget(id: wonder.id, nameCs: wonder.nameCs, pin: pin)
        }
    }
}

final class NaturalWonderRepository {
    let wonders: [NaturalWonder]
    private let land: CountryMapRepository
    private var maps: [Continent: NaturalWonderMapRegion] = [:]
    private static func bundledData() throws -> Data {
        #if SWIFT_PACKAGE
        let bundle = Bundle.module
        #else
        let bundle = Bundle.main
        #endif
        guard let url = bundle.url(forResource: "natural-wonders", withExtension: "json") else { throw NaturalWonderError.invalidCatalog }
        return try Data(contentsOf: url)
    }
    static func loadCatalog() throws -> [NaturalWonder] { try decode(bundledData()) }
    static func decode(_ data: Data) throws -> [NaturalWonder] {
        let wonders = try JSONDecoder().decode([NaturalWonder].self, from: data)
        guard wonders.count == 150, Set(wonders.map(\.id)).count == 150,
              Set(wonders.map(\.nameCs)).count == 150,
              Continent.playable.allSatisfy({ region in wonders.filter { $0.continent == region }.count == 25 }) else {
            throw NaturalWonderError.invalidCatalog
        }
        for wonder in wonders {
            guard !wonder.id.isEmpty, wonder.id.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") }),
                  !wonder.name.isEmpty, !wonder.nameCs.isEmpty, !wonder.locationLabel.isEmpty,
                  !wonder.featureType.isEmpty, wonder.featureType != "river",
                  ["specific", "representative"].contains(wonder.anchor.kind),
                  wonder.anchor.latitude.isFinite, wonder.anchor.longitude.isFinite,
                  (-90...90).contains(wonder.anchor.latitude), (-180...180).contains(wonder.anchor.longitude) else {
                throw NaturalWonderError.invalidCatalog
            }
            if let photo = wonder.photo {
                let licenses = ["https://creativecommons.org/licenses/by/1.0/", "https://creativecommons.org/licenses/by/2.0/", "https://creativecommons.org/licenses/by/2.5/", "https://creativecommons.org/licenses/by/3.0/", "https://creativecommons.org/licenses/by/4.0/", "https://creativecommons.org/licenses/by-sa/2.0/", "https://creativecommons.org/licenses/by-sa/3.0/", "https://creativecommons.org/licenses/by-sa/4.0/", "https://creativecommons.org/publicdomain/zero/1.0/", "https://www.nasa.gov/nasa-brand-center/images-and-media/"]
                guard photo.localAsset == "wonder-photo-" + wonder.id,
                      URL(string: photo.sourcePage)?.host == "commons.wikimedia.org",
                      URL(string: photo.sourcePage)?.scheme == "https", licenses.contains(photo.licenseUrl),
                      !photo.workTitle.isEmpty, !photo.author.isEmpty, !photo.licenseName.isEmpty, !photo.changes.isEmpty,
                      photo.sha256.count == 64, photo.sha256.allSatisfy(\.isHexDigit) else {
                    throw NaturalWonderError.invalidCatalog
                }
            }
        }
        return wonders
    }
    static func load(countries: [Country]) throws -> NaturalWonderRepository {
        try NaturalWonderRepository(wonders: loadCatalog(), land: CountryMapRepository.load(countries: countries))
    }
    init(wonders: [NaturalWonder], land: CountryMapRepository) {
        self.wonders = wonders; self.land = land
    }
    func region(for region: Continent) throws -> NaturalWonderMapRegion {
        if let map = maps[region] { return map }
        let map = try NaturalWonderMapRegion(land: land.region(for: region), wonders: wonders.filter { $0.continent == region })
        maps[region] = map
        return map
    }
    func validate(selection: Continent?) throws {
        for region in selection.map({ [$0] }) ?? Continent.playable { _ = try self.region(for: region) }
    }
}
struct NaturalWonderQuestionContext {
    let question: QuizQuestion
    let map: NaturalWonderMapRegion
    var eligibleIDs: Set<String> { Set(map.pins.map(\.id)) }
    init(question: QuizQuestion, map: NaturalWonderMapRegion) throws {
        let ids = Set(map.pins.map(\.id))
        guard question.mode == .naturalWonders, question.subject.continent == map.region,
              question.correctID == question.subject.id, ids.contains(question.correctID),
              ids == Set(question.options.map(\.id)), ids.count == question.options.count else {
            throw NaturalWonderError.invalidCatalog
        }
        self.question = question; self.map = map
    }
}
