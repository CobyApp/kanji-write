import ComposableArchitecture
import Foundation
import KanjiDetail
import KanjiListFeature
import Practice
import Review
import SharedModels
import TestMode
import Worksheet
import XCTest

@testable import AppFeature

private extension Kanji {
    static let yama = Kanji(id: 1, literal: "山", strokeCount: 3, grade: 1,
                            jlptLevel: "N5", onReadings: ["サン"], kunReadings: ["やま"])
    static let gaku = Kanji(id: 2, literal: "学", strokeCount: 8, grade: 1,
                            jlptLevel: "N5", onReadings: ["ガク"], kunReadings: ["まな.ぶ"])
}

private extension WordEntry {
    static let yamamichi = WordEntry(id: 10, surface: "山道", reading: "やまみち",
                                     meaningEn: "mountain path")
}

@MainActor
final class RootFeatureTests: XCTestCase {
    func testSettingsSheetToggles() async {
        let store = TestStore(initialState: RootFeature.State()) { RootFeature() }
        store.exhaustivity = .off

        await store.send(.setShowSettings(true))
        XCTAssertTrue(store.state.showSettings)
        await store.send(.setShowSettings(false))
        XCTAssertFalse(store.state.showSettings)
    }

    func testSearchListsTypedKanjiFirst() {
        let glosses = [1: ["en": "mountain"], 2: ["en": "study"]]
        XCTAssertEqual(matchingKanji("学山", in: [.yama, .gaku], glosses: glosses).map(\.literal), ["学", "山"])
        XCTAssertEqual(matchingKanji("mountain", in: [.yama, .gaku], glosses: glosses).map(\.literal), ["山"])
    }

    func testHomeSearchAndSpeedQuizOpen() async {
        var initial = RootFeature.State()
        initial.review.kanji = IdentifiedArray(uniqueElements: [.yama])
        let store = TestStore(initialState: initial) { RootFeature() }
        store.exhaustivity = .off

        await store.send(.openSearch)
        guard case let .wordDictionary(search) = store.state.path.first else {
            return XCTFail("expected search pushed")
        }
        XCTAssertTrue(search.startsSearching)
        XCTAssertEqual(search.kanji.map(\.literal), ["山"])

        await store.send(.startSpeedQuiz(level: "N5"))
        guard case let .speed(quiz) = store.state.session else { return XCTFail("expected the speed quiz") }
        XCTAssertEqual(quiz.level, "N5")
    }

    func testKanjiLinkWaitsForTheDictionary() async throws {
        let store = TestStore(initialState: RootFeature.State()) { RootFeature() }
        store.exhaustivity = .off
        let url = try XCTUnwrap(StudyCard(glyph: "学", meaning: "", readings: "").url)

        await store.send(.openLink(url))
        XCTAssertTrue(store.state.path.isEmpty)
        await store.send(.review(.loaded([], [.yama, .gaku], 0, [:])))
        guard case let .kanji(detail) = store.state.path.first else { return XCTFail("expected 学 opened") }
        XCTAssertEqual(detail.kanji.literal, "学")
        XCTAssertEqual(store.state.path.count, 1)
    }

    func testKanjiLinkKeepsARunningSession() async throws {
        var initial = RootFeature.State()
        initial.review.kanji = IdentifiedArray(uniqueElements: [.yama])
        initial.session = .speed(SpeedQuizFeature.State(level: "N5"))
        let store = TestStore(initialState: initial) { RootFeature() }
        store.exhaustivity = .off

        await store.send(.openLink(try XCTUnwrap(URL(string: "mykanji://kanji/%E5%B1%B1"))))
        XCTAssertNotNil(store.state.session)
        XCTAssertEqual(store.state.sessionPath.count, 1)
        XCTAssertTrue(store.state.path.isEmpty)
    }

