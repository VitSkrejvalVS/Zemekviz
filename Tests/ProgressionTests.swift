import XCTest
#if canImport(UIKit)
import UIKit
#endif
#if SWIFT_PACKAGE
@testable import GeographyQuizCore
#else
@testable import GeographyQuiz
#endif

final class ProgressionTests: XCTestCase {
    func testExactXPExamplesAndPartialRounding() {
        for (correct, active, expected) in [(10, 50, 197), (8, 60, 153), (8, 100, 142), (5, 100, 93), (0, 50, 20)] {
            XCTAssertEqual(XPPolicy.award(answers: 10, correct: correct, completed: true,
                                          activeMs: Int64(active), referenceMs: 100, eligible: true).total, Int64(expected))
        }
        XCTAssertEqual(XPPolicy.award(answers: 3, correct: 3, completed: false).total, 26)
        XCTAssertEqual(XPPolicy.award(answers: 2, correct: 2, completed: false).total, 0)
        XCTAssertEqual(XPPolicy.award(answers: 10, correct: 10, completed: true,
                                     activeMs: 50, referenceMs: 100, eligible: false).speed, 0)
    }

    func testSpeedEligibilityBoundariesAndHalfUpRounding() {
        XCTAssertEqual(XPPolicy.award(answers: 0, correct: 0, completed: true).total, 0)
        func speed(_ answers: Int, _ correct: Int, _ activeMs: Int64?, _ referenceMs: Int64? = 100) -> Int64 {
            XPPolicy.award(answers: answers, correct: correct, completed: true,
                           activeMs: activeMs, referenceMs: referenceMs, eligible: true).speed
        }
        XCTAssertEqual(speed(10, 10, 75), 9)
        XCTAssertEqual(speed(10, 10, 76), 8)
        XCTAssertEqual(speed(10, 7, 50), 12)
        XCTAssertEqual(speed(10, 6, 50), 0)
        XCTAssertEqual(speed(9, 9, 50), 0)
        XCTAssertEqual(speed(10, 10, nil), 0)
        XCTAssertEqual(speed(10, 10, 50, nil), 0)
    }

    #if canImport(UIKit)
    @MainActor
    func testAllRankAndAvatarSymbolsExistOnIOS() {
        for icon in RankDefinition.catalog.map(\.icon) + ProfileAvatar.allCases.map(\.icon) {
            XCTAssertNotNil(UIImage(systemName: icon), icon)
        }
    }
    #endif

    func testEveryLevelAndRankBoundary() {
        XCTAssertEqual(RankDefinition.catalog.count, 20)
        XCTAssertEqual(Set(RankDefinition.catalog.map(\.icon)).count, 20)
        for level in 1...100 {
            let threshold = PlayerLevel.threshold(level)
            XCTAssertEqual(PlayerLevel(xp: threshold).number, level)
            if level > 1 { XCTAssertEqual(PlayerLevel(xp: threshold - 1).number, level - 1) }
        }
        XCTAssertEqual(PlayerLevel.threshold(50), 122_500)
        XCTAssertEqual(PlayerLevel.threshold(100), 495_000)
        XCTAssertEqual(PlayerLevel(xp: .max).rank.english, "Terra Sage")
        XCTAssertEqual(PlayerLevel(xp: .max).grade, "V")
        XCTAssertEqual(PlayerLevel(xp: .max).progress, 1)
    }
}

