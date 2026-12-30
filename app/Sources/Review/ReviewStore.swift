import ComposableArchitecture
import Foundation
import SharedModels

/// Persists the learner's SRS records.
@DependencyClient
public struct ReviewStore: Sendable {
    public var loadRecords: @Sendable () async -> [ReviewRecord] = { [] }
    public var saveRecords: @Sendable (_ records: [ReviewRecord]) async -> Void
    /// Erases the records on every synced device. Saving an empty list doesn't.
    public var removeAll: @Sendable () async -> Void
}

extension ReviewStore {
    /// A plain file on this device only.
    public static func directory(_ directory: URL, file: String = "reviews.json") -> ReviewStore {
        .file(SyncedFiles.reviewFile(file, in: directory, cloud: nil))
    }

    static func file(_ file: SyncedFile<ReviewRecord>) -> ReviewStore {
        ReviewStore(loadRecords: { await file.load() }, saveRecords: { await file.save($0) },
                    removeAll: { await file.removeAll() })
    }
}

extension ReviewStore: DependencyKey {
    public static let liveValue = ReviewStore.file(SyncedFiles.reviews)
}

extension ReviewStore: TestDependencyKey {
    // A safe empty store: reads yield no records, writes are no-ops. Lets
    // features that reload records on navigation (e.g. RootFeature refreshing
    // home progress on session end) run in tests without stubbing.
    public static let testValue = ReviewStore(loadRecords: { [] }, saveRecords: { _ in }, removeAll: {})
}

extension DependencyValues {
    public var reviewStore: ReviewStore {
        get { self[ReviewStore.self] }
        set { self[ReviewStore.self] = newValue }
    }
}

/// The word wordbook/SRS store — same shape as `ReviewStore` but a separate file
/// so kanji and word progress never mix. Records key `kanjiID` holds a word id.
public enum WordReviewStoreKey: DependencyKey {
    public static let liveValue = ReviewStore.file(SyncedFiles.words)
    public static let testValue = ReviewStore(loadRecords: { [] }, saveRecords: { _ in }, removeAll: {})
}

extension DependencyValues {
    public var wordReviewStore: ReviewStore {
        get { self[WordReviewStoreKey.self] }
        set { self[WordReviewStoreKey.self] = newValue }
    }
}
