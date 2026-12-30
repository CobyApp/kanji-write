import ComposableArchitecture
import DictionaryClient
import Foundation
import SharedModels

/// The saved words of the wordbook. They are kept as review records, as before the
/// wordbook had its own review, so nobody loses theirs. Words are saved from their
/// detail screen.
@Reducer
public struct WordReviewFeature {
    @ObservableState
    public struct State: Equatable {
        public var records: IdentifiedArrayOf<ReviewRecord> = []
        public var words: IdentifiedArrayOf<WordEntry> = []
        public var isLoading = false
        public init() {}

    }

    public enum Action: Equatable {
        case onAppear
        case loaded([ReviewRecord], [WordEntry])
        case remove(wordID: Int)    // drop a word from the wordbook
        case wordTapped(WordEntry)  // delegate → parent pushes the word detail
    }

    @Dependency(\.wordReviewStore) var wordReviewStore
    @Dependency(\.dictionaryClient) var dictionaryClient

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .onAppear:
                // Reload each appearance so words just saved elsewhere show up.
                state.isLoading = true
                return .run { send in
                    let records = await wordReviewStore.loadRecords()
                    var words: [WordEntry] = []
                    for record in records {
                        if let word = try? await dictionaryClient.word(record.kanjiID) {
                            words.append(word)
                        }
                    }
                    await send(.loaded(records, words))
                }
            case let .loaded(records, words):
                state.isLoading = false
                state.records = IdentifiedArray(uniqueElements: records)
                state.words = IdentifiedArray(uniqueElements: words)
                return .none
            case let .remove(wordID):
                state.records.remove(id: wordID)
                state.words.remove(id: wordID)
                // From the file: another device may have added words meanwhile.
                return .run { _ in
                    let saved = await wordReviewStore.loadRecords()
                    await wordReviewStore.saveRecords(saved.filter { $0.kanjiID != wordID })
                }
            case .wordTapped:
                return .none  // handled by the parent (navigation)
            }
        }
    }
}
