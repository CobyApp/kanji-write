import ComposableArchitecture
import CoreGraphics
import SharedModels
import WritingCanvas
import XCTest

@testable import Practice

final class StrokeCoachTests: XCTestCase {
    private let two = ["M20,30 L88,30", "M12,85 L96,85"]
    private func card(_ id: Int) -> StrokeCoach.Card {
        .init(item: PracticeItem(id: id, answer: "二", glosses: [:]), strokes: two)
    }
    private func write(_ coach: inout StrokeCoach) {
        for stroke in two { coach.draw(StrokeMatcher.points(stroke)) }
    }

    func testAKanjiIsWrittenThreeTimesWithLessHelp() {
        var coach = StrokeCoach([card(1)])
        XCTAssertTrue(coach.highlightsStroke)
        write(&coach); coach.advance()
        XCTAssertEqual(coach.step, .dots)
        XCTAssertFalse(coach.highlightsStroke)
        XCTAssertTrue(coach.showsStart)
        write(&coach); coach.advance()
        XCTAssertEqual(coach.step, .memory)
        XCTAssertFalse(coach.showsStart)
        write(&coach)
        XCTAssertTrue(coach.kanjiIsDone)
        coach.advance()
        XCTAssertTrue(coach.isFinished)
        XCTAssertEqual(coach.clean, 1)
        XCTAssertTrue(coach.helped.isEmpty)
    }

    func testAKanjiThatNeededHelpComesBackOnceFromMemory() {
        var coach = StrokeCoach([card(1), card(2)])
        write(&coach); coach.advance(); write(&coach); coach.advance()
        coach.draw([CGPoint(x: 50, y: 5), CGPoint(x: 50, y: 100)])
        XCTAssertFalse(coach.highlightsStroke)
        coach.draw([CGPoint(x: 50, y: 5), CGPoint(x: 50, y: 100)])
        XCTAssertTrue(coach.highlightsStroke)          // twice wrong: shown
        write(&coach); coach.advance()
        XCTAssertEqual(coach.card?.id, 2)
        XCTAssertEqual(coach.done, 0)                   // 1 still has to come back
        coach.skip()
        XCTAssertEqual(coach.card?.id, 1)
        XCTAssertEqual(coach.step, .memory)
        coach.showStroke()
        write(&coach); coach.advance()
        XCTAssertTrue(coach.isFinished)                 // help again does not loop forever
        XCTAssertEqual(coach.clean, 0)
        XCTAssertEqual(coach.helped.map(\.id), [1])
    }

    @MainActor
    func testARoundLoadsEachKanjisStrokes() async {
        let two = two
        let store = TestStore(initialState: PracticeFeature.State()) { PracticeFeature() } withDependencies: {
            $0.dictionaryClient.strokeOrder = { $0 == 1 ? two : [] }
        }
        store.exhaustivity = .off
        await store.send(.startCoach([card(1).item, card(2).item]))
        await store.receive(\.coachLoaded)
        XCTAssertEqual(store.state.phase, .coaching)
        XCTAssertEqual(store.state.coach?.total, 1)     // no strokes, nothing to check
        await store.send(.exitToSetup)
        XCTAssertNil(store.state.coach)
    }
}
