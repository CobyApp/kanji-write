import SharedModels
import SwiftUI
import WidgetKit

/// The kanji of the hour on the watch face and in the Smart Stack.
@main
struct KanjiWatchWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "KanjiWatchWidget", provider: CardProvider()) { entry in
            if let card = entry.card {
                Group { CornerOrAccessory(card: card) }
                    .widgetURL(card.url)
                    .containerBackground(.clear, for: .widget)
            }
        }
        .configurationDisplayName("漢字")
        .description("1時間ごとに新しい漢字")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner])
    }
}

private struct CornerOrAccessory: View {
    @Environment(\.widgetFamily) private var family
    let card: StudyCard

    var body: some View {
        if family == .accessoryCorner {
            Text(card.glyph).font(.system(size: 28, weight: .bold, design: .rounded))
                .typesettingLanguage(Locale.Language(identifier: "ja"))
                .widgetAccentable()
                .widgetLabel(card.meaning)
        } else {
            AccessoryCardView(card: card)
        }
    }
}
