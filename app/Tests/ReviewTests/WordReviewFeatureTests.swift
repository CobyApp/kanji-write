import ComposableArchitecture
import Foundation
import SharedModels
import XCTest

@testable import Review

@MainActor
final class WordReviewFeatureTests: XCTestCase {
    func testOnAppearLoadsSavedWords() async {
        let record = ReviewRecord(kanjiID: 1, stability: 5, difficulty: 5,
                                  due: 100, lastReviewedDay: 95)
        let store = TestStore(initialState: WordReviewFeature.State()) {
            WordReviewFeature()
        } withDependencies: {
            $0.wordReviewStore.loadRecords = { [record] }
            $0.dictionaryClient.word = { id in
                WordEntry(id: id, surface: "山", reading: "やま", meaningEn: "mountain")
            }
        }
        store.exhaustivity = .off

        await store.send(.onAppear)
        await store.receive(\.loaded)
        XCTAssertEqual(store.state.words[id: 1]?.surface, "山")
    }

    func testRemovingAWordSavesTheRest() async {
        let saved = LockIsolated<[ReviewRecord]?>(nil)
        let records = [1, 2].map { ReviewRecord(kanjiID: $0, stability: 5, difficulty: 5, due: 100, lastReviewedDay: 95) }
        var initial = WordReviewFeature.State()
        initial.records = records.reduce(into: []) { $0.append($1) }
        let store = TestStore(initialState: initial) { WordReviewFeature() } withDependencies: {
            $0.wordReviewStore.loadRecords = { records }
            $0.wordReviewStore.saveRecords = { saved.setValue($0) }
        }
        store.exhaustivity = .off
        await store.send(.remove(wordID: 1))
        XCTAssertEqual(saved.value?.map(\.kanjiID), [2])
    }
}