extension ProgressionTests {
    @MainActor
    func testRealQuestionGenerationAcrossModesAndLengths() throws {
        let fixture = try Fixture()
        for mode in GameMode.allCases {
            for length in QuizLength.allCases {
                let region: Continent = mode == .seas && length == .allEligible ? .northAmerica : .europe
                var session = try fixture.start(mode, length, region: region)
                let target = length == .unlimited ? 13 : session.questionLimit
                XCTAssertGreaterThan(target, 0)
                for _ in 0..<target {
                    let question = try fixture.answer(&session)
                    let attempt = try XCTUnwrap(fixture.coordinator.current?.attempts.last)
                    XCTAssertEqual(attempt.mode, question.mode)
                    XCTAssertEqual(attempt.subjectID, question.subject.id)
                    XCTAssertEqual(attempt.region, question.subject.continent)
                    XCTAssertEqual(attempt.referenceMs, TimingReferences.initial.milliseconds(mode: question.mode, region: question.subject.continent))
                }
                try fixture.coordinator.leave()
                let run = try XCTUnwrap(fixture.coordinator.current)
                let awards = fixture.coordinator.state.ledger.filter { $0.id.sessionID == run.id }
                XCTAssertEqual(run.attempts.count, target)
                XCTAssertEqual(run.correct, target)
                XCTAssertEqual(run.configuration.questionLimit, session.questionLimit)
                XCTAssertEqual(run.status, length == .unlimited ? .endedByUser : .completed)
                XCTAssertEqual(awards.count, length == .unlimited ? 2 : length == .allEligible ? (target + 9) / 10 : 1)
                XCTAssertEqual(awards.first?.firstSequence, 1)
                XCTAssertEqual(awards.last?.lastSequence, target)
                XCTAssertEqual(awards.map(\.id.segmentIndex), Array(0..<awards.count))
                if mode == .aroundWorld && length == .allEligible {
                    XCTAssertEqual(Set(run.attempts.map(\.mode)), [.capitals, .flags, .country, .seas])
                    XCTAssertGreaterThan(target, fixture.countries.filter { $0.continent == region }.count)
                }
                if mode == .seas && length == .allEligible {
                    XCTAssertEqual(run.configuration.regionTitle, "Amerika")
                    XCTAssertEqual(Set(run.attempts.map(\.region)), [.northAmerica, .southAmerica])
                }
            }
        }
        let stats = PlayerStatistics(sessions: fixture.coordinator.state.sessions)
        XCTAssertEqual(stats.attempted, GameMode.allCases.count * 4)
        XCTAssertEqual(stats.completed, GameMode.allCases.count * 3)
        XCTAssertEqual(stats.endedByUser, GameMode.allCases.count)
    }

    @MainActor
    func testMonotonicTimingExcludesFeedbackAndInactivityAndOnlyInvalidatesCurrentSegment() throws {
        let fixture = try Fixture()
        var session = try fixture.start(.flags, .unlimited)
        let first = try XCTUnwrap(session.question)
        fixture.coordinator.present(questionID: first.id)
        fixture.move(seconds: 1)
        fixture.coordinator.present(questionID: first.id)
        try fixture.coordinator.focusChanged(active: false)
        fixture.move(seconds: 100)
        try fixture.coordinator.focusChanged(active: false)
        try fixture.coordinator.focusChanged(active: true)
        _ = try fixture.answer(&session)
        fixture.move(seconds: 30)
        for _ in 1..<20 { try fixture.answer(&session) }
        try fixture.coordinator.leave()
        let run = try XCTUnwrap(fixture.coordinator.current)
        XCTAssertEqual(run.attempts[0].activeMs, 2_000)
        XCTAssertEqual(run.attempts[1].activeMs, 1_000)
        XCTAssertEqual(run.activeMs, 21_000)
        XCTAssertEqual(run.wallMs, 151_000)
        XCTAssertTrue(run.wasInterrupted)
        let ledger = fixture.coordinator.state.ledger
        XCTAssertEqual(ledger.map(\.breakdown.speed), [0, 17])
        XCTAssertEqual(ledger.map(\.speedEligible), [false, true])
        XCTAssertNil(session.result.elapsedTime)
    }

    @MainActor
    func testFiniteRemaindersAndShortExits() throws {
        let fixture = try Fixture()
        var sea = try fixture.start(.seas, .allEligible, region: .africa)
        XCTAssertLessThan(sea.questionLimit, 10)
        for _ in 0..<sea.questionLimit { try fixture.answer(&sea) }
        let award = try XCTUnwrap(fixture.coordinator.state.ledger.last)
        XCTAssertEqual(award.breakdown.total, Int64(sea.questionLimit) * 18)
        XCTAssertEqual(award.breakdown.speed, 0)
        XCTAssertEqual(fixture.coordinator.current?.status, .completed)

        var flags = try fixture.start(.flags, .twenty)
        for _ in 0..<2 { try fixture.answer(&flags) }
        try fixture.coordinator.leave()
        XCTAssertEqual(fixture.coordinator.state.ledger.count, 1)
        XCTAssertEqual(fixture.coordinator.current?.status, .abandoned)
    }

