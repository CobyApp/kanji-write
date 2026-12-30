import ComposableArchitecture
import DesignSystem
import Review
import SharedModels
import SwiftUI
import WritingCanvas

/// Home: one page, no tabs. Today's kanji as a deck of colour cards with the study
/// button under it, then practice and the dictionaries as colour tiles whose
/// pictures are kanji. Details push over it; sessions, settings and the plan cover it.
struct HomeView: View {
    @Bindable var store: StoreOf<RootFeature>
    @AppStorage("appLanguage") private var appLanguage: AppLanguage = .en
    @AppStorage("examType") private var examType: ExamType = .kanken
    @AppStorage("targetLevel") private var targetLevel = "10級"
    @AppStorage("newPerDay") private var newPerDay = 7
    // Study-plan start position: how many kanji to skip at the front of the level.
    @AppStorage("studyStartIndex") private var studyStartIndex = 0
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var showPlan = false
    @State private var showPictures = false
    @State private var wordbookTab = 0          // 0: 한자, 1: 단어
    @State private var flashcards: [FlashcardItem] = []   // non-empty → card session shown

    /// The stored `targetLevel` label as a typed level, falling back to the
    /// exam's first level if the stored string isn't a level of this exam.
    private var targetExamLevel: ExamLevel { ExamLevel(rawValue: targetLevel) ?? examType.defaultLevel }

    private var levelOrder: [Kanji] { studyOrder(store.review.kanji.elements, exam: examType, level: ExamLevel(rawValue: targetLevel)) }
    private var levelTotal: Int { max(levelOrder.count, 1) }
    private var session: StudySession {
        todaysSession(records: store.review.records.elements, order: levelOrder,
                      today: store.review.today, newPerDay: newPerDay, startIndex: studyStartIndex)
    }

    private var bookmarkedKanji: [Kanji] {
        let ids = Set(store.bookmarkedIDs)
        return store.review.kanji.elements.filter { ids.contains($0.id) }
    }

    private var doneToday: Int { learnedToday(records: store.review.records.elements, today: store.review.today) }
    private func startStudyTapped() {
        // Below today's goal → finish the remaining quota. Goal already met →
        // seamlessly study ahead with a fresh batch (no repeated confirmation).
        store.send(.startStudy(pullAhead: doneToday >= newPerDay))
    }

    /// What the widget and the Watch go through: the next kanji not studied yet, or
    /// the level again once it is finished.
    private var upcomingKanji: [Kanji] {
        let tracked = Set(store.review.records.ids)
        let order = levelOrder
        let ahead = order.dropFirst(studyStartIndex).filter { !tracked.contains($0.id) }.prefix(20)
        // The last few of a level alone would repeat all day.
        let ids = Set(ahead.map(\.id))
        return Array(ahead) + order.filter { !ids.contains($0.id) }.prefix(max(0, 6 - ahead.count))
    }

    private struct SnapshotKey: Equatable {
        let level: ExamLevel
        let language: AppLanguage
        let day: Int
        let kanji: [Kanji]
    }
    private var planKey: String { "\(examType.rawValue) \(targetLevel) \(studyStartIndex) \(newPerDay)" }
    private var snapshotKey: SnapshotKey {
        SnapshotKey(level: targetExamLevel, language: appLanguage, day: store.review.today, kanji: upcomingKanji)
    }

    var body: some View {
        ZStack {
            page
            .accessibilityHidden(showPlan || showPictures || store.showWordbook || !flashcards.isEmpty)
            // The plan editor is a full-screen in-app overlay (same style as
            // settings). In-content buttons respond reliably on Mac Catalyst.
            if showPlan { planOverlay.zIndex(1) }
            if showPictures {
                PictureGallery(kanji: drawnKanji, onSelect: { store.send(.kanjiSelected($0)) }) {
                    withAnimation(.easeOut(duration: 0.18)) { showPictures = false }
                }
                .zIndex(1)
            }
            if store.showWordbook { wordbookOverlay.zIndex(1) }
            if !flashcards.isEmpty {
                FlashcardView(items: flashcards) { flashcards = [] }
                    .transition(.scale(scale: 0.97).combined(with: .opacity))
                    .zIndex(2)
            }
        }
        .animation(.easeOut(duration: 0.2), value: flashcards.isEmpty)
        .toolbar(.hidden, for: .navigationBar)
        .task {
            // Keep the plan's level valid for the current exam (guards against a
            // stale JLPT level lingering after switching to 漢検, or vice versa).
            if !examType.levels.contains(where: { $0.rawValue == targetLevel }) {
                targetLevel = examType.defaultLevel.rawValue
            }
            store.send(.bookmarksAppeared)
            store.send(.wordReview(.onAppear))
        }
        .onChange(of: examType) { _, newExam in
            if !newExam.levels.contains(where: { $0.rawValue == targetLevel }) {
                targetLevel = newExam.defaultLevel.rawValue
                studyStartIndex = 0
            }
        }
        .onChange(of: planKey) { store.send(.syncProgress) }
        .onChange(of: snapshotKey, initial: true) { _, key in
            store.send(.publishSnapshot(level: key.level, language: key.language, kanji: key.kanji))
        }
    }

