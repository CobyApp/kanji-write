import ComposableArchitecture
import Foundation
import KanjiDetail
import KanjiListFeature
import Practice
import Reminders
import Review
import SharedModels
import TestMode
import Worksheet

@Reducer
public struct RootFeature {
    /// One screen on the navigation stack, all reached from the single Home
    /// dashboard: the dictionaries, a level's kanji list, and kanji / word details.
    @Reducer(state: .equatable)
    public enum Path {
        case kanjiList(KanjiListPathFeature)
        case kanji(KanjiDetailFeature)
        case word(WordDetailFeature)
        case dictionary(DictionaryFeature)
        case wordDictionary(WordDictionaryFeature)
        case yojiDictionary(YojiDictionaryFeature)
        case yojiDetail(YojiDetailFeature)
    }

    /// A full-screen study session launched from Home.
    @Reducer(state: .equatable)
    public enum Session {
        case worksheet(WorksheetFeature)
        case practice(PracticeFeature)
        case quiz(QuizFeature)
        case kanken(KankenExamFeature)
        case speed(SpeedQuizFeature)
    }

    @ObservableState
    public struct State: Equatable {
        // Data source (kanji / records / today) powering Home's plan summary and
        // due count; also the dictionary's kanji list.
        public var review = ReviewFeature.State()
        // The wordbook (reached from the dictionary).
        public var wordReview = WordReviewFeature.State()
        // Settings (plan / language / reminder).
        public var reminder = ReminderFeature.State()

        // Settings sheet presented from the Home toolbar.
        public var showSettings = false
        // 단어장 관리 overlay presented from the Home 단어장 launcher.
        public var showWordbook = false
        // Bookmarked kanji ids (loaded on Home appear).
        public var bookmarkedIDs: [Int] = []
        /// A kanji asked for by a link before the dictionary had loaded.
        public var linkedGlyph: String?
        public var path = StackState<Path.State>()
        // The active full-screen study session, if any.
        @Presents public var session: Session.State?
        // Navigation stack *inside* the study session (tapping a word/kanji while
        // studying drills into its detail without leaving the session).
        public var sessionPath = StackState<Path.State>()

        public init() {}
    }

    public enum Action {
        case onAppear
        case review(ReviewFeature.Action)
        case wordReview(WordReviewFeature.Action)
        case reminder(ReminderFeature.Action)
        case setShowSettings(Bool)
        case setShowWordbook(Bool)
        case removeBookmarkedKanji(Int)
        case kanjiSelected(Kanji)
        case levelSelected(KanjiLevel)
        case openDictionary
        case openWordDictionary
        /// The word dictionary with its field focused, matching kanji too.
        case openSearch
        case openYojiDictionary
        /// mykanji://review | study | kanji/夢 — from a notification or widget.
        case openLink(URL)
        /// Hands the coming kanji to the widget and the Watch.
        case publishSnapshot(level: ExamLevel, language: AppLanguage, kanji: [Kanji])
        /// Brings this device and the learner's others together.
        case syncProgress
        case progressSynced
        case bookmarksAppeared
        case bookmarksLoaded([Int])
        case startStudy(pullAhead: Bool)
        case startPractice
        /// 書き取り questions, every one answered by hand.
        case startSentenceWriting(level: ExamLevel, language: AppLanguage)
        case startQuiz(level: String, planned: [Int])
        case startKanken(level: ExamLevel)
        case startSpeedQuiz(level: String)
        // The mock paper launches straight from Home, bypassing the section hub.
        case startKankenRealExam(level: ExamLevel, language: AppLanguage)
        case path(StackActionOf<Path>)
        case sessionPath(StackActionOf<Path>)
        case session(PresentationAction<Session.Action>)
    }

    @Dependency(\.kanjiBookmarkStore) var kanjiBookmarkStore
    @Dependency(\.progressSync) var progressSync
    @Dependency(\.date) var date
    @Dependency(\.dictionaryClient) var dictionaryClient
    @Dependency(\.snapshotPublisher) var snapshotPublisher

    private enum CancelID { case snapshot, cloudChanges }

    public init() {}

