import Foundation
import Combine

@MainActor
final class ProgressionCoordinator {
    private struct QuestionTimer {
        let id: Int
        var startedAt: ContinuousClock.Instant?
        var accumulated: Duration = .zero
        var firstStartedAt: ContinuousClock.Instant?

        func milliseconds(at now: ContinuousClock.Instant) -> Int64? {
            guard firstStartedAt != nil else { return nil }
            return (accumulated + (startedAt?.duration(to: now) ?? .zero)).progressionMilliseconds
        }
    }

    @MainActor
    final class Store {
        private let repository: any ProfileRepository
        @Published private(set) var state: ProfileState

        init(repository: any ProfileRepository, wallNow: () -> Date = { Date() }) throws {
            self.repository = repository
            if var saved = try repository.load() {
                var recovered = false
                for index in saved.sessions.indices where saved.sessions[index].status == .inProgress {
                    var run = saved.sessions[index]
                    run.status = .interrupted
                    run.wasInterrupted = true
                    run.segmentInterrupted = true
                    run.endedAt = run.lastObservedAt
                    ProgressionCoordinator.award(run: &run, ledger: &saved.ledger, completed: false, date: run.lastObservedAt)
                    run.endingLifetimeXP = saved.lifetimeXP
                    saved.sessions[index] = run
                    recovered = true
                }
                if recovered { try repository.save(saved) }
                state = saved
            } else {
                let initial = ProfileState(createdAt: wallNow())
                try repository.save(initial)
                state = initial
            }
        }

        func commit(_ updated: ProfileState) throws {
            do { try repository.save(updated) }
            catch { throw ProfileStoreError.unavailable }
            state = updated
        }
    }

    private static var appStore: Store?
    static func applicationSupport() throws -> ProgressionCoordinator {
        if let appStore { return ProgressionCoordinator(store: appStore) }
        let store = try Store(repository: JSONProfileRepository.applicationSupport())
        appStore = store
        return ProgressionCoordinator(store: store)
    }

    private let store: Store
    private let references: TimingReferences
    private let now: () -> ContinuousClock.Instant
    private let wallNow: () -> Date
    var state: ProfileState { store.state }
    var updates: Published<ProfileState>.Publisher { store.$state }
    private(set) var sessionID: UUID?
    private var origin: ContinuousClock.Instant?
    private var timer: QuestionTimer?
    private var isActive = true
    private var pendingInterruption = false

    convenience init(repository: any ProfileRepository, references: TimingReferences = .initial,
                     now: @escaping () -> ContinuousClock.Instant = { .now }, wallNow: @escaping () -> Date = { Date() }) throws {
        try self.init(store: Store(repository: repository, wallNow: wallNow), references: references,
                      now: now, wallNow: wallNow)
    }

    init(store: Store, references: TimingReferences = .initial,
         now: @escaping () -> ContinuousClock.Instant = { .now }, wallNow: @escaping () -> Date = { Date() }) {
        self.store = store
        self.references = references
        self.now = now
        self.wallNow = wallNow
    }

    func edit(name: String, avatar: ProfileAvatar) throws {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, clean.count <= 32, clean.rangeOfCharacter(from: .newlines) == nil else {
            throw ProfileStoreError.invalidName
        }
        var updated = state
        updated.player.displayName = clean
        updated.player.avatar = avatar
        try store.commit(updated)
    }

    func start(settings: GameSettings, questionLimit: Int, seed: UInt64, style: GameplayStyle = .standard) throws {
        guard let length = QuizLength(rawValue: settings.questionCount) else { throw ProfileStoreError.invalidSession }
        let date = wallNow()
        let start = now()
        let configuration = RunConfiguration(mode: settings.mode, selectedRegion: settings.continent, length: length,
                                             questionLimit: questionLimit,
                                             riverDifficulty: settings.mode == .rivers ? settings.riverDifficulty : nil,
                                             mountainDifficulty: settings.mode == .mountainRanges ? settings.mountainDifficulty : nil,
                                             showsCountryName: settings.mode == .capitals || settings.mode == .aroundWorld
                                                 ? settings.showCountryName : nil,
                                             style: style, timingPolicy: style.timingPolicy,
                                             rulesVersion: RunConfiguration.currentRules, datasetID: settings.mode == .mountainRanges ? "gmba-v2-standard-mountains-v1" : settings.mode == .usStates ? "us-states-census2024-v1" : RunConfiguration.currentDataset,
                                             xpPolicyVersion: XPPolicy.version, referenceVersion: references.version)
        let run = QuizSessionRecord(id: UUID(), configuration: configuration, seed: seed,
                                    createdAt: date, lastObservedAt: date,
                                    segmentInterrupted: !isActive, wasInterrupted: !isActive)
        var updated = state
        if let index = currentIndex, updated.sessions[index].status == .inProgress {
            var previous = updated.sessions[index]
            previous.segmentInterrupted = previous.segmentInterrupted || pendingInterruption
            previous.wasInterrupted = previous.wasInterrupted || pendingInterruption
            Self.close(run: &previous, ledger: &updated.ledger, date: date)
            previous.endingLifetimeXP = updated.lifetimeXP
            updated.sessions[index] = previous
        }
        updated.sessions.append(run)
        try store.commit(updated)
        sessionID = run.id
        origin = start
        timer = nil
        pendingInterruption = false
    }

    private var currentIndex: Int? {
        guard let sessionID else { return nil }
        return state.sessions.firstIndex { $0.id == sessionID }
    }

