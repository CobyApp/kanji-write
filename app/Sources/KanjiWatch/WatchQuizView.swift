import SharedModels
import SwiftUI
import WatchKit

/// Ten questions, four answers each (a word's reading, or the kanji of a picture), with a tap on the wrist for right and wrong.
struct WatchQuizView: View {
    let language: AppLanguage
    let showsPicture: Bool
    private let deal: (inout SystemRandomNumberGenerator) -> QuizRound
    @State private var round: QuizRound

    init(language: AppLanguage, showsPicture: Bool = false,
         deal: @escaping (inout SystemRandomNumberGenerator) -> QuizRound) {
        self.language = language
        self.showsPicture = showsPicture
        self.deal = deal
        var rng = SystemRandomNumberGenerator()
        _round = State(initialValue: deal(&rng))
    }

    var body: some View {
        Group {
            if let question = round.current {
                WatchQuestion(question: question, showsPicture: showsPicture, chosen: round.chosen, choose: choose)
                    .navigationTitle("\(round.index + 1)/\(round.questions.count)")
            } else {
                WatchQuizResult(round: round, language: language) {
                    var rng = SystemRandomNumberGenerator()
                    round = deal(&rng)
                }
            }
        }
        // Waits here rather than in a detached task, so leaving the quiz ends it.
        .task(id: round.chosen) {
            guard let chosen = round.chosen else { return }
            let isRight = chosen == round.current?.answer
            try? await Task.sleep(for: .milliseconds(isRight ? 450 : 1500))
            guard !Task.isCancelled else { return }
            round.advance()
            if round.isFinished { WKInterfaceDevice.current().play(.notification) }
        }
    }

    private func choose(_ option: String) {
        guard let isRight = round.choose(option) else { return }
        WKInterfaceDevice.current().play(isRight ? .success : .failure)
    }
}

struct WatchQuestion: View {
    let question: StudyQuestion
    let showsPicture: Bool
    let chosen: String?
    let choose: (String) -> Void

    var body: some View {
        VStack(spacing: 5) {
            VStack(spacing: 0) {
                if showsPicture {
                    // The kanji writes itself over the picture once it is answered.
                    PictureView(question.word, showsKanji: chosen != nil).id(question.word)
                } else {
                    Text(question.word)
                        .font(.system(size: 34, weight: .heavy, design: .rounded)).japanese()
                        .lineLimit(1).minimumScaleFactor(0.5)
                }
                // The meaning only once it is answered: it can give the reading away.
                if chosen != nil, !showsPicture {
                    Text(question.meaning)
                        .font(.system(.caption2, design: .rounded)).foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxHeight: .infinity)
            Grid(horizontalSpacing: 5, verticalSpacing: 5) {
                ForEach([0, 2], id: \.self) { row in
                    GridRow {
                        ForEach(Array(question.options.dropFirst(row).prefix(2)), id: \.self, content: option)
                    }
                }
            }
        }
    }

    private func option(_ text: String) -> some View {
        Button { choose(text) } label: {
            Text(text)
                .font(.system(size: showsPicture ? 22 : 16, weight: .bold, design: .rounded)).japanese()
                .lineLimit(1).minimumScaleFactor(0.5)
                .foregroundStyle(watchInk)
                .padding(.horizontal, 4)
                .frame(maxWidth: .infinity, minHeight: showsPicture ? 34 : 40)
                .background(color(text), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(alignment: .topTrailing) {
                    // Not by colour alone.
                    if let mark = mark(text) {
                        Image(systemName: mark).font(.system(size: 11, weight: .black))
                            .foregroundStyle(watchInk).padding(5)
                    }
                }
        }
        .buttonStyle(.plain)
    }

    private func mark(_ text: String) -> String? {
        guard let chosen else { return nil }
        if text == question.answer { return "checkmark" }
        return text == chosen ? "xmark" : nil
    }

    private func color(_ text: String) -> Color {
        guard let chosen else { return Pop.yellow.color }
        if text == question.answer { return Pop.mint.color }
        return text == chosen ? Pop.pink.color : Pop.yellow.color.opacity(0.45)
    }
}

struct WatchQuizResult: View {
    let round: QuizRound
    let language: AppLanguage
    let again: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                Text("\(round.score)/\(round.questions.count)")
                    .font(.system(size: 46, weight: .heavy, design: .rounded)).monospacedDigit()
                    .foregroundStyle(Pop.yellow.color)
                Button(action: again) {
                    Text(L.speedAgain[language])
                        .font(.system(.headline, design: .rounded).weight(.bold)).foregroundStyle(watchInk)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Pop.yellow.color, in: Capsule())
                }
                .buttonStyle(.plain)
                if !round.missed.isEmpty {
                    Text(L.speedMissed[language])
                        .font(.system(.footnote, design: .rounded).weight(.bold)).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 6)
                    ForEach(Array(round.missed.enumerated()), id: \.offset) { _, question in
                        VStack(alignment: .leading, spacing: 0) {
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text(question.word).font(.system(.headline, design: .rounded))
                                if question.answer != question.word {
                                    Text(question.answer).font(.system(.footnote, design: .rounded))
                                        .foregroundStyle(Pop.mint.color)
                                }
                            }
                            .japanese().lineLimit(1).minimumScaleFactor(0.6)
                            Text(question.meaning).font(.system(.caption2, design: .rounded))
                                .foregroundStyle(.secondary).lineLimit(2)
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }
}
