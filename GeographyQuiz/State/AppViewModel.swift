import Foundation
import Combine

@MainActor
final class AppViewModel: ObservableObject {
    enum Screen: Equatable { case menu, quiz, results, profile }
    @Published var settings: GameSettings { didSet { settings.save() } }
    @Published private(set) var countries: [Country] = []
    @Published private(set) var session: QuizSession?
    @Published private(set) var screen: Screen = .menu
    @Published var error: String?
    @Published private(set) var countrySelection: String?
    @Published private(set) var profileState: ProfileState?
    @Published private(set) var profileError: String?
    private let preferredMapInteraction: MapAnswerInteraction
    private let injectedProfileRepository: (any ProfileRepository)?
    private var progression: ProgressionCoordinator?
    private var profileUpdates: AnyCancellable?
    var recordedRun: QuizSessionRecord? {
        guard session?.mapInteraction == .chooseName else { return nil }
        return progression?.current
    }
    var recordedAwards: [XPTransaction] {
        guard let id = recordedRun?.id else { return [] }
        return profileState?.ledger.filter { $0.id.sessionID == id } ?? []
    }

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
        guard let session, session.mapInteraction == .chooseName, session.question?.mode.isMapQuiz == true, !session.isFinished, session.selectedID == nil,
              let countrySelection else { return false }
        return session.question?.options.contains { $0.id==countrySelection } == true
    }
    func selectCountry(_ id: String?) {
        guard let session, session.mapInteraction == .chooseName, session.question?.mode.isMapQuiz == true, session.selectedID == nil, !session.isFinished else { return }
        countrySelection=session.question?.options.contains(where: { $0.id==id }) == true ? id : nil
    }
    func submitSelectedCountry() {
        guard canSubmitCountry, let countrySelection else { return }
        accept(countrySelection)
    }
    func submitMapTap(_ id: String, questionID: Int) {
        guard session?.mapInteraction == .tapMap, let context = countryQuestion,
              context.question.id == questionID, context.map.countryIDs.contains(id) else { return }
        accept(id)
    }

    private let testing = ProcessInfo.processInfo.arguments.contains("--ui-testing")

    private var sessionSeed: UInt64 {
        #if DEBUG
        let args=ProcessInfo.processInfo.arguments
        if testing, let index=args.firstIndex(of:"--quiz-seed"), args.indices.contains(index+1), let seed=UInt64(args[index+1]) { return seed }
        #endif
        return testing ? 42 : .random(in:.min ... .max)
    }
    init(profileRepository: (any ProfileRepository)? = nil, mapInteraction: MapAnswerInteraction = .tapMap) {
        #if DEBUG
        preferredMapInteraction = ProcessInfo.processInfo.arguments.contains("--legacy-map-answers") ? .chooseName : mapInteraction
        #else
        preferredMapInteraction = mapInteraction
        #endif
        injectedProfileRepository = profileRepository
        settings = ProcessInfo.processInfo.arguments.contains("--ui-testing") ? GameSettings() : GameSettings.restore()
        reload()
        normalizeQuestionCount()
        loadProfile()
        #if DEBUG && !SWIFT_PACKAGE
        prepareSnapshotIfRequested()
        #endif
    }
    var showsMapTapSettings: Bool { settings.mode.isMapQuiz && preferredMapInteraction == .tapMap }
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
    func loadProfile() {
        guard progression == nil else { return }
        do {
            let coordinator: ProgressionCoordinator
            if let injectedProfileRepository {
                coordinator = try ProgressionCoordinator(repository: injectedProfileRepository)
            } else if testing || ProcessInfo.processInfo.arguments.contains("--snapshot-game")
                        || ProcessInfo.processInfo.arguments.contains("--snapshot-results") {
                coordinator = try ProgressionCoordinator(repository: MemoryProfileRepository())
            } else {
                coordinator = try ProgressionCoordinator.applicationSupport()
            }
            progression = coordinator
            profileUpdates = coordinator.updates.sink { [weak self] value in self?.profileState = value }
            profileError = nil
        } catch {
            profileError = (error as? ProfileStoreError)?.localizedDescription ?? ProfileStoreError.unavailable.localizedDescription
        }
    }

    func openProfile() { screen = .profile }

    func editProfile(name: String, avatar: ProfileAvatar) throws {
        guard let progression else { throw ProfileStoreError.unavailable }
        try progression.edit(name: name, avatar: avatar)
    }

    func questionPresented(_ id: Int) {
        guard screen == .quiz, session?.mapInteraction == .chooseName, session?.selectedID == nil, session?.question?.id == id else { return }
        progression?.present(questionID: id)
    }

    func sceneFocusChanged(active: Bool) {
        do { try progression?.focusChanged(active: active) }
        catch { self.error = error.localizedDescription }
    }

    func start() {
        do {
            if (settings.mode == .country || settings.mode == .aroundWorld) && mapRepository == nil { mapRepository = try CountryMapRepository.load(countries:countries) }
            if (settings.mode == .seas || settings.mode == .aroundWorld) && seaMapRepository == nil { seaMapRepository = try SeaMapRepository.load() }
            let seed = sessionSeed
            let next = try QuizSession(countries: countries, seas: seas, settings: settings, seed: seed,
                                       mapInteraction: preferredMapInteraction)
            if next.mapInteraction == .tapMap {
                if screen == .quiz && session?.mapInteraction == .chooseName { try progression?.leave() }
            } else {
                try progression?.start(settings: next.settings, questionLimit: next.questionLimit, seed: seed)
            }
            countrySelection = nil
            session = next
            error = nil
            screen = .quiz
        } catch { self.error = error.localizedDescription }
    }
    func submit(_ id: String) {
        guard session?.question?.mode.isMapQuiz == false else { return }
        accept(id)
    }

    private func accept(_ id: String) {
        guard screen == .quiz, var updated = session, let question = updated.question, updated.submit(id) else { return }
        do {
            // The engine's accepted answer and its reward become visible only after the durable write.
            if updated.mapInteraction == .chooseName {
                try progression?.submit(question: question, selectedID: id, sequence: updated.answered)
            }
            session = updated
        } catch { self.error = error.localizedDescription }
    }
    func advance() {
        do {
            let previous=session?.question?.id
            try session?.advance()
            if previous != session?.question?.id || session?.isFinished == true { countrySelection=nil }
            if session?.isFinished == true { screen = .results }
        } catch { self.error = error.localizedDescription }
    }
    func finish() {
        guard screen == .quiz, closeRun() else { return }
        session?.finish()
        screen = .results
    }

    func home() {
        guard screen != .quiz || closeRun() else { return }
        session = nil
        countrySelection = nil
        screen = .menu
    }

    private func closeRun() -> Bool {
        guard session?.mapInteraction == .chooseName else { return true }
        do {
            try progression?.leave()
            return true
        } catch {
            self.error = error.localizedDescription
            return false
        }
    }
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
                                questionCount: args.contains("--snapshot-all") ? -1 : args.contains("--snapshot-20") ? 20
                                    : args.contains("--snapshot-results") || args.contains("--snapshot-10") ? 10 : 0)
        start()
        if args.contains("--snapshot-feedback"), let question = session?.question {
            if let wrong = question.options.first(where: { $0.id != question.correctID && (countryQuestion?.map.countryIDs.contains($0.id) ?? true) }) {
                submitSnapshotAnswer(wrong.id, question: question)
            }
        }
        if args.contains("--snapshot-results") {
            for index in 0..<10 {
                guard let question = session?.question else { break }
                let answer=index < 8 ? question.correctID : question.options.first { $0.id != question.correctID }!.id
                submitSnapshotAnswer(answer, question: question)
                advance()
            }
        }
    }
    private func submitSnapshotAnswer(_ id: String, question: QuizQuestion) {
        if session?.mapInteraction == .tapMap { submitMapTap(id, questionID: question.id) }
        else if question.mode.isMapQuiz { selectCountry(id); submitSelectedCountry() }
        else { submit(id) }
    }
    #endif

}
