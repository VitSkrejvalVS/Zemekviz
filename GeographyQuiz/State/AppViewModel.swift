import Foundation
import Combine

@MainActor
final class AppViewModel: ObservableObject {
    enum Screen: Equatable { case menu, quiz, results, profile, mountainStudy }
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
        guard session != nil else { return nil }
        return progression?.current
    }
    var recordedAwards: [XPTransaction] {
        guard let id = recordedRun?.id else { return [] }
        return profileState?.ledger.filter { $0.id.sessionID == id } ?? []
    }

    private var mountainRepository: MountainRangeRepository?
    @Published private(set) var mountainRanges: [MountainRange] = []
    private var mountainTransition: Task<Void, Never>?
    private var mountainTransitionGeneration = UUID()
    private var mountainFeedbackPaused = false
    private let mountainFeedbackDelay: (Bool) -> Duration
    var mountainQuestion: CountryQuestionContext? {
        guard let question = session?.question, question.mode == .mountainRanges else { return nil }
        return try? mountainRepository?.context(for: question)
    }
    func mountainStudyContext(region: Continent, layer: Int) -> CountryQuestionContext? {
        try? mountainRepository?.studyContext(region: region, layer: layer)
    }
    private func prepareMountains() throws {
        if mapRepository == nil { mapRepository = try CountryMapRepository.load(countries: countries) }
        if mountainRepository == nil, let mapRepository {
            mountainRepository = try MountainRangeRepository.load(ranges: mountainRanges, land: mapRepository)
        }
    }
    func openMountainStudy() {
        do {
            try prepareMountains()
            screen = .mountainStudy
        } catch { self.error = error.localizedDescription }
    }
    private var usStateRepository: USStateRepository?
    @Published private(set) var usStates: [USState] = []
    private var mapRepository: CountryMapRepository?
    private var seaMapRepository: SeaMapRepository?
    private var riverRepository: RiverRepository?
    private var wonderRepository: NaturalWonderRepository?
    @Published private(set) var wonders: [NaturalWonder] = []
    var wonderQuestion: NaturalWonderQuestionContext? {
        guard let question = session?.question, question.mode == .naturalWonders,
              let map = try? wonderRepository?.region(for: question.subject.continent) else { return nil }
        return try? NaturalWonderQuestionContext(question: question, map: map)
    }
    @Published private(set) var rivers: [River] = []
    var riverQuestion: RiverQuestionContext? {
        guard let question = session?.question, question.mode == .rivers,
              let map = try? riverRepository?.region(for: question.subject.continent) else { return nil }
        return try? RiverQuestionContext(question: question, map: map, difficulty: session?.settings.riverDifficulty ?? .all)
    }
    @Published private(set) var seas: [Sea] = []
    var countryQuestion: CountryQuestionContext? {
        guard let question = session?.question, question.mode.isMapQuiz, !question.mode.isPinQuiz else { return nil }
        let region = question.subject.continent
        let map: CountryMapRegion?
        switch question.mode {
        case .usStates: map = usStateRepository?.map
        case .seas: map = try? seaMapRepository?.region(for: region)
        default: map = try? mapRepository?.region(for: region)
        }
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
        guard let session, session.mapInteraction == .tapMap, let question = session.question,
              question.id == questionID, question.options.contains(where: { $0.id == id }) else { return }
        if question.mode == .mountainRanges {
            guard mountainQuestion?.map.countryIDs.contains(id) == true else { return }
        } else if question.mode == .naturalWonders {
            guard wonderQuestion?.eligibleIDs.contains(id) == true else { return }
        } else if question.mode == .rivers {
            guard riverQuestion?.eligibleIDs.contains(id) == true else { return }
        } else {
            guard countryQuestion?.map.countryIDs.contains(id) == true else { return }
        }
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
    init(profileRepository: (any ProfileRepository)? = nil, mapInteraction: MapAnswerInteraction = .tapMap,
         mountainFeedbackDelay: @escaping (Bool) -> Duration = { $0 ? .milliseconds(900) : .milliseconds(1500) }) {
        self.mountainFeedbackDelay = mountainFeedbackDelay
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
    var showsMapTapSettings: Bool { settings.mode != .mountainRanges && settings.mode != .usStates && (settings.mode.isPinQuiz || (settings.mode.isMapQuiz && preferredMapInteraction == .tapMap)) }
    var poolCount: Int { count(for: settings.continent) }
    func count(for continent: Continent?) -> Int {
        if settings.mode == .mountainRanges { return mountainRanges.filter { $0.matches(region: continent, difficulty: settings.mountainDifficulty) }.count }
        if settings.mode == .usStates { return usStates.count }
        if settings.mode == .naturalWonders { return wonders.filter { continent == nil || $0.continent == continent }.count }
        if settings.mode == .rivers {
            return rivers.filter { (continent == nil || $0.continent == continent) && settings.riverDifficulty.includes($0) }.count
        }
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
        if settings.mode == .mountainRanges { return "\(count) pohoří" }
        if settings.mode == .aroundWorld { return "\(count) otázek" }
        if settings.mode == .naturalWonders { return "\(count) \(count == 1 ? "přírodní div" : (2...4).contains(count) ? "přírodní divy" : "přírodních divů")" }
        if settings.mode == .rivers { return "\(count) \(count == 1 ? "řeka" : (2...4).contains(count) ? "řeky" : "řek")" }
        if settings.mode == .seas { return "\(count) \((1...4).contains(count) ? "moře" : "moří")" }
        return "\(count) států"
    }
    func canUseCount(_ count: Int) -> Bool {
        let available = poolCount
        return GameSettings.questionCountChoices.contains(count) && available >= settings.mode.minimumPoolCount && count <= available
    }
    func selectMountainDifficulty(_ difficulty: RiverDifficulty) {
        settings.mountainDifficulty = difficulty
        normalizeQuestionCount()
    }
    func selectRiverDifficulty(_ difficulty: RiverDifficulty) {
        settings.riverDifficulty = difficulty
        normalizeQuestionCount()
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
        if mode == .usStates { updated.continent = nil }
        updated.mode = mode
        settings = updated
        normalizeQuestionCount()
    }
    func selectContinent(_ continent: Continent?) {
        settings.continent = settings.mode == .usStates ? nil : settings.mode == .seas ? continent?.seaSelection : continent
        normalizeQuestionCount()
    }
    func reload() {
        do {
            countries = try CountryRepository.load()
            seas = try SeaMapRepository.loadCatalog()
            rivers = try RiverRepository.loadCatalog()
            wonders = try NaturalWonderRepository.loadCatalog()
            usStates = try USStateRepository.loadCatalog()
            mountainRanges = try MountainRangeRepository.loadCatalog()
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
        guard screen == .quiz, session?.selectedID == nil, session?.question?.id == id else { return }
        progression?.present(questionID: id)
    }

    func sceneFocusChanged(active: Bool) {
        setMountainFeedbackPaused(!active)
        do { try progression?.focusChanged(active: active) }
        catch { self.error = error.localizedDescription }
    }

    func start() {
        cancelMountainTransition()
        mountainFeedbackPaused = false
        do {
            if settings.mode == .mountainRanges { try prepareMountains() }
            if (settings.mode == .country || settings.mode == .aroundWorld) && mapRepository == nil { mapRepository = try CountryMapRepository.load(countries:countries) }
            if (settings.mode == .seas || settings.mode == .aroundWorld) && seaMapRepository == nil { seaMapRepository = try SeaMapRepository.load() }
            if settings.mode == .rivers {
                if riverRepository == nil { riverRepository = try RiverRepository.load(countries: countries) }
                try riverRepository?.validate(eligible: rivers.filter { (settings.continent == nil || $0.continent == settings.continent) && settings.riverDifficulty.includes($0) })
            }
            if settings.mode == .naturalWonders {
                if wonderRepository == nil { wonderRepository = try NaturalWonderRepository.load(countries: countries) }
                try wonderRepository?.validate(selection: settings.continent)
            }
            if settings.mode == .usStates, usStateRepository == nil { usStateRepository = try USStateRepository.load(states: usStates) }
            let seed = sessionSeed
            let next = try QuizSession(countries: countries, seas: seas, rivers: rivers, wonders: wonders, usStates: usStates, mountainRanges: mountainRanges, settings: settings, seed: seed,
                                       mapInteraction: preferredMapInteraction)
            try progression?.start(settings: next.settings, questionLimit: next.questionLimit, seed: seed)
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
            try progression?.submit(question: question, selectedID: id, sequence: updated.answered,
                                    isLastQuestion: updated.isLastQuestion)
            session = updated
            if question.mode == .mountainRanges { scheduleMountainTransition() }
        } catch { self.error = error.localizedDescription }
    }
    func advance() {
        cancelMountainTransition()
        do {
            let previous=session?.question?.id
            try session?.advance()
            if previous != session?.question?.id || session?.isFinished == true { countrySelection=nil }
            if session?.isFinished == true { screen = .results }
        } catch { self.error = error.localizedDescription }
    }
    func finish() {
        cancelMountainTransition()
        guard screen == .quiz, closeRun() else { return }
        session?.finish()
        screen = .results
    }

    func home() {
        cancelMountainTransition()
        guard screen != .quiz || closeRun() else { return }
        session = nil
        countrySelection = nil
        screen = .menu
    }

    private func cancelMountainTransition() {
        mountainTransition?.cancel()
        mountainTransition = nil
        mountainTransitionGeneration = UUID()
    }
    func setMountainFeedbackPaused(_ paused: Bool) {
        mountainFeedbackPaused = paused
        if paused { cancelMountainTransition() }
        else if session?.settings.mode == .mountainRanges, session?.selectedID != nil, screen == .quiz {
            scheduleMountainTransition()
        }
    }
    private func scheduleMountainTransition() {
        cancelMountainTransition()
        guard !mountainFeedbackPaused, screen == .quiz, let session,
              session.settings.mode == .mountainRanges, let question = session.question,
              let selectedID = session.selectedID else { return }
        let generation = mountainTransitionGeneration
        let delay = mountainFeedbackDelay(selectedID == question.correctID)
        mountainTransition = Task { [weak self] in
            do { try await Task.sleep(for: delay) } catch { return }
            guard !Task.isCancelled, let self, self.screen == .quiz,
                  self.mountainTransitionGeneration == generation,
                  self.session?.question?.id == question.id, self.session?.selectedID == selectedID else { return }
            self.advance()
        }
    }

    private func closeRun() -> Bool {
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
                                mode: args.contains("--snapshot-wonders") ? .naturalWonders : args.contains("--snapshot-rivers") ? .rivers : args.contains("--snapshot-seas") ? .seas : args.contains("--snapshot-country") ? .country : args.contains("--snapshot-flags") ? .flags : .capitals,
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
