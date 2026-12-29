import ComposableArchitecture
import SharedModels
import XCTest

@testable import TestMode

@MainActor
final class SpeedQuizTests: XCTestCase {
    private func word(_ id: Int, _ surface: String, _ reading: String) -> WordEntry {
        WordEntry(id: id, surface: surface, reading: reading, meaningEn: "m\(id)")
    }

    private var pool: [WordEntry] {
        [word(1, "食べる", "たべる"), word(2, "調べる", "しらべる"), word(3, "比べる", "くらべる"),
         word(4, "並べる", "ならべる"), word(5, "明日", "あした"), word(6, "明日", "あす"),
         word(7, "今日", "きょう"), word(8, "学校", "がっこう"), word(9, "先生", "せんせい"),
         word(10, "電車", "でんしゃ"), word(11, "写真", "しゃしん")]
    }

    func testEveryQuestionHasFourReadingsAndOneRightAnswer() {
        var rng = SystemRandomNumberGenerator()
        for _ in 0..<20 {
            let questions = speedQuestions(from: pool, using: &rng)
            XCTAssertEqual(questions.count, pool.count)
            for question in questions {
                XCTAssertEqual(Set(question.options).count, 4)
                XCTAssertTrue(question.options.contains(question.word.reading))
                if question.word.surface == "明日" {
                    XCTAssertEqual(question.options.filter { ["あした", "あす"].contains($0) }.count, 1)
                }
            }
        }
    }

    func testVisibleKanaNeverGivesTheAnswerAway() throws {
        var rng = SystemRandomNumberGenerator()
        let question = try XCTUnwrap(speedQuestions(from: pool, using: &rng).first { $0.word.surface == "食べる" })
        XCTAssertTrue(question.options.allSatisfy { $0.hasSuffix("べる") }, "\(question.options)")
    }

    private func playing(_ questions: [SpeedQuestion]) -> SpeedQuizFeature.State {
        var state = SpeedQuizFeature.State(level: "N5")
        state.questions = questions
        state.phase = .playing
        return state
    }

    func testStreaksScoreMoreAndAMissCostsTime() async {
        let q = SpeedQuestion(word: word(1, "学校", "がっこう"), options: ["がっこう", "a", "b", "c"])
        let store = TestStore(initialState: playing([q, q])) { SpeedQuizFeature(sleep: { _ in try await Task.never() }) }
        store.exhaustivity = .off

        await store.send(.choose("がっこう"))
        await store.send(.choose("a"))   // already answered
        XCTAssertEqual(store.state.score, 10)
        await store.send(.advance)
        await store.send(.choose("がっこう"))
        XCTAssertEqual(store.state.score, 21)
        await store.send(.advance)
        await store.send(.choose("a"))
        XCTAssertEqual(store.state.combo, 0)
        XCTAssertEqual(store.state.bestCombo, 2)
        XCTAssertEqual(store.state.remaining, 57)
        XCTAssertEqual(store.state.missed.map(\.id), [1])
        await store.send(.advance)
    }

    func testTheClockEndsTheRound() async {
        let q = SpeedQuestion(word: word(1, "学校", "がっこう"), options: ["がっこう", "a", "b", "c"])
        var ready = playing([q])
        ready.phase = .ready
        let store = TestStore(initialState: ready) { SpeedQuizFeature(sleep: { _ in try await Task.never() }) }
        store.exhaustivity = .off
        await store.send(.start(best: 5))
        await store.send(.choose("がっこう"))
        for _ in 0..<60 { await store.send(.tick) }
        XCTAssertEqual(store.state.phase, .finished)
        XCTAssertTrue(store.state.isNewBest)
    }
}
