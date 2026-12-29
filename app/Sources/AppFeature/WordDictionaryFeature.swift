import ComposableArchitecture
import DictionaryClient
import Foundation
import KanjiListFeature
import SharedModels

/// The word dictionary browse: pick a JLPT level to list its words (common
/// first), or search across every word by surface / reading / meaning. Word
/// selection delegates up to `RootFeature`, which pushes the word detail.
@Reducer
public struct WordDictionaryFeature {
    @ObservableState
    public struct State: Equatable {
        /// Current level, seeded from the active exam (JLPT "N5" / 漢検 "10級").
        public var level: String = ExamType.current.defaultLevel.rawValue
        public var words: [WordEntry] = []          // current level's words
        public var searchText = ""
        public var searchResults: [WordEntry] = []
        public var isLoading = false
        /// true = 표현(expression) dictionary (phrases); false = plain 단어 dictionary.
        public var expressions = false

        /// Opened as Home's search: also matches kanji, and starts in the field.
        public let kanji: [Kanji]
        public let glosses: [Int: [String: String]]
        public let startsSearching: Bool
        public var kanjiResults: [Kanji] = []

        public init(expressions: Bool = false, kanji: [Kanji] = [],
                    glosses: [Int: [String: String]] = [:], startsSearching: Bool = false) {
            self.expressions = expressions
            self.kanji = kanji
            self.glosses = glosses
            self.startsSearching = startsSearching
        }

        public var isSearching: Bool {
            !searchText.trimmingCharacters(in: .whitespaces).isEmpty
        }

        /// The level list, split to this dictionary's mode (word vs expression).
        public var visibleWords: [WordEntry] {
            words.filter { isExpressionSurface($0.surface) == expressions }
        }
        /// Search results, split to this dictionary's mode.
        public var visibleResults: [WordEntry] {
            searchResults.filter { isExpressionSurface($0.surface) == expressions }
        }
    }

    public enum Action: Equatable {
        case onAppear
        case levelSelected(String)
        case searchChanged(String)
        case modeChanged(Bool)         // false = 단어, true = 표현 — filters the same data
        case levelLoaded([WordEntry])
        case searchLoaded(query: String, [WordEntry])
        case wordSelected(WordEntry)   // delegate → parent pushes the word detail
        case kanjiSelected(Kanji)      // delegate → parent pushes the kanji detail
    }

    private enum CancelID { case search }

    @Dependency(\.dictionaryClient) var dictionaryClient

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .onAppear:
                guard state.words.isEmpty else { return .none }
                return loadLevel(state: &state)

            case let .levelSelected(level):
                state.level = level
                return loadLevel(state: &state)

            case let .modeChanged(expressions):
                // Both modes list from the same loaded data (filtered by surface),
                // so switching is instant — no reload.
                state.expressions = expressions
                return .none

            case let .levelLoaded(words):
                state.isLoading = false
                state.words = words
                return .none

            case let .searchChanged(text):
                state.searchText = text
                state.kanjiResults = state.isSearching
                    ? matchingKanji(text, in: state.kanji, glosses: state.glosses) : []
                guard state.isSearching else {
                    state.searchResults = []
                    return .cancel(id: CancelID.search)
                }
                return .run { send in
                    let results = (try? await dictionaryClient.searchWords(text, 120)) ?? []
                    await send(.searchLoaded(query: text, results))
                }
                .cancellable(id: CancelID.search, cancelInFlight: true)

            case let .searchLoaded(query, results):
                guard query == state.searchText else { return .none }  // ignore stale
                state.searchResults = results
                return .none

            case .wordSelected, .kanjiSelected:
                return .none  // handled by the parent (navigation)
            }
        }
    }

    private func loadLevel(state: inout State) -> Effect<Action> {
        state.isLoading = true
        let level = state.level
        return .run { send in
            // A JLPT level lists that level's official vocabulary — what the
            // 文字・語彙 paper actually asks. 漢検 has no word list, so it keeps
            // "words written with this 級's kanji".
            var words: [WordEntry] = []
            if ExamLevel(rawValue: level)?.exam == .jlpt {
                words = (try? await dictionaryClient.jlptVocabulary(level, 3000)) ?? []
            }
            if words.isEmpty {
                words = (try? await dictionaryClient.quizWords(level, 200)) ?? []
            }
            await send(.levelLoaded(words))
        }
    }
}

/// Kanji for a search: the ones typed, in the order typed (学校 → 学, 校), then those
/// whose reading or meaning matches.
func matchingKanji(_ query: String, in kanji: [Kanji], glosses: [Int: [String: String]]) -> [Kanji] {
    let typed = query.compactMap { character in kanji.first { $0.literal == String(character) } }
    let matched = kanji.filter { searchMatches($0, query, meaning: glosses[$0.id]?.values.joined(separator: " ")) }
    var seen = Set<Int>()
    return Array((typed + matched).filter { seen.insert($0.id).inserted }.prefix(30))
}
