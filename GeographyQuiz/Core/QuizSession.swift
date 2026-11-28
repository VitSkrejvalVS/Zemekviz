import Foundation

enum MapAnswerInteraction {
    case chooseName, tapMap
}

struct MapTapFeedback: Equatable {
    enum Temporary: Equatable {
        case correct(String)
        case incorrect(selected: String, correct: String?)
    }

    let completed: Set<String>
    let temporary: Temporary?
}

struct MissedQuizAnswer: Identifiable, Equatable {
    let id: Int
    let selected: String
    let correct: String
}

struct QuizSession {
    let settings: GameSettings
    /// Resolved finite length; zero retains the existing unlimited behavior.
    let questionLimit: Int
    let mapInteraction: MapAnswerInteraction
    private(set) var completedMapIDs: Set<String> = []
    private var attemptedSubjectIDs: Set<String> = []
    private(set) var firstAttemptCorrect = 0
    var firstAttemptAccuracy: Int {
        attemptedSubjectIDs.isEmpty ? 0 : Int((100 * Double(firstAttemptCorrect) / Double(attemptedSubjectIDs.count)).rounded())
    }
    private var remainingFreshQuestions = 0
    private var retries: [QuizQuestion] = []

    private var engine: any QuizQuestionSource
    private let now: () -> ContinuousClock.Instant
    private let startedAt: ContinuousClock.Instant?
    private var elapsedTime: Duration?
    private(set) var question: QuizQuestion?
    private(set) var selectedID: String?
    private(set) var score = 0
    private(set) var answered = 0
    private(set) var missedAnswers: [MissedQuizAnswer] = []
    private(set) var isFinished = false
    var result: GameResult { GameResult(answered: answered, correct: score, elapsedTime: elapsedTime) }
    var isMapCompletion: Bool { mapInteraction == .tapMap && settings.isAllCountries }
    var isLastQuestion: Bool {
        isMapCompletion ? completedMapIDs.count == questionLimit : questionLimit > 0 && answered >= questionLimit
    }

    var mapFeedback: MapTapFeedback? {
        guard mapInteraction == .tapMap else { return nil }
        let temporary: MapTapFeedback.Temporary?
        if let selectedID, let question {
            temporary = selectedID == question.correctID
                ? .correct(selectedID)
                : .incorrect(selected: selectedID, correct: settings.showMapAnswerAfterMiss ? question.correctID : nil)
        } else {
            temporary = nil
        }
        let visibleCompletedIDs = settings.keepCompletedMapAreasHighlighted ? completedMapIDs : []
        return MapTapFeedback(completed: visibleCompletedIDs, temporary: temporary)
    }
    init(countries: [Country], seas: [Sea] = [], rivers: [River] = [], wonders: [NaturalWonder] = [], usStates: [USState] = [], mountainRanges: [MountainRange] = [], settings: GameSettings,
         seed: UInt64 = .random(in: .min ... .max), mapInteraction: MapAnswerInteraction = .chooseName, now: @escaping () -> ContinuousClock.Instant = { .now }) throws {
        var settings = settings
        if settings.mode == .usStates {
            settings.continent = nil
            settings.showMapAnswerAfterMiss = true
            settings.keepCompletedMapAreasHighlighted = true
        }
        if settings.mode == .mountainRanges {
            settings.showMapAnswerAfterMiss = true
            settings.keepCompletedMapAreasHighlighted = true
        }
        self.settings = settings
        self.mapInteraction = (settings.mode == .mountainRanges || settings.mode == .usStates || settings.mode.isPinQuiz) ? .tapMap : settings.mode.isMapQuiz ? mapInteraction : .chooseName
        if settings.mode == .aroundWorld {
            self.engine = try MixedQuizEngine(countries: countries, seas: seas, settings: settings, seed: seed)
        } else {
            self.engine = try QuizEngine(countries: countries, seas: seas, rivers: rivers, wonders: wonders, usStates: usStates, mountainRanges: mountainRanges, settings: settings, seed: seed)
        }
        self.questionLimit = engine.questionLimit
        self.question = try engine.nextQuestion()
        self.now = now
        self.startedAt = questionLimit > 0 ? now() : nil
        if isMapCompletion { remainingFreshQuestions = questionLimit - 1 }
    }
    /// The only score mutation path. Invalid and duplicate submissions are ignored.
    @discardableResult mutating func submit(_ optionID: String) -> Bool {
        guard !isFinished, selectedID == nil, (settings.mode == .mountainRanges || settings.mode == .usStates || !completedMapIDs.contains(optionID)),
              let question, let option = question.options.first(where: { $0.id == optionID }) else { return false }
        if attemptedSubjectIDs.insert(question.subject.id).inserted, optionID == question.correctID { firstAttemptCorrect += 1 }
        selectedID = optionID
        answered += 1
        if optionID == question.correctID {
            score += 1
            if isMapCompletion { completedMapIDs.insert(optionID) }
        } else {
            let correct = question.options.first { $0.id == question.correctID }?.text ?? question.subject.nameCs
            missedAnswers.append(MissedQuizAnswer(id: question.id, selected: option.text, correct: correct))
            if isMapCompletion { retries.append(question) }
        }
        if isLastQuestion, let startedAt {
            elapsedTime = startedAt.duration(to: now())
        }
        return true
    }
    mutating func advance() throws {
        guard !isFinished, selectedID != nil else { return }
        if isLastQuestion { finish(); return }
        if isMapCompletion && remainingFreshQuestions == 0 {
            guard !retries.isEmpty else { throw QuizError.insufficientQuestions }
            let retry = retries.removeFirst()
            question = QuizQuestion(id: answered + 1, mode: retry.mode, subject: retry.subject,
                                    options: retry.options, correctID: retry.correctID)
        } else {
            question = try engine.nextQuestion()
            if isMapCompletion { remainingFreshQuestions -= 1 }
        }
        selectedID = nil
    }
    mutating func finish() { isFinished = true }
}
