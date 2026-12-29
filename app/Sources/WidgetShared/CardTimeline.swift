import SharedModels
import SwiftUI
import WidgetKit

// Compiled into both the iPhone widget and the Watch complication.

struct CardEntry: TimelineEntry {
    let date: Date
    let snapshot: StudySnapshot
    let index: Int

    var card: StudyCard? { snapshot.cards.indices.contains(index) ? snapshot.cards[index] : nil }
    /// The `count` cards after this one.
    func following(_ count: Int) -> [(index: Int, card: StudyCard)] {
        guard snapshot.cards.count > 1 else { return [] }
        return (1...min(count, snapshot.cards.count - 1)).map {
            let i = (index + $0) % snapshot.cards.count
            return (i, snapshot.cards[i])
        }
    }
}

/// A new kanji on every hour, without the app running.
struct CardProvider: TimelineProvider {
    func placeholder(in context: Context) -> CardEntry { entry(.sample(.en), at: Date(), offset: 0) }

    func getSnapshot(in context: Context, completion: @escaping (CardEntry) -> Void) {
        completion(entry(StudySnapshotStore.loadOrSample(), at: Date(), offset: StudySnapshotStore.offset))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CardEntry>) -> Void) {
        let snapshot = StudySnapshotStore.loadOrSample()
        let offset = StudySnapshotStore.offset
        let now = Date()
        let hour = Date(timeIntervalSince1970: (now.timeIntervalSince1970 / 3600).rounded(.down) * 3600)
        let entries = [entry(snapshot, at: now, offset: offset)]
            + (1..<12).map { entry(snapshot, at: hour.addingTimeInterval(Double($0) * 3600), offset: offset) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }

    private func entry(_ snapshot: StudySnapshot, at date: Date, offset: Int) -> CardEntry {
        CardEntry(date: date, snapshot: snapshot, index: snapshot.cardIndex(at: date, offset: offset))
    }
}

/// The small single-colour sizes: the Lock Screen and Watch faces.
struct AccessoryCardView: View {
    @Environment(\.widgetFamily) private var family
    let card: StudyCard

    private var glyph: some View {
        Text(card.glyph).typesettingLanguage(Locale.Language(identifier: "ja"))
    }

    var body: some View {
        switch family {
        case .accessoryInline:
            Text("\(card.glyph) \(card.meaning)")
        case .accessoryRectangular:
            HStack(spacing: 8) {
                glyph.font(.system(size: 44, weight: .bold, design: .rounded)).widgetAccentable()
                VStack(alignment: .leading, spacing: 1) {
                    Text(card.meaning).font(.system(.headline, design: .rounded)).lineLimit(2).minimumScaleFactor(0.7)
                    Text(card.readings).font(.system(.caption, design: .rounded)).lineLimit(1).minimumScaleFactor(0.7)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
        default:
            ZStack {
                AccessoryWidgetBackground()
                glyph.font(.system(size: 32, weight: .bold, design: .rounded)).widgetAccentable()
            }
            .accessibilityLabel("\(card.glyph), \(card.meaning)")
        }
    }
}
