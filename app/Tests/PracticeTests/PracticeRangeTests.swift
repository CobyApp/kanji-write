import ComposableArchitecture
import SharedModels
import XCTest

@testable import Practice

@MainActor
final class PracticeRangeTests: XCTestCase {
    private func loaded(_ kanji: [Kanji]) async -> TestStoreOf<PracticeFeature> {
        let store = TestStore(initialState: PracticeFeature.State()) {
            PracticeFeature()
        } withDependencies: {
            $0.dictionaryClient.strokeOrder = { _ in ["M10,50 L100,50"] }
        }
        store.exhaustivity = .off
        await store.send(.loaded(kanji, [:]))
        return store
    }

    /// A level can hold far fewer kanji than the range remembered from another.
    func testARangeNeverReachesPastTheLevel() async {
        let store = await loaded(Self.threeKanji)
        await store.send(.setEnd(19))
        XCTAssertEqual(store.state.count, 3)
        await store.send(.startTapped)
        await store.receive(\.coachLoaded)
        XCTAssertEqual(store.state.coach?.total, 3)
        XCTAssertEqual(store.state.phase, .coaching)
    }

    func testOnlyTheChosenRangeIsWritten() async {
        let store = await loaded(Self.threeKanji)
        await store.send(.setStart(1))
        await store.send(.setEnd(2))
        await store.send(.startTapped)
        await store.receive(\.coachLoaded)
        XCTAssertEqual(store.state.coach?.total, 2)
        XCTAssertEqual(store.state.coach?.card?.item.answer, "川")

        // Closing a run returns to setup with the range as it was.
        await store.send(.exitToSetup)
        XCTAssertEqual(store.state.phase, .setup)
        XCTAssertEqual(store.state.start, 1)
    }

    func testAnEmptyLevelHasNothingToStart() async {
        let store = await loaded([])
        XCTAssertEqual(store.state.count, 0)
        await store.send(.startTapped)
        XCTAssertEqual(store.state.phase, .setup)
    }

    private static var threeKanji: [Kanji] {
        ["山", "川", "空"].enumerated().map { index, literal in
            Kanji(id: index + 1, literal: literal, strokeCount: 3, grade: 1,
                  jlptLevel: "N5", kankenLevel: "10級",
                  kankenMemberships: ["10級"], hasVerifiedStrokeOrder: true,
                  onReadings: ["サン"], kunReadings: ["やま"], radical: 46)
        }
    }
}