    func testPublishedSnapshotKeepsItsQuestionsUntilTheCardsChange() async {
        let published = LockIsolated<[StudySnapshot]>([])
        var initial = RootFeature.State()
        initial.review.kanji = IdentifiedArray(uniqueElements: [.yama, .gaku])
        initial.review.glosses = [1: ["en": "mountain; hill"], 2: ["en": "study"]]
        let words = ["一", "二", "三", "四", "五"].enumerated().map { index, kanji in
            WordEntry(id: index, surface: kanji + "人", reading: ["いちにん", "ふたにん", "さんにん", "よにん", "ごにん"][index],
                      meaningEn: "\(index)")
        }
        let store = TestStore(initialState: initial) { RootFeature() } withDependencies: {
            $0.date.now = Date(timeIntervalSince1970: 86_400 * 3)
            $0.dictionaryClient.words = { id, _ in id == 1 ? [.yamamichi] : [] }
            $0.dictionaryClient.jlptVocabulary = { _, _ in words }
            $0.snapshotPublisher.current = { published.value.last }
            $0.snapshotPublisher.publish = { snapshot in published.withValue { $0.append(snapshot) } }
        }
        store.exhaustivity = .off

        await store.send(.publishSnapshot(level: ExamLevel(rawValue: "N5")!, language: .en, kanji: [.yama])).finish()
        await store.send(.publishSnapshot(level: ExamLevel(rawValue: "N5")!, language: .en, kanji: [.yama])).finish()
        await store.send(.publishSnapshot(level: ExamLevel(rawValue: "N5")!, language: .en, kanji: [.gaku])).finish()

        XCTAssertEqual(published.value.count, 3)
        let first = published.value[0]
        XCTAssertEqual(first.title, "JLPT N5")
        XCTAssertEqual(first.day, 3)
        XCTAssertEqual(first.cards, [StudyCard(
            glyph: "山", meaning: "mountain", readings: "サン・やま",
            word: "山道", wordReading: "やまみち", wordMeaning: "mountain path")])
        XCTAssertEqual(first.questions.count, 5)
        XCTAssertTrue(first.questions.allSatisfy { $0.options.contains($0.answer) && $0.options.count == 4 })
        XCTAssertEqual(published.value[1], first)
        XCTAssertEqual(published.value[2].cards.map(\.glyph), ["学"])
        XCTAssertNil(published.value[2].cards[0].word)
    }

    func testCardTurnsEveryHourAndWithTheButton() {
        let snapshot = StudySnapshot.sample(.en)
        let start = Date(timeIntervalSince1970: 0)
        XCTAssertEqual(snapshot.cardIndex(at: start), 0)
        XCTAssertEqual(snapshot.cardIndex(at: start.addingTimeInterval(3599)), 0)
        XCTAssertEqual(snapshot.cardIndex(at: start.addingTimeInterval(3600)), 1)
        XCTAssertEqual(snapshot.cardIndex(at: start, offset: snapshot.cards.count + 1), 1)
    }

    func testQuizRoundScoresAndCollectsMisses() {
        let pool = (0..<12).map { StudyQuestion(word: "\($0)", meaning: "", answer: "a", options: ["a", "b"]) }
        var rng = SystemRandomNumberGenerator()
        var round = QuizRound(from: pool, using: &rng)
        XCTAssertEqual(round.questions.count, 10)
        XCTAssertEqual(round.choose("b"), false)
        XCTAssertNil(round.choose("a"))
        XCTAssertEqual(round.score, 0)
        round.advance()
        round.advance()   // nothing chosen: stays
        XCTAssertEqual(round.index, 1)
        while !round.isFinished { _ = round.choose("a"); round.advance() }
        XCTAssertEqual(round.score, 9)
        XCTAssertEqual(round.missed.count, 1)
    }

    func testOpenDictionaryPushesBrowse() async {
        var initial = RootFeature.State()
        initial.review.kanji = IdentifiedArray(uniqueElements: [.yama])
        let store = TestStore(initialState: initial) { RootFeature() }
        store.exhaustivity = .off

        await store.send(.openDictionary)
        guard case .dictionary = store.state.path.first else {
            return XCTFail("expected the dictionary browse pushed as the stack root")
        }
    }

