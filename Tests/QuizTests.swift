import XCTest
#if canImport(UIKit)
import UIKit
#endif
#if SWIFT_PACKAGE
@testable import GeographyQuizCore
#else
@testable import GeographyQuiz
#endif

final class QuizTests: XCTestCase {
    func testMissReviewRecordsOnlyAcceptedWrongAnswersAndSurvivesAdvancing() throws {
        let countries = try CountryRepository.load()
        var session = try QuizSession(countries: countries, settings: .init(mode: .capitals, questionCount: 10), seed: 42)
        let question = try XCTUnwrap(session.question)
        let correct = try XCTUnwrap(question.options.first { $0.id == question.correctID })
        let wrong = try XCTUnwrap(question.options.first { $0.id != question.correctID })
        XCTAssertFalse(session.submit("invalid"))
        XCTAssertTrue(session.submit(wrong.id))
        XCTAssertFalse(session.submit(correct.id))
        try session.advance()
        XCTAssertTrue(session.submit(try XCTUnwrap(session.question).correctID))
        XCTAssertEqual(session.missedAnswers, [
            MissedQuizAnswer(id: question.id, selected: wrong.text, correct: correct.text)
        ])
    }

    func testEveryFiniteModuleMeasuresTimeThroughTheFinalAnswer() throws {
        let countries = try countries()
        let seas = try SeaMapRepository.loadCatalog()
        for mode in GameMode.allCases {
            for length in [10, 20, GameSettings.allCountriesQuestionCount] {
                var now = ContinuousClock.now
                var session = try QuizSession(countries: countries, seas: seas, rivers: try RiverRepository.loadCatalog(), wonders: try NaturalWonderRepository.loadCatalog(), usStates: try USStateRepository.loadCatalog(), mountainRanges: try MountainRangeRepository.loadCatalog(),
                                              settings: GameSettings(continent: .europe, mode: mode, questionCount: length),
                                              seed: 42, now: { now })
                for index in 1...session.questionLimit {
                    let question = try XCTUnwrap(session.question)
                    now += .seconds(1)
                    XCTAssertFalse(session.submit("invalid"))
                    XCTAssertNil(session.result.elapsedTime)
                    XCTAssertTrue(session.submit(question.correctID))
                    if index == session.questionLimit {
                        XCTAssertEqual(session.result.elapsedTime, .seconds(index))
                        now += .seconds(60)
                        XCTAssertFalse(session.submit(question.correctID))
                    }
                    try session.advance()
                }
                XCTAssertTrue(session.isFinished)
                XCTAssertEqual(session.result.elapsedTime, .seconds(session.questionLimit))
                let replay = try QuizSession(countries: countries, seas: seas, rivers: try RiverRepository.loadCatalog(), wonders: try NaturalWonderRepository.loadCatalog(), usStates: try USStateRepository.loadCatalog(), mountainRanges: try MountainRangeRepository.loadCatalog(), settings: session.settings, seed: 42, now: { now })
                XCTAssertNil(replay.result.elapsedTime)
            }
        }
    }

    func testUnlimitedGameFinishesWithoutReadingTheClock() throws {
        var clockReads = 0
        var session = try QuizSession(countries: countries(), settings: GameSettings(mode: .flags), seed: 42, now: {
            clockReads += 1
            return .now
        })
        let question = try XCTUnwrap(session.question)
        XCTAssertTrue(session.submit(question.correctID))
        try session.advance()
        session.finish()
        XCTAssertNil(session.result.elapsedTime)
        XCTAssertEqual(clockReads, 0)
    }

