import ComposableArchitecture
import DesignSystem
import SharedModels
import SwiftUI

/// 60초 스피드 퀴즈: one word at a time, four readings, a running clock.
public struct SpeedQuizView: View {
    public let store: StoreOf<SpeedQuizFeature>
    @AppStorage("appLanguage") private var appLanguage: AppLanguage = .en
    @AppStorage("speedQuizBest") private var best = 0
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(store: StoreOf<SpeedQuizFeature>) { self.store = store }

    public var body: some View {
        ZStack {
            Pop.yellow.color.ignoresSafeArea()
            ScrollView {
                content
                    .padding(.horizontal, 20).padding(.vertical, 12)
                    .readableWidth(sizeClass)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            if store.isNewBest { ConfettiView().ignoresSafeArea() }
        }
        .task { store.send(.onAppear) }
        .onChange(of: store.phase) { _, phase in
            if phase == .finished { best = max(best, store.score) }
        }
        .sensoryFeedback(trigger: store.chosen) { _, new in
            guard let new else { return nil }
            return new == store.current?.word.reading ? .success : .error
        }
    }

    @ViewBuilder private var content: some View {
        switch store.phase {
        case .loading:
            ProgressView().controlSize(.large).tint(Palette.ink).padding(.top, 160)
        case .unavailable:
            Text(L.speedUnavailable[appLanguage])
                .font(.kawaii(17, weight: .bold, language: appLanguage)).foregroundStyle(Palette.ink)
                .multilineTextAlignment(.center).padding(.top, 160)
        case .ready: ready
        case .playing: playing
        case .finished: finished
        }
    }

    // MARK: Before

    private var ready: some View {
        VStack(spacing: 20) {
            PopGlyph("速", size: 200)
            Text(L.speedQuiz[appLanguage])
                .font(.kawaii(28, weight: .bold, language: appLanguage)).foregroundStyle(Palette.ink)
                .multilineTextAlignment(.center)
            Text(L.speedRules[appLanguage])
                .font(.kawaii(16, weight: .bold, language: appLanguage)).foregroundStyle(Palette.ink.opacity(0.75))
                .multilineTextAlignment(.center).lineSpacing(4)
            if best > 0 {
                Text(L.speedBest(best, appLanguage))
                    .font(.kawaii(17, weight: .bold, language: appLanguage)).foregroundStyle(Palette.ink)
                    .padding(.horizontal, 16).padding(.vertical, 8)
                    .background(.white, in: Capsule())
            }
            bigButton(L.speedStart[appLanguage]).padding(.top, 8)
        }
        .padding(.top, 24)
    }

    // MARK: During

    private var playing: some View {
        VStack(spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(store.remaining)")
                    .font(.kawaii(40, weight: .bold, language: .en)).monospacedDigit()
                    .foregroundStyle(store.remaining <= 10 ? Palette.pinkDeep : Palette.ink)
                    .contentTransition(.numericText(countsDown: true))
                Spacer()
                if store.combo >= 2 {
                    Text(L.speedCombo(store.combo, appLanguage))
                        .font(.kawaii(17, weight: .bold, language: appLanguage)).foregroundStyle(.white)
                        .padding(.horizontal, 14).padding(.vertical, 6)
                        .background(Palette.ink, in: Capsule())
                        .transition(.scale.combined(with: .opacity))
                }
                Spacer()
                Text(L.speedPoints(store.score, appLanguage))
                    .font(.kawaii(24, weight: .bold, language: appLanguage)).monospacedDigit()
                    .foregroundStyle(Palette.ink)
                    .contentTransition(.numericText())
            }
            .animation(reduceMotion ? nil : .snappy, value: store.combo)
            .animation(reduceMotion ? nil : .snappy, value: store.remaining)
            .frame(minHeight: 48)

            GeometryReader { geo in
                Capsule().fill(.white.opacity(0.6))
                    .overlay(alignment: .leading) {
                        Capsule().fill(Palette.ink)
                            .frame(width: geo.size.width * CGFloat(store.remaining)
                                   / CGFloat(SpeedQuizFeature.duration))
                            .animation(reduceMotion ? nil : .linear(duration: 0.9), value: store.remaining)
                    }
            }
            .frame(height: 10)
            .accessibilityHidden(true)

            if let question = store.current {
                VStack(spacing: 10) {
                    Text(question.word.surface)
                        .font(.kawaiiJP(68)).japaneseGlyphs().foregroundStyle(Palette.ink)
                        .lineLimit(1).minimumScaleFactor(0.4)
                    // The meaning turns a guess into something learned.
                    Text(question.word.meaning(appLanguage) ?? " ")
                        .font(.kawaii(15, weight: .bold, language: appLanguage))
                        .foregroundStyle(Palette.inkSoft)
                        .lineLimit(2).multilineTextAlignment(.center)
                }
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity, minHeight: 250)
                .background(.white, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                .id(store.index)
                .transition(reduceMotion ? .opacity : .asymmetric(
                    insertion: .scale(scale: 0.92).combined(with: .opacity), removal: .identity))

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
                    ForEach(Array(question.options.enumerated()), id: \.element) { index, reading in
                        option(option: reading, answer: question.word.reading).answerKey(index)
                    }
                }
            }
        }
        .animation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.75), value: store.index)
    }

    private func option(option: String, answer: String) -> some View {
        let answered = store.chosen != nil
        let isAnswer = answered && option == answer
        let isMiss = answered && option == store.chosen && option != answer
        return Button { store.send(.choose(option)) } label: {
            Text(option)
                .font(.kawaii(22, weight: .bold, language: .ja)).japaneseGlyphs()
                .foregroundStyle(isAnswer || isMiss ? .white : Palette.ink)
                .lineLimit(1).minimumScaleFactor(0.5)
                .padding(.horizontal, 10)
                .frame(maxWidth: .infinity, minHeight: 92)
                .background(isAnswer ? Palette.mintDeep : isMiss ? Palette.pinkDeep : .white)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.bouncy)
        .disabled(answered)
        .accessibilityValue(isAnswer ? L.quizCorrect[appLanguage] : isMiss ? L.quizWrong[appLanguage] : "")
    }

    // MARK: After

    private var finished: some View {
        VStack(spacing: 18) {
            Text(store.isNewBest ? L.speedNewBest[appLanguage] : L.speedTimeUp[appLanguage])
                .font(.kawaii(26, weight: .bold, language: appLanguage)).foregroundStyle(Palette.ink)
            Text("\(store.score)")
                .font(.kawaii(104, weight: .bold, language: .en)).monospacedDigit()
                .foregroundStyle(Palette.ink)
                .accessibilityLabel(L.speedPoints(store.score, appLanguage))
            Text(L.speedSummary(correct: store.correct, bestCombo: store.bestCombo, appLanguage))
                .font(.kawaii(17, weight: .bold, language: appLanguage)).foregroundStyle(Palette.ink.opacity(0.75))
            if !store.isNewBest, best > 0 {
                Text(L.speedBest(best, appLanguage))
                    .font(.kawaii(15, weight: .bold, language: appLanguage)).foregroundStyle(Palette.ink.opacity(0.75))
            }
            bigButton(L.speedAgain[appLanguage])
            if !store.missed.isEmpty { missedWords }
        }
        .padding(.top, 20)
    }

    private var missedWords: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L.speedMissed[appLanguage])
                .font(.kawaii(18, weight: .bold, language: appLanguage)).foregroundStyle(Palette.ink)
            ForEach(store.missed) { word in
                Button { store.send(.wordTapped(word)) } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            RubyWord(word.surface, reading: word.reading, size: 22)
                            if let meaning = word.meaning(appLanguage) {
                                Text(meaning).font(.kawaii(14, language: appLanguage))
                                    .foregroundStyle(Palette.inkSoft).multilineTextAlignment(.leading)
                            }
                        }
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .semibold)).foregroundStyle(Palette.inkSoft)
                    }
                    .padding(16)
                    .background(.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                }
                .buttonStyle(.bouncy)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 8)
    }

    private func bigButton(_ title: String) -> some View {
        Button { store.send(.start(best: best)) } label: {
            Text(title)
                .font(.kawaii(20, weight: .bold, language: appLanguage)).foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 60)
                .background(Palette.ink, in: Capsule())
        }
        .buttonStyle(.bouncy)
        .continueKey()
    }
}
