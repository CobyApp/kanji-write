import ComposableArchitecture
import DictionaryClient
import Foundation
import Review
import SharedModels

@Reducer
public struct KanjiDetailFeature {
    @ObservableState
    public struct State: Equatable {
        public var kanji: Kanji
        /// The list this detail was opened from + the current position, so prev/
        /// next can step through it without returning to the list.
        public var siblings: [Kanji]
        public var index: Int
        public var glosses: [String: String] = [:]
        public var words: IdentifiedArrayOf<WordEntry> = []
        public var sentences: [ExampleSentence] = []
        public var strokePaths: [String] = []
        public var isLoading = false
        public var isBookmarked = false

        public init(kanji: Kanji, siblings: [Kanji] = [], index: Int = 0) {
            self.kanji = kanji
            self.siblings = siblings.isEmpty ? [kanji] : siblings
            self.index = siblings.isEmpty ? 0 : index
        }

        public var hasPrev: Bool { index > 0 }
        public var hasNext: Bool { index < siblings.count - 1 }
    }

    public enum Action: Equatable {
        case onAppear
        case loaded([String: String], [WordEntry], [ExampleSentence], [String])
        case bookmarkLoaded(Bool)
        case showSibling(delta: Int)   // prev (-1) / next (+1)
        case wordTapped(WordEntry)  // delegate → parent pushes the word detail
        case toggleBookmark
    }

    @Dependency(\.dictionaryClient) var dictionaryClient
    @Dependency(\.kanjiBookmarkStore) var kanjiBookmarkStore

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .onAppear:
                guard state.glosses.isEmpty else { return .none }
                state.isLoading = true
                return load(state.kanji.id)

            case let .showSibling(delta):
                let new = state.index + delta
                guard state.siblings.indices.contains(new) else { return .none }
                state.index = new
                state.kanji = state.siblings[new]
                // Reset the previous kanji's loaded content and re-fetch.
                state.glosses = [:]
                state.words = []
                state.sentences = []
                state.strokePaths = []
                state.isLoading = true
                return load(state.kanji.id)
            case let .loaded(glosses, words, sentences, strokePaths):
                state.isLoading = false
                state.glosses = glosses
                state.words = IdentifiedArray(uniqueElements: words)
                state.sentences = sentences
                state.strokePaths = strokePaths
                return .none
            case let .bookmarkLoaded(bookmarked):
                state.isBookmarked = bookmarked
                return .none
            case .toggleBookmark:
                state.isBookmarked.toggle()
                let id = state.kanji.id
                let nowBookmarked = state.isBookmarked
                return .run { _ in
                    var ids = await kanjiBookmarkStore.load()
                    if nowBookmarked {
                        if !ids.contains(id) { ids.append(id) }
                    } else {
                        ids.removeAll { $0 == id }
                    }
                    await kanjiBookmarkStore.save(ids)
                }
            case .wordTapped:
                return .none  // handled by the parent (navigation)
            }
        }
    }

    /// Fetch a kanji's detail content (glosses / words / sentences / strokes) plus its bookmark state.
    private func load(_ id: Int) -> Effect<Action> {
        .run { send in
            async let glosses = dictionaryClient.glosses(id)
            async let words = dictionaryClient.words(id, 12)
            async let sentences = dictionaryClient.sentences(id, 3)
            async let strokes = dictionaryClient.strokeOrder(id)
            await send(.loaded(
                (try? await glosses) ?? [:],
                (try? await words) ?? [],
                (try? await sentences) ?? [],
                (try? await strokes) ?? []
            ))
            await send(.bookmarkLoaded(await kanjiBookmarkStore.load().contains(id)))
        }
    }
}
