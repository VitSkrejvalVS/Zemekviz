import Foundation

struct QuizSession {
    let settings: GameSettings
    /// Resolved finite length; zero retains the existing unlimited behavior.
    let questionLimit: Int
    private var engine: any QuizQuestionSource
    private let now: () -> ContinuousClock.Instant
    private let startedAt: ContinuousClock.Instant?
    private var elapsedTime: Duration?
    private(set) var question: QuizQuestion?
    private(set) var selectedID: String?
    private(set) var score = 0
    private(set) var answered = 0
    private(set) var isFinished = false
    var result: GameResult { GameResult(answered: answered, correct: score, elapsedTime: elapsedTime) }
    var isLastQuestion: Bool { questionLimit > 0 && answered >= questionLimit }
    init(countries: [Country], seas: [Sea] = [], settings: GameSettings,
         seed: UInt64 = .random(in: .min ... .max), now: @escaping () -> ContinuousClock.Instant = { .now }) throws {
        self.settings = settings
        if settings.mode == .aroundWorld {
            self.engine = try MixedQuizEngine(countries: countries, seas: seas, settings: settings, seed: seed)
        } else {
            self.engine = try QuizEngine(countries: countries, seas: seas, settings: settings, seed: seed)
        }
        self.questionLimit = engine.questionLimit
        self.question = try engine.nextQuestion()
        self.now = now
        self.startedAt = questionLimit > 0 ? now() : nil
    }
    /// The only score mutation path. Invalid and duplicate submissions are ignored.
    @discardableResult mutating func submit(_ optionID: String) -> Bool {
        guard !isFinished, selectedID == nil, let question, question.options.contains(where: { $0.id == optionID }) else { return false }
        selectedID = optionID
        answered += 1
        if optionID == question.correctID { score += 1 }
        if isLastQuestion, let startedAt {
            elapsedTime = startedAt.duration(to: now())
        }
        return true
    }
    mutating func advance() throws {
        guard !isFinished, selectedID != nil else { return }
        if isLastQuestion { finish(); return }
        question = try engine.nextQuestion()
        selectedID = nil
    }
    mutating func finish() { isFinished = true }
}