    @MainActor
    func testFeedbackInterruptionInvalidatesOpenSegment() throws {
        let fixture = try Fixture()
        var session = try fixture.start(.flags, .ten)
        try fixture.answer(&session)
        try fixture.coordinator.focusChanged(active: false)
        try fixture.coordinator.focusChanged(active: true)
        for _ in 1..<10 { try fixture.answer(&session) }
        XCTAssertEqual(fixture.coordinator.state.ledger.map(\.breakdown.total), [180])
    }

    @MainActor
    func testIndependentWindowsShareOneDurableLedger() throws {
        let repository = MemoryProfileRepository()
        let store = try ProgressionCoordinator.Store(repository: repository)
        let left = try Fixture(store: store)
        let right = try Fixture(store: store)
        var capitals = try left.start(.capitals, .ten)
        var flags = try right.start(.flags, .unlimited)
        for _ in 0..<10 {
            try left.answer(&capitals)
            try right.answer(&flags)
        }
        try right.coordinator.edit(name: "Eva", avatar: .globe)
        try right.coordinator.leave()
        let saved = try XCTUnwrap(repository.load())
        XCTAssertEqual(saved.sessions.map(\.status), [.completed, .endedByUser])
        XCTAssertEqual(saved.sessions.map(\.endingLifetimeXP), [197, 394])
        XCTAssertEqual(saved.sessions.map { $0.attempts.count }, [10, 10])
        XCTAssertEqual(saved.ledger.count, 2)
        XCTAssertEqual(saved.lifetimeXP, 394)
        XCTAssertEqual(left.coordinator.state.player.displayName, "Eva")
        XCTAssertEqual(left.coordinator.current?.configuration.mode, .capitals)
    }

    @MainActor
    func testDiskRecoveryAndPartialAwardsAreIdempotent() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let repository = JSONProfileRepository(url: directory.appendingPathComponent("profile.json"))
        let fixture = try Fixture(repository: repository)
        let playerID = fixture.coordinator.state.player.id
        try fixture.coordinator.edit(name: "  Jana  ", avatar: .mountain)
        XCTAssertThrowsError(try fixture.coordinator.edit(name: " ", avatar: .map))