    func testKanjiSelectedMakesKanjiTheStackRoot() async {
        let store = TestStore(initialState: RootFeature.State()) { RootFeature() }
        store.exhaustivity = .off

        await store.send(.kanjiSelected(.yama))
        XCTAssertEqual(store.state.path.count, 1)
        guard case let .kanji(detail) = store.state.path.first else {
            return XCTFail("expected a kanji at the stack root")
        }
        XCTAssertEqual(detail.kanji, .yama)
    }

    func testLevelSelectedPushesKanjiList() async {
        var initial = RootFeature.State()
        initial.review.kanji = IdentifiedArray(uniqueElements: [.yama, .gaku])
        let store = TestStore(initialState: initial) { RootFeature() }
        store.exhaustivity = .off

        await store.send(.levelSelected(KanjiLevel(level: "N5")))
        guard case let .kanjiList(list) = store.state.path.first else {
            return XCTFail("expected a kanji list at the stack root")
        }
        XCTAssertEqual(list.kanji, [.yama, .gaku])
    }

    func testWordTappedInKanjiDetailPushesWordDetail() async {
        var initial = RootFeature.State()
        initial.path = StackState([.kanji(KanjiDetailFeature.State(kanji: .yama))])
        let store = TestStore(initialState: initial) { RootFeature() }
        store.exhaustivity = .off

        let id = store.state.path.ids.first!
        await store.send(.path(.element(id: id, action: .kanji(.wordTapped(.yamamichi)))))
        XCTAssertEqual(store.state.path.count, 2)
        guard case let .word(word) = store.state.path.last else {
            return XCTFail("expected a word pushed on top")
        }
        XCTAssertEqual(word.word, .yamamichi)
    }

    func testKanjiTappedInWordDetailPushesKanjiDetail() async {
        var initial = RootFeature.State()
        initial.path = StackState([.word(WordDetailFeature.State(word: .yamamichi))])
        let store = TestStore(initialState: initial) { RootFeature() }
        store.exhaustivity = .off

        let id = store.state.path.ids.first!
        await store.send(.path(.element(id: id, action: .word(.kanjiTapped(.gaku)))))
        XCTAssertEqual(store.state.path.count, 2)
        guard case let .kanji(detail) = store.state.path.last else {
            return XCTFail("expected a kanji pushed on top")
        }
        XCTAssertEqual(detail.kanji, .gaku)
    }

    func testStartStudyPresentsWorksheetSession() async {
        let store = TestStore(initialState: RootFeature.State()) { RootFeature() }
        store.exhaustivity = .off

        await store.send(.startStudy(pullAhead: false))
        guard case .worksheet = store.state.session else {
            return XCTFail("expected a worksheet session")
        }
    }

    func testWritingOpensTheStrokeCoach() async {
        let store = TestStore(initialState: RootFeature.State()) { RootFeature() }
        store.exhaustivity = .off
        await store.send(.startPractice)
        guard case .practice = store.state.session else { return XCTFail("expected a practice session") }
    }

    func testTheMockPaperAsksHowToMarkItFirst() async {
        let store = TestStore(initialState: RootFeature.State()) { RootFeature() }
        store.exhaustivity = .off
        await store.send(.startKankenRealExam(level: .k5, language: .ko))
        guard case let .kanken(mock) = store.state.session else { return XCTFail("expected an exam session") }
        XCTAssertTrue(mock.isRealExamIntro)
        XCTAssertFalse(mock.isPlaying)
        await store.finish()
    }

    /// Old notifications and widgets may still link to the notebook, which is gone.
    func testAnOldNotebookLinkOpensTheReview() async throws {
        let store = TestStore(initialState: RootFeature.State()) { RootFeature() }
        store.exhaustivity = .off
        await store.send(.openLink(try XCTUnwrap(URL(string: "mykanji://notebook"))))
        await store.receive(\.startQuiz)
        guard case .quiz = store.state.session else { return XCTFail("expected the review quiz") }
    }

