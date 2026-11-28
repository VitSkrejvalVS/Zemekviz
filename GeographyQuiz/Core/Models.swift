import Foundation

enum Continent: String, Codable, CaseIterable, Identifiable, Sendable {
    case europe, asia, africa, northAmerica, southAmerica, oceania
    var id: String { rawValue }
    var isPlayable: Bool { true }
    static var playable: [Continent] { allCases.filter(\.isPlayable) }
    /// The stored North America selection represents both Americas in Moře.
    var seaSelection: Continent { self == .southAmerica ? .northAmerica : self }
    var title: String {
        switch self {
        case .europe: return "Evropa"
        case .asia: return "Asie"
        case .africa: return "Afrika"
        case .northAmerica: return "Severní Amerika"
        case .southAmerica: return "Jižní Amerika"
        case .oceania: return "Austrálie a Oceánie"
        }
    }
}
struct Country: Codable, Identifiable, Equatable {
    let id: String
    let nameCs: String
    let nameEn: String
    let continent: Continent
    let capital: String
    let alternativeCapitals: [String]
    let flagAsset: String
    let notes: String?
    let status: String
    var acceptedCapitals: [String] { [capital] + alternativeCapitals }
}
struct Sea: Decodable, Identifiable, Equatable {
    let id: String
    let nameCs: String
    /// The first region is the default map for worldwide questions.
    let regions: [Continent]

    func mapRegion(for selection: Continent?, mergeAmericas: Bool = true) -> Continent? {
        guard let selection else { return regions.first }
        if !mergeAmericas { return regions.first { $0 == selection } }
        return regions.first { $0.seaSelection == selection.seaSelection }
    }
}

enum QuizSubject: Equatable {
    case mountainRange(MountainRange, Continent)
    case usState(USState)
    case country(Country)
    case sea(Sea, Continent)
    case river(River)
    case wonder(NaturalWonder)

    var id: String {
        switch self {
        case .mountainRange(let range, _): return range.id
        case .usState(let state): return state.id
        case .country(let country): return country.id
        case .sea(let sea, _): return sea.id
        case .river(let river): return river.id
        case .wonder(let wonder): return wonder.id
        }
    }

    var nameCs: String {
        switch self {
        case .mountainRange(let range, _): return range.nameCs
        case .usState(let state): return state.nameCs
        case .country(let country): return country.nameCs
        case .sea(let sea, _): return sea.nameCs
        case .river(let river): return river.nameCs
        case .wonder(let wonder): return wonder.nameCs
        }
    }

    var continent: Continent {
        switch self {
        case .mountainRange(_, let region): return region
        case .usState: return .northAmerica
        case .country(let country): return country.continent
        case .sea(_, let continent): return continent
        case .river(let river): return river.continent
        case .wonder(let wonder): return wonder.continent
        }
    }

    var country: Country? {
        if case .country(let country) = self { return country }
        return nil
    }
}

