import Foundation

/// SplitMix64 gives repeatable tests; production seeds use system randomness.
struct QuizRandom: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}
/// A new mode supplies a strategy without changing scoring or session state.
protocol QuestionStrategy {
    func answer(for country: Country) -> String
    func isEligible(_ candidate: Country, for country: Country) -> Bool
}
struct CapitalStrategy: QuestionStrategy {
    func answer(for country: Country) -> String { country.capital }
    func isEligible(_ candidate: Country, for country: Country) -> Bool {
        let own = Set(country.acceptedCapitals.map { $0.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "cs")) })
        let other = Set(candidate.acceptedCapitals.map { $0.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "cs")) })
        return own.isDisjoint(with: other)
    }
}
struct FlagStrategy: QuestionStrategy {
    func answer(for country: Country) -> String { country.nameCs }
    func isEligible(_ candidate: Country, for country: Country) -> Bool { candidate.id != country.id }
}
protocol QuizQuestionSource {
    var questionLimit: Int { get }
    mutating func nextQuestion() throws -> QuizQuestion
}

struct QuizEngine: QuizQuestionSource {
    private let countries: [Country]
    private let eligible: [QuizSubject]
    private let seas: [Sea]
    private let rivers: [River]
    private let wonders: [NaturalWonder]
    private let usStates: [USState]
    private let mountainRanges: [MountainRange]
    private let strategy: any QuestionStrategy
    private var random: QuizRandom
    private var pool: [QuizSubject] = []
    private var lastID: String?
    private var sequence = 0
    private let settings: GameSettings
    private var regionalPools: [Continent: [QuizSubject]] = [:]
    private var lastRegionalID: [Continent: String] = [:]

    var questionLimit: Int { settings.isAllCountries ? eligible.count : settings.questionCount }