    func testDismissingSessionClearsIt() async {
        var initial = RootFeature.State()
        initial.session = .worksheet(WorksheetFeature.State())
        let store = TestStore(initialState: initial) {
            RootFeature()
        } withDependencies: {
            // Session end reloads records, which stamps `today` off the date clock.
            $0.date = .constant(Date(timeIntervalSince1970: 0))
        }
        store.exhaustivity = .off

        await store.send(.session(.dismiss))
        XCTAssertNil(store.state.session)
    }

    // MARK: Progress from the learner's other devices

    func testProgressFromAnotherDeviceIsShown() async {
        let record = ReviewRecord(kanjiID: 1, stability: 5, difficulty: 5, due: 100, lastReviewedDay: 95)
        let store = TestStore(initialState: RootFeature.State()) { RootFeature() } withDependencies: {
            $0.progressSync.sync = { true }
            $0.reviewStore.loadRecords = { [record] }
            $0.kanjiBookmarkStore.load = { [7] }
            $0.date = .constant(Date(timeIntervalSince1970: 0))
        }
        store.exhaustivity = .off
        await store.send(.syncProgress)
        await store.receive(\.progressSynced)
        await store.finish()
        await store.skipReceivedActions()
        XCTAssertEqual(store.state.review.records.ids, [1])
        XCTAssertEqual(store.state.bookmarkedIDs, [7])
    }

    func testSyncWaitsForTheSessionToEnd() async {
        let synced = LockIsolated(0)
        var initial = RootFeature.State()
        initial.session = .worksheet(WorksheetFeature.State())
        let store = TestStore(initialState: initial) { RootFeature() } withDependencies: {
            $0.progressSync.sync = { synced.withValue { $0 += 1 }; return false }
            $0.date = .constant(Date(timeIntervalSince1970: 0))
        }
        store.exhaustivity = .off
        await store.send(.syncProgress)
        XCTAssertEqual(synced.value, 0)
        await store.send(.session(.dismiss))
        await store.receive(\.syncProgress)
        await store.finish()
        XCTAssertEqual(synced.value, 1)
    }

    // MARK: In-session navigation (drilling while studying)

    func testWordTappedWhileStudyingDrillsOnSessionPath() async {
        var initial = RootFeature.State()
        initial.session = .worksheet(WorksheetFeature.State())
        let store = TestStore(initialState: initial) { RootFeature() }
        store.exhaustivity = .off

        await store.send(.session(.presented(.worksheet(.wordTapped(.yamamichi)))))
        XCTAssertEqual(store.state.sessionPath.count, 1)
        guard case let .word(word) = store.state.sessionPath.first else {
            return XCTFail("expected the word pushed on the in-session stack")
        }
        XCTAssertEqual(word.word, .yamamichi)
    }

    func testKanjiTappedInSessionWordDrillsToKanji() async {
        var initial = RootFeature.State()
        initial.session = .worksheet(WorksheetFeature.State())
        initial.sessionPath = StackState([.word(WordDetailFeature.State(word: .yamamichi))])
        let store = TestStore(initialState: initial) { RootFeature() }
        store.exhaustivity = .off

        let id = store.state.sessionPath.ids.first!
        await store.send(.sessionPath(.element(id: id, action: .word(.kanjiTapped(.gaku)))))
        XCTAssertEqual(store.state.sessionPath.count, 2)
        guard case let .kanji(detail) = store.state.sessionPath.last else {
            return XCTFail("expected the kanji pushed on the in-session stack")
        }
        XCTAssertEqual(detail.kanji, .gaku)
    }

    func testDismissingSessionClearsSessionPath() async {
        var initial = RootFeature.State()
        initial.session = .worksheet(WorksheetFeature.State())
        initial.sessionPath = StackState([.word(WordDetailFeature.State(word: .yamamichi))])
        let store = TestStore(initialState: initial) {
            RootFeature()
        } withDependencies: {
            $0.date = .constant(Date(timeIntervalSince1970: 0))
        }
        store.exhaustivity = .off

        await store.send(.session(.dismiss))
        XCTAssertTrue(store.state.sessionPath.isEmpty)
    }
}
