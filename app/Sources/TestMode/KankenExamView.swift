import ComposableArchitecture
import DesignSystem
import SharedModels
import SwiftUI
import WritingCanvas

/// The exam hub screen: the level's 大問 list, a mock paper and the 오답노트,
/// and — once one is picked — the question player. Readings can be typed and
/// 書き取り written by hand, the way the real 漢検 is answered.
public struct KankenExamView: View {
    @Bindable public var store: StoreOf<KankenExamFeature>
    @AppStorage("appLanguage") private var appLanguage: AppLanguage = .en
    @AppStorage("examType") private var examType: ExamType = .kanken
    // Answer by writing (type the reading, write the kanji by hand) vs. choosing.
    // Kept per exam: 漢検 is a writing exam, so it defaults to typing readings +
    // handwriting kanji; JLPT 文字・語彙 is multiple-choice, so it defaults to 選ぶ.
    // "손글씨" writes every answer (readings included) by hand and self-marks it.
    @AppStorage("kankenAnswerMode") private var kankenAnswerMode: ExamAnswerMode = .type
    @AppStorage("jlptAnswerMode") private var jlptAnswerMode: ExamAnswerMode = .choose
    // 실전 모의고사: self-mark written answers all at the end (true) vs. as you
    // go (false). Honors what the real exam does by default — all at the end.
    @AppStorage("examDeferGrading") private var deferGrading = true
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(store: StoreOf<KankenExamFeature>) {
        self.store = store
    }

    private var answerMode: ExamAnswerMode { examType == .kanken ? kankenAnswerMode : jlptAnswerMode }
    private var answerModeBinding: Binding<ExamAnswerMode> {
        examType == .kanken ? $kankenAnswerMode : $jlptAnswerMode
    }
    /// Anything other than 選ぶ: the hint applies and answers aren't multiple choice.
    private var writeMode: Bool { answerMode != .choose }

    public var body: some View {
        ZStack {
            AuroraBackground()
            if store.isRealExamIntro, let paper = KankenPaper.official(for: store.level) {
                realExamIntro(paper)
            } else if store.isPlaying {
                player
            } else {
                hub
            }
        }
        .task { store.send(.onAppear(level: store.level, language: appLanguage)) }
        .sensoryFeedback(trigger: store.chosen) { _, new in
            // The real-format paper is marked only at the end; a buzz per
            // answer would mark it as it goes.
            guard new != nil, !(store.isRealExam && deferGrading) else { return nil }
            return store.isCorrect ? .success : .error
        }
    }

    // MARK: - Hub

    private var hub: some View {
        ScrollView {
            VStack(spacing: 14) {
                header
                answerModeCard
                weakMixCard
                ForEach(Array(examType.sections(for: store.level).enumerated()), id: \.element.id) { i, section in
                    sectionCard(section, tint: Palette.tint(i))
                }
                wrongNoteCard
            }
            .frame(maxWidth: .infinity)
            .padding(16)
            .readableWidth(sizeClass)
        }
        .scrollIndicators(.hidden)
    }

    // MARK: - Real exam briefing

    /// Shown before the official-format sitting starts (launched from Home): the
    /// paper's layout, the grading-method choice, and Start.
    private func realExamIntro(_ paper: KankenPaper) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(spacing: 6) {
                    Text("\(L.realExam[appLanguage]) · \(paper.level)")
                        .font(.kawaii(22, weight: .bold, language: appLanguage)).foregroundStyle(Palette.ink)
                    Text(L.realExamSub(paper.exam, appLanguage))
                        .font(.kawaii(13, language: appLanguage)).foregroundStyle(Palette.inkSoft)
                        .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity).padding(.top, 8)