    var current: QuizSessionRecord? {
        currentIndex.map { state.sessions[$0] }
    }

    func present(questionID: Int) {
        guard let run = current, run.status == .inProgress, timer?.id != questionID else { return }
        let instant = isActive ? now() : nil
        timer = QuestionTimer(id: questionID, startedAt: instant, firstStartedAt: instant)
    }

    func focusChanged(active: Bool) throws {
        guard isActive != active else { return }
        isActive = active
        let instant = now()
        if active {
            if timer != nil {
                timer?.startedAt = instant
                if timer?.firstStartedAt == nil { timer?.firstStartedAt = instant }
            }
            return
        }
        if let start = timer?.startedAt {
            timer?.accumulated += start.duration(to: instant)
            timer?.startedAt = nil
        }
        guard current?.status == .inProgress else { return }
        pendingInterruption = true
        try updateCurrent { run, _, date in run.lastObservedAt = date }
    }

    func submit(question: QuizQuestion, selectedID: String, sequence: Int, isLastQuestion: Bool? = nil) throws {
        let instant = now()
        guard let run = current, run.status == .inProgress, sequence == run.attempts.count + 1,
              let selected = question.options.first(where: { $0.id == selectedID }),
              let correct = question.options.first(where: { $0.id == question.correctID })
        else { throw ProfileStoreError.invalidSession }

        let activeMs = timer?.id == question.id ? timer?.milliseconds(at: instant) : nil
        let timingStart = timer?.id == question.id ? timer?.firstStartedAt : nil
        try updateCurrent { run, ledger, date in
            let attempt = QuestionAttemptRecord(id: UUID(), sessionID: run.id, sequence: sequence, mode: question.mode,
                                                subjectID: question.subject.id, subjectName: question.subject.nameCs,
                                                region: question.subject.continent, selectedID: selectedID, selectedText: selected.text,
                                                correctID: question.correctID, correctText: correct.text, activeMs: activeMs,
                                                referenceMs: references.milliseconds(mode: question.mode, region: question.subject.continent),
                                                segmentInterruptedAtSubmission: run.segmentInterrupted, submittedAt: date)
            run.attempts.append(attempt)
            run.lastObservedAt = date
            if let origin {
                if sequence == 1, let timingStart { run.timedStartOffsetMs = origin.duration(to: timingStart).progressionMilliseconds }
                run.timedEndOffsetMs = origin.duration(to: instant).progressionMilliseconds
            }

            // Map completion can take extra attempts when missed areas are retried.
            let finished = isLastQuestion ?? (run.configuration.questionLimit > 0 && sequence == run.configuration.questionLimit)
            if finished {
                run.status = .completed
                run.endedAt = date
            }
            if finished || (run.configuration.length.usesCheckpoints && sequence - run.awardedThrough == XPPolicy.checkpoint) {
                Self.award(run: &run, ledger: &ledger, completed: true, date: date)
            }
        }
        timer = nil
    }

    func leave() throws {
        guard current?.status == .inProgress else { return }
        try updateCurrent(Self.close)
        timer = nil
    }

    private static func close(run: inout QuizSessionRecord, ledger: inout [XPTransaction], date: Date) {
        run.status = run.configuration.length == .unlimited ? .endedByUser : .abandoned
        run.endedAt = date
        run.lastObservedAt = date
        award(run: &run, ledger: &ledger, completed: false, date: date)
    }

    private func updateCurrent(_ update: (inout QuizSessionRecord, inout [XPTransaction], Date) -> Void) throws {
        guard let index = currentIndex else { throw ProfileStoreError.invalidSession }
        var updated = state
        var run = updated.sessions[index]
        if pendingInterruption {
            run.segmentInterrupted = true
            run.wasInterrupted = true
        }
        update(&run, &updated.ledger, wallNow())
        if run.status != .inProgress { run.endingLifetimeXP = updated.lifetimeXP }
        updated.sessions[index] = run
        try store.commit(updated)
        pendingInterruption = false
    }

    private static func award(run: inout QuizSessionRecord, ledger: inout [XPTransaction], completed: Bool, date: Date) {
        let attempts = run.attempts.dropFirst(run.awardedThrough)
        guard let first = attempts.first, let last = attempts.last else { return }
        let key = XPTransaction.Key(sessionID: run.id, segmentIndex: run.nextSegmentIndex,
                                    policyVersion: run.configuration.xpPolicyVersion)
        guard !ledger.contains(where: { $0.id == key }) else { return }

        let active = attempts.allSatisfy(\.hasValidTiming) ? attempts.compactMap(\.activeMs).reduce(0, +) : nil
        let reference = attempts.allSatisfy(\.hasValidReference) ? attempts.compactMap(\.referenceMs).reduce(0, +) : nil
        let eligible = !run.segmentInterrupted && (active ?? 0) > 0 && (reference ?? 0) > 0
        let breakdown = XPPolicy.award(answers: attempts.count, correct: attempts.filter(\.isCorrect).count,
                                       completed: completed, activeMs: active, referenceMs: reference, eligible: eligible)
        if breakdown.total > 0 {
            ledger.append(.init(id: key, createdAt: date, firstSequence: first.sequence, lastSequence: last.sequence,
                                completed: completed, activeMs: active, referenceMs: reference,
                                referenceVersion: run.configuration.referenceVersion,
                                speedEligible: completed && attempts.count >= XPPolicy.checkpoint && eligible, breakdown: breakdown))
            run.nextSegmentIndex += 1
        }
        run.awardedThrough = last.sequence
        run.segmentInterrupted = false
    }
}