    public var body: some ReducerOf<Self> {
        Scope(state: \.review, action: \.review) { ReviewFeature() }
        Scope(state: \.wordReview, action: \.wordReview) { WordReviewFeature() }
        Scope(state: \.reminder, action: \.reminder) { ReminderFeature() }
        Reduce { state, action in
            switch action {
            case .onAppear:
                return .merge(
                    .send(.review(.onAppear)),
                    .run { send in
                        // Listening first, so nothing that arrives meanwhile is missed.
                        let changes = progressSync.changes()
                        await send(.syncProgress)
                        for await _ in changes { await send(.syncProgress) }
                    }
                    .cancellable(id: CancelID.cloudChanges, cancelInFlight: true))

            case .syncProgress:
                // A session holds the records it started with; it syncs when it ends.
                guard state.session == nil else { return .none }
                return .run { send in
                    if await progressSync.sync() { await send(.progressSynced) }
                }
            case .progressSynced:
                return .merge(.send(.review(.reloadRecords)), .send(.wordReview(.onAppear)), .send(.bookmarksAppeared))

            case let .setShowSettings(show):
                state.showSettings = show
                return .none

            case let .setShowWordbook(show):
                state.showWordbook = show
                // Refresh the saved words each time it opens (words may have been
                // added from a detail screen since last time).
                return show ? .send(.wordReview(.onAppear)) : .none

            case let .removeBookmarkedKanji(id):
                state.bookmarkedIDs.removeAll { $0 == id }
                return .run { _ in
                    let ids = await kanjiBookmarkStore.load()
                    await kanjiBookmarkStore.save(ids.filter { $0 != id })
                }

            case let .kanjiSelected(kanji):
                state.path.append(.kanji(KanjiDetailFeature.State(kanji: kanji)))
                return .none

            case let .levelSelected(level):
                let items = studyOrder(state.review.kanji.elements, exam: ExamType.current, level: ExamLevel(rawValue: level.level))
                state.path.append(
                    .kanjiList(KanjiListPathFeature.State(
                        title: level.label, kanji: items, glosses: state.review.glosses)))
                return .none

            // Open the dictionary browse from the study hub (pushed onto its stack).
            case .openDictionary:
                state.path.append(.dictionary(DictionaryFeature.State(
                    kanji: state.review.kanji.elements, glosses: state.review.glosses)))
                return .none

            case .openWordDictionary:
                state.path.append(.wordDictionary(WordDictionaryFeature.State()))
                return .none

            case .openSearch:
                state.path.append(.wordDictionary(WordDictionaryFeature.State(
                    kanji: state.review.kanji.elements, glosses: state.review.glosses, startsSearching: true)))
                return .none

            case let .path(.element(id: _, action: .wordDictionary(.kanjiSelected(kanji)))):
                state.path.append(.kanji(KanjiDetailFeature.State(kanji: kanji)))
                return .none

            case .openYojiDictionary:
                state.path.append(.yojiDictionary(YojiDictionaryFeature.State()))
                return .none

            case let .openLink(url):
                guard url.scheme == "mykanji" else { return .none }
                if let glyph = StudyCard.glyph(in: url) {
                    state.showSettings = false
                    state.showWordbook = false
                    state.linkedGlyph = glyph
                    openLinkedKanji(&state)
                    return .none
                }
                // The plan lives in @AppStorage; read it the same way the views do.
                let defaults = UserDefaults.standard
                let exam = ExamType(rawValue: defaults.string(forKey: "examType") ?? "") ?? .kanken
                let level = defaults.string(forKey: "targetLevel")
                    .flatMap(ExamLevel.init(rawValue:))
                    .flatMap { exam.levels.contains($0) ? $0 : nil } ?? exam.defaultLevel
                state.path.removeAll()
                state.showSettings = false
                switch url.host() {
                case "study": return .send(.startStudy(pullAhead: false))
                default: return .send(.startQuiz(level: level.rawValue, planned: []))
                }

            // Word dictionary → drill into a selected word's detail, carrying the
            // visible list for prev/next.
            case let .path(.element(id: id, action: .wordDictionary(.wordSelected(word)))):
                var siblings: [WordEntry] = []
                if case let .wordDictionary(dict)? = state.path[id: id] {
                    siblings = dict.isSearching ? dict.searchResults : dict.words
                }
                let idx = siblings.firstIndex(of: word) ?? 0
                state.path.append(.word(WordDetailFeature.State(word: word, siblings: siblings, index: idx)))
                return .none

            // 四字熟語 dictionary → idiom detail; idiom detail → a constituent kanji.
            case let .path(.element(id: id, action: .yojiDictionary(.yojiSelected(yoji)))):
                var siblings: [Yojijukugo] = []
                if case let .yojiDictionary(dict)? = state.path[id: id] { siblings = dict.visible }
                let idx = siblings.firstIndex(of: yoji) ?? 0
                state.path.append(.yojiDetail(YojiDetailFeature.State(yoji: yoji, siblings: siblings, index: idx)))
                return .none
            case let .path(.element(id: _, action: .yojiDetail(.kanjiTapped(kanji)))):
                state.path.append(.kanji(KanjiDetailFeature.State(kanji: kanji)))
                return .none

            case .review(.loaded):
                openLinkedKanji(&state)
                return .none

            case let .publishSnapshot(level, language, kanji):
                guard !kanji.isEmpty else { return .none }
                let glosses = state.review.glosses
                let day = Int(date.now.timeIntervalSince1970 / 86_400)
                return .run { _ in
                    var cards: [StudyCard] = []
                    for item in kanji {
                        let words = (try? await dictionaryClient.words(item.id, 12)) ?? []
                        cards.append(studyCard(item, glosses: glosses[item.id] ?? [:], words: words, language))
                    }
                    var snapshot = StudySnapshot(
                        title: "\(level.exam == .kanken ? "漢検" : "JLPT") \(level.rawValue)",
                        language: language.rawValue, day: day, cards: cards)
                    // Keep the questions while nothing else changed: a new set each time
                    // would spend the widget's limited reloads.
                    if var last = snapshotPublisher.current() {
                        let questions = last.questions
                        last.questions = []
                        if last == snapshot { snapshot.questions = questions }
                    }
                    if snapshot.questions.isEmpty {
                        let pool = await speedWords(level: level.rawValue, dictionaryClient)
                        var rng = SystemRandomNumberGenerator()
                        snapshot.questions = speedQuestions(from: pool, using: &rng).prefix(60).map {
                            StudyQuestion(word: $0.word.surface, meaning: $0.word.meaning(language) ?? "",
                                          answer: $0.word.reading, options: $0.options)
                        }
                    }
                    try Task.checkCancellation()
                    await snapshotPublisher.publish(snapshot)
                } catch: { _, _ in }
                .cancellable(id: CancelID.snapshot, cancelInFlight: true)

            case .bookmarksAppeared:
                return .run { send in await send(.bookmarksLoaded(await kanjiBookmarkStore.load())) }
            case let .bookmarksLoaded(ids):
                state.bookmarkedIDs = ids
                return .none

            // Dictionary browse (from the study hub) → drill into a level / a searched kanji.
            case let .path(.element(id: _, action: .dictionary(.levelSelected(level)))):
                let items = studyOrder(state.review.kanji.elements, exam: ExamType.current, level: ExamLevel(rawValue: level.level))
                state.path.append(
                    .kanjiList(KanjiListPathFeature.State(
                        title: level.label, kanji: items, glosses: state.review.glosses)))
                return .none
            case let .path(.element(id: id, action: .dictionary(.kanjiSelected(kanji)))):
                var siblings: [Kanji] = []
                if case let .dictionary(dict)? = state.path[id: id] { siblings = dict.searchResults }
                let idx = siblings.firstIndex(of: kanji) ?? 0
                state.path.append(.kanji(KanjiDetailFeature.State(kanji: kanji, siblings: siblings, index: idx)))
                return .none

            case let .wordReview(.wordTapped(word)):
                state.path.append(.word(WordDetailFeature.State(word: word)))
                return .none

            // Home session launchers → full-screen cover. Start each with a fresh
            // in-session navigation stack.
            case let .startStudy(pullAhead):
                state.sessionPath.removeAll()
                state.session = .worksheet(WorksheetFeature.State(pullAhead: pullAhead))
                return .none
            case .startPractice:
                state.sessionPath.removeAll()
                state.session = .practice(PracticeFeature.State())
                return .none
            case let .startSentenceWriting(level, language):
                guard let section = ExamType.section(id: "writing", title: "書き取り") else { return .none }
                state.sessionPath.removeAll()
                var writing = KankenExamFeature.State(level: level, language: language)
                writing.writesByHand = true
                writing.activeSection = section
                writing.isLoading = true
                state.session = .kanken(writing)
                return .merge(
                    .send(.session(.presented(.kanken(.onAppear(level: level, language: language))))),
                    .send(.session(.presented(.kanken(.selectSection(section))))))
            case let .startQuiz(level, planned):
                state.sessionPath.removeAll()
                // QuizFeature reads today's studied / due kanji fresh from the
                // store; `planned` lets it also quiz today's not-yet-studied kanji.
                state.session = .quiz(QuizFeature.State(level: level, plannedIDs: planned))
                return .none
            case let .startKanken(level):
                state.sessionPath.removeAll()
                state.session = .kanken(KankenExamFeature.State(level: level))
                return .none
            case let .startSpeedQuiz(level):
                state.sessionPath.removeAll()
                state.session = .speed(SpeedQuizFeature.State(level: level))
                return .none
            case let .session(.presented(.speed(.wordTapped(word)))):
                state.sessionPath.append(.word(WordDetailFeature.State(word: word)))
                return .none
            case let .startKankenRealExam(level, language):
                state.sessionPath.removeAll()
                // Open on the pre-exam briefing, not the section hub.
                var realExam = KankenExamFeature.State(level: level, language: language)
                realExam.isRealExamIntro = true
                state.session = .kanken(realExam)
                return .send(.session(.presented(.kanken(.onAppear(level: level, language: language)))))
            case .session(.presented(.kanken(.closeTapped))):
                return .send(.session(.dismiss))

            // Tapping a word / kanji while studying drills into its detail on the
            // in-session stack (stays inside the full-screen session).
            case .session(.presented(.worksheet(.closeTapped))):
                state.sessionPath.removeAll()
                state.session = nil
                // Refresh home progress with what was just learned.
                return .merge(.send(.review(.reloadRecords)), .send(.syncProgress))
            case let .session(.presented(.worksheet(.wordTapped(word)))):
                state.sessionPath.append(.word(WordDetailFeature.State(word: word)))
                return .none
            case let .session(.presented(.worksheet(.kanjiTapped(kanji)))):
                state.sessionPath.append(.kanji(KanjiDetailFeature.State(kanji: kanji)))
                return .none
            case .session(.dismiss):
                state.sessionPath.removeAll()
                // A study / quiz session may have updated SRS records — refresh
                // home progress so it doesn't need an app restart.
                return .merge(.send(.review(.reloadRecords)), .send(.syncProgress))

            // In-session drilling (word → kanji), mirroring the
            // dictionary stack.
            case let .sessionPath(.element(id: _, action: .kanji(.wordTapped(word)))):
                state.sessionPath.append(.word(WordDetailFeature.State(word: word)))
                return .none
            case let .sessionPath(.element(id: _, action: .word(.kanjiTapped(kanji)))):
                state.sessionPath.append(.kanji(KanjiDetailFeature.State(kanji: kanji)))
                return .none
            case let .sessionPath(.element(id: _, action: .kanjiList(.kanjiTapped(kanji)))):
                state.sessionPath.append(.kanji(KanjiDetailFeature.State(kanji: kanji)))
                return .none
            // Dictionary drill routing. Carry the level's kanji list into the
            // detail so it can step prev/next without returning to the list.
            case let .path(.element(id: id, action: .kanjiList(.kanjiTapped(kanji)))):
                var siblings: [Kanji] = []
                if case let .kanjiList(list)? = state.path[id: id] { siblings = list.kanji }
                let idx = siblings.firstIndex(of: kanji) ?? 0
                state.path.append(.kanji(KanjiDetailFeature.State(kanji: kanji, siblings: siblings, index: idx)))
                return .none
            case let .path(.element(id: _, action: .kanji(.wordTapped(word)))):
                state.path.append(.word(WordDetailFeature.State(word: word)))
                return .none
            case let .path(.element(id: _, action: .word(.kanjiTapped(kanji)))):
                state.path.append(.kanji(KanjiDetailFeature.State(kanji: kanji)))
                return .none
            // Reset clears the store files (in ReminderFeature); also drop the
                // in-memory records so Home / Study / word list update immediately.
            case .reminder(.resetProgress):
                state.review.records.removeAll()
                state.wordReview.records.removeAll()
                state.wordReview.words.removeAll()
                return .none

            case .review, .wordReview, .reminder, .path, .sessionPath, .session:
                return .none
            }
        }
        .forEach(\.path, action: \.path)
        .forEach(\.sessionPath, action: \.sessionPath)
        .ifLet(\.$session, action: \.session)
    }
}

/// Shows the kanji a link asked for, once the dictionary is there to find it in.
/// During a study session it opens inside it, so the session is not lost.
private func openLinkedKanji(_ state: inout RootFeature.State) {
    guard let glyph = state.linkedGlyph, !state.review.kanji.isEmpty else { return }
    state.linkedGlyph = nil
    guard let kanji = state.review.kanji.first(where: { $0.literal == glyph }) else { return }
    if state.session != nil {
        state.sessionPath.append(.kanji(KanjiDetailFeature.State(kanji: kanji)))
    } else {
        state.path.removeAll()
        state.path.append(.kanji(KanjiDetailFeature.State(kanji: kanji)))
    }
}