    func testAroundWorldMixesEveryModuleAndSharesProgress() throws {
        let settings = GameSettings(continent: .southAmerica, mode: .aroundWorld, questionCount: 10)
        let catalog = try SeaMapRepository.loadCatalog()
        let countries = try countries()
        var session = try QuizSession(countries: countries, seas: catalog, settings: settings, seed: 42)
        let replay = try QuizSession(countries: countries, seas: catalog, settings: settings, seed: 42)
        XCTAssertEqual(session.question, replay.question)
        var firstRound = Set<GameMode>()
        var seen = Set<String>()
        for index in 1...10 {
            let question = try XCTUnwrap(session.question)
            XCTAssertEqual(question.id, index)
            XCTAssertEqual(question.subject.continent, .southAmerica)
            XCTAssertTrue(seen.insert("\(question.mode.rawValue):\(question.correctID)").inserted)
            if index <= 4 { firstRound.insert(question.mode) }
            XCTAssertTrue(session.submit(question.correctID))
            XCTAssertFalse(session.submit(question.correctID))
            try session.advance()
        }
        XCTAssertEqual(firstRound, [.capitals, .flags, .country, .seas])
        XCTAssertTrue(session.isFinished)
        XCTAssertEqual(session.result.correct, 10)
    }

    func testAroundWorldAllQuestionsAndUnlimitedCycle() throws {
        let countries = try countries()
        let seas = try SeaMapRepository.loadCatalog()
        let expected = countries.count * 3 + seas.count
        for length in [-1, 0, 20] {
            var session = try QuizSession(countries: countries, seas: seas, rivers: try RiverRepository.loadCatalog(), wonders: try NaturalWonderRepository.loadCatalog(), usStates: try USStateRepository.loadCatalog(), mountainRanges: try MountainRangeRepository.loadCatalog(),
                                          settings: GameSettings(mode: .aroundWorld, questionCount: length), seed: 17)
            XCTAssertEqual(session.questionLimit, length == -1 ? expected : length)
            var seen = Set<String>()
            for _ in 0..<(length == 20 ? 20 : expected) {
                let question = try XCTUnwrap(session.question)
                XCTAssertTrue(seen.insert("\(question.mode.rawValue):\(question.correctID)").inserted)
                XCTAssertTrue(session.submit(question.correctID))
                try session.advance()
            }
            XCTAssertEqual(session.isFinished, length != 0)
            if length == 0 { XCTAssertEqual(session.question?.id, expected + 1) }
        }
    }

    @MainActor
    func testAroundWorldUsesBothMapRepositoriesAndClassicAnswers() throws {
        let model = AppViewModel(profileRepository: MemoryProfileRepository(), mapInteraction: .chooseName)
        let previous = model.settings
        defer { model.settings = previous }
        model.settings = GameSettings(continent: .europe, mode: .aroundWorld, questionCount: 10)
        let seaCount = try SeaMapRepository.loadCatalog().filter { $0.mapRegion(for: .europe) != nil }.count
        XCTAssertEqual(model.poolCount, model.countries.filter { $0.continent == .europe }.count * 3 + seaCount)
        XCTAssertEqual(GameSettings.questionCountTitle(-1, mode: .aroundWorld), "Všechny otázky")
        model.start()
        for index in 1...4 {
            let question = try XCTUnwrap(model.session?.question)
            if question.mode.isMapQuiz {
                let context = try XCTUnwrap(model.countryQuestion)
                XCTAssertNotNil(context.map.shape(for: question.correctID))
                model.submit(question.correctID)
                XCTAssertNil(model.session?.selectedID)
                model.selectCountry(question.correctID)
                model.submitSelectedCountry()
            } else {
                XCTAssertNil(model.countryQuestion)
                model.selectCountry(question.correctID)
                XCTAssertNil(model.countrySelection)
                model.submit(question.correctID)
            }
            XCTAssertEqual(model.session?.score, index)
            model.advance()
            XCTAssertNil(model.countrySelection)
        }
        model.playAgain()
        XCTAssertEqual(model.session?.settings.mode, .aroundWorld)
        XCTAssertEqual(model.session?.question?.id, 1)
        XCTAssertEqual(model.session?.score, 0)
    }

