import ComposableArchitecture
import DictionaryClient
import Foundation
import SharedModels

/// A word whose reading is asked, with four readings to choose from.
public struct SpeedQuestion: Equatable, Sendable {
    public let word: WordEntry
    public let options: [String]
}

/// Questions over `pool` in random order. Wrong readings come from words that end
/// in the same kana and are about as long, so neither gives the answer away; up to
/// two share a kanji with the word (火花 → はなび), so it has to be read. Never from another reading of the same word (明日: あした / あす).
public func speedQuestions(from pool: [WordEntry], using rng: inout some RandomNumberGenerator) -> [SpeedQuestion] {
    let words = pool.filter { word in
        !word.reading.isEmpty && word.surface.count <= 6 && word.surface != word.reading
            && !isExpressionSurface(word.surface)
    }
    let readings = Dictionary(grouping: words, by: \.surface).mapValues { Set($0.map(\.reading)) }
    let byEnding = Dictionary(grouping: words) { kanaEnding($0.surface) }
    var byKanji: [Character: [WordEntry]] = [:]
    for word in words {
        for character in Set(word.surface) where !isHiragana(character) { byKanji[character, default: []].append(word) }
    }
    return words.shuffled(using: &rng).compactMap { word in
        let right = readings[word.surface] ?? []
        func pick(_ candidates: [WordEntry], within gap: Int, upTo limit: Int = 3, into chosen: inout [String]) {
            for other in candidates.shuffled(using: &rng) where chosen.count < limit {
                guard abs(other.reading.count - word.reading.count) <= gap,
                      !right.contains(other.reading), !chosen.contains(other.reading) else { continue }
                chosen.append(other.reading)
            }
        }
        var wrong: [String] = []
        let ending = kanaEnding(word.surface)
        let sharing = Set(word.surface).sorted().flatMap { byKanji[$0] ?? [] }
        pick(sharing.filter { kanaEnding($0.surface) == ending }, within: 1, upTo: 2, into: &wrong)
        pick(byEnding[ending] ?? [], within: 1, into: &wrong)
        if wrong.count < 3 { pick(words, within: 1, into: &wrong) }
        if wrong.count < 3 { pick(words, within: 9, into: &wrong) }
        guard wrong.count == 3 else { return nil }
        return SpeedQuestion(word: word, options: (wrong + [word.reading]).shuffled(using: &rng))
    }
}

/// The words a level's reading questions are drawn from.
public func speedWords(level: String, _ dictionaryClient: DictionaryClient) async -> [WordEntry] {
    if ExamLevel(rawValue: level)?.exam == .jlpt,
       let words = try? await dictionaryClient.jlptVocabulary(level, 3000), !words.isEmpty { return words }
    return (try? await dictionaryClient.quizWords(level, 400)) ?? []
}

/// The kana a word ends in: 食べる → べる, 学校 → "".
private func kanaEnding(_ surface: String) -> String {
    String(surface.reversed().prefix(while: isHiragana).reversed())
}

private func isHiragana(_ character: Character) -> Bool { ("ぁ"..."ん").contains(character) }

/// 60초 스피드 퀴즈 — readings against the clock.
@Reducer
public struct SpeedQuizFeature {
    public static let duration = 60
    public static let penalty = 3

    public enum Phase: Equatable, Sendable { case loading, unavailable, ready, playing, finished }

    @ObservableState
    public struct State: Equatable {
        public let level: String
        public var phase: Phase = .loading
        public var questions: [SpeedQuestion] = []
        public var index = 0
        public var chosen: String?
        public var remaining = SpeedQuizFeature.duration
        public var score = 0
        public var combo = 0
        public var bestCombo = 0
        public var correct = 0
        public var missed: [WordEntry] = []
        /// The record to beat, as of the start of this round.
        public var best = 0

        public init(level: String) { self.level = level }

        public var current: SpeedQuestion? { questions.indices.contains(index) ? questions[index] : nil }
        public var isNewBest: Bool { phase == .finished && score > best }
    }

    public enum Action: Equatable {
        case onAppear
        case loaded([SpeedQuestion])
        case start(best: Int)
        case tick
        case choose(String)
        case advance
        case wordTapped(WordEntry)   // delegate → parent pushes the word's detail
    }

    private enum CancelID { case timer, advance }

    @Dependency(\.dictionaryClient) var dictionaryClient
    @Dependency(\.withRandomNumberGenerator) var withRandomNumberGenerator

    /// Waits between ticks and answers. Tests pass one that never returns and send
    /// the actions themselves.
    private let sleep: @Sendable (Duration) async throws -> Void

    public init(sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }) {
        self.sleep = sleep
    }

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .onAppear:
                guard state.phase == .loading else { return .none }
                let level = state.level
                return .run { send in
                    let words = await speedWords(level: level, dictionaryClient)
                    await send(.loaded(withRandomNumberGenerator { speedQuestions(from: words, using: &$0) }))
                }

            case let .loaded(questions):
                state.questions = questions
                state.phase = questions.count < 10 ? .unavailable : .ready
                return .none

            case let .start(best):
                guard state.phase == .ready || state.phase == .finished else { return .none }
                if state.phase == .finished {
                    withRandomNumberGenerator { state.questions.shuffle(using: &$0) }
                }
                state.phase = .playing
                state.best = best
                state.index = 0
                state.chosen = nil
                state.remaining = Self.duration
                state.score = 0
                state.combo = 0
                state.bestCombo = 0
                state.correct = 0
                state.missed = []
                return .run { [sleep] send in
                    while true {
                        try await sleep(.seconds(1))
                        await send(.tick)
                    }
                }
                .cancellable(id: CancelID.timer, cancelInFlight: true)

            case .tick:
                guard state.phase == .playing else { return .none }
                state.remaining = max(0, state.remaining - 1)
                return state.remaining == 0 ? finish(&state) : .none

            case let .choose(option):
                guard state.phase == .playing, state.chosen == nil, let question = state.current
                else { return .none }
                state.chosen = option
                let isRight = option == question.word.reading
                if isRight {
                    state.combo += 1
                    state.bestCombo = max(state.bestCombo, state.combo)
                    state.correct += 1
                    state.score += 10 + min(state.combo - 1, 10)
                } else {
                    state.combo = 0
                    if !state.missed.contains(question.word) { state.missed.append(question.word) }
                    state.remaining = max(0, state.remaining - Self.penalty)
                    if state.remaining == 0 { return finish(&state) }
                }
                // A miss stays up long enough to read the right answer.
                return .run { [sleep] send in
                    try await sleep(.milliseconds(isRight ? 280 : 1100))
                    await send(.advance)
                }
                .cancellable(id: CancelID.advance, cancelInFlight: true)

            case .advance:
                guard state.phase == .playing else { return .none }
                state.chosen = nil
                state.index = (state.index + 1) % state.questions.count
                return .none

            case .wordTapped:
                return .none
            }
        }
    }

    private func finish(_ state: inout State) -> Effect<Action> {
        state.phase = .finished
        return .merge(.cancel(id: CancelID.timer), .cancel(id: CancelID.advance))
    }
}
