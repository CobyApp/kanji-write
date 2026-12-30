import ComposableArchitecture
import Foundation
import SharedModels

/// Persists per-quiz-item spaced-repetition records (Leitner box + due day) so
/// items resurface on schedule across sessions. Separate file from the kanji /
/// word SRS.
@DependencyClient
public struct QuizStore: Sendable {
    public var load: @Sendable () async -> [QuizRecord] = { [] }
    public var save: @Sendable (_ records: [QuizRecord]) async -> Void
    /// Erases the records on every synced device. Saving an empty list doesn't.
    public var removeAll: @Sendable () async -> Void
}

extension QuizStore: DependencyKey {
    public static let liveValue = QuizStore(
        load: { await SyncedFiles.quiz.load() }, save: { await SyncedFiles.quiz.save($0) },
        removeAll: { await SyncedFiles.quiz.removeAll() })
}

extension QuizStore: TestDependencyKey {
    public static let testValue = QuizStore()
}

extension DependencyValues {
    public var quizStore: QuizStore {
        get { self[QuizStore.self] }
        set { self[QuizStore.self] = newValue }
    }
}
