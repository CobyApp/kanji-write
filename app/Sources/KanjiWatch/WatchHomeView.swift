import SharedModels
import SwiftUI

extension Pop {
    var color: Color {
        Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

/// The dark text of the colour cards.
let watchInk = Color(red: 0x1F / 255, green: 0x20 / 255, blue: 0x24 / 255)

extension View {
    /// Han characters in their Japanese shapes, whatever the Watch's language.
    func japanese() -> some View { typesettingLanguage(Locale.Language(identifier: "ja")) }
}

enum WatchRoute: Hashable {
    case cards(start: Int)
    case quiz
    case pictures
}

/// Colour tiles: the cards and the two quizzes.
struct WatchHomeView: View {
    let snapshot: StudySnapshot
    let isSynced: Bool
    @State private var path: [WatchRoute] = []

    private var language: AppLanguage { snapshot.appLanguage }
    private var now: Int { snapshot.cardIndex(at: Date()) }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: 8) {
                    tile(snapshot.cards.isEmpty ? "字" : snapshot.cards[now].glyph,
                         L.watchCards[language], .pink, .cards(start: now))
                    if !snapshot.questions.isEmpty {
                        tile("読", L.watchQuiz[language], .yellow, .quiz)
                    }
                    tile("絵", L.watchPictureQuiz[language], .blue, .pictures, picture: "犬")
                    if !isSynced {
                        Text(L.watchSync[language])
                            .font(.system(.footnote, design: .rounded)).foregroundStyle(.secondary)
                            .multilineTextAlignment(.center).padding(.top, 4)
                    }
                }
            }
            .navigationTitle(snapshot.title)
            .navigationDestination(for: WatchRoute.self) { route in
                switch route {
                case let .cards(start): WatchCardsView(snapshot: snapshot, start: start)
                case .quiz: WatchQuizView(language: language) { rng in QuizRound(from: snapshot.questions, using: &rng) }
                case .pictures:
                    WatchQuizView(language: language, showsPicture: true) { rng in
                        QuizRound(from: PictureBook.shared.questions(QuizRound.length, language, studying: snapshot.cards.map(\.glyph),
                                                                  using: &rng), using: &rng)
                    }
                }
            }
        }
        // From the complication: straight to the kanji it showed.
        .onOpenURL { url in
            guard let glyph = StudyCard.glyph(in: url),
                  let index = snapshot.cards.firstIndex(where: { $0.glyph == glyph }) else { return }
            path = [.cards(start: index)]
        }
    }

    private func tile(_ glyph: String, _ title: String, _ pop: Pop, _ route: WatchRoute,
                      picture: String? = nil) -> some View {
        NavigationLink(value: route) {
            Text(title)
                .font(.system(.headline, design: .rounded).weight(.bold)).foregroundStyle(watchInk)
                .multilineTextAlignment(.leading)
                .padding(12)
                .frame(maxWidth: .infinity, minHeight: 70, alignment: .topLeading)
                .background(alignment: .bottomTrailing) {
                    Group {
                        if let picture { PictureView(picture, size: 58).offset(x: -6, y: 8) } else {
                            Text(glyph).font(.system(size: 56, weight: .heavy, design: .rounded)).japanese()
                                .foregroundStyle(.white).fixedSize().offset(x: 4, y: 12)
                        }
                    }
                    .accessibilityHidden(true)
                }
                .background(pop.color)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

/// One kanji to a page, turned with the Digital Crown. A drawn kanji starts as its
/// picture and writes itself; taps go on to the story behind it and a word.
struct WatchCardsView: View {
    let snapshot: StudySnapshot
    @State private var page: Int
    @State private var turn = 0

    init(snapshot: StudySnapshot, start: Int) {
        self.snapshot = snapshot
        _page = State(initialValue: start)
    }

    var body: some View {
        TabView(selection: $page) {
            ForEach(Array(snapshot.cards.enumerated()), id: \.offset) { index, card in
                let sides = WatchCard.sides(of: card)
                WatchCard(card: card, side: index == page ? sides[turn % sides.count] : .kanji,
                          isCurrent: index == page, language: snapshot.appLanguage)
                    .contentShape(Rectangle())
                    .onTapGesture { if sides.count > 1 { withAnimation(.snappy) { turn += 1 } } }
                    .accessibilityAddTraits(sides.count > 1 ? .isButton : [])
                    .containerBackground(Pop.cycle(index).color, for: .tabView)
                    .tag(index)
            }
        }
        .tabViewStyle(.verticalPage)
        .onChange(of: page) { turn = 0 }
    }
}

struct WatchCard: View {
    enum Side { case kanji, memory, word }

    let card: StudyCard
    let side: Side
    let isCurrent: Bool
    let language: AppLanguage
    @State private var writes = false

    private var picture: KanjiPicture? { PictureBook.shared.pictures[card.glyph] }

    static func sides(of card: StudyCard) -> [Side] {
        let book = PictureBook.shared
        var sides: [Side] = [.kanji]
        if book.pictures.has(card.glyph) || !book.parts(of: card.glyph).isEmpty { sides.append(.memory) }
        if card.word != nil { sides.append(.word) }
        return sides
    }

    var body: some View {
        VStack(spacing: 3) {
            switch side {
            case .kanji: front
            case .memory: memory
            case .word: word
            }
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
        // The drawing alone for a moment, then the kanji over it.
        .task(id: isCurrent) {
            writes = false
            guard isCurrent else { return }
            try? await Task.sleep(for: .seconds(0.9))
            if !Task.isCancelled { writes = true }
        }
    }

    @ViewBuilder private var front: some View {
        if picture != nil {
            PictureView(card.glyph, showsKanji: writes).accessibilityLabel(card.glyph)
        } else {
            Text(card.glyph).font(.system(size: 88, weight: .heavy, design: .rounded)).japanese()
                .foregroundStyle(.white).minimumScaleFactor(0.6)
        }
        Text(card.meaning).font(.system(.title3, design: .rounded).weight(.bold))
            .foregroundStyle(watchInk).lineLimit(picture == nil ? 2 : 1).minimumScaleFactor(0.6)
        Text(card.readings).font(.system(.footnote, design: .rounded).weight(.semibold)).japanese()
            .foregroundStyle(watchInk.opacity(0.75)).lineLimit(1).minimumScaleFactor(0.6)
    }

    @ViewBuilder private var memory: some View {
        if let picture {
            PictureView(card.glyph, showsKanji: true).accessibilityHidden(true)
            Text(picture.story(language)).font(.system(.headline, design: .rounded))
                .foregroundStyle(watchInk).lineLimit(3).minimumScaleFactor(0.7)
        } else {
            let parts = PictureBook.shared.parts(of: card.glyph)
            HStack(spacing: 4) {
                ForEach(Array(parts.enumerated()), id: \.offset) { index, part in
                    if index > 0 { Image(systemName: "plus").font(.system(size: 12, weight: .black)).foregroundStyle(watchInk) }
                    PictureView(part, showsKanji: true)
                }
            }
            .frame(maxHeight: 76)
            .accessibilityElement(children: .ignore).accessibilityLabel(parts.joined(separator: " + "))
            Text(card.glyph).font(.system(size: 52, weight: .heavy, design: .rounded)).japanese().foregroundStyle(.white)
        }
    }

    @ViewBuilder private var word: some View {
        Text(card.wordReading ?? "").font(.system(.body, design: .rounded).weight(.semibold))
            .foregroundStyle(watchInk.opacity(0.75)).japanese()
        Text(card.word ?? "").font(.system(size: 48, weight: .heavy, design: .rounded)).japanese()
            .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.5)
        Text(card.wordMeaning ?? "").font(.system(.headline, design: .rounded))
            .foregroundStyle(watchInk).lineLimit(3).minimumScaleFactor(0.7)
    }
}
