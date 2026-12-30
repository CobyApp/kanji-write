import ComposableArchitecture
import Reminders
import SharedModels
import WidgetKit

/// Hands a snapshot to the widget and the Watch.
struct SnapshotPublisher: Sendable {
    /// The one last published.
    var current: @Sendable () -> StudySnapshot?
    var publish: @Sendable (StudySnapshot) async -> Void
}

extension SnapshotPublisher: DependencyKey {
    static let liveValue = SnapshotPublisher(
        current: { StudySnapshotStore.load() },
        publish: { snapshot in
            if snapshot != StudySnapshotStore.load() {
                StudySnapshotStore.save(snapshot)
                WidgetCenter.shared.reloadAllTimelines()
            }
            // Sent even when unchanged: the Watch app may have been installed since.
            await MainActor.run { PhoneWatchSync.shared.send(snapshot) }
            // The reminders ask about these same kanji.
            await NotificationClient.refresh()
        })
    static let testValue = SnapshotPublisher(current: { nil }, publish: { _ in })
}

extension DependencyValues {
    var snapshotPublisher: SnapshotPublisher {
        get { self[SnapshotPublisher.self] }
        set { self[SnapshotPublisher.self] = newValue }
    }
}

/// A kanji with its short meaning and a common word to go with it, one that opens
/// with the kanji if there is one (山道 rather than 沢山 for 山).
func studyCard(_ kanji: Kanji, glosses: [String: String], words: [WordEntry], _ language: AppLanguage) -> StudyCard {
    let usable = words.filter {
        $0.surface.contains(kanji.literal) && $0.surface.count > 1 && $0.surface.count <= 5
            && !($0.meaning(language) ?? "").isEmpty
    }
    let word = usable.first { $0.surface.hasPrefix(kanji.literal) } ?? usable.first
    return StudyCard(
        glyph: kanji.literal,
        meaning: shortKanjiGloss(kanji, glosses, language),
        readings: (kanji.onReadings.prefix(2) + kanji.kunReadingsForDisplay.prefix(2)).joined(separator: "・"),
        word: word?.surface, wordReading: word?.reading, wordMeaning: word?.meaning(language))
}
