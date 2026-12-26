import Foundation

enum ProfileAvatar: String, Codable, CaseIterable, Identifiable, Sendable {
    case compass, globe, map, flag, mountain, binoculars

    var id: Self { self }
    var icon: String {
        switch self {
        case .compass: return "safari"
        case .globe: return "globe.europe.africa"
        case .map: return "map"
        case .flag: return "flag"
        case .mountain: return "mountain.2"
        case .binoculars: return "binoculars"
        }
    }

    var title: String {
        switch self {
        case .compass: return "Kompas"
        case .globe: return "Zeměkoule"
        case .map: return "Mapa"
        case .flag: return "Vlajka"
        case .mountain: return "Hory"
        case .binoculars: return "Dalekohled"
        }
    }
}

struct PlayerProfile: Codable, Sendable {
    let id: UUID
    let createdAt: Date
    var displayName: String
    var avatar: ProfileAvatar

    init(createdAt: Date) {
        id = UUID()
        self.createdAt = createdAt
        displayName = "Cestovatel"
        avatar = .compass
    }
}

enum QuizLength: Int, Codable, CaseIterable, Identifiable, Sendable {
    case ten = 10, twenty = 20, unlimited = 0, allEligible = -1

    var id: Int { rawValue }
    var usesCheckpoints: Bool { self == .unlimited || self == .allEligible }
    func title(mode: GameMode?) -> String {
        if self == .allEligible, mode == nil { return "Všechny dostupné otázky" }
        return GameSettings.questionCountTitle(rawValue, mode: mode ?? .aroundWorld)
    }
}

enum SessionStatus: String, Codable, Sendable {
    case inProgress, completed, endedByUser, abandoned, interrupted

    var title: String {
        switch self {
        case .inProgress: return "Probíhá"
        case .completed: return "Dokončeno"
        case .endedByUser: return "Ukončeno hráčem"
        case .abandoned: return "Opuštěno"
        case .interrupted: return "Přerušeno"
        }
    }
}

struct QuestionAttemptRecord: Codable, Identifiable, Sendable {
    let id: UUID
    let sessionID: UUID
    let sequence: Int
    let mode: GameMode
    let subjectID: String
    let subjectName: String
    let region: Continent
    let selectedID: String
    let selectedText: String
    let correctID: String
    let correctText: String
    let activeMs: Int64?
    let referenceMs: Int64?
    let segmentInterruptedAtSubmission: Bool
    let submittedAt: Date

    var isCorrect: Bool { selectedID == correctID }
    var hasValidTiming: Bool { activeMs.map { $0 >= 0 } ?? false }
    var hasValidReference: Bool { referenceMs.map { $0 > 0 } ?? false }
}

struct RunConfiguration: Codable, Hashable, Sendable {
    // Increment these when question generation/scoring or bundled content change.
    static let currentRules = 1
    static let currentDataset = "map-focus-countries-seas-rivers-wonders-v6"

    let mode: GameMode
    let selectedRegion: Continent?
    let length: QuizLength
    let questionLimit: Int
    let riverDifficulty: RiverDifficulty?
    var mountainDifficulty: RiverDifficulty? = nil
    let showsCountryName: Bool?
    let style: GameplayStyle
    let timingPolicy: TimingPolicy
    let rulesVersion: Int
    let datasetID: String
    let xpPolicyVersion: Int
    let referenceVersion: Int

    var regionTitle: String {
        if mode == .usStates { return "USA" }
        if mode == .seas && selectedRegion == .northAmerica { return "Amerika" }
        return selectedRegion?.title ?? "Všechny kontinenty"
    }
}

struct QuizSessionRecord: Codable, Identifiable, Sendable {
    let id: UUID
    let configuration: RunConfiguration
    let seed: UInt64
    let createdAt: Date
    var lastObservedAt: Date
    var endedAt: Date?
    var endingLifetimeXP: Int64?
    var status: SessionStatus = .inProgress
    var attempts: [QuestionAttemptRecord] = []
    var nextSegmentIndex = 0
    var awardedThrough = 0
    var segmentInterrupted = false
    var wasInterrupted = false
    // Offsets from the in-process monotonic session origin. No clock instant survives relaunch.
    var timedStartOffsetMs: Int64?
    var timedEndOffsetMs: Int64?