    private var testBundle: Bundle {
        #if SWIFT_PACKAGE
        return .module
        #else
        return Bundle(for: Self.self)
        #endif
    }
    func countries() throws -> [Country] { try CountryRepository.load() }
    func testIndependentInventory() throws {
        let expected = try JSONDecoder().decode([String: [String]].self, from: Data(contentsOf: testBundle.url(forResource: "reference-inventory", withExtension: "json")!))
        let all = try countries()
        XCTAssertEqual(all.count, 197)
        XCTAssertEqual(Set(all.map(\.id)).count, 197)
        for (continent, ids) in expected {
            XCTAssertEqual(Set(all.filter { $0.continent.rawValue == continent }.map(\.id)), Set(ids), continent)
        }
        for c in all { XCTAssertFalse(c.nameCs.isEmpty); XCTAssertFalse(c.capital.isEmpty); XCTAssertEqual(c.flagAsset, c.id) }
        XCTAssertEqual(all.filter { $0.continent.isPlayable }.count, 197)
    }
    func testEveryCountryBothModesAndDistractors() throws {
        let all = try countries()
        for mode in [GameMode.capitals, .flags] {
            var engine = try QuizEngine(countries: all, settings: GameSettings(mode: mode), seed: 42)
            var seen = Set<String>(); var positions = Set<Int>()
            for _ in 0..<197 {
                let q = try engine.nextQuestion()
                seen.insert(q.subject.id)
                XCTAssertEqual(q.options.count, 4)
                XCTAssertEqual(Set(q.options.map(\.text)).count, 4)
                XCTAssertEqual(q.options.filter { $0.id == q.correctID }.count, 1)
                positions.insert(q.options.firstIndex { $0.id == q.correctID }!)
                for o in q.options {
                    let origin = all.first { $0.id == o.id }!
                    XCTAssertEqual(origin.continent, q.subject.continent)
                    if mode == .capitals && o.id != q.correctID {
                        XCTAssertFalse(try XCTUnwrap(q.subject.country).acceptedCapitals.contains(o.text))
                    }
                }
            }
            XCTAssertEqual(seen.count, 197); XCTAssertEqual(positions.count, 4)
        }
    }
    func testEverySelectionAndFiniteNoRepeats() throws {
        for continent in Continent.playable {
            for count in [10, 20] {
                if [Continent.southAmerica, .oceania].contains(continent) && count == 20 {
                    XCTAssertThrowsError(try QuizSession(countries: countries(), settings: GameSettings(continent: continent, questionCount: count), seed: 7))
                    continue
                }
                var session = try QuizSession(countries: countries(), settings: GameSettings(continent: continent, questionCount: count), seed: 7)
                var seen = Set<String>()
                for i in 0..<count {
                    let q = try XCTUnwrap(session.question)
                    XCTAssertTrue(seen.insert(q.subject.id).inserted)
                    XCTAssertTrue(session.submit(q.correctID))
                    XCTAssertFalse(session.submit(q.correctID))
                    XCTAssertFalse(session.submit("invalid"))
                    XCTAssertEqual(session.score, i + 1)
                    try session.advance()
                }
                XCTAssertTrue(session.isFinished); XCTAssertEqual(session.result.correct, count)
                XCTAssertEqual(session.result.answered, count); XCTAssertEqual(session.result.accuracy, 100)
            }
        }
    }
    func testSmallPoolCyclesWithoutImmediateRepeat() throws {
        var engine = try QuizEngine(countries: countries(), settings: GameSettings(continent: .southAmerica), seed: 25)
        var previous: String?; var cycle = Set<String>()
        for i in 0..<120 {
            let q = try engine.nextQuestion()
            XCTAssertNotEqual(previous, q.subject.id)
            XCTAssertTrue(cycle.insert(q.subject.id).inserted)
            previous = q.subject.id
            if i % 12 == 11 { XCTAssertEqual(cycle.count, 12); cycle.removeAll() }
        }
    }
    func testEvaluationManualFinishAndReset() throws {
        let all = try countries()
        var s = try QuizSession(countries: all, settings: GameSettings(), seed: 8)
        let q = try XCTUnwrap(s.question)
        XCTAssertFalse(s.submit("invalid")); try s.advance(); XCTAssertEqual(s.question?.id, q.id)
        XCTAssertTrue(s.submit(q.options.first { $0.id != q.correctID }!.id))
        XCTAssertEqual(s.result.incorrect, 1); XCTAssertEqual(s.score, 0)
        try s.advance(); XCTAssertEqual(s.answered, 1)
        XCTAssertTrue(s.submit(s.question!.correctID)); s.finish(); s.finish()
        XCTAssertEqual(s.result.answered, 2); XCTAssertEqual(s.result.correct, 1); XCTAssertEqual(s.result.accuracy, 50)
        XCTAssertFalse(s.submit(s.question!.correctID)); try s.advance(); XCTAssertEqual(s.answered, 2)
        s = try QuizSession(countries: all, settings: GameSettings(), seed: 8)
        XCTAssertEqual(s.score, 0); XCTAssertEqual(s.answered, 0); XCTAssertNil(s.selectedID)
        s.finish(); XCTAssertEqual(s.result.accuracy, 0)
    }
    func testInvalidConfigurationsAndReproducibility() throws {
        XCTAssertThrowsError(try QuizEngine(countries: [], settings: GameSettings(), seed: 1))
        XCTAssertThrowsError(try QuizEngine(countries: countries(), settings: GameSettings(questionCount: 30), seed: 1))
        XCTAssertThrowsError(try QuizEngine(countries: countries(), settings: GameSettings(continent: .oceania, questionCount: 20), seed: 1))
        var a = try QuizEngine(countries: countries(), settings: GameSettings(), seed: 123)
        var b = try QuizEngine(countries: countries(), settings: GameSettings(), seed: 123)
        for _ in 0..<100 { XCTAssertEqual(try a.nextQuestion(), try b.nextQuestion()) }
    }
    func testPersistedSettings() {
        let defaults = UserDefaults(suiteName: "QuizTests.preferences")!
        defaults.removePersistentDomain(forName: "QuizTests.preferences")
        XCTAssertEqual(GameSettings.restore(from: defaults), GameSettings())
        let settings = GameSettings(continent: .africa, mode: .flags, questionCount: 20, showCountryName: false)
        settings.save(to: defaults)
        XCTAssertEqual(GameSettings.restore(from: defaults), settings)
        defaults.set(Data("invalid".utf8), forKey: "gameSettings")
        XCTAssertEqual(GameSettings.restore(from: defaults), GameSettings())
        defaults.removePersistentDomain(forName: "QuizTests.preferences")
    }
    #if !SWIFT_PACKAGE
    func testBundledFlagsExistInNativeCatalog() throws {
        for country in try countries() { XCTAssertNotNil(UIImage(named: country.flagAsset), country.id) }
    }
    #endif
    func testMalformedDatabaseAndAmbiguousPoolsAreRejected() throws {
        XCTAssertThrowsError(try CountryRepository.decode(Data("[]".utf8)))
        XCTAssertThrowsError(try CountryRepository.decode(Data("not JSON".utf8)))
        let encoded = try JSONEncoder().encode(countries())
        let rows = try JSONSerialization.jsonObject(with: encoded) as! [[String: Any]]
        let duplicated = try JSONSerialization.data(withJSONObject: [rows[0], rows[0]])
        XCTAssertThrowsError(try CountryRepository.decode(duplicated))
        var invalid = rows[0]; invalid["capital"] = ""
        XCTAssertThrowsError(try CountryRepository.decode(JSONSerialization.data(withJSONObject: [invalid])))
        var same = Array(rows.prefix(4))
        for i in same.indices { same[i]["capital"] = "Stejné město"; same[i]["continent"] = "europe"; same[i]["alternativeCapitals"] = [] }
        let ambiguous = try CountryRepository.decode(JSONSerialization.data(withJSONObject: same))
        XCTAssertThrowsError(try QuizEngine(countries: ambiguous, settings: GameSettings(), seed: 1))
        for error in [QuizError.invalidData, .invalidSettings, .insufficientAnswers, .insufficientCountries] { XCTAssertFalse(error.localizedDescription.isEmpty) }
    }
    func testCombinedFiniteAndUnlimitedSessionBoundaries() throws {
        for count in [10, 20] {
            var session = try QuizSession(countries: countries(), settings: GameSettings(questionCount: count), seed: 93)
            for i in 0..<count {
                let q = session.question!
                let answer = i % 2 == 0 ? q.correctID : q.options.first { $0.id != q.correctID }!.id
                session.submit(answer)
                XCTAssertEqual(session.isLastQuestion, i == count - 1)
                try session.advance()
            }
            XCTAssertEqual(session.result.correct, count / 2)
            XCTAssertEqual(session.result.incorrect, count / 2)
            XCTAssertEqual(session.result.accuracy, 50)
        }
        var unlimited = try QuizSession(countries: countries(), settings: GameSettings(continent: .oceania), seed: 4)
        var last: String?
        for _ in 0..<43 {
            XCTAssertNotEqual(unlimited.question!.subject.id, last)
            last = unlimited.question!.subject.id
            unlimited.submit(unlimited.question!.correctID)
            try unlimited.advance()
            XCTAssertFalse(unlimited.isFinished)
        }
        unlimited.finish(); XCTAssertEqual(unlimited.result.correct, 43)
    }

}

