import Foundation

struct StatisticsFilter: Sendable {
    var mode: GameMode?
    var region: Continent?
    var length: QuizLength?

    func includes(_ session: QuizSessionRecord) -> Bool {
        guard length == nil || session.configuration.length == length else { return false }
        if mode == .aroundWorld && session.configuration.mode != .aroundWorld { return false }
        if mode == nil && region == nil { return true }
        if session.attempts.contains(where: includes) { return true }
        // A zero-answer session still counts in its own configured category.
        return session.attempts.isEmpty
            && (mode == nil || mode == session.configuration.mode)
            && (region == nil || region == session.configuration.selectedRegion
                || (session.configuration.mode == .seas && region?.seaSelection == session.configuration.selectedRegion))
    }

    func includes(_ attempt: QuestionAttemptRecord) -> Bool {
        (mode == nil || mode == .aroundWorld || mode == attempt.mode)
            && (region == nil || region == attempt.region)
    }
}

struct AnswerStatistics: Sendable {
    let answered: Int
    let correct: Int
    let timedCount: Int
    let averageMs: Int64?
    var accuracy: Double? { answered == 0 ? nil : Double(correct) / Double(answered) }

    init(_ attempts: [QuestionAttemptRecord]) {
        answered = attempts.count
        correct = attempts.filter(\.isCorrect).count
        let timings = attempts.filter(\.hasValidTiming).compactMap(\.activeMs)
        timedCount = timings.count
        averageMs = timings.isEmpty ? nil : timings.reduce(0, +) / Int64(timings.count)
    }

    static func streak(_ attempts: [QuestionAttemptRecord], matching filter: StatisticsFilter = .init()) -> (current: Int, longest: Int) {
        var current = 0
        var longest = 0
        for attempt in attempts {
            current = filter.includes(attempt) && attempt.isCorrect ? current + 1 : 0
            longest = max(longest, current)
        }
        return (current, longest)
    }
}

struct RunBest: Identifiable, Sendable {
    struct Group: Hashable, Sendable {
        let configuration: RunConfiguration
        let seed: UInt64?
    }

    let id: Group
    var highestAccuracy: Double?
    var highestScore = 0
    var longestStreak = 0
    var fastestPerfectMs: Int64?
    var fastest90Ms: Int64?

    mutating func include(_ run: QuizSessionRecord) {
        let answers = run.attempts.count
        guard answers > 0 else { return }
        let accuracy = Double(run.correct) / Double(answers)
        highestAccuracy = max(highestAccuracy ?? 0, accuracy)
        highestScore = max(highestScore, run.correct)
        longestStreak = max(longestStreak, AnswerStatistics.streak(run.attempts).longest)
        guard run.status == .completed, !run.wasInterrupted, id.configuration.length != .unlimited,
              run.attempts.allSatisfy(\.hasValidTiming) else { return }
        let time = id.configuration.style == .speedRun ? run.continuousMs : run.activeMs
        guard let time, time > 0 else { return }
        if run.correct == answers { fastestPerfectMs = min(fastestPerfectMs ?? time, time) }
        if 10 * run.correct >= 9 * answers { fastest90Ms = min(fastest90Ms ?? time, time) }
    }
}

struct PlayerStatistics: Sendable {
    let answers: AnswerStatistics
    let attempted: Int
    let completed: Int
    let endedByUser: Int
    let abandoned: Int
    let interrupted: Int
    let longestStreak: Int
    let currentStreak: Int
    let submodes: [GameMode: AnswerStatistics]
    let bests: [RunBest]

    init(sessions: [QuizSessionRecord], filter: StatisticsFilter = .init()) {
        let matching = sessions.filter(filter.includes)
        let attempts = matching.flatMap(\.attempts).filter(filter.includes)
        answers = AnswerStatistics(attempts)
        attempted = matching.count
        completed = matching.filter { $0.status == .completed }.count
        endedByUser = matching.filter { $0.status == .endedByUser }.count
        abandoned = matching.filter { $0.status == .abandoned }.count
        interrupted = matching.filter { $0.status == .interrupted }.count
        let streaks = matching.map { AnswerStatistics.streak($0.attempts, matching: filter) }
        longestStreak = streaks.map(\.longest).max() ?? 0
        currentStreak = streaks.last?.current ?? 0
        let mixedAttempts = matching.filter { $0.configuration.mode == .aroundWorld }.flatMap(\.attempts).filter(filter.includes)
        submodes = Dictionary(grouping: mixedAttempts, by: \.mode).mapValues(AnswerStatistics.init)

        var records: [RunBest.Group: RunBest] = [:]
        var groups: [RunBest.Group] = []
        for run in matching.reversed() where !run.attempts.isEmpty
            && (run.status == .completed || run.status == .endedByUser) {
            if let mode = filter.mode, mode != run.configuration.mode { continue }
            if let region = filter.region {
                let selection = run.configuration.mode == .seas ? region.seaSelection : region
                if selection != run.configuration.selectedRegion { continue }
            }
            if run.configuration.style == .speedRun && !run.eligibleRankedTime { continue }
            let key = RunBest.Group(configuration: run.configuration,
                                    seed: run.configuration.style == .speedRun ? run.seed : nil)
            if records[key] == nil { groups.append(key) }
            records[key, default: RunBest(id: key)].include(run)
        }
        bests = groups.compactMap { records[$0] }
    }
}

enum SpeedRunRanking {
    // Only compare compatible, eligible attempts against the same seeded set.
    static func precedes(_ lhs: QuizSessionRecord, _ rhs: QuizSessionRecord) -> Bool? {
        guard lhs.eligibleRankedTime, rhs.eligibleRankedTime, lhs.configuration == rhs.configuration,
              lhs.seed == rhs.seed, let leftTime = lhs.continuousMs, let rightTime = rhs.continuousMs else { return nil }
        let leftAccuracy = lhs.correct * rhs.attempts.count
        let rightAccuracy = rhs.correct * lhs.attempts.count
        return leftAccuracy == rightAccuracy ? leftTime < rightTime : leftAccuracy > rightAccuracy
    }
}