    var correct: Int { attempts.filter(\.isCorrect).count }
    var activeMs: Int64? {
        let samples = attempts.compactMap(\.activeMs)
        return samples.isEmpty ? nil : samples.reduce(0, +)
    }

    var wallMs: Int64? {
        endedAt.map { Int64(max(0, $0.timeIntervalSince(createdAt)) * 1_000) }
    }

    var continuousMs: Int64? {
        guard let start = timedStartOffsetMs, let end = timedEndOffsetMs else { return nil }
        return end - start
    }

    var eligibleRankedTime: Bool {
        status == .completed && !wasInterrupted && configuration.style == .speedRun
            && configuration.timingPolicy == .continuous && (continuousMs ?? 0) > 0
            && !attempts.isEmpty
    }
}

struct XPTransaction: Codable, Identifiable, Sendable {
    struct Key: Hashable, Codable, Sendable {
        let sessionID: UUID
        let segmentIndex: Int
        let policyVersion: Int
    }

    let id: Key
    let createdAt: Date
    let firstSequence: Int
    let lastSequence: Int
    let completed: Bool
    let activeMs: Int64?
    let referenceMs: Int64?
    let referenceVersion: Int
    let speedEligible: Bool
    let breakdown: XPBreakdown
}

struct ProfileState: Codable, Sendable {
    static let currentSchema = 1
    let schemaVersion: Int
    var player: PlayerProfile
    var sessions: [QuizSessionRecord] = []
    var ledger: [XPTransaction] = []

    init(createdAt: Date) {
        schemaVersion = Self.currentSchema
        player = PlayerProfile(createdAt: createdAt)
    }

    var lifetimeXP: Int64 {
        ledger.reduce(0) { total, entry in
            let sum = total.addingReportingOverflow(entry.breakdown.total)
            return sum.overflow ? .max : sum.partialValue
        }
    }
}

protocol ProfileRepository {
    func load() throws -> ProfileState?
    func save(_ state: ProfileState) throws
    /// Moves an unreadable profile out of the way without deleting it. Healthy profiles stay put.
    func setAsideDamagedProfile() throws
}

extension ProfileRepository {
    func setAsideDamagedProfile() throws {}
}

struct JSONProfileRepository: ProfileRepository {
    let url: URL

    static func applicationSupport() throws -> Self {
        guard let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        else { throw ProfileStoreError.unavailable }
        return Self(url: directory.appendingPathComponent("Zemekviz", isDirectory: true).appendingPathComponent("profile.json"))
    }

    func load() throws -> ProfileState? {
        let data: Data
        do { data = try Data(contentsOf: url) }
        catch let error as NSError where error.domain == NSCocoaErrorDomain && error.code == NSFileReadNoSuchFileError {
            return nil
        }
        struct Header: Decodable { let schemaVersion: Int }
        let decoder = JSONDecoder()
        do {
            guard try decoder.decode(Header.self, from: data).schemaVersion == ProfileState.currentSchema else {
                throw ProfileStoreError.unsupportedVersion
            }
            return try decoder.decode(ProfileState.self, from: data)
        } catch is DecodingError {
            throw ProfileStoreError.damaged
        }
    }

    func setAsideDamagedProfile() throws {
        do { _ = try load() }
        catch ProfileStoreError.damaged {
            let backup = url.deletingLastPathComponent().appendingPathComponent("profile-damaged-\(UUID().uuidString).json")
            try FileManager.default.moveItem(at: url, to: backup)
        }
    }

    func save(_ state: ProfileState) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(state).write(to: url, options: .atomic)
    }
}

final class MemoryProfileRepository: ProfileRepository {
    private var state: ProfileState?

    func load() throws -> ProfileState? { state }
    func save(_ state: ProfileState) throws { self.state = state }
}

enum ProfileStoreError: LocalizedError {
    case unsupportedVersion, damaged, unavailable, invalidSession, invalidName

    var errorDescription: String? {
        switch self {
        case .unsupportedVersion: return "Profil vyžaduje jinou verzi aplikace."
        case .damaged: return "Uložený profil je poškozený a nelze ho načíst."
        case .unavailable: return "Profil se nepodařilo načíst nebo uložit."
        case .invalidSession: return "Postup v této hře se nepodařilo uložit."
        case .invalidName: return "Zadejte jméno o délce 1 až 32 znaků."
        }
    }
}