enum GameMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case capitals, flags, country, usStates, seas, rivers, naturalWonders, mountainRanges, aroundWorld
    var id: String { rawValue }
    var title: String {
        switch self { case .capitals: return "Hlavní města"; case .flags: return "Vlajky"; case .usStates: return "Státy USA"; case .country: return "Země"; case .seas: return "Moře"; case .rivers: return "Řeky"; case .mountainRanges: return "Pohoří"; case .naturalWonders: return "Přírodní divy"; case .aroundWorld: return "Kolem světa" }
    }
    var isPinQuiz: Bool { self == .rivers || self == .naturalWonders }
    var isMapQuiz: Bool { self == .mountainRanges || self == .usStates || self == .country || self == .seas || isPinQuiz }
    var continentChoices: [Continent] {
        self == .usStates ? [] : Continent.playable.filter { self != .seas || $0 == $0.seaSelection }
    }
    var minimumPoolCount: Int {
        switch self {
        case .mountainRanges, .usStates, .country, .rivers, .naturalWonders, .aroundWorld: return 1
        case .seas: return 2
        case .flags, .capitals: return 4
        }
    }
    var titleEn: String {
        switch self { case .capitals: return "Capital Cities"; case .flags: return "Flags"; case .usStates: return "US States"; case .country: return "Country"; case .seas: return "Seas"; case .rivers: return "Rivers"; case .mountainRanges: return "Mountain Ranges"; case .naturalWonders: return "Natural Wonders"; case .aroundWorld: return "Around the World" }
    }
    var icon: String {
        switch self { case .capitals: return "building.2.crop.circle"; case .flags: return "flag.circle"; case .usStates: return "map"; case .country: return "map.circle"; case .seas: return "water.waves"; case .rivers: return "point.topleft.down.to.point.bottomright.curvepath"; case .mountainRanges: return "mountain.2.circle"; case .naturalWonders: return "mountain.2"; case .aroundWorld: return "globe" }
    }
    var detail: String {
        switch self {
        case .capitals: return "Poznejte města, kde se rozhoduje."
        case .flags: return "Objevte svět podle jeho barev."
        case .usStates: return "Najděte 50 států Spojených států amerických."
        case .country: return "Poznejte státy na slepé mapě."
        case .seas: return "Poznejte moře na slepé mapě."
        case .rivers: return "Poznejte řeky podle jejich toku."
        case .naturalWonders: return "Objevte přírodní divy světa."
        case .mountainRanges: return "Poznejte horské systémy a regionální pohoří."
        case .aroundWorld: return "Střídejte hlavní města, vlajky, země a moře."
        }
    }
    var prompt: String {
        switch self {
        case .capitals: return "Jaké je hlavní město tohoto státu?"
        case .flags: return "Kterému státu patří tato vlajka?"
        case .usStates: return "Najdi na mapě stát"
        case .mountainRanges: return "Najdi na mapě pohoří"
        case .country: return "Která země je zvýrazněna na mapě?"
        case .seas: return "Které moře je zvýrazněno na mapě?"
        case .rivers: return "Klepněte na řeku na mapě."
        case .naturalWonders: return "Klepněte na přírodní div na mapě."
        case .aroundWorld: return "Kolem světa"
        }
    }
}
struct GameSettings: Codable, Equatable {
    static let allCountriesQuestionCount = -1
    static let questionCountChoices = [10, 20, 0, allCountriesQuestionCount]
    static func questionCountTitle(_ count: Int, mode: GameMode = .country) -> String {
        if count == allCountriesQuestionCount {
            switch mode {
            case .usStates, .mountainRanges: return "Všechny"
            case .seas: return "Všechna moře"
            case .rivers: return "Všechny řeky"
            case .naturalWonders: return "Všechny přírodní divy"
            case .aroundWorld: return "Všechny otázky"
            default: return "Všechny země"
            }
        }
        return count == 0 ? "Neomezeně" : "\(count) otázek"
    }
    var isAllCountries: Bool { questionCount == Self.allCountriesQuestionCount }
    var continent: Continent? = nil
    var mode: GameMode = .capitals
    /// Zero means unlimited; allCountriesQuestionCount resolves to the selected pool size.
    var questionCount: Int = 0
    var showCountryName: Bool = true
    var showMapAnswerAfterMiss: Bool = true
    var keepCompletedMapAreasHighlighted: Bool = true
    var riverDifficulty: RiverDifficulty = .all
    var mountainDifficulty: RiverDifficulty = .all
    func save(to defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(self) { defaults.set(data, forKey: "gameSettings") }
    }
    static func restore(from defaults: UserDefaults = .standard) -> GameSettings {
        guard let data = defaults.data(forKey: "gameSettings"), var value = try? JSONDecoder().decode(Self.self, from: data), questionCountChoices.contains(value.questionCount), value.continent?.isPlayable != false else { return Self() }
        if value.mode == .usStates { value.continent = nil }
        if value.mode == .seas { value.continent = value.continent?.seaSelection }
        return value
    }
}
extension GameSettings {
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        continent = try values.decodeIfPresent(Continent.self, forKey: .continent)
        mode = try values.decode(GameMode.self, forKey: .mode)
        questionCount = try values.decode(Int.self, forKey: .questionCount)
        showCountryName = try values.decode(Bool.self, forKey: .showCountryName)
        showMapAnswerAfterMiss = try values.decodeIfPresent(Bool.self, forKey: .showMapAnswerAfterMiss) ?? true
        keepCompletedMapAreasHighlighted = try values.decodeIfPresent(Bool.self, forKey: .keepCompletedMapAreasHighlighted) ?? true
        riverDifficulty = try values.decodeIfPresent(RiverDifficulty.self, forKey: .riverDifficulty) ?? .all
        mountainDifficulty = try values.decodeIfPresent(RiverDifficulty.self, forKey: .mountainDifficulty) ?? .all
    }
}
struct AnswerOption: Identifiable, Equatable {
    let id: String
    let text: String

    static func matching(_ query: String, in options: [AnswerOption]) -> [AnswerOption] {
        let locale = Locale(identifier: "cs_CZ")
        let folding: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
        let terms = query.folding(options: folding, locale: locale).split(whereSeparator: \.isWhitespace)
        guard !terms.isEmpty else { return options }
        return options.filter { option in
            let name = option.text.folding(options: folding, locale: locale)
            return terms.allSatisfy { name.contains($0) }
        }
    }
}
struct QuizQuestion: Identifiable, Equatable {
    let id: Int
    let mode: GameMode
    let subject: QuizSubject
    let options: [AnswerOption]
    let correctID: String
}
struct GameResult: Equatable {
    let answered: Int
    let correct: Int
    let elapsedTime: Duration?
    var incorrect: Int { answered - correct }
    var accuracy: Int { answered == 0 ? 0 : Int((Double(correct) / Double(answered) * 100).rounded()) }
}
enum QuizError: LocalizedError {
    case invalidData, invalidSettings, insufficientCountries, insufficientSeas, insufficientQuestions, insufficientAnswers
    var errorDescription: String? {
        switch self {
        case .invalidData: return "Databázi států se nepodařilo načíst."
        case .invalidSettings: return "Zvolte platný kontinent a počet otázek."
        case .insufficientCountries: return "Pro tento počet otázek není dostatek různých států. Zvolte 10 otázek, Všechny země nebo neomezenou hru."
        case .insufficientSeas: return "Pro tuto hru není v oblasti dostatek moří."
        case .insufficientQuestions: return "Pro zvolenou délku hry není v oblasti dostatek otázek."
        case .insufficientAnswers: return "Pro otázku nelze sestavit čtyři jednoznačné odpovědi."
        }
    }
}

extension Country {
    static func localizedOrder(_ lhs: Country, _ rhs: Country) -> Bool {
        let comparison=lhs.nameCs.compare(rhs.nameCs,options:[.caseInsensitive],range:nil,locale:Locale(identifier:"cs_CZ"))
        return comparison == .orderedSame ? lhs.id < rhs.id : comparison == .orderedAscending
    }
}