        var session = try fixture.start(.country, .allEligible)
        for _ in 0..<13 { try fixture.answer(&session) }
        let persisted = try XCTUnwrap(repository.load())
        XCTAssertEqual(persisted.sessions.last?.status, .inProgress)
        XCTAssertEqual(persisted.ledger.count, 1)
        fixture.move(seconds: 4_000)
        let recovered = try ProgressionCoordinator(repository: repository, wallNow: { fixture.wall })
        let run = try XCTUnwrap(recovered.state.sessions.last)
        XCTAssertEqual(run.status, .interrupted)
        XCTAssertEqual(run.wallMs, 13_000)
        XCTAssertEqual(run.attempts.count, 13)
        XCTAssertEqual(recovered.state.ledger.map(\.breakdown.total), [197, 26])
        XCTAssertEqual(recovered.state.player.id, playerID)
        XCTAssertEqual(recovered.state.player.displayName, "Jana")
        XCTAssertEqual(recovered.state.player.avatar, .mountain)
        let reopened = try ProgressionCoordinator(repository: repository)
        XCTAssertEqual(reopened.state.ledger.map(\.id), recovered.state.ledger.map(\.id))
        XCTAssertEqual(reopened.state.lifetimeXP, 223)
    }

    @MainActor
    func testSaveFailureLeavesAttemptAndLedgerRetryable() throws {
        let repository = FailingRepository()
        let fixture = try Fixture(repository: repository)
        var session = try fixture.start(.flags, .ten)
        for _ in 0..<9 { try fixture.answer(&session) }
        let question = try XCTUnwrap(session.question)
        fixture.coordinator.present(questionID: question.id)
        repository.fail = true
        XCTAssertThrowsError(try fixture.coordinator.focusChanged(active: false))
        try fixture.coordinator.focusChanged(active: true)
        XCTAssertThrowsError(try fixture.coordinator.submit(question: question, selectedID: question.correctID, sequence: 10))
        XCTAssertEqual(fixture.coordinator.current?.attempts.count, 9)
        XCTAssertEqual(fixture.coordinator.state.lifetimeXP, 0)
        repository.fail = false
        try fixture.coordinator.submit(question: question, selectedID: question.correctID, sequence: 10)
        XCTAssertThrowsError(try fixture.coordinator.submit(question: question, selectedID: question.correctID, sequence: 10))
        try fixture.coordinator.leave()
        try fixture.coordinator.leave()
        XCTAssertEqual(fixture.coordinator.current?.status, .completed)
        XCTAssertEqual(fixture.coordinator.state.ledger.map(\.breakdown.total), [180])
    }

    @MainActor
    func testUnrecognizedAndUnreadableProfileRemainIntact() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let repository = JSONProfileRepository(url: directory.appendingPathComponent("profile.json"))
        for raw in ["{\"schemaVersion\":99}", "broken file"] {
            let data = Data(raw.utf8)
            try data.write(to: repository.url)
            XCTAssertThrowsError(try ProgressionCoordinator(repository: repository))
            XCTAssertEqual(try Data(contentsOf: repository.url), data)
        }
    }

    @MainActor
    func testDamagedProfileIsSetAsideOnlyOnRequest() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let repository = JSONProfileRepository(url: directory.appendingPathComponent("profile.json"))
        let damaged = Data("{\"schemaVersion\":1,\"player\":".utf8)
        try damaged.write(to: repository.url)

        let model = AppViewModel(profileRepository: repository)
        XCTAssertNil(model.profileState)
        XCTAssertTrue(model.canReplaceDamagedProfile)
        XCTAssertEqual(try Data(contentsOf: repository.url), damaged)

        model.replaceDamagedProfile()
        XCTAssertNotNil(model.profileState)
        XCTAssertNil(model.profileError)
        XCTAssertFalse(model.canReplaceDamagedProfile)
        let backups = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent != "profile.json" }
        XCTAssertEqual(try backups.map { try Data(contentsOf: $0) }, [damaged])

        // A healthy profile is never moved.
        try repository.setAsideDamagedProfile()
        XCTAssertNotNil(try repository.load())
    }

    @MainActor
    func testProfileFromAnotherVersionCannotBeReplaced() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let repository = JSONProfileRepository(url: directory.appendingPathComponent("profile.json"))
        let newer = Data("{\"schemaVersion\":99}".utf8)
        try newer.write(to: repository.url)
        let model = AppViewModel(profileRepository: repository)
        XCTAssertFalse(model.canReplaceDamagedProfile)
        model.replaceDamagedProfile()
        XCTAssertNil(model.profileState)
        XCTAssertEqual(try Data(contentsOf: repository.url), newer)
    }

    @MainActor
    func testReplayKeepsMapHintPreferences() {
        let defaults = UserDefaults.standard, previous = defaults.object(forKey: "gameSettings")
        defer {
            if let previous { defaults.set(previous, forKey: "gameSettings") }
            else { defaults.removeObject(forKey: "gameSettings") }
        }
        for mode in [GameMode.usStates, .mountainRanges] {
            let model = AppViewModel(profileRepository: MemoryProfileRepository())
            model.settings = GameSettings(mode: mode, questionCount: 10, showMapAnswerAfterMiss: false,
                                          keepCompletedMapAreasHighlighted: false)
            model.start()
            XCTAssertEqual(model.screen, .quiz)
            model.playAgain()
            XCTAssertEqual(model.settings.mode, mode)
            XCTAssertFalse(model.settings.showMapAnswerAfterMiss, mode.rawValue)
            XCTAssertFalse(model.settings.keepCompletedMapAreasHighlighted, mode.rawValue)
        }
    }

    @MainActor
    func testAbandonmentAndWeightedModeRegionStatistics() throws {
        let fixture = try Fixture()
        var flags = try fixture.start(.flags, .ten)
        for _ in 0..<3 { try fixture.answer(&flags, correct: false) }
        try fixture.coordinator.leave()
        XCTAssertEqual(fixture.coordinator.current?.status, .abandoned)
        XCTAssertEqual(fixture.coordinator.state.lifetimeXP, 3)
        var mixed = try fixture.start(.aroundWorld, .ten, region: nil)
        for _ in 0..<10 { try fixture.answer(&mixed) }
        let run = try XCTUnwrap(fixture.coordinator.current)
        let overall = PlayerStatistics(sessions: fixture.coordinator.state.sessions)
        XCTAssertEqual(overall.answers.accuracy, 10.0 / 13.0)
        XCTAssertEqual(overall.answers.averageMs, 1_000)
        XCTAssertEqual(overall.answers.timedCount, 13)
        XCTAssertEqual(overall.abandoned, 1)
        XCTAssertEqual(overall.completed, 1)
        XCTAssertEqual(overall.longestStreak, 10)
        XCTAssertEqual(overall.bests.map(\.highestScore), [10])
        XCTAssertEqual(overall.bests.first?.fastestPerfectMs, 10_000)
        XCTAssertEqual(overall.submodes.values.map(\.answered).reduce(0, +), 10)

        let sample = try XCTUnwrap(run.attempts.first)
        let filtered = PlayerStatistics(sessions: fixture.coordinator.state.sessions,
                                        filter: .init(mode: .aroundWorld, region: sample.region, length: .ten))
        XCTAssertEqual(filtered.answers.answered, run.attempts.filter { $0.region == sample.region }.count)
        XCTAssertTrue(filtered.bests.isEmpty)
        let base = PlayerStatistics(sessions: fixture.coordinator.state.sessions, filter: .init(mode: .flags))
        XCTAssertEqual(base.answers.answered, 3 + run.attempts.filter { $0.mode == .flags }.count)
    }

    @MainActor
    func testSeededSpeedRunComparisonPrefersAccuracyThenContinuousElapsed() throws {
        let fixture = try Fixture()
        var records: [QuizSessionRecord] = []
        for (wrong, pause) in [(1, 0), (0, 10), (0, 0)] {
            var session = try fixture.start(.capitals, .ten, style: .speedRun)
            for index in 0..<10 {
                if index == 1 { fixture.move(seconds: pause) }
                try fixture.answer(&session, correct: index >= wrong)
            }
            records.append(try XCTUnwrap(fixture.coordinator.current))
        }
        XCTAssertEqual(records[1].continuousMs, 20_000)
        XCTAssertEqual(records[1].activeMs, 10_000)
        XCTAssertEqual(SpeedRunRanking.precedes(records[1], records[0]), true)
        XCTAssertEqual(SpeedRunRanking.precedes(records[2], records[1]), true)
        var interrupted = records[2]
        interrupted.wasInterrupted = true
        XCTAssertNil(SpeedRunRanking.precedes(interrupted, records[0]))
    }

    @MainActor
    func testAppModelRecordsOnlyConfirmedValidSubmissionsAndReplayStartsNewRun() throws {
        let defaults = UserDefaults.standard
        let previous = defaults.object(forKey: "gameSettings")
        defer { defaults.set(previous, forKey: "gameSettings") }
        let store = MemoryProfileRepository()
        let model = AppViewModel(profileRepository: store, mapInteraction: .chooseName)
        model.settings = GameSettings(continent: .oceania, mode: .country, questionCount: 0)
        model.start()
        XCTAssertEqual(model.screen, .quiz)
        let firstID = try XCTUnwrap(model.recordedRun?.id)
        let first = try XCTUnwrap(model.session?.question)
        model.questionPresented(first.id)
        model.selectCountry(first.correctID)
        XCTAssertEqual(model.recordedRun?.attempts.count, 0)
        model.submitSelectedCountry()
        model.submitSelectedCountry()
        XCTAssertEqual(model.recordedRun?.attempts.count, 1)
        model.finish()
        model.finish()
        XCTAssertEqual(model.recordedRun?.status, .endedByUser)
        XCTAssertEqual(model.profileState?.lifetimeXP, 0)
        model.playAgain()
        XCTAssertNotEqual(model.recordedRun?.id, firstID)
        model.home()
        model.openProfile()
        XCTAssertEqual(model.screen, .profile)
        XCTAssertEqual(try store.load()?.sessions.count, 2)
    }

    @MainActor
    func testMapTapAnswerCanRetryAfterProfileWriteFailsWithoutDuplicateCredit() throws {
        let defaults = UserDefaults.standard
        let previous = defaults.object(forKey: "gameSettings")
        defer { defaults.set(previous, forKey: "gameSettings") }
        let repository = FailingRepository()
        let model = AppViewModel(profileRepository: repository)
        model.settings = .init(continent: .europe, mode: .seas, questionCount: 10)
        model.start()
        let question = try XCTUnwrap(model.session?.question)
        repository.fail = true
        model.submitMapTap(question.correctID, questionID: question.id)
        XCTAssertNotNil(model.error)
        XCTAssertNil(model.session?.selectedID)
        XCTAssertEqual(model.recordedRun?.attempts.count, 0)
        repository.fail = false
        model.submitMapTap(question.correctID, questionID: question.id)
        model.submitMapTap(question.correctID, questionID: question.id)
        XCTAssertEqual(model.session?.answered, 1)
        XCTAssertEqual(try repository.load()?.sessions.last?.attempts.count, 1)
    }
}