    init(countries: [Country], seas: [Sea] = [], rivers: [River] = [], wonders: [NaturalWonder] = [], usStates: [USState] = [], mountainRanges: [MountainRange] = [], settings: GameSettings, seed: UInt64 = .random(in: .min ... .max),
         mergeAmericanSeas: Bool = true) throws {
        guard settings.mode != .aroundWorld, GameSettings.questionCountChoices.contains(settings.questionCount),
              settings.continent?.isPlayable != false else { throw QuizError.invalidSettings }
        let eligible: [QuizSubject]
        let poolError: QuizError
        if settings.mode == .mountainRanges {
            eligible = mountainRanges.compactMap { range in
                guard range.matches(region: settings.continent, difficulty: settings.mountainDifficulty),
                      let region = range.mapRegion(for: settings.continent) else { return nil }
                return .mountainRange(range, region)
            }
            poolError = .insufficientQuestions
        } else if settings.mode == .usStates {
            eligible = usStates.map(QuizSubject.usState)
            poolError = .insufficientQuestions
        } else if settings.mode == .naturalWonders {
            eligible = wonders.filter { settings.continent == nil || $0.continent == settings.continent }.map(QuizSubject.wonder)
            poolError = .insufficientQuestions
        } else if settings.mode == .rivers {
            eligible = rivers.filter { (settings.continent == nil || $0.continent == settings.continent) && settings.riverDifficulty.includes($0) }.map(QuizSubject.river)
            poolError = .insufficientQuestions
        } else if settings.mode == .seas {
            eligible = seas.compactMap { sea in
                guard let region = sea.mapRegion(for: settings.continent, mergeAmericas: mergeAmericanSeas) else { return nil }
                return .sea(sea, region)
            }
            poolError = .insufficientSeas
        } else {
            eligible = countries.filter {
                $0.continent.isPlayable && (settings.continent == nil || $0.continent == settings.continent)
            }.map(QuizSubject.country)
            poolError = .insufficientCountries
        }
        guard eligible.count >= settings.mode.minimumPoolCount, settings.questionCount <= eligible.count else { throw poolError }
        self.settings = settings
        self.countries = countries
        self.seas = seas
        self.rivers = rivers
        self.wonders = wonders
        self.usStates = usStates
        self.mountainRanges = mountainRanges
        self.eligible = eligible
        self.strategy = settings.mode == .capitals ? CapitalStrategy() : FlagStrategy()
        self.random = QuizRandom(seed: seed)
        // Validate up front so starting never leads to an unanswerable session.
        for country in eligible.compactMap(\.country) where !settings.mode.isMapQuiz {
            guard Set(candidates(for: country).map { strategy.answer(for: $0) }).count >= 3 else { throw QuizError.insufficientAnswers }
        }
    }
    private func candidates(for country: Country) -> [Country] {
        countries.filter { $0.continent == country.continent && $0.id != country.id && strategy.isEligible($0, for: country) }
    }
    mutating func nextQuestion() throws -> QuizQuestion {
        if pool.isEmpty {
            if (settings.mode == .country || settings.mode.isPinQuiz) && settings.continent == nil && !settings.isAllCountries {
                refillBalancedPool()
            } else {
                pool = eligible.shuffled(using: &random)
            }
            if pool.count > 1 && pool.last?.id == lastID { pool.swapAt(0, pool.count - 1) }
        }
        guard let subject = pool.popLast() else { throw QuizError.insufficientCountries }
        if settings.mode.isMapQuiz {
            let options: [AnswerOption]
            switch subject {
            case .mountainRange(let range, let region):
                options = MountainRange.selectableLayer(catalog: mountainRanges, region: region, layer: range.layer)
                    .map { AnswerOption(id: $0.id, text: $0.nameCs) }
            case .usState:
                options = usStates.map { AnswerOption(id: $0.id, text: $0.nameCs) }.sorted {
                    $0.text.compare($1.text, locale: Locale(identifier: "cs_CZ")) == .orderedAscending
                }
            case .country(let country):
                options = countries.filter { $0.continent == country.continent }.sorted(by: Country.localizedOrder)
                    .map { AnswerOption(id: $0.id, text: $0.nameCs) }
            case .wonder(let wonder):
                options = wonders.filter { $0.continent == wonder.continent }
                    .map { AnswerOption(id: $0.id, text: $0.nameCs) }.sorted { $0.id < $1.id }
            case .river(let river):
                options = rivers.filter { $0.continent == river.continent && settings.riverDifficulty.includes($0) }
                    .map { AnswerOption(id: $0.id, text: $0.nameCs) }
                    .sorted { $0.id < $1.id }
            case .sea(_, let region):
                let locale = Locale(identifier: "cs_CZ")
                options = seas.filter { $0.mapRegion(for: region) != nil }.sorted {
                    $0.nameCs.compare($1.nameCs, options: .caseInsensitive, locale: locale) == .orderedAscending
                }.map { AnswerOption(id: $0.id, text: $0.nameCs) }
            }
            lastID = subject.id
            sequence += 1
            return QuizQuestion(id: sequence, mode: settings.mode, subject: subject, options: options, correctID: subject.id)
        }
        guard let country = subject.country else { throw QuizError.invalidSettings }
        var used = Set([strategy.answer(for: country)])
        let distractors = candidates(for: country).shuffled(using: &random).filter { used.insert(strategy.answer(for: $0)).inserted }.prefix(3)
        guard distractors.count == 3 else { throw QuizError.insufficientAnswers }
        let options = ([country] + distractors).map { AnswerOption(id: $0.id, text: strategy.answer(for: $0)) }.shuffled(using: &random)
        lastID = country.id
        sequence += 1
        return QuizQuestion(id: sequence, mode: settings.mode, subject: subject, options: options, correctID: country.id)
    }
    private mutating func regionalCountry(_ region: Continent) -> QuizSubject? {
        var remaining=regionalPools[region] ?? []
        if remaining.isEmpty {
            remaining=eligible.filter { $0.continent==region }.shuffled(using:&random)
            if remaining.count > 1 && remaining.last?.id==lastRegionalID[region] { remaining.swapAt(0,remaining.count-1) }
        }
        let country=remaining.popLast()
        regionalPools[region]=remaining; lastRegionalID[region]=country?.id
        return country
    }
    private mutating func refillBalancedPool() {
        let regions=Continent.playable.filter { region in eligible.contains { $0.continent==region } }.shuffled(using:&random)
        guard !regions.isEmpty else { return }
        // Finite quizzes allocate floor(n/r) to each region, randomizing the remainder.
        // Unlimited quizzes use one country per region in each randomized round.
        let count=settings.questionCount==0 ? regions.count : settings.questionCount
        let base=count/regions.count, extras=count%regions.count
        var round: [QuizSubject]=[]
        for (index,region) in regions.enumerated() {
            for _ in 0..<(base+(index<extras ? 1:0)) {
                if let country=regionalCountry(region) { round.append(country) }
            }
        }
        pool=round.shuffled(using:&random)
        if settings.questionCount==0, pool.count>1,
           let lastID, let previous=eligible.first(where: { $0.id==lastID }), pool.last?.continent==previous.continent {
            pool.swapAt(0,pool.count-1)
        }
    }

}