                FlowLayout(spacing: 8) {
                    infoPill(icon: "rosette",
                             text: "\(L.paperTotal[appLanguage]) \(paper.total)\(L.points[appLanguage])")
                    infoPill(icon: "flag.checkered",
                             text: "\(passLabel(paper.exam)) \(paper.pass)\(L.points[appLanguage])")
                    infoPill(icon: "clock", text: "\(paper.minutes)\(L.minutesUnit[appLanguage])")
                    infoPill(icon: "list.number", text: L.questionCount(paper.questionCount, appLanguage))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if !paper.exam.hasOfficialPassLine {
                    Text(L.jlptPaperNote(timeIsGuide: paper.exam.officialMinutes(for: store.level) == nil, appLanguage))
                        .font(.kawaii(12, language: appLanguage)).foregroundStyle(Palette.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }

                VStack(spacing: 4) {
                    ForEach(paper.parts) { part in
                        HStack(spacing: 8) {
                            Text(paper.numeral(part.index))
                                .font(.kawaiiJP(12, weight: .bold)).foregroundStyle(Palette.inkSoft)
                                .frame(width: 26, alignment: .leading)
                            Text(part.title)
                                .font(.kawaiiJP(13, weight: .bold)).japaneseGlyphs().foregroundStyle(Palette.ink)
                                .lineLimit(1).minimumScaleFactor(0.7)
                            Spacer(minLength: 6)
                            Text("\(part.points)×\(part.count) = \(part.maxPoints)")
                                .font(.kawaii(12)).monospacedDigit().foregroundStyle(Palette.inkSoft)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity)
                .background(Palette.background)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                // Grading choice, right where you start the sitting.
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(L.gradeMode[appLanguage])
                            .font(.kawaii(13, weight: .bold, language: appLanguage))
                            .foregroundStyle(Palette.inkSoft)
                        Spacer()
                        Picker(L.gradeMode[appLanguage], selection: $deferGrading) {
                            Text(L.gradeModeInstant[appLanguage]).tag(false)
                            Text(L.gradeModeEnd[appLanguage]).tag(true)
                        }
                        .pickerStyle(.segmented)
                        .frame(maxWidth: 220)
                    }
                    Text(L.gradeModeHint[appLanguage])
                        .font(.kawaii(12, language: appLanguage)).foregroundStyle(Palette.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .roundedCard(padding: 14)

                Button { store.send(.selectRealExam(deferGrading: deferGrading)) } label: {
                    Text(L.realExamStart[appLanguage])
                        .font(.kawaii(16, weight: .bold, language: appLanguage)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity).padding(.vertical, 14)
                        .background(Palette.ink)
                        .clipShape(Capsule())
                }
                .buttonStyle(.bouncy)
            }
            .frame(maxWidth: .infinity)
            .padding(16)
            .readableWidth(sizeClass)
        }
        .scrollIndicators(.hidden)
    }

    /// JLPT has no pass mark for this part alone, so its line is only a target.
    private func passLabel(_ exam: ExamType) -> String {
        exam.hasOfficialPassLine ? L.passMark[appLanguage] : L.examGuideLine[appLanguage]
    }

    private func infoPill(icon: String, text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon).font(.system(size: 11, weight: .bold))
            Text(text).font(.kawaii(12, weight: .bold, language: appLanguage))
                .lineLimit(1).minimumScaleFactor(0.75)
        }
        .foregroundStyle(Palette.ink)
        .padding(.horizontal, 10).padding(.vertical, 5)
        .background(Palette.surface)
        .overlay(Capsule().stroke(Palette.line, lineWidth: 1))
        .clipShape(Capsule())
    }

    /// "JLPT 문제" / "칸켄 문제", per the active exam.
    private var hubTitle: String {
        examType == .kanken ? L.kankenHub[appLanguage] : L.jlptHub[appLanguage]
    }

    private var header: some View {
        VStack(spacing: 8) {
            Text(hubTitle)
                .font(.kawaii(24, weight: .bold)).foregroundStyle(Palette.ink)
            // The level used to be fixed to the study plan's; drilling another
            // 級 meant changing the plan. It is a choice here now.
            Menu {
                ForEach(examType.levels, id: \.self) { level in
                    Button {
                        store.send(.levelChanged(level))
                    } label: {
                        if level == store.level {
                            Label(level.label, systemImage: "checkmark")
                        } else {
                            Text(level.label)
                        }
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Text(store.level.label)
                        .font(.kawaiiJP(16, weight: .bold)).japaneseGlyphs()
                    Image(systemName: "chevron.down")
                        .font(.system(size: 11, weight: .bold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 16).padding(.vertical, 9)
                .background(Palette.accent)
                .clipShape(Capsule())
                .contentShape(Capsule())
            }
            .accessibilityLabel("\(L.examLevelPicker[appLanguage]): \(store.level.label)")
            Text(L.kankenHubSubtitle[appLanguage])
                .font(.kawaii(13, language: appLanguage)).foregroundStyle(Palette.inkSoft)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8).padding(.bottom, 4)
    }

    private var answerModeCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(L.answerMode[appLanguage])
                    .font(.kawaii(13, weight: .bold, language: appLanguage))
                    .foregroundStyle(Palette.inkSoft)
                Spacer()
                Picker(L.answerMode[appLanguage], selection: answerModeBinding) {
                    Text(L.answerModeChoice[appLanguage]).tag(ExamAnswerMode.choose)
                    Text(L.answerModeType[appLanguage]).tag(ExamAnswerMode.type)
                    Text(L.answerModeWrite[appLanguage]).tag(ExamAnswerMode.write)
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 220)
            }
            if writeMode {
                Text(L.answerModeHint[appLanguage])
                    .font(.kawaii(12, language: appLanguage)).foregroundStyle(Palette.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .roundedCard(padding: 14)
    }

    private func sectionCard(_ section: ExamSection, tint: (soft: Color, accent: Color)) -> some View {
        Button { store.send(.selectSection(section)) } label: {
            HStack(spacing: 14) {
                Text(section.numeral)
                    .font(.kawaiiJP(20, weight: .bold)).foregroundStyle(Palette.ink)
                    .lineLimit(1).minimumScaleFactor(0.5)
                    .frame(width: 44, height: 44)
                    .background(Palette.vivid(tint.soft))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                VStack(alignment: .leading, spacing: 3) {
                    // Title + localized name stack vertically and wrap. Keeping
                    // them side by side in one line pushed long titles (準1級's
                    // 熟語と一字訓の読み) past the screen, so the whole hub scrolled
                    // sideways at those levels.
                    Text(section.jaTitle)
                        .font(.kawaiiJP(18, weight: .bold)).japaneseGlyphs().foregroundStyle(Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    if let name = section.localizedName(appLanguage) {
                        Text(name)
                            .font(.kawaii(13, weight: .bold, language: appLanguage))
                            .foregroundStyle(Palette.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text(section.instruction(appLanguage))
                        .font(.kawaii(13, language: appLanguage)).foregroundStyle(Palette.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Spacer(minLength: 0)
                accuracyBadge(store.state.stat(for: section))
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(Palette.inkSoft)
            }
            .roundedCard()
        }
        .buttonStyle(.bouncy)
    }

    /// First-try accuracy for a section, coloured against the pass line.
    @ViewBuilder
    private func accuracyBadge(_ stat: SectionStat?) -> some View {
        if let stat, stat.attempts > 0 {
            let percent = Int((stat.accuracy * 100).rounded())
            let good = stat.accuracy >= examType.passRatio(for: store.level)
            VStack(spacing: 1) {
                Text("\(percent)%")
                    .font(.kawaii(15, weight: .bold)).monospacedDigit()
                    .foregroundStyle(good ? Palette.mintDeep : Palette.coralDeep)
                Text(L.questionCount(stat.attempts, appLanguage))
                    .font(.kawaii(10)).monospacedDigit().foregroundStyle(Palette.inkSoft)
            }
            .accessibilityElement(children: .combine)
        }
    }

    /// 약점 집중 — a mixed drill over the lowest-scoring sections.
    private var weakMixCard: some View {
        let weak = store.state.weakSections
        let tried = weak.contains { store.state.stat(for: $0) != nil }
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 14) {
                Image(systemName: "scope").accessibilityHidden(true)
                    .font(.system(size: 19, weight: .bold)).foregroundStyle(Palette.ink)
                    .frame(width: 44, height: 44)
                    .background(Palette.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                VStack(alignment: .leading, spacing: 3) {
                    Text(L.weakMix[appLanguage])
                        .font(.kawaii(17, weight: .bold)).foregroundStyle(Palette.ink)
                    Text(tried ? L.weakMixSub[appLanguage] : L.weakMixEmpty[appLanguage])
                        .font(.kawaii(13, language: appLanguage)).foregroundStyle(Palette.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            if tried {
                // Which sections the drill will mix, weakest first.
                FlowChips(items: weak.map { section in
                    let stat = store.state.stat(for: section)
                    let score = stat.map { "\(Int(($0.accuracy * 100).rounded()))%" } ?? L.notTriedYet[appLanguage]
                    return "\(section.jaTitle) \(score)"
                })
                Button { store.send(.selectWeakMix) } label: {
                    Text(L.weakMixStart[appLanguage])
                        .font(.kawaii(15, weight: .bold, language: appLanguage)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity).padding(.vertical, 12)
                        .background(Palette.ink).clipShape(Capsule())
                }
                .buttonStyle(.bouncy)
            }
        }
        .roundedCard()
    }


    private var wrongNoteCard: some View {
        Button { store.send(.selectWrongNote) } label: {
            HStack(spacing: 14) {
                Image(systemName: "exclamationmark.bubble.fill")
                    .font(.system(size: 19, weight: .bold)).foregroundStyle(Palette.ink)
                    .frame(width: 44, height: 44)
                    .background(Palette.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                VStack(alignment: .leading, spacing: 3) {
                    Text(L.wrongNote[appLanguage])
                        .font(.kawaii(17, weight: .bold)).foregroundStyle(Palette.ink)
                    Text(store.wrongCount == 0 ? L.wrongNoteDesc[appLanguage]
                                               : store.wrongDue > 0
                                                 ? "\(L.wrongDueToday[appLanguage]) \(store.wrongDue) · \(L.wrongNoteSpaced[appLanguage])"
                                                 : L.wrongNoteSpaced[appLanguage])
                        .font(.kawaii(13, language: appLanguage)).foregroundStyle(Palette.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                if store.wrongCount > 0 {
                    Text("\(store.wrongCount)")
                        .font(.kawaii(14, weight: .bold)).monospacedDigit().foregroundStyle(.white)
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(Palette.accent).clipShape(Capsule())
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold)).foregroundStyle(Palette.inkSoft)
                }
            }
            .roundedCard()
        }
        .buttonStyle(.bouncy)
        .disabled(store.wrongCount == 0)
    }

    // MARK: - Player

    @ViewBuilder
    private var player: some View {
        VStack(spacing: 0) {
            if store.isLoading {
                loadingCard
            } else if store.isGrading, let item = store.gradingItem {
                ScrollView {
                    gradingCard(item)
                        .padding(16)
                        .readableWidth(sizeClass)
                        .id(store.attempt)
                }
                .scrollIndicators(.hidden)
            } else if store.isFinished {
                ScrollView {
                    resultCard
                        .readableWidth(sizeClass)
                }
                .scrollIndicators(.hidden)
            } else if let item = store.current {
                ScrollView {
                    VStack(spacing: 20) {
                        progress
                        questionCard(item)
                        answerArea(item)
                        if store.answered { explanationCard(item); nextButton }
                    }
                    .padding(16)
                    .readableWidth(sizeClass)
                    .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.85),
                               value: store.answered)
                    .animation(reduceMotion ? nil : .easeInOut, value: store.current?.id)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
            } else {
                emptyCard
            }
        }
    }

    private var loadingCard: some View {
        VStack(spacing: 14) {
            ProgressView().controlSize(.large).tint(Palette.accent)
            Text(L.loadingQuestions[appLanguage])
                .font(.kawaii(15, language: appLanguage)).foregroundStyle(Palette.inkSoft)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// The one top strip during a section: the section title, the progress
    /// count and a progress bar. Exiting is the session's ✕ (top-left).
    private var progress: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                Text(store.sessionTitle)
                    .font(.kawaiiJP(15, weight: .bold)).japaneseGlyphs().foregroundStyle(Palette.ink)
                    .lineLimit(1).minimumScaleFactor(0.7)
                if store.isRealExam, let points = store.current?.points {
                    Text("\(points)\(L.points[appLanguage])")
                        .font(.kawaii(11, weight: .bold, language: appLanguage))
                        .foregroundStyle(Palette.inkSoft)
                        .padding(.horizontal, 7).padding(.vertical, 2)
                        .background(Palette.surface).clipShape(Capsule())
                }
                Spacer(minLength: 8)
                if let limit = store.timeLimit, let started = store.startedAt {
                    countdown(limit: limit, started: started)
                }
                Text("\(store.progressCount) / \(store.total)")
                    .font(.kawaii(15, weight: .bold)).monospacedDigit().foregroundStyle(Palette.inkSoft)
            }
            ProgressView(value: Double(store.progressCount), total: Double(max(store.total, 1)))
                .tint(Palette.accent)
        }
        .roundedCard()
        .accessibilityElement(children: .combine)
    }

    /// Remaining time on a mock paper; turns red in the last minute.
    private func countdown(limit: Int, started: Date) -> some View {
        TimelineView(.periodic(from: started, by: 1)) { context in
            let left = max(0, limit - Int(context.date.timeIntervalSince(started)))
            Label(L.clock(left), systemImage: "timer")
                .font(.kawaii(14, weight: .bold)).monospacedDigit()
                .foregroundStyle(left <= 60 ? Palette.pinkDeep : Palette.ink)
                .accessibilityLabel("\(L.timeLeft[appLanguage]) \(L.clock(left))")
        }
    }

    private func questionCard(_ item: KankenQuestion) -> some View {
        VStack(spacing: 10) {
            // The directive in Japanese, as the real paper prints it, with the
            // learner-language gloss beneath so it is still understood.
            VStack(spacing: 3) {
                Text(ExamSection.japaneseDirective(for: item.sectionID, type: item.type))
                    .font(.kawaiiJP(14, weight: .bold)).japaneseGlyphs().foregroundStyle(Palette.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text(item.label ?? item.type.instruction(appLanguage))
                    .font(.kawaii(12, language: appLanguage)).foregroundStyle(Palette.inkSoft)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let paths = item.strokePaths, let marked = item.markedStroke {
                // 筆順 cannot be asked in text: the question is "this stroke,
                // where does it come?", so the stroke has to be pointed at.
                MarkedStrokeGlyph(paths: paths, marked: marked)
                    .frame(maxWidth: 200).aspectRatio(1, contentMode: .fit)
            } else {
                ExamPromptText(prompt: item.prompt, focus: item.focus, language: appLanguage)
            }
        }
        .frame(maxWidth: .infinity).padding(.vertical, 22).padding(.horizontal, 12)
        .roundedCard()
    }

    // MARK: Answer input

    /// A few sections are multiple-choice (or visual) even on the real paper, so
    /// they stay choice no matter the answer mode: 熟語の構成 (pick ア〜オ), 画数
    /// (a number), 筆順 (which stroke), 部首 (pick the radical).
    private func isChoiceOnly(_ item: KankenQuestion) -> Bool {
        switch item.sectionID {
        case "kousei", "strokes", "hitsujun", "radical": return true
        default: return false
        }
    }

    /// Typed kana input — only in 입력(type) mode, for a kana-only answer.
    private func canType(_ item: KankenQuestion) -> Bool {
        answerMode == .type && !isChoiceOnly(item) && ExamKana.isKanaOnly(item.answer)
    }

    private func hasKanji(_ text: String) -> Bool {
        text.unicodeScalars.contains { scalar in
            (0x4E00...0x9FFF).contains(scalar.value)
                || (0x3400...0x4DBF).contains(scalar.value)
                || (0xF900...0xFAFF).contains(scalar.value)
        }
    }

    /// Handwritten answers on the canvas.
    /// * 입력(type): only kanji answers (書き取り, 同音異字 …); kana go to `canType`.
    /// * 손글씨(write): every short answer by hand, readings included — long
    ///   meaning phrases (四字熟語 "pick the meaning", 用法) still fall to choices.
    private func canHandwrite(_ item: KankenQuestion) -> Bool {
        guard !isChoiceOnly(item) else { return false }
        switch answerMode {
        case .choose:
            return false
        case .type:
            return item.answer.count <= 6 && hasKanji(item.answer)
        case .write:
            return item.answer.count <= 10
                && (ExamKana.isKanaOnly(item.answer) || hasKanji(item.answer))
        }
    }

    /// Keyed by the attempt, so a fresh attempt starts from an empty field or
    /// canvas even when the same question comes straight back.
    @ViewBuilder
    private func answerArea(_ item: KankenQuestion) -> some View {
        Group {
            if canType(item) {
                TypedReadingAnswer(answer: item.answer, chosen: store.chosen, language: appLanguage,
                                   submitTitle: (store.isRealExam && deferGrading) ? L.next[appLanguage] : nil) {
                    store.send(.chose($0))
                }
            } else if canHandwrite(item) {
                if store.isRealExam, deferGrading {
                    // Real exam, "grade at the end": write it and move on; it's
                    // self-marked after the whole sitting.
                    HandwrittenAnswer(answer: item.answer, answered: false, language: appLanguage,
                                      deferred: true, submitTitle: L.next[appLanguage],
                                      onSubmit: { store.send(.deferAnswer) })
                } else {
                    HandwrittenAnswer(answer: item.answer, answered: store.answered,
                                      language: appLanguage) {
                        store.send(.chose($0 ? item.answer : ExamKana.selfMarkedWrong))
                    }
                }
            } else {
                ExamOptionList(options: item.options, answer: item.answer, chosen: store.chosen,
                               isReading: item.type == .reading, language: appLanguage) {
                    store.send(.chose($0))
                }
            }
        }
        .id(store.attempt)
    }

    private func explanationCard(_ item: KankenQuestion) -> some View {
        ExamExplanationCard(isCorrect: store.isCorrect, chosen: store.chosen, options: item.options,
                            answer: item.answer, explanation: item.explanation, language: appLanguage)
    }

    private var nextButton: some View {
        ExamPrimaryButton(title: L.next[appLanguage], language: appLanguage) { store.send(.next) }
    }

    // MARK: Grading (real exam, after the sitting)

    /// One written answer being self-marked after the paper is done: the
    /// question, the correct answer, and ○ / × — the real exam's "mark it all
    /// at the end" instead of revealing as you go.
    private func gradingCard(_ item: KankenQuestion) -> some View {
        VStack(spacing: 20) {
            VStack(spacing: 8) {
                HStack {
                    Text(L.gradeTitle[appLanguage])
                        .font(.kawaii(15, weight: .bold, language: appLanguage)).foregroundStyle(Palette.ink)
                    Spacer()
                    Text("\(store.graded + 1) / \(store.gradingTotal)")
                        .font(.kawaii(15, weight: .bold)).monospacedDigit().foregroundStyle(Palette.inkSoft)
                }
                ProgressView(value: Double(store.graded), total: Double(max(store.gradingTotal, 1)))
                    .tint(Palette.accent)
            }
            .roundedCard()

            questionCard(item)

            VStack(spacing: 8) {
                Text(L.correctAnswer[appLanguage])
                    .font(.kawaii(13, language: appLanguage)).foregroundStyle(Palette.inkSoft)
                Text(item.answer)
                    .font(.kawaiiJP(40, weight: .bold)).japaneseGlyphs().foregroundStyle(Palette.ink)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                if let explanation = item.explanation, !explanation.isEmpty {
                    Text(explanation)
                        .font(.kawaii(13, language: appLanguage)).foregroundStyle(Palette.inkSoft)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity).roundedCard()

            Text(L.selfMarkPrompt[appLanguage])
                .font(.kawaii(14, language: appLanguage)).foregroundStyle(Palette.inkSoft)
            HStack(spacing: 12) {
                gradeButton(L.selfMarkWrong[appLanguage], icon: "xmark", color: Palette.pinkDeep) {
                    store.send(.grade(false))
                }
                gradeButton(L.selfMarkRight[appLanguage], icon: "checkmark", color: Palette.mintDeep) {
                    store.send(.grade(true))
                }
            }
        }
    }

    private func gradeButton(_ title: String, icon: String, color: Color,
                             action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.kawaii(16, weight: .bold, language: appLanguage)).foregroundStyle(.white)
                .frame(maxWidth: .infinity).padding(.vertical, 13)
                .background(color).clipShape(Capsule())
        }
        .buttonStyle(.bouncy)
    }

    // MARK: Results

    @ViewBuilder
    private var resultCard: some View {
        VStack(spacing: 16) {
            if store.isWrongNote {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 48)).foregroundStyle(Palette.mint)
                Text(L.wrongNoteCleared[appLanguage])
                    .font(.kawaii(18, weight: .bold)).foregroundStyle(Palette.ink)
                    .multilineTextAlignment(.center)
            } else if store.isMockExam {
                if let limit = store.timeLimit, store.elapsedSeconds >= limit {
                    Label(L.timeUp[appLanguage], systemImage: "timer")
                        .font(.kawaii(13, weight: .bold, language: appLanguage))
                        .foregroundStyle(Palette.pinkDeep)
                        .multilineTextAlignment(.center)
                }
                mockResult
            } else {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 48)).foregroundStyle(Palette.mint)
                Text(L.examPracticeDone[appLanguage])
                    .font(.kawaii(18, weight: .bold)).foregroundStyle(Palette.ink)
                statRow(L.examFirstTry[appLanguage],
                        "\(Int((store.scoreRatio * 100).rounded()))%  (\(store.firstTryCorrect)/\(store.total))")
                statRow(L.examElapsed[appLanguage], L.clock(store.elapsedSeconds))
            }
            if !store.isWrongNote, store.firstTryCorrect < store.total {
                Text(L.examMissedCount[appLanguage])
                    .font(.kawaii(13, language: appLanguage)).foregroundStyle(Palette.inkSoft)
                    .multilineTextAlignment(.center)
            }
            HStack(spacing: 12) {
                Button { store.send(.restart) } label: {
                    Text(L.quizAgain[appLanguage])
                        .font(.kawaii(16, weight: .bold)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity).padding(.vertical, 13)
                        .background(Palette.ink).clipShape(Capsule())
                }
                .buttonStyle(.bouncy)
                Button { store.send(.exitToHub) } label: {
                    Text(L.backToHub[appLanguage])
                        .font(.kawaii(16, weight: .bold)).foregroundStyle(Palette.ink)
                        .frame(maxWidth: .infinity).padding(.vertical, 13)
                        .background(Palette.card).clipShape(Capsule())
                        .overlay(Capsule().stroke(Palette.ink.opacity(0.10), lineWidth: 1))
                }
                .buttonStyle(.bouncy)
            }
        }
        .frame(maxWidth: .infinity).padding(.vertical, 28).padding(.horizontal, 4)
        .roundedCard().padding(16)
    }

    private var mockResult: some View {
        let percent = Int((store.scoreRatio * 100).rounded())
        let passPercent = Int((store.passRatio * 100).rounded())
        return Group {
            if store.isRealExam { realResult } else { shortMockResult(percent, passPercent) }
        }
    }

    /// A real-format paper's result: points out of the paper's total against
    /// its pass mark, per 大問, and every miss to look back over.
    private var realResult: some View {
        let ratio = store.maxPoints > 0 ? Double(store.earnedPoints) / Double(store.maxPoints) : 0
        let exam = store.paper?.exam ?? .kanken
        let short = store.passPoints - store.earnedPoints
        let passedText = exam.hasOfficialPassLine ? L.realExamPassed[appLanguage] : L.jlptTargetReached[appLanguage]
        let shortText = exam.hasOfficialPassLine ? L.belowPassPoints(short, appLanguage)
                                                 : L.belowTargetPoints(short, appLanguage)
        return VStack(spacing: 14) {
            Text(L.realExamDone[appLanguage])
                .font(.kawaii(16, weight: .bold, language: appLanguage)).foregroundStyle(Palette.inkSoft)
            ZStack {
                Circle().stroke(Palette.ink.opacity(0.08), lineWidth: 12)
                Circle()
                    .trim(from: 0, to: ratio)
                    .stroke(store.passed ? Palette.mint : Palette.coral,
                            style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 2) {
                    Text("\(store.earnedPoints)")
                        .font(.kawaii(38, weight: .bold)).monospacedDigit().foregroundStyle(Palette.ink)
                    Text("/ \(store.maxPoints)\(L.points[appLanguage])")
                        .font(.kawaii(13, weight: .bold, language: appLanguage)).monospacedDigit()
                        .foregroundStyle(Palette.inkSoft)
                }
            }
            .frame(width: 150, height: 150)
            .accessibilityElement(children: .combine)

            Text(store.passed ? passedText : shortText)
                .font(.kawaii(17, weight: .bold, language: appLanguage))
                .foregroundStyle(store.passed ? Palette.mintDeep : Palette.coralDeep)
                .multilineTextAlignment(.center)

            VStack(spacing: 6) {
                statRow(passLabel(exam),
                        "\(store.passPoints) / \(store.maxPoints)\(L.points[appLanguage])")
                statRow(L.examFirstTry[appLanguage], "\(store.firstTryCorrect) / \(store.total)")
                statRow(L.examElapsed[appLanguage], L.clock(store.elapsedSeconds))
            }

            VStack(alignment: .leading, spacing: 10) {
                Text(L.examBySection[appLanguage])
                    .font(.kawaii(14, weight: .bold, language: appLanguage)).foregroundStyle(Palette.ink)
                ForEach(store.sectionTallies) { tally in
                    sectionBar(tally)
                }
            }
            .padding(14)
            .background(Palette.background)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

            if !store.missedItems.isEmpty { missedReview }
        }
    }

    /// The paper is marked only at the end, so this is where the learner
    /// sees what they got wrong: their answer, the right one, and why.
    private var missedReview: some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(store.missedItems) { item in
                    VStack(alignment: .leading, spacing: 4) {
                        if let index = item.partIndex {
                            Text(store.sectionTitles["p\(index)"] ?? "")
                                .font(.kawaiiJP(11, weight: .bold)).foregroundStyle(Palette.coralDeep)
                        }
                        Text(item.prompt.components(separatedBy: "\n")[0])
                            .font(.kawaiiJP(15, weight: .bold)).japaneseGlyphs().foregroundStyle(Palette.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        if let chosen = store.chosenAnswers[item.id],
                           chosen != ExamKana.selfMarkedWrong {
                            Text("\(L.yourAnswer[appLanguage]): \(chosen)")
                                .font(.kawaiiJP(13)).japaneseGlyphs().foregroundStyle(Palette.pinkDeep)
                        }
                        Text("\(L.correctAnswer[appLanguage]): \(item.answer)")
                            .font(.kawaiiJP(13, weight: .bold)).japaneseGlyphs().foregroundStyle(Palette.mintDeep)
                        if let explanation = item.explanation, !explanation.isEmpty {
                            Text(explanation)
                                .font(.kawaii(12, language: appLanguage)).foregroundStyle(Palette.inkSoft)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                    .background(Palette.card)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
            .padding(.top, 8)
        } label: {
            Text(L.reviewMissed(store.missedItems.count, appLanguage))
                .font(.kawaii(14, weight: .bold, language: appLanguage)).foregroundStyle(Palette.ink)
        }
        .tint(Palette.ink)
        .padding(14)
        .background(Palette.background)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func shortMockResult(_ percent: Int, _ passPercent: Int) -> some View {
        VStack(spacing: 14) {
            Text(L.examMockDone[appLanguage])
                .font(.kawaii(16, weight: .bold, language: appLanguage)).foregroundStyle(Palette.inkSoft)
            ZStack {
                Circle().stroke(Palette.ink.opacity(0.08), lineWidth: 12)
                Circle()
                    .trim(from: 0, to: store.scoreRatio)
                    .stroke(store.passed ? Palette.mint : Palette.coral,
                            style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 2) {
                    Text("\(percent)%")
                        .font(.kawaii(34, weight: .bold)).monospacedDigit().foregroundStyle(Palette.ink)
                    Text("\(store.firstTryCorrect) / \(store.total)")
                        .font(.kawaii(13, weight: .bold)).monospacedDigit().foregroundStyle(Palette.inkSoft)
                }
            }
            .frame(width: 150, height: 150)
            .accessibilityElement(children: .combine)

            Text(store.passed ? L.examPassed[appLanguage]
                              : L.belowPassLine(max(0, passPercent - percent), appLanguage))
                .font(.kawaii(17, weight: .bold, language: appLanguage))
                .foregroundStyle(store.passed ? Palette.mintDeep : Palette.coralDeep)
                .multilineTextAlignment(.center)

            VStack(spacing: 6) {
                statRow(ExamType.current.hasOfficialPassLine ? L.examPassLine[appLanguage]
                                                             : L.examGuideLine[appLanguage],
                        "\(passPercent)%")
                statRow(L.examElapsed[appLanguage], L.clock(store.elapsedSeconds))
            }

            VStack(alignment: .leading, spacing: 10) {
                Text(L.examBySection[appLanguage])
                    .font(.kawaii(14, weight: .bold, language: appLanguage)).foregroundStyle(Palette.ink)
                ForEach(store.sectionTallies) { tally in
                    sectionBar(tally)
                }
            }
            .padding(14)
            .background(Palette.background)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    private func sectionBar(_ tally: KankenExamFeature.SectionTally) -> some View {
        let ratio = tally.total > 0 ? Double(tally.correct) / Double(tally.total) : 0
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(tally.title)
                    .font(.kawaiiJP(14, weight: .bold)).japaneseGlyphs().foregroundStyle(Palette.ink)
                    .lineLimit(1).minimumScaleFactor(0.7)
                Spacer()
                if let earned = tally.earnedPoints, let worth = tally.maxPoints {
                    Text("\(earned)/\(worth)\(L.points[appLanguage])")
                        .font(.kawaii(13, weight: .bold, language: appLanguage)).monospacedDigit()
                        .foregroundStyle(Palette.inkSoft)
                } else {
                    Text("\(tally.correct)/\(tally.total)")
                        .font(.kawaii(13, weight: .bold)).monospacedDigit().foregroundStyle(Palette.inkSoft)
                }
            }
            ProgressView(value: ratio)
                .tint(ratio >= store.passRatio ? Palette.mint : Palette.coral)
        }
        .accessibilityElement(children: .combine)
    }

    private func statRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .font(.kawaii(14, language: appLanguage)).foregroundStyle(Palette.inkSoft)
            Spacer()
            Text(value)
                .font(.kawaii(15, weight: .bold)).monospacedDigit().foregroundStyle(Palette.ink)
        }
        .frame(maxWidth: 320)
    }

    private var emptyCard: some View {
        VStack(spacing: 14) {
            Image(systemName: store.isWrongNote ? "checkmark.seal.fill" : "tray")
                .font(.system(size: 44)).foregroundStyle(store.isWrongNote ? Palette.mint : Palette.inkSoft)
            Text(store.isWrongNote ? L.wrongNoteEmpty[appLanguage] : L.kankenSectionEmpty[appLanguage])
                .font(.kawaii(16, language: appLanguage)).foregroundStyle(Palette.inkSoft)
                .multilineTextAlignment(.center)
            Button { store.send(.exitToHub) } label: {
                Text(L.backToHub[appLanguage])
                    .font(.kawaii(15, weight: .bold)).foregroundStyle(Palette.ink)
                    .padding(.horizontal, 22).padding(.vertical, 12)
                    .background(Palette.card).clipShape(Capsule())
                    .overlay(Capsule().stroke(Palette.ink.opacity(0.10), lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 40)
        .roundedCard().padding(16)
    }

}

/// Small wrapping chips — the weak-spot sections.
private struct FlowChips: View {
    let items: [String]
    var body: some View {
        FlowLayout(spacing: 6) {
            ForEach(items, id: \.self) { item in
                Text(item)
                    .font(.kawaiiJP(13, weight: .bold)).japaneseGlyphs()
                    .foregroundStyle(Palette.ink)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(Palette.surface)
                    .overlay(Capsule().stroke(Palette.line, lineWidth: 1))
                    .clipShape(Capsule())
            }
        }
    }
}

/// A minimal left-to-right wrapping layout.
private struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, maxX: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                x = 0; y += rowHeight + spacing; rowHeight = 0
            }
            x += size.width + spacing
            maxX = max(maxX, x - spacing)
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: min(maxX, width), height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX; y += rowHeight + spacing; rowHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