    private func closePlan() { withAnimation(.easeOut(duration: 0.18)) { showPlan = false } }

    /// The study-plan editor as a full-screen overlay with the shared header
    /// (✕ top-left + title) — the same presentation as settings.
    private var planOverlay: some View {
        ScrollView {
            planEditor
                .padding(20)
                .readableWidth(sizeClass)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .top) {
            OverlayHeader(title: L.studyPlan[appLanguage]) { closePlan() }
        }
        .background(Palette.background.ignoresSafeArea())
        .transition(.scale(scale: 0.97).combined(with: .opacity))
    }

    // MARK: Page

    // The sections are AnyViews: this many nested generics in one body overflowed
    // the device's stack during metadata instantiation (the iPad launch crash).
    private var page: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                VStack(spacing: 14) { header; searchButton }.padding(.horizontal, margin)
                deck
                practiceSection.padding(.horizontal, margin)
                writingSection.padding(.horizontal, margin)
                lookUpSection
            }
            .padding(.top, 14).padding(.bottom, 40)
            .frame(maxWidth: sizeClass == .compact ? .infinity : 900)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .background(Color.white.ignoresSafeArea())
    }

    private var margin: CGFloat { sizeClass == .compact ? 20 : 32 }

    /// The exam and level being studied, which open the plan, and settings.
    private var header: AnyView {
        AnyView(HStack {
            Button { withAnimation(.easeOut(duration: 0.18)) { showPlan = true } } label: {
                HStack(spacing: 8) {
                    Text("\(examType == .kanken ? "漢検" : "JLPT") \(targetLevel)")
                        .font(.kawaii(28, weight: .bold, language: .ja)).japaneseGlyphs()
                        .foregroundStyle(Palette.ink)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 13, weight: .heavy)).foregroundStyle(Palette.ink)
                        .frame(width: 26, height: 26)
                        .background(Palette.surface, in: Circle())
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.bouncy)
            .accessibilityLabel("\(L.studyPlan[appLanguage]): \(examType == .kanken ? "漢検" : "JLPT") \(targetLevel)")
            Spacer()
            CircleButton("gearshape", size: 44) { store.send(.setShowSettings(true)) }
                .accessibilityLabel(L.settings[appLanguage])
        })
    }

    private var searchButton: AnyView {
        AnyView(Button { store.send(.openSearch) } label: {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").font(.system(size: 16, weight: .bold))
                Text(L.searchEverything[appLanguage]).font(.kawaii(16, language: appLanguage))
                Spacer(minLength: 0)
            }
            .foregroundStyle(Palette.inkSoft)
            .padding(.horizontal, 18).frame(minHeight: 50)
            .background(Palette.surface, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.bouncy))
    }

    // MARK: Today's kanji

    /// What the deck shows: today's new kanji, or the ones after them once today's
    /// are done, or the level itself once it is finished.
    private var deckKanji: [Kanji] {
        let today = Set(session.newIDs)
        let new = levelOrder.filter { today.contains($0.id) }
        if !new.isEmpty { return Array(new.prefix(12)) }
        let tracked = Set(store.review.records.ids)
        let ahead = levelOrder.dropFirst(studyStartIndex).filter { !tracked.contains($0.id) }
        return Array((ahead.isEmpty ? levelOrder : Array(ahead)).prefix(max(1, min(newPerDay, 12))))
    }

    private var deck: AnyView {
        let count = session.newIDs.count
        let kanji = deckKanji
        // Until the dictionary has loaded there is nothing to count: show empty
        // cards rather than a "0" and the wording of a finished day.
        let loading = store.review.kanji.isEmpty
        return AnyView(VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                sectionTitle(count > 0 || loading ? L.todaysKanji[appLanguage] : L.nextKanji[appLanguage])
                if !loading {
                    Text("\(count > 0 ? count : kanji.count)")
                        .font(.kawaii(22, weight: .bold)).monospacedDigit().foregroundStyle(Palette.accent)
                }
            }
            .padding(.horizontal, margin)
            // A mouse can't swipe sideways, so a wide Mac window shows them all.
            if Platform.isMac, sizeClass != .compact {
                deckGrid(kanji, loading: loading)
            } else {
                deckRow(kanji, loading: loading)
            }
            Button { startStudyTapped() } label: {
                HStack(spacing: 10) {
                    Text(count > 0 || loading ? L.startStudy[appLanguage] : L.studyMore[appLanguage])
                        .font(.kawaii(19, weight: .bold, language: appLanguage))
                    Image(systemName: "arrow.right").font(.system(size: 16, weight: .heavy))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 60)
                .background(Palette.ink, in: Capsule())
            }
            .buttonStyle(.bouncy)
            .padding(.horizontal, margin)
        })
    }

    private func deckRow(_ kanji: [Kanji], loading: Bool) -> some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 12) {
                if loading {
                    ForEach(0..<2, id: \.self) { index in
                        RoundedRectangle(cornerRadius: 32, style: .continuous)
                            .fill(Pop.cycle(index).color).frame(width: 250, height: 300)
                            .accessibilityHidden(true)
                    }
                }
                ForEach(Array(kanji.enumerated()), id: \.element.id) { index, item in
                    deckCard(item, pop: Pop.cycle(index), fillsWidth: kanji.count == 1)
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, margin, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .scrollIndicators(.hidden)
        .frame(height: 300)
    }

    private func deckGrid(_ kanji: [Kanji], loading: Bool) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 126), spacing: 12)], spacing: 12) {
            if loading {
                ForEach(0..<6, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(Pop.cycle(index).color).frame(height: 190)
                        .accessibilityHidden(true)
                }
            }
            ForEach(Array(kanji.enumerated()), id: \.element.id) { index, item in
                smallDeckCard(item, pop: Pop.cycle(index))
            }
        }
        .padding(.horizontal, margin)
    }

    private func smallDeckCard(_ kanji: Kanji, pop: Pop) -> some View {
        let meaning = shortKanjiGloss(kanji, store.review.glosses[kanji.id] ?? [:], appLanguage)
        return Button { store.send(.kanjiSelected(kanji)) } label: {
            VStack(spacing: 6) {
                PopGlyph(kanji.literal, size: 104)
                Text(meaning)
                    .font(.kawaii(16, weight: .bold, language: appLanguage)).foregroundStyle(Palette.ink)
                    .lineLimit(2).minimumScaleFactor(0.7).multilineTextAlignment(.center)
                    .frame(maxHeight: .infinity)
            }
            .padding(.horizontal, 10).padding(.vertical, 14)
            .frame(maxWidth: .infinity).frame(height: 190)
            .background(pop.color)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(.bouncy)
        .accessibilityLabel("\(kanji.literal), \(meaning)")
    }

    private func deckCard(_ kanji: Kanji, pop: Pop, fillsWidth: Bool) -> some View {
        let readings = (kanji.onReadings.prefix(2) + kanji.kunReadingsForDisplay.prefix(2)).joined(separator: "・")
        let meaning = shortKanjiGloss(kanji, store.review.glosses[kanji.id] ?? [:], appLanguage)
        return Button { store.send(.kanjiSelected(kanji)) } label: {
            VStack(alignment: .leading, spacing: 4) {
                Spacer(minLength: 0)
                Text(meaning)
                    .font(.kawaii(21, weight: .bold, language: appLanguage)).foregroundStyle(Palette.ink)
                    .lineLimit(2).minimumScaleFactor(0.7).multilineTextAlignment(.leading)
                Text(readings)
                    .font(.kawaii(15, weight: .bold, language: .ja)).japaneseGlyphs()
                    .foregroundStyle(Palette.ink.opacity(0.75)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .padding(20)
            .containerRelativeFrame(.horizontal, alignment: .leading) { width, _ in fillsWidth ? width : 250 }
            .frame(height: 300, alignment: .bottomLeading)
            .background(alignment: .top) { PopGlyph(kanji.literal, size: 166).padding(.top, 18) }
            .background(pop.color)
            .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
        }
        .buttonStyle(.bouncy)
        .accessibilityLabel("\(kanji.literal), \(meaning), \(readings)")
    }

    // MARK: Practice

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.kawaii(22, weight: .bold, language: appLanguage)).foregroundStyle(Palette.ink)
            .accessibilityAddTraits(.isHeader)
    }

    /// The kanji that have a picture, in study order.
    private var drawnKanji: [Kanji] {
        let book = PictureBook.shared.pictures
        return studyOrder(store.review.kanji.elements.filter { book.has($0.literal) }, exam: examType)
    }

    /// The way into the pictures: a few of them, running off the edge.
    private var pictureTile: some View {
        Button { withAnimation(.easeOut(duration: 0.18)) { showPictures = true } } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text(L.pictureKanji[appLanguage]).font(.kawaii(18, weight: .bold, language: appLanguage))
                    .foregroundStyle(Palette.ink)
                Text(L.pictureKanjiSub[appLanguage]).font(.kawaii(13, weight: .bold, language: appLanguage))
                    .foregroundStyle(Palette.ink.opacity(0.75))
                HStack(spacing: 10) {
                    ForEach(["山", "犬", "木", "出", "魚", "火", "王", "花"], id: \.self) { PictureView($0, size: 76) }
                }
                .fixedSize().padding(.top, 10).accessibilityHidden(true)
            }
            .padding(16)
            .frame(minWidth: 0, maxWidth: .infinity, alignment: .topLeading)
            .background(Pop.pink.color)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(.bouncy)
        .accessibilityElement(children: .combine)
    }

    private var practiceSection: AnyView {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: sizeClass == .compact ? 2 : 4)
        return AnyView(VStack(alignment: .leading, spacing: 14) {
            sectionTitle(L.homePractice[appLanguage])
            pictureTile
            LazyVGrid(columns: columns, spacing: 12) {
                PopTile("問", title: L.bySection[appLanguage], pop: .violet) {
                    store.send(.startKanken(level: targetExamLevel))
                }
                PopTile("試", title: L.mockExams[appLanguage], pop: .coral) {
                    store.send(.startKankenRealExam(level: targetExamLevel, language: appLanguage))
                }
                PopTile("復", title: L.reviewShort[appLanguage], pop: .mint,
                        badge: session.dueIDs.isEmpty ? nil : session.dueIDs.count) {
                    store.send(.startQuiz(level: targetLevel, planned: session.newIDs))
                }
                PopTile("速", title: L.speedQuizShort[appLanguage], pop: .yellow) {
                    store.send(.startSpeedQuiz(level: targetLevel))
                }
            }
        })
    }

    // MARK: Writing

    private var writingSection: AnyView {
        AnyView(VStack(alignment: .leading, spacing: 14) {
            sectionTitle(L.writeKanji[appLanguage])
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
                PopTile("筆", title: L.coachTitle[appLanguage], pop: .blue) { store.send(.startPractice) }
                PopTile("文", title: L.sentenceWriting[appLanguage], pop: .pink) {
                    store.send(.startSentenceWriting(level: targetExamLevel, language: appLanguage))
                }
            }
        })
    }

    // MARK: Look it up

    private var lookUpSection: AnyView {
        let saved = bookmarkedKanji.count + store.wordReview.words.count
        return AnyView(VStack(alignment: .leading, spacing: 14) {
            sectionTitle(L.homeLookUp[appLanguage]).padding(.horizontal, margin)
            ScrollView(.horizontal) {
                HStack(spacing: 12) {
                    lookUpTile("帳", L.wordbook[appLanguage], .pink, badge: saved > 0 ? saved : nil) {
                        store.send(.setShowWordbook(true))
                    }
                    lookUpTile("漢", L.shortKanji[appLanguage], .blue) { store.send(.openDictionary) }
                    lookUpTile("語", L.shortWords[appLanguage], .mint) { store.send(.openWordDictionary) }
                    // JLPT has no 四字熟語 question type.
                    if examType == .kanken {
                        lookUpTile("四", L.shortIdioms[appLanguage], .coral) { store.send(.openYojiDictionary) }
                    }
                }
            }
            .contentMargins(.horizontal, margin, for: .scrollContent)
            .scrollIndicators(.hidden)
        })
    }

    private func lookUpTile(_ glyph: String, _ title: String, _ pop: Pop, badge: Int? = nil,
                            action: @escaping () -> Void) -> some View {
        PopTile(glyph, title: title, pop: pop, badge: badge, height: 128, action: action)
            .frame(width: 128)
    }

    // MARK: Plan

    /// A pill for one exam level, filled when it's the target.
    private func levelChip(_ level: String) -> some View {
        let selected = targetLevel == level
        return Button {
            guard !selected else { return }
            targetLevel = level
            studyStartIndex = 0
        } label: {
            Text(level)
                .font(.kawaii(14, weight: .bold)).monospacedDigit()
                .foregroundStyle(selected ? .white : Palette.ink)
                .lineLimit(1).minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity).padding(.vertical, 9)
                .background(selected ? Palette.accent : Palette.card)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(selected ? Color.clear : Palette.ink.opacity(0.1), lineWidth: 1))
        }
        .buttonStyle(.bouncy)
    }

    private var planEditor: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Text(L.examType[appLanguage])
                    .font(.kawaii(14, weight: .semibold)).foregroundStyle(Palette.inkSoft)
                Picker(L.examType[appLanguage], selection: $examType) {
                    Text("JLPT").tag(ExamType.jlpt)
                    Text("漢検").tag(ExamType.kanken)
                }
                .pickerStyle(.segmented)
            }
            // Level chips wrap to as many rows as needed — a segmented control is
            // too cramped for 漢検's 10 levels on iPhone.
            VStack(alignment: .leading, spacing: 8) {
                Text(L.targetLevel[appLanguage])
                    .font(.kawaii(14, weight: .semibold)).foregroundStyle(Palette.inkSoft)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 56), spacing: 8)], spacing: 8) {
                    ForEach(examType.levels.map(\.rawValue), id: \.self) { level in
                        levelChip(level)
                    }
                }
            }

            // 시작 위치 — where in the level to begin (skip kanji already known),
            // so a returning learner can start mid-level instead of from the top.
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(L.writeStartPos[appLanguage])
                        .font(.kawaii(15, weight: .semibold)).foregroundStyle(Palette.inkSoft)
                    Spacer()
                    Text(L.startFrom(studyStartIndex + 1, appLanguage))
                        .font(.kawaii(18, weight: .bold)).foregroundStyle(Palette.accent)
                }
                Slider(value: Binding(
                    get: { Double(studyStartIndex) },
                    set: { studyStartIndex = min(Int($0), max(0, levelTotal - 1)) }),
                       in: 0...Double(max(1, levelTotal - 1)))
                    .tint(Palette.accent)
            }
            Divider()

            Stepper(value: $newPerDay, in: 1...50) {
                HStack {
                    Text(L.perDayGoal[appLanguage])
                        .font(.kawaii(15, weight: .semibold)).foregroundStyle(Palette.inkSoft)
                    Spacer()
                    Text("\(newPerDay)\(L.perDayUnit[appLanguage])")
                        .font(.kawaii(22, weight: .bold)).foregroundStyle(Palette.accent)
                }
            }
        }
        .cardBackground()
    }

    // MARK: 단어장 (bulk manage saved kanji + words)

    private func closeWordbook() { store.send(.setShowWordbook(false)) }

    /// The 단어장 as a full-screen overlay (same presentation as plan/settings):
    /// saved kanji and words, each openable and removable in one place.
    private var wordbookOverlay: some View {
        let isEmpty = bookmarkedKanji.isEmpty && store.wordReview.words.isEmpty
        return Group {
            if isEmpty {
                ScrollView { emptyWordbook.padding(20).readableWidth(sizeClass) }
            } else {
                wordbookList
            }
        }
        .safeAreaInset(edge: .top) {
            VStack(spacing: 12) {
                OverlayHeader(title: L.wordbook[appLanguage]) { closeWordbook() }
                if !isEmpty {
                    Picker("", selection: $wordbookTab) {
                        Text("\(L.kanji[appLanguage]) \(bookmarkedKanji.count)").tag(0)
                        Text("\(L.words[appLanguage]) \(store.wordReview.words.count)").tag(1)
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 20).readableWidth(sizeClass)
                    cardStudyButton
                        .padding(.horizontal, 20).readableWidth(sizeClass)
                }
            }
            .padding(.bottom, 6)
            .background(Palette.background)
        }
        .background(Palette.background.ignoresSafeArea())
        .transition(.scale(scale: 0.97).combined(with: .opacity))
    }

    /// The active tab's saved items in a List, so rows swipe to delete (no inline
    /// delete icons). Kanji rows reuse the dictionary's KanjiListRow for a look
    /// consistent with 한자사전; words match 단어사전.
    @ViewBuilder private var wordbookList: some View {
        List {
            if wordbookTab == 0 {
                ForEach(Array(bookmarkedKanji.enumerated()), id: \.element.id) { i, kanji in
                    KanjiListRow(kanji: kanji,
                                 meaning: kanjiGloss(store.review.glosses[kanji.id] ?? [:], appLanguage),
                                 tint: Palette.tint(i), language: appLanguage) {
                        closeWordbook(); store.send(.kanjiSelected(kanji))
                    }
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 5, leading: 0, bottom: 5, trailing: 0))
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) { store.send(.removeBookmarkedKanji(kanji.id)) } label: {
                            Label(L.delete[appLanguage], systemImage: "trash")
                        }
                    }
                }
            } else {
                ForEach(store.wordReview.words.elements) { word in
                    wordbookWordRow(word)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets(top: 5, leading: 0, bottom: 5, trailing: 0))
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) { store.send(.wordReview(.remove(wordID: word.id))) } label: {
                                Label(L.delete[appLanguage], systemImage: "trash")
                            }
                        }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .scrollIndicators(.hidden)
        .padding(.horizontal, 16)
        .readableWidth(sizeClass)
    }

    private func wordbookWordRow(_ word: WordEntry) -> some View {
        Button {
            closeWordbook(); store.send(.wordReview(.wordTapped(word)))
        } label: {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 3) {
                    RubyWord(word.surface, reading: word.reading, size: 20)
                    if let meaning = wordMeaningText(word, appLanguage), !meaning.isEmpty {
                        Text(meaning).font(.kawaii(14, language: appLanguage)).foregroundStyle(Palette.inkSoft)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(Palette.inkSoft)
            }
            .roundedCard()
        }
        .buttonStyle(.bouncy)
    }

    /// Starts a flashcard session over the current tab's saved items.
    private var cardStudyButton: some View {
        Button {
            flashcards = wordbookTab == 0 ? kanjiFlashcards : wordFlashcards
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "rectangle.on.rectangle.angled").font(.system(size: 13, weight: .bold))
                Text(L.flashcards[appLanguage]).font(.kawaii(14, weight: .bold, language: appLanguage))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity).padding(.vertical, 11)
            .background(Palette.ink).clipShape(Capsule())
        }
        .buttonStyle(.bouncy)
        .disabled(wordbookTab == 0 ? bookmarkedKanji.isEmpty : store.wordReview.words.isEmpty)
    }

    private var kanjiFlashcards: [FlashcardItem] {
        bookmarkedKanji.map { kanji in
            let on = kanji.onReadings.isEmpty ? nil : "\(L.onReading[appLanguage]) \(kanji.onReadings.prefix(4).joined(separator: "、"))"
            let kun = kanji.kunReadings.isEmpty ? nil : "\(L.kunReading[appLanguage]) \(kanji.kunReadingsForDisplay.prefix(4).joined(separator: "、"))"
            return FlashcardItem(
                id: kanji.id, front: kanji.literal, frontReading: nil,
                back: kanjiGloss(store.review.glosses[kanji.id] ?? [:], appLanguage) ?? "",
                backSub: [on, kun].compactMap { $0 }.joined(separator: "\n"), isKanji: true)
        }
    }

    private var wordFlashcards: [FlashcardItem] {
        store.wordReview.words.elements.map { word in
            FlashcardItem(
                id: word.id, front: word.surface, frontReading: word.reading,
                back: wordMeaningText(word, appLanguage) ?? "", backSub: "", isKanji: false)
        }
    }

    private var emptyWordbook: some View {
        VStack(spacing: 10) {
            Image(systemName: "bookmark")
                .font(.system(size: 40, weight: .light)).foregroundStyle(Palette.inkSoft)
            Text(L.wordbookEmpty[appLanguage])
                .font(.kawaii(16, weight: .semibold, language: appLanguage)).foregroundStyle(Palette.ink)
            Text(L.wordbookEmptyHint[appLanguage])
                .font(.kawaii(13, language: appLanguage)).foregroundStyle(Palette.inkSoft)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 60)
    }
}

private extension View {
    /// The shared soft-card container used by Home sections.
    func cardBackground() -> some View {
        padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .softCard()
    }
}
