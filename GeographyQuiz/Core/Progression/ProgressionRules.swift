import Foundation

struct RankDefinition: Identifiable, Sendable {
    let id: String
    let english: String
    let title: String
    let icon: String

    private init(_ id: String, _ english: String, _ title: String, _ icon: String) {
        self.id = id
        self.english = english
        self.title = title
        self.icon = icon
    }

    static let catalog: [Self] = [
        .init("tourist", "Tourist", "Turista", "suitcase"),
        .init("scout", "Scout", "Průzkumník", "binoculars"),
        .init("explorer", "Explorer", "Objevitel", "safari"),
        .init("cartographer", "Cartographer", "Kartograf", "map"),
        .init("globetrotter", "Globetrotter", "Světoběžník", "globe"),
        .init("wayfinder", "Wayfinder", "Hledač cest", "signpost.right"),
        .init("pathfinder", "Pathfinder", "Průkopník cest", "point.topleft.down.to.point.bottomright.curvepath"),
        .init("navigator", "Navigator", "Navigátor", "location.north.circle"),
        .init("surveyor", "Surveyor", "Zeměměřič", "ruler"),
        .init("pioneer", "Pioneer", "Pionýr", "mountain.2"),
        .init("trailblazer", "Trailblazer", "Tvůrce stezek", "figure.hiking"),
        .init("expedition-leader", "Expedition Leader", "Vedoucí expedice", "flag.2.crossed"),
        .init("circumnavigator", "Circumnavigator", "Cestovatel kolem světa", "globe.europe.africa"),
        .init("geographer", "Geographer", "Geograf", "mappin.and.ellipse"),
        .init("geodesist", "Geodesist", "Geodet", "scope"),
        .init("atlas-scholar", "Atlas Scholar", "Znalec atlasů", "book"),
        .init("cosmographer", "Cosmographer", "Kosmograf", "sparkle.magnifyingglass"),
        .init("meridian-master", "Meridian Master", "Mistr poledníků", "globe.desk"),
        .init("atlas-master", "Atlas Master", "Mistr atlasů", "books.vertical"),
        .init("terra-sage", "Terra Sage", "Mudrc Země", "laurel.leading")
    ]
}

struct PlayerLevel: Sendable {
    static let max = 100
    let number: Int
    let lifetimeXP: Int64

    init(xp: Int64) {
        lifetimeXP = Swift.max(0, xp)
        var low = 1
        var high = Self.max
        while low < high {
            let midpoint = (low + high + 1) / 2
            if Self.threshold(midpoint) <= lifetimeXP { low = midpoint }
            else { high = midpoint - 1 }
        }
        number = low
    }

    static func threshold(_ level: Int) -> Int64 {
        let level = Int64(min(max, Swift.max(1, level)))
        return 50 * (level - 1) * level
    }

    var rank: RankDefinition { RankDefinition.catalog[(number - 1) / 5] }
    var grade: String { ["I", "II", "III", "IV", "V"][(number - 1) % 5] }
    var title: String { "\(rank.title) \(grade)" }
    var earnedInLevel: Int64 { lifetimeXP - Self.threshold(number) }
    var nextThreshold: Int64? { number < Self.max ? Self.threshold(number + 1) : nil }
    var progress: Double {
        guard let nextThreshold else { return 1 }
        return Double(earnedInLevel) / Double(nextThreshold - Self.threshold(number))
    }
}

struct XPBreakdown: Codable, Equatable, Sendable {
    let base: Int64
    let accuracy: Int64
    let speed: Int64
    let completion: Int64
    let partialReduction: Int64
    var total: Int64 { base + accuracy + speed + completion - partialReduction }

    static func sum(_ awards: [Self]) -> Self {
        .init(base: awards.map(\.base).reduce(0, +), accuracy: awards.map(\.accuracy).reduce(0, +),
              speed: awards.map(\.speed).reduce(0, +), completion: awards.map(\.completion).reduce(0, +),
              partialReduction: awards.map(\.partialReduction).reduce(0, +))
    }
}

enum XPPolicy {
    static let version = 1
    static let checkpoint = 10

    static func award(answers: Int, correct: Int, completed: Bool,
                      activeMs: Int64? = nil, referenceMs: Int64? = nil, eligible: Bool = false) -> XPBreakdown {
        guard answers > 0, completed || answers >= 3 else { return .sum([]) }
        let q = Int64(answers)
        let c = Int64(correct)
        let base = 2 * q + 10 * c
        let accuracy = (5 * c * c * 2 + q) / (2 * q)
        let merit = base + accuracy
        let completion = completed && 2 * c >= q ? q : 0
        var speed: Int64 = 0
        if completed, answers >= checkpoint, 10 * c >= 7 * q, eligible,
           let activeMs, let referenceMs, activeMs > 0, referenceMs > 0, activeMs < referenceMs {
            let reference = Decimal(referenceMs)
            let speedNumerator = min(reference, 2 * Decimal(referenceMs - activeMs))
            var bonus = Decimal(merit) * speedNumerator / (10 * reference)
            var rounded = Decimal()
            NSDecimalRound(&rounded, &bonus, 0, .plain)
            speed = NSDecimalNumber(decimal: rounded).int64Value
        }
        return .init(base: base, accuracy: accuracy, speed: speed, completion: completion,
                     partialReduction: completed ? 0 : merit / 2)
    }
}

enum GameplayStyle: String, Codable, Sendable {
    case standard, speedRun

    var timingPolicy: TimingPolicy { self == .standard ? .activeAnswers : .continuous }
}

enum TimingPolicy: String, Codable, Sendable { case activeAnswers, continuous }

enum AnswerInteraction: String, Codable, Sendable { case fourChoices, searchableList, pinTap }

struct TimingReferences: Sendable {
    struct Key: Hashable, Sendable {
        let mode: GameMode
        let region: Continent?
        let interaction: AnswerInteraction
    }

    let version: Int
    let values: [Key: Int64]

    func milliseconds(mode: GameMode, region: Continent) -> Int64? {
        let interaction: AnswerInteraction = mode == .rivers ? .pinTap : mode.isMapQuiz ? .searchableList : .fourChoices
        return values[Key(mode: mode, region: region, interaction: interaction)]
            ?? values[Key(mode: mode, region: nil, interaction: interaction)]
    }

    // Provisional defaults in milliseconds. A calibration change needs a new version.
    static let initial = Self(version: 2, values: [
        .init(mode: .flags, region: nil, interaction: .fourChoices): 6_000,
        .init(mode: .capitals, region: nil, interaction: .fourChoices): 8_000,
        .init(mode: .country, region: nil, interaction: .searchableList): 18_000,
        .init(mode: .seas, region: nil, interaction: .searchableList): 16_000
    ])
}

extension Duration {
    var progressionMilliseconds: Int64 {
        let parts = components
        return max(0, parts.seconds * 1_000 + parts.attoseconds / 1_000_000_000_000_000)
    }
}