struct MixedQuizEngine: QuizQuestionSource {
    private static let modes: [GameMode] = [.capitals, .flags, .country, .seas]
    let questionLimit: Int
    private var engines: [GameMode: QuizEngine] = [:]
    private let poolSizes: [GameMode: Int]
    private var remaining: [GameMode: Int]
    private var random: QuizRandom
    private var round: [GameMode] = []
    private var lastMode: GameMode?
    private var sequence = 0

    private static func counts(countries: [Country], seas: [Sea], continent: Continent?) -> [GameMode: Int] {
        let countriesCount = countries.filter { continent == nil || $0.continent == continent }.count
        let seasCount = seas.filter { $0.mapRegion(for: continent, mergeAmericas: false) != nil }.count
        return Dictionary(uniqueKeysWithValues: modes.compactMap { mode in
            let count = mode == .seas ? seasCount : countriesCount
            return count >= mode.minimumPoolCount ? (mode, count) : nil
        })
    }

    static func poolCount(countries: [Country], seas: [Sea], continent: Continent?) -> Int {
        counts(countries: countries, seas: seas, continent: continent).values.reduce(0, +)
    }

    init(countries: [Country], seas: [Sea], settings: GameSettings, seed: UInt64) throws {
        guard GameSettings.questionCountChoices.contains(settings.questionCount),
              settings.continent?.isPlayable != false else { throw QuizError.invalidSettings }
        let sizes = Self.counts(countries: countries, seas: seas, continent: settings.continent)
        let total = sizes.values.reduce(0, +)
        guard total > 0, settings.questionCount <= total else { throw QuizError.insufficientQuestions }
        questionLimit = settings.isAllCountries ? total : settings.questionCount
        poolSizes = sizes
        remaining = sizes
        random = QuizRandom(seed: seed)
        for mode in Self.modes where sizes[mode] != nil {
            var moduleSettings = settings
            moduleSettings.mode = mode
            // Each module shuffles its complete pool, including country maps in worldwide play.
            moduleSettings.questionCount = GameSettings.allCountriesQuestionCount
            engines[mode] = try QuizEngine(countries: countries, seas: seas, settings: moduleSettings,
                                           seed: random.next(), mergeAmericanSeas: false)
        }
    }

    mutating func nextQuestion() throws -> QuizQuestion {
        if round.isEmpty {
            if remaining.values.allSatisfy({ $0 == 0 }) { remaining = poolSizes }
            round = Self.modes.filter { remaining[$0, default: 0] > 0 }.shuffled(using: &random)
            if round.count > 1, round.last == lastMode { round.swapAt(0, round.count - 1) }
        }
        guard let mode = round.popLast(), let question = try engines[mode]?.nextQuestion() else {
            throw QuizError.insufficientQuestions
        }
        remaining[mode, default: 0] -= 1
        lastMode = mode
        sequence += 1
        return QuizQuestion(id: sequence, mode: question.mode, subject: question.subject,
                            options: question.options, correctID: question.correctID)
    }
}
