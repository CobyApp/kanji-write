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
}

/// Two colour tiles: the cards and the quiz.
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
                case .quiz: WatchQuizView(pool: snapshot.questions, language: language)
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

    private func tile(_ glyph: String, _ title: String, _ pop: Pop, _ route: WatchRoute) -> some View {
        NavigationLink(value: route) {
            Text(title)
                .font(.system(.headline, design: .rounded).weight(.bold)).foregroundStyle(watchInk)
                .multilineTextAlignment(.leading)
                .padding(12)
                .frame(maxWidth: .infinity, minHeight: 70, alignment: .topLeading)
                .background(alignment: .bottomTrailing) {
                    Text(glyph).font(.system(size: 56, weight: .heavy, design: .rounded)).japanese()
                        .foregroundStyle(.white).fixedSize().offset(x: 4, y: 12)
                        .accessibilityHidden(true)
                }
                .background(pop.color)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

/// One kanji to a page, turned with the Digital Crown. A tap swaps the meaning for
/// a word that uses the kanji.
struct WatchCardsView: View {
    let snapshot: StudySnapshot
    @State private var page: Int
    @State private var showsWord = false

    init(snapshot: StudySnapshot, start: Int) {
        self.snapshot = snapshot
        _page = State(initialValue: start)
    }

    var body: some View {
        TabView(selection: $page) {
            ForEach(Array(snapshot.cards.enumerated()), id: \.offset) { index, card in
                WatchCard(card: card, showsWord: showsWord && index == page)
                    .contentShape(Rectangle())
                    .onTapGesture { if card.word != nil { withAnimation(.snappy) { showsWord.toggle() } } }
                    .accessibilityAddTraits(card.word == nil ? [] : .isButton)
                    .containerBackground(Pop.cycle(index).color, for: .tabView)
                    .tag(index)
            }
        }
        .tabViewStyle(.verticalPage)
        .onChange(of: page) { showsWord = false }
    }
}

struct WatchCard: View {
    let card: StudyCard
    let showsWord: Bool

    var body: some View {
        VStack(spacing: 2) {
            if showsWord, let word = card.word {
                Text(card.wordReading ?? "").font(.system(.body, design: .rounded).weight(.semibold))
                    .foregroundStyle(watchInk.opacity(0.75)).japanese()
                Text(word).font(.system(size: 48, weight: .heavy, design: .rounded)).japanese()
                    .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.5)
                Text(card.wordMeaning ?? "").font(.system(.headline, design: .rounded))
                    .foregroundStyle(watchInk).lineLimit(3).minimumScaleFactor(0.7)
            } else {
                Text(card.glyph).font(.system(size: 88, weight: .heavy, design: .rounded)).japanese()
                    .foregroundStyle(.white).minimumScaleFactor(0.6)
                Text(card.meaning).font(.system(.title3, design: .rounded).weight(.bold))
                    .foregroundStyle(watchInk).lineLimit(2).minimumScaleFactor(0.6)
                Text(card.readings).font(.system(.footnote, design: .rounded).weight(.semibold)).japanese()
                    .foregroundStyle(watchInk.opacity(0.75)).lineLimit(1).minimumScaleFactor(0.6)
            }
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
    }
}
