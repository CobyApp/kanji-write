import ComposableArchitecture
import DictionaryClient
import Foundation
import Review
import SharedModels

/// Builds today's guided-study queue: the next `newPerDay` never-seen kanji from
/// `studyOrder(kanji)`, mapped from `todaysSession(...).newIDs` to the matching
/// `Kanji`. IDs whose kanji is missing are dropped so the queue never holds an
/// unshowable lesson. Order is preserved from `newIDs` (JLPT → strokes → id).
public func buildWorksheetQueue(
    records: [ReviewRecord], kanji: [Kanji], today: Int, newPerDay: Int,
    level: ExamLevel? = nil, startIndex: Int = 0, pullAhead: Bool = false
) -> [Kanji] {
    let session = todaysSession(
        records: records, order: studyOrder(kanji, exam: ExamType.current, level: level), today: today,
        newPerDay: newPerDay, startIndex: startIndex, ignoreTodaysProgress: pullAhead)
    let byID = Dictionary(kanji.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    return session.newIDs.compactMap { byID[$0] }
}

/// A guided study-sheet for today's NEW kanji: for each one, write it once over
/// the stroke-order guide, see one word that uses it, and one example sentence.
/// Finishing schedules an initial FSRS record for every kanji learned so it
/// enters the review cycle.
/// A kanji's prefetched study content (words, example sentences, stroke guide,
/// meanings), so a card can render instantly without an async fetch.
public struct CardContent: Equatable, Sendable {
    public var words: [WordEntry]
    public var sentences: [ExampleSentence]
    public var strokePaths: [String]
    public var glosses: [String: String]
    public var verbs: [WordEntry] = []
    /// Pre-authored JLPT-style questions about this kanji, for the study check.
    public var jlptQuestions: [JLPTQuestion] = []
}

@Reducer
public struct WorksheetFeature {
    @ObservableState
    public struct State: Equatable {
        /// All persisted SRS records, keyed by kanji id.
        public var records: IdentifiedArrayOf<ReviewRecord> = []
        /// Today's new-kanji lesson queue, in study order.
        public var queue: [Kanji] = []
        /// Index into `queue` of the kanji currently being studied.
        public var index = 0
        /// Today as an integer epoch-day number.
        public var today = 0
        /// New kanji per day (from `@AppStorage("newPerDay")`, passed on appear).
        public var newPerDay = 7
        /// Target JLPT level for the plan (from `@AppStorage("targetLevel")`); new
        /// kanji are drawn only from this level. nil = all levels.
        public var targetLevel: ExamLevel? = .k10
        /// How many kanji to skip at the front of the level (the study plan's
        /// start position), so study can begin mid-level.
        public var startIndex = 0
        /// Study ahead: serve a full `newPerDay` batch even if today's goal is
        /// already met (set when the learner pulls tomorrow's study forward).
        public var pullAhead = false
        /// Kanji already learned today before this session started — so the deck's
        /// progress counter is cumulative (11/20, not a fresh 1/10 each session).
        public var doneBefore = 0
        /// All queue kanji's card content, prefetched up front and keyed by kanji
        /// id — so swiping to the next kanji shows its words/sentences/strokes/
        /// meaning instantly, with no load flicker.
        public var content: [Int: CardContent] = [:]
        /// Bumped whenever the write canvas should reset to a blank page.
        public var clearToken = 0

        private var currentContent: CardContent? { current.flatMap { content[$0.id] } }
        /// Words that use the current kanji (a few, in commonness order).
        public var words: [WordEntry] { currentContent?.words ?? [] }
        /// Example sentences for the current kanji (a few).
        public var sentences: [ExampleSentence] { currentContent?.sentences ?? [] }
        /// KanjiVG stroke-order guide (path `d` strings) for the current kanji.
        public var strokePaths: [String] { currentContent?.strokePaths ?? [] }
        /// Raw gloss map (lang code → meaning) for the current kanji.
        public var glosses: [String: String] { currentContent?.glosses ?? [:] }
        /// Verbs formed with the current kanji (for the 활용 card).
        public var verbs: [WordEntry] { currentContent?.verbs ?? [] }
        /// JLPT-style questions about the current kanji (for the study check).
        public var jlptQuestions: [JLPTQuestion] { currentContent?.jlptQuestions ?? [] }
        /// Never-seen kanji remaining in the target level (for the finish estimate).
        public var remaining = 0
        public var isLoading = false
        /// True once today's queue has been built at least once. Until then the
        /// view shows a loading placeholder instead of the "no kanji" empty state.
        public var hasLoaded = false
        public var isFinished = false
        /// The closing recall round: ids still to answer, the current one first. A
        /// kanji answered wrong goes to the back, so the round ends only once every
        /// one has been recalled.
        public var recall: [Int] = []
        public var recallTotal = 0
        /// Whether the current recall question was answered right; nil until then.
        public var recallCorrect: Bool?
        /// Kanji missed at least once in the round; they come back sooner.
        public var missed: Set<Int> = []
        /// Counts questions asked, so a repeated kanji is a fresh question.
        public var recallAsked = 0
        /// What the closing round can ask: it needs a meaning, and something to
        /// choose between.
        public var recallable: [Int] { queue.map(\.id).filter { content[$0]?.glosses.isEmpty == false } }
        public var recallKanji: Kanji? { recall.first.flatMap { id in queue.first { $0.id == id } } }

        public init(pullAhead: Bool = false) {
            self.pullAhead = pullAhead
        }

        /// The kanji currently being studied, or nil when the queue is exhausted.
        public var current: Kanji? {
            queue.indices.contains(index) ? queue[index] : nil
        }

        /// True when the current kanji is the last one in the queue.
        public var isLast: Bool { index >= queue.count - 1 }

        /// Cumulative position in today's study (1-based): kanji learned earlier
        /// today + the current card. So a session that follows 10 earlier kanji
        /// starts at 11, not 1.
        public var deckPosition: Int { doneBefore + min(index + 1, queue.count) }
        /// Today's running total once this session's queue is done.
        public var deckTotal: Int { doneBefore + queue.count }
    }

    public enum Action: Equatable {
        case onAppear(newPerDay: Int, level: ExamLevel?, startIndex: Int)
        case loaded([ReviewRecord], [Kanji], Int)
        case contentLoaded([Int: CardContent])  // all queue kanji, prefetched
        case nextTapped
        case skipTapped          // "이미 알아요" — learn now + jump to the next kanji
        case doneTapped
        case recallAnswered(correct: Bool)
        case recallNext
        case closeTapped          // delegate → parent dismisses the session
        case kanjiTapped(Kanji)   // delegate → parent drills into the kanji detail
        case wordTapped(WordEntry) // delegate → parent drills into the word detail
        case quizAnswered(correct: Bool)  // a study card's mini-quiz → the day's log
    }

    @Dependency(\.reviewStore) var reviewStore
    @Dependency(\.dictionaryClient) var dictionaryClient
    @Dependency(\.date) var date
    @Dependency(\.studyLogStore) var studyLogStore
    @Dependency(\.withRandomNumberGenerator) var withRandomNumberGenerator

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case let .quizAnswered(correct):
                let today = Int(date.now.timeIntervalSince1970 / 86_400)
                return .run { _ in await studyLogStore.record(today, correct) }

            case let .onAppear(newPerDay, level, startIndex):
                guard state.queue.isEmpty, !state.isFinished, !state.isLoading else { return .none }
                state.isLoading = true
                state.newPerDay = max(1, newPerDay)  // never let a 0/day plan blank the lesson
                state.targetLevel = level
                state.startIndex = max(0, startIndex)
                let today = Int(date.now.timeIntervalSince1970 / 86_400)
                return .run { send in
                    async let records = reviewStore.loadRecords()
                    let kanji = (try? await dictionaryClient.allKanji()) ?? []
                    await send(.loaded(await records, kanji, today))
                }

            case let .loaded(records, kanji, today):
                state.isLoading = false
                state.records = IdentifiedArray(uniqueElements: records)
                state.today = today
                // Baseline for the cumulative deck counter: kanji already learned
                // today (records aren't updated until finish, so this stays fixed
                // through the session).
                state.doneBefore = records.filter { $0.lastReviewedDay == today }.count
                state.queue = buildWorksheetQueue(
                    records: records, kanji: kanji, today: today, newPerDay: state.newPerDay,
                    level: state.targetLevel, startIndex: state.startIndex, pullAhead: state.pullAhead)
                state.remaining = remainingNew(
                    order: studyOrder(kanji, exam: ExamType.current, level: state.targetLevel), records: records,
                    startIndex: state.startIndex)
                state.index = 0
                // Nothing to study → mark loaded (shows the empty state). Otherwise
                // prefetch every queue kanji's content before revealing the deck.
                if state.queue.isEmpty {
                    state.hasLoaded = true
                    return .none
                }
                let isAdvancedKanken = ExamType.current == .kanken
                    && state.targetLevel.map { [.kPre1, .k1].contains($0) } == true
                return prefetch(state.queue, includeJLPTQuestions: !isAdvancedKanken)

            case let .contentLoaded(content):
                state.content = content
                state.hasLoaded = true
                return .none

            case .nextTapped:
                guard !state.isLast else { return .none }
                state.index += 1
                state.clearToken += 1
                return .none  // content is already prefetched — instant, no flicker

            case .skipTapped:
                // "이미 알아요" — mark the current kanji learned right away (so it
                // leaves the new-kanji queue) and jump ahead. Lets a returning
                // learner skip past kanji they already know and start mid-way.
                guard let kanji = state.current else { return .none }
                let today = state.today
                if state.records[id: kanji.id] == nil {
                    let initial = FSRS.initialState(.good)
                    let interval = FSRS.interval(stability: initial.stability, retention: 0.9)
                    state.records[id: kanji.id] = ReviewRecord(
                        kanjiID: kanji.id, stability: initial.stability,
                        difficulty: initial.difficulty, due: today + interval,
                        lastReviewedDay: today, lapses: 0, reps: 1)
                }
                let all = Array(state.records)
                if state.isLast {
                    state.isFinished = true
                } else {
                    state.index += 1
                    state.clearToken += 1
                }
                return .run { _ in await reviewStore.saveRecords(all) }

            case .doneTapped:
                let today = state.today
                // Each learned kanji gets an initial FSRS record (rated Good) so it
                // enters the review cycle, due today + the first interval. Never
                // overwrite an existing record.
                for kanji in state.queue where state.records[id: kanji.id] == nil {
                    let initial = FSRS.initialState(.good)
                    let interval = FSRS.interval(stability: initial.stability, retention: 0.9)
                    state.records[id: kanji.id] = ReviewRecord(
                        kanjiID: kanji.id, stability: initial.stability,
                        difficulty: initial.difficulty, due: today + interval,
                        lastReviewedDay: today, lapses: 0, reps: 1)
                }
                // Asking again after the other kanji, in a new order, is what makes
                // the answers stick; right after its own card it's only an echo.
                let asked = state.recallable
                if asked.count >= 2 {
                    state.recall = withRandomNumberGenerator { asked.shuffled(using: &$0) }
                    state.recallTotal = asked.count
                } else {
                    state.isFinished = true
                }
                let all = Array(state.records)
                return .run { _ in await reviewStore.saveRecords(all) }

            case let .recallAnswered(correct):
                guard state.recallCorrect == nil, let id = state.recall.first else { return .none }
                state.recallCorrect = correct
                let today = state.today
                let first = !state.missed.contains(id)
                if !correct { state.missed.insert(id) }
                return .run { _ in if first { await studyLogStore.record(today, correct) } }

            case .recallNext:
                guard let correct = state.recallCorrect, !state.recall.isEmpty else { return .none }
                let id = state.recall.removeFirst()
                if !correct { state.recall.append(id) }
                state.recallCorrect = nil
                state.recallAsked += 1
                guard state.recall.isEmpty else { return .none }
                state.isFinished = true
                guard !state.missed.isEmpty else { return .none }
                // Missed in the round → schedule as Again instead of Good.
                let again = FSRS.initialState(.again)
                let due = state.today + FSRS.interval(stability: again.stability, retention: 0.9)
                for id in state.missed where state.records[id: id]?.reps == 1 {
                    state.records[id: id]?.stability = again.stability
                    state.records[id: id]?.difficulty = again.difficulty
                    state.records[id: id]?.due = due
                }
                let all = Array(state.records)
                return .run { _ in await reviewStore.saveRecords(all) }

            case .closeTapped, .kanjiTapped, .wordTapped:
                return .none  // handled by the parent (dismiss / in-session nav)
            }
        }
    }

    /// Prefetches words / sentences / stroke guide / meanings for every kanji in
    /// today's queue at once, so advancing cards is instant (no load flicker).
    private func prefetch(_ queue: [Kanji], includeJLPTQuestions: Bool) -> Effect<Action> {
        .run { send in
            var result: [Int: CardContent] = [:]
            for kanji in queue {
                let id = kanji.id
                // Fetch a wider set so both the on'yomi and kun'yomi example
                // groups have words to show.
                async let wordsTask = try? await dictionaryClient.words(id, 8)
                async let sentencesTask = try? await dictionaryClient.sentences(id, 3)
                async let glossesTask = try? await dictionaryClient.glosses(id)
                async let verbsTask = try? await dictionaryClient.verbs(id, 6)
                let questions = includeJLPTQuestions
                    ? (try? await dictionaryClient.jlptQuestions([id], 3)) ?? []
                    : []
                let paths = (try? await dictionaryClient.strokeOrder(id)) ?? []
                result[id] = CardContent(
                    words: await wordsTask ?? [], sentences: await sentencesTask ?? [],
                    strokePaths: paths, glosses: await glossesTask ?? [:],
                    verbs: await verbsTask ?? [], jlptQuestions: questions)
            }
            await send(.contentLoaded(result))
        }
    }
}
