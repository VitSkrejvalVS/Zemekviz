import Foundation
import Combine

@MainActor
final class AppViewModel: ObservableObject {
    enum Screen: Equatable { case menu, quiz, results }
    @Published var settings: GameSettings { didSet { settings.save() } }
    @Published private(set) var countries: [Country] = []
    @Published private(set) var session: QuizSession?
    @Published private(set) var screen: Screen = .menu
    @Published var error: String?
    @Published private(set) var countrySelection: String?
    private var mapRepository: CountryMapRepository?
    private var seaMapRepository: SeaMapRepository?
    @Published private(set) var seas: [Sea] = []
    var countryQuestion: CountryQuestionContext? {
        guard let question = session?.question, question.mode.isMapQuiz else { return nil }
        let region = question.subject.continent
        let map = question.mode == .seas ? try? seaMapRepository?.region(for: region) : try? mapRepository?.region(for: region)
        guard let map else { return nil }
        return try? CountryQuestionContext(question:question,map:map)
    }
    var canSubmitCountry: Bool {
        guard let session, session.question?.mode.isMapQuiz == true, !session.isFinished, session.selectedID == nil,
              let countrySelection else { return false }
        return session.question?.options.contains { $0.id==countrySelection } == true
    }
    func selectCountry(_ id: String?) {
        guard let session, session.question?.mode.isMapQuiz == true, session.selectedID == nil, !session.isFinished else { return }
        countrySelection=session.question?.options.contains(where: { $0.id==id }) == true ? id : nil
    }
    func submitSelectedCountry() {
        guard canSubmitCountry, let countrySelection else { return }
        session?.submit(countrySelection)
    }
    private let testing = ProcessInfo.processInfo.arguments.contains("--ui-testing")

    private var sessionSeed: UInt64 {
        #if DEBUG
        let args=ProcessInfo.processInfo.arguments
        if testing, let index=args.firstIndex(of:"--quiz-seed"), args.indices.contains(index+1), let seed=UInt64(args[index+1]) { return seed }
        #endif
        return testing ? 42 : .random(in:.min ... .max)
    }
    init() {
        settings = ProcessInfo.processInfo.arguments.contains("--ui-testing") ? GameSettings() : GameSettings.restore()
        reload()
        normalizeQuestionCount()
        #if DEBUG && !SWIFT_PACKAGE
        prepareSnapshotIfRequested()
        #endif
    }
    var poolCount: Int { count(for: settings.continent) }
    func count(for continent: Continent?) -> Int {
        if settings.mode == .aroundWorld {
            return MixedQuizEngine.poolCount(countries: countries, seas: seas, continent: continent)
        }
        if settings.mode == .seas {
            guard let continent else { return seas.count }
            return seas.filter { $0.mapRegion(for: continent) != nil }.count
        }
        return countries.filter { continent == nil || $0.continent == continent }.count
    }
    func countLabel(for continent: Continent?) -> String {
        let count = count(for: continent)
        if settings.mode == .aroundWorld { return "\(count) otázek" }
        if settings.mode == .seas { return "\(count) \((1...4).contains(count) ? "moře" : "moří")" }
        return "\(count) států"
    }
    func canUseCount(_ count: Int) -> Bool {
        let available = poolCount
        return GameSettings.questionCountChoices.contains(count) && available >= settings.mode.minimumPoolCount && count <= available
    }
    private func normalizeQuestionCount() {
        if !canUseCount(settings.questionCount) {
            settings.questionCount = canUseCount(10) ? 10 : GameSettings.allCountriesQuestionCount
        }
    }
    func selectMode(_ mode: GameMode) {
        var updated = settings
        if mode == .seas {
            updated.continent = updated.continent?.seaSelection
        } else if updated.mode == .seas && updated.continent == .northAmerica {
            updated.continent = nil
        }
        updated.mode = mode
        settings = updated
        normalizeQuestionCount()
    }
    func selectContinent(_ continent: Continent?) {
        settings.continent = settings.mode == .seas ? continent?.seaSelection : continent
        normalizeQuestionCount()
    }
    func reload() {
        do {
            countries = try CountryRepository.load()
            seas = try SeaMapRepository.loadCatalog()
            error = nil
        } catch { self.error = error.localizedDescription }
    }
    func start() {
        do {
            if (settings.mode == .country || settings.mode == .aroundWorld) && mapRepository == nil { mapRepository = try CountryMapRepository.load(countries:countries) }
            if (settings.mode == .seas || settings.mode == .aroundWorld) && seaMapRepository == nil { seaMapRepository = try SeaMapRepository.load() }
            countrySelection = nil
            session = try QuizSession(countries: countries, seas: seas, settings: settings, seed: sessionSeed)
            error = nil
            screen = .quiz
        } catch { self.error = error.localizedDescription }
    }
    func submit(_ id: String) { guard session?.question?.mode.isMapQuiz == false else { return }; session?.submit(id) }
    func advance() {
        do {
            let previous=session?.question?.id
            try session?.advance()
            if previous != session?.question?.id || session?.isFinished == true { countrySelection=nil }
            if session?.isFinished == true { screen = .results }
        } catch { self.error = error.localizedDescription }
    }
    func finish() { session?.finish(); screen = .results }
    func home() { session = nil; countrySelection=nil; screen = .menu }
    func playAgain() {
        if let session { settings = session.settings }
        start()
    }
    #if DEBUG && !SWIFT_PACKAGE
    /// Screenshot harness uses the real engine and session transitions, never mock data.
    private func prepareSnapshotIfRequested() {
        let args = ProcessInfo.processInfo.arguments
        guard args.contains("--snapshot-game") || args.contains("--snapshot-results") else { return }
        let regionIndex=args.firstIndex(of:"--snapshot-region")
        let region=regionIndex.flatMap { args.indices.contains($0+1) ? Continent(rawValue:args[$0+1]):nil }
        settings = GameSettings(continent: region ?? (args.contains("--snapshot-oceania") ? .oceania : nil),
                                mode: args.contains("--snapshot-seas") ? .seas : args.contains("--snapshot-country") ? .country : args.contains("--snapshot-flags") ? .flags : .capitals,
                                questionCount: args.contains("--snapshot-20") ? 20 : args.contains("--snapshot-results") ? 10 : 0)
        start()
        if args.contains("--snapshot-feedback"), let question = session?.question {
            if question.mode.isMapQuiz {
                selectCountry(question.options.first { $0.id != question.correctID }?.id); submitSelectedCountry()
            } else { submit(question.options.first { $0.id != question.correctID }!.id) }
        }
        if args.contains("--snapshot-results") {
            for index in 0..<10 {
                guard let question = session?.question else { break }
                let answer=index < 8 ? question.correctID : question.options.first { $0.id != question.correctID }!.id
                if question.mode.isMapQuiz { selectCountry(answer); submitSelectedCountry() }
                else { submit(answer) }
                advance()
            }
        }
    }
    #endif

}
