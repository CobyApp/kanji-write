import ComposableArchitecture
import Foundation

/// Persists the set of bookmarked kanji ids (a plain favorites list — separate
/// from the FSRS review records and the word wordbook).
@DependencyClient
public struct KanjiBookmarkStore: Sendable {
    public var load: @Sendable () async -> [Int] = { [] }
    public var save: @Sendable (_ ids: [Int]) async -> Void
}

extension KanjiBookmarkStore: DependencyKey {
    public static let liveValue = KanjiBookmarkStore(
        load: { await SyncedFiles.bookmarks.load() }, save: { await SyncedFiles.bookmarks.save($0) })
}

extension KanjiBookmarkStore: TestDependencyKey {
    public static let testValue = KanjiBookmarkStore()
}

extension DependencyValues {
    public var kanjiBookmarkStore: KanjiBookmarkStore {
        get { self[KanjiBookmarkStore.self] }
        set { self[KanjiBookmarkStore.self] = newValue }
    }
}