@MainActor
private final class Fixture {
    private final class Clock {
        var now = ContinuousClock.now
        var wall = Date(timeIntervalSinceReferenceDate: 100)
    }

    private let clock = Clock()
    let coordinator: ProgressionCoordinator
    let countries: [Country]
    let seas: [Sea]
    var wall: Date { clock.wall }

    init(repository: any ProfileRepository = MemoryProfileRepository(), store: ProgressionCoordinator.Store? = nil) throws {
        countries = try CountryRepository.load()
        seas = try SeaMapRepository.loadCatalog()
        let clock = self.clock
        let shared = try store ?? ProgressionCoordinator.Store(repository: repository, wallNow: { clock.wall })
        coordinator = ProgressionCoordinator(store: shared, now: { clock.now }, wallNow: { clock.wall })
    }

    func move(seconds: Int) {
        clock.now += .seconds(seconds)
        clock.wall += TimeInterval(seconds)
    }

    func start(_ mode: GameMode, _ length: QuizLength, region: Continent? = .europe,
               style: GameplayStyle = .standard) throws -> QuizSession {
        let settings = GameSettings(continent: region, mode: mode, questionCount: length.rawValue)
        let clock = self.clock
        let session = try QuizSession(countries: countries, seas: seas, rivers: try RiverRepository.loadCatalog(), wonders: try NaturalWonderRepository.loadCatalog(), usStates: try USStateRepository.loadCatalog(), mountainRanges: try MountainRangeRepository.loadCatalog(), settings: settings, seed: 42, now: { clock.now })
        try coordinator.start(settings: session.settings, questionLimit: session.questionLimit, seed: 42, style: style)
        return session
    }

    @discardableResult
    func answer(_ session: inout QuizSession, correct: Bool = true) throws -> QuizQuestion {
        let question = try XCTUnwrap(session.question)
        let id = try XCTUnwrap(correct ? question.correctID : question.options.first { $0.id != question.correctID }?.id)
        coordinator.present(questionID: question.id)
        move(seconds: 1)
        XCTAssertTrue(session.submit(id))
        try coordinator.submit(question: question, selectedID: id, sequence: session.answered)
        try session.advance()
        return question
    }
}

private final class FailingRepository: ProfileRepository {
    let memory = MemoryProfileRepository()
    var fail = false

    func load() throws -> ProfileState? { try memory.load() }
    func save(_ state: ProfileState) throws {
        if fail { throw ProfileStoreError.unavailable }
        try memory.save(state)
    }
}