extension QuizTests {
    @MainActor func testAppNavigationConfigurationAndReplay() async throws {
        let original = GameSettings.restore()
        defer { original.save() }
        let model = AppViewModel(profileRepository: MemoryProfileRepository(), mapInteraction: .chooseName)
        model.settings = GameSettings(questionCount: 20)
        model.selectContinent(.oceania)
        XCTAssertEqual(model.settings.questionCount, 10)
        XCTAssertEqual(model.poolCount, 14)
        XCTAssertFalse(model.canUseCount(20))
        model.selectContinent(.southAmerica)
        XCTAssertEqual(model.poolCount, 12)
        model.selectContinent(nil)
        XCTAssertEqual(model.poolCount, 197)
        model.settings = GameSettings(continent: .europe, mode: .flags, questionCount: 10)
        model.start()
        XCTAssertEqual(model.screen, .quiz)
        model.submit(try XCTUnwrap(model.session?.question?.correctID))
        XCTAssertEqual(model.session?.score, 1)
        model.advance()
        XCTAssertEqual(model.session?.question?.id, 2)
        model.finish()
        XCTAssertEqual(model.screen, .results)
        model.playAgain()
        XCTAssertEqual(model.screen, .quiz)
        XCTAssertEqual(model.session?.score, 0)
        XCTAssertEqual(model.settings.mode, .flags)
        model.home()
        XCTAssertEqual(model.screen, .menu)
        XCTAssertNil(model.session)
        model.settings = GameSettings(continent: .oceania, questionCount: 20)
        model.start()
        XCTAssertNotNil(model.error)
        XCTAssertEqual(model.screen, .menu)
        model.reload()
        XCTAssertNil(model.error)
        model.settings = GameSettings(questionCount: 10)
        model.start()
        for _ in 0..<10 { model.submit(model.session!.question!.correctID); model.advance() }
        XCTAssertEqual(model.screen, .results)
        XCTAssertEqual(model.session?.result.correct, 10)
    }
    func testAllCountriesFinishesExactlyOnceForEveryModeAndRegion() throws {
        let all=try countries()
        let regions: [Continent?]=[nil]+Continent.playable.map { Optional($0) }
        for mode in [GameMode.capitals, .flags, .country] {
            for region in regions {
                let eligible=all.filter { region == nil || $0.continent == region }
                var session=try QuizSession(countries:all,settings:GameSettings(continent:region,mode:mode,questionCount:GameSettings.allCountriesQuestionCount),seed:42)
                XCTAssertEqual(session.questionLimit,eligible.count)
                var seen=Set<String>()
                for index in eligible.indices {
                    let question=try XCTUnwrap(session.question)
                    XCTAssertFalse(session.isFinished)
                    XCTAssertEqual(question.id,index+1)
                    XCTAssertTrue(seen.insert(question.subject.id).inserted)
                    if let region { XCTAssertEqual(question.subject.continent,region) }
                    try session.advance()
                    XCTAssertEqual(session.question?.id,question.id,"Next cannot skip an unanswered country")
                    let answer=index%2==0 ? question.correctID : try XCTUnwrap(question.options.first { $0.id != question.correctID }).id
                    XCTAssertTrue(session.submit(answer))
                    XCTAssertFalse(session.submit(answer))
                    XCTAssertEqual(session.isLastQuestion,index==eligible.count-1)
                    XCTAssertFalse(session.isFinished,"The final answer remains visible until Next")
                    try session.advance()
                }
                XCTAssertEqual(seen,Set(eligible.map(\.id)))
                XCTAssertTrue(session.isFinished)
                XCTAssertEqual(session.result.answered,eligible.count)
                XCTAssertEqual(session.result.correct,(eligible.count+1)/2)
                let final=session.question
                try session.advance()
                XCTAssertEqual(session.question,final,"A completed all-country game must never cycle")
                XCTAssertFalse(session.submit(final?.correctID ?? ""))
            }
        }
    }
    func testAllCountriesChoicePersistsWithoutStoringARegionSpecificLength() {
        let defaults=UserDefaults(suiteName:"QuizTests.allCountries")!
        defer { defaults.removePersistentDomain(forName:"QuizTests.allCountries") }
        let settings=GameSettings(continent:.oceania,mode:.country,questionCount:GameSettings.allCountriesQuestionCount)
        settings.save(to:defaults)
        XCTAssertEqual(GameSettings.restore(from:defaults),settings)
        XCTAssertEqual(GameSettings.questionCountTitle(GameSettings.allCountriesQuestionCount),"Všechny země")
        XCTAssertEqual(GameSettings.questionCountChoices,[10,20,0,GameSettings.allCountriesQuestionCount])
    }
    @MainActor func testAllCountriesRecomputesLengthAfterRegionChangesAndReplay() async throws {
        let original=GameSettings.restore(); defer { original.save() }
        let model=AppViewModel(profileRepository: MemoryProfileRepository(), mapInteraction: .chooseName)
        model.settings=GameSettings(continent:.southAmerica,mode:.country,questionCount:GameSettings.allCountriesQuestionCount)
        for region: Continent? in [.southAmerica,.oceania,.europe,nil] {
            model.selectContinent(region)
            XCTAssertEqual(model.settings.questionCount,GameSettings.allCountriesQuestionCount)
            XCTAssertTrue(model.canUseCount(GameSettings.allCountriesQuestionCount))
            model.start()
            XCTAssertNil(model.error)
            XCTAssertEqual(model.session?.questionLimit,model.poolCount)
            let target=try XCTUnwrap(model.countryQuestion?.countryID)
            model.selectCountry(target); model.submitSelectedCountry()
            model.playAgain()
            XCTAssertEqual(model.session?.settings.questionCount,GameSettings.allCountriesQuestionCount)
            XCTAssertEqual(model.session?.questionLimit,model.poolCount)
            XCTAssertEqual(model.session?.score,0)
            model.home()
        }
        XCTAssertFalse(model.canUseCount(-2))
    }

}
