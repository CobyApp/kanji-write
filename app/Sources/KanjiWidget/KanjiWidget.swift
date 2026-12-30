import AppIntents
import DesignSystem
import SharedModels
import SwiftUI
import WidgetKit

@main
struct KanjiWidgetBundle: WidgetBundle {
    var body: some Widget {
        KanjiWidget()
    }
}

/// The kanji coming up in the plan, a new one every hour, as the colour cards of
/// Home. Tapping one opens it in the app; the arrow turns to the next.
struct KanjiWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "KanjiWidget", provider: CardProvider()) { entry in
            CardWidgetView(entry: entry)
        }
        // The widget gallery is drawn by the system before the app runs, so these
        // two cannot come from `L` like the rest of the chrome — they resolve
        // through the target's String Catalog against the device language.
        .configurationDisplayName("漢字")
        .description("1時間ごとに新しい漢字")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge,
                            .accessoryCircular, .accessoryRectangular, .accessoryInline])
        .contentMarginsDisabled()
    }
}

struct NextCardIntent: AppIntent {
    static let title: LocalizedStringResource = "次の漢字"
    static let isDiscoverable = false

    func perform() async throws -> some IntentResult {
        StudySnapshotStore.offset += 1
        return .result()
    }
}

private struct CardWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.showsWidgetContainerBackground) private var showsBackground
    @Environment(\.widgetRenderingMode) private var renderingMode
    let entry: CardEntry

    private var language: AppLanguage { entry.snapshot.appLanguage }
    private var pop: Pop { Pop.cycle(entry.index) }
    /// Dark ink on the card's colour; light where the system takes the colour away
    /// (StandBy at night, the tinted and clear Home Screens).
    private var ink: Color { showsBackground && renderingMode == .fullColor ? Palette.ink : .white }

    var body: some View {
        if let card = entry.card {
            Group {
                switch family {
                case .systemSmall: small(card)
                case .systemMedium: medium(card)
                case .systemLarge: large(card)
                default: AccessoryCardView(card: card)
                }
            }
            .widgetURL(card.url)
            .containerBackground(for: .widget) { pop.color }
        }
    }

    private func small(_ card: StudyCard) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(alignment: .top) {
                face(card, size: 82)
                Spacer(minLength: 0)
                nextButton
            }
            Spacer(minLength: 0)
            meaning(card, size: 17)
            readings(card, size: 13)
        }
        .padding(14)
    }

    private func medium(_ card: StudyCard) -> some View {
        HStack(spacing: 14) {
            face(card, size: 122)
            VStack(alignment: .leading, spacing: 1) {
                HStack {
                    level
                    Spacer(minLength: 0)
                    nextButton
                }
                Spacer(minLength: 0)
                meaning(card, size: 19)
                readings(card, size: 13)
                // The story keeps its two lines; the Japanese font is the tallest.
                Group { if hasMemory(card) { memory(card) } else { example(card) } }
                    .padding(.top, 3).layoutPriority(1)
            }
        }
        .padding(16)
    }

    private func large(_ card: StudyCard) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                level
                Spacer(minLength: 0)
                nextButton
            }
            HStack(spacing: 16) {
                face(card, size: 144)
                VStack(alignment: .leading, spacing: 3) {
                    meaning(card, size: 24)
                    readings(card, size: 15)
                    memory(card).padding(.top, 4)
                    example(card).padding(.top, 4)
                }
                Spacer(minLength: 0)
            }
            .frame(maxHeight: .infinity)
            HStack(spacing: 8) {
                ForEach(entry.following(4), id: \.index) { item in
                    if let url = item.card.url {
                        Link(destination: url) { tile(item.card, Pop.cycle(item.index)) }
                    }
                }
            }
        }
        .padding(18)
    }

    private func tile(_ card: StudyCard, _ pop: Pop) -> some View {
        VStack(spacing: 4) {
            if hasPicture(card) { PictureView(card.glyph, size: 46, showsKanji: true) } else { PopGlyph(card.glyph, size: 44) }
            // A tile this small has room for the first sense only.
            Text(card.meaning.split(separator: "・").first.map(String.init) ?? card.meaning)
                .font(.kawaii(12, weight: .bold, language: language)).foregroundStyle(ink)
                .lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 5)
        .frame(maxWidth: .infinity, minHeight: 84)
        .background(renderingMode == .fullColor ? pop.color : .white.opacity(0.15),
                    in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(.white.opacity(0.9), lineWidth: 2)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(card.glyph), \(card.meaning)")
    }

    // MARK: Pictures

    /// The system flattens colours in the tinted and clear styles, where a drawing
    /// would be a white blob: those keep the plain kanji.
    private var drawsPictures: Bool { renderingMode == .fullColor }
    private func hasPicture(_ card: StudyCard) -> Bool {
        drawsPictures && PictureBook.shared.pictures.has(card.glyph)
    }
    private func hasMemory(_ card: StudyCard) -> Bool {
        hasPicture(card) || (drawsPictures && !PictureBook.shared.parts(of: card.glyph).isEmpty)
    }

    /// The picture with the kanji written over it, or the kanji alone.
    @ViewBuilder private func face(_ card: StudyCard, size: CGFloat) -> some View {
        if hasPicture(card) {
            PictureView(card.glyph, size: size, showsKanji: true)
                .overlay {
                    RoundedRectangle(cornerRadius: size * 0.2, style: .continuous).strokeBorder(.white, lineWidth: 3)
                }
        } else {
            PopGlyph(card.glyph, size: size * 0.92).widgetAccentable()
        }
    }

    /// The picture's one-line story, or the pictures the kanji is built from.
    @ViewBuilder private func memory(_ card: StudyCard) -> some View {
        if hasPicture(card), let picture = PictureBook.shared.pictures[card.glyph] {
            Text(picture.story(language))
                .font(.kawaii(14, weight: .bold, language: language)).foregroundStyle(ink)
                .lineLimit(2).minimumScaleFactor(0.75)
                .lineSpacing(language == .ja ? -3 : 0)
        } else if hasMemory(card) {
            let parts = PictureBook.shared.parts(of: card.glyph)
            HStack(spacing: 5) {
                ForEach(Array(parts.enumerated()), id: \.offset) { index, part in
                    if index > 0 { Image(systemName: "plus").font(.system(size: 11, weight: .heavy)).foregroundStyle(ink) }
                    PictureView(part, size: 38, showsKanji: true)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(parts.joined(separator: " + "))
        }
    }

    private var level: some View {
        Text(entry.snapshot.title)
            .font(.kawaii(14, weight: .bold, language: .ja)).japaneseGlyphs()
            .foregroundStyle(ink.opacity(0.75)).lineLimit(1)
    }

    private func meaning(_ card: StudyCard, size: CGFloat) -> some View {
        Text(card.meaning)
            .font(.kawaii(size, weight: .bold, language: language)).foregroundStyle(ink)
            .lineLimit(family == .systemSmall ? 1 : 2).minimumScaleFactor(0.6)
            .accessibilityLabel("\(card.glyph), \(card.meaning)")
    }

    private func readings(_ card: StudyCard, size: CGFloat) -> some View {
        Text(card.readings)
            .font(.kawaii(size, weight: .bold, language: .ja)).japaneseGlyphs()
            .foregroundStyle(ink.opacity(0.75)).lineLimit(1).minimumScaleFactor(0.6)
    }

    /// 火山 かざん volcano
    @ViewBuilder private func example(_ card: StudyCard) -> some View {
        if let word = card.word, let reading = card.wordReading {
            VStack(alignment: .leading, spacing: 1) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(word).font(.kawaii(17, weight: .bold, language: .ja)).foregroundStyle(ink)
                    Text(reading).font(.kawaii(13, language: .ja)).foregroundStyle(ink.opacity(0.75))
                }
                .japaneseGlyphs().lineLimit(1).minimumScaleFactor(0.7)
                Text(card.wordMeaning ?? "")
                    .font(.kawaii(13, language: language)).foregroundStyle(ink.opacity(0.75)).lineLimit(1)
            }
        }
    }

    private var nextButton: some View {
        Button(intent: NextCardIntent()) {
            Image(systemName: "arrow.right")
                .font(.system(size: 13, weight: .heavy)).foregroundStyle(ink)
                .frame(width: 32, height: 32)
                .background(.white.opacity(renderingMode == .fullColor && showsBackground ? 0.55 : 0.2), in: Circle())
                .contentShape(Circle().inset(by: -8))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L.nextCard[language])
    }
}
