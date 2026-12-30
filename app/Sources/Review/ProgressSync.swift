import ComposableArchitecture
import Foundation
import SharedModels

/// Keeps study records, the wordbook and the study plan the same on all of the
/// learner's devices, through their own iCloud. Without iCloud it does nothing.
@DependencyClient
public struct ProgressSync: Sendable {
    /// Fires when another device's changes arrive.
    public var changes: @Sendable () -> AsyncStream<Void> = { .finished }
    /// Brings this device and iCloud together. Returns whether anything changed here.
    public var sync: @Sendable () async -> Bool = { false }
}

extension ProgressSync: DependencyKey {
    public static let liveValue = ProgressSync(
        changes: {
            AsyncStream { continuation in
                let observer = NotificationCenter.default.addObserver(
                    forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
                    object: NSUbiquitousKeyValueStore.default, queue: nil) { _ in continuation.yield() }
                nonisolated(unsafe) let token = observer
                continuation.onTermination = { _ in NotificationCenter.default.removeObserver(token) }
                NSUbiquitousKeyValueStore.default.synchronize()
            }
        },
        sync: {
            // Before the other devices' records come in: it is about this one.
            let lastStudied = await SyncedFiles.reviews.load().map(\.lastReviewedDay).max() ?? 0
            var changed = await SyncedFiles.reviews.sync()
            if await SyncedFiles.words.sync() { changed = true }
            if await SyncedFiles.quiz.sync() { changed = true }
            if await SyncedFiles.bookmarks.sync() { changed = true }
            await MainActor.run {
                PlanSync(defaults: .standard, cloud: .iCloud).sync(lastStudiedDay: lastStudied)
            }
            return changed
        })
    public static let testValue = ProgressSync(changes: { .finished }, sync: { false })
}

extension DependencyValues {
    public var progressSync: ProgressSync {
        get { self[ProgressSync.self] }
        set { self[ProgressSync.self] = newValue }
    }
}

/// The files that sync, one of each: two would overwrite each other.
enum SyncedFiles {
    static let reviews = reviewFile("reviews.json", in: .applicationSupportDirectory, cloud: .iCloud)
    static let words = reviewFile("word_reviews.json", in: .applicationSupportDirectory, cloud: .iCloud, removesMissing: true)
    static let quiz = quizFile("quiz_srs.json", in: .applicationSupportDirectory, cloud: .iCloud)
    static let bookmarks = bookmarksFile("kanji_bookmarks.json", in: .applicationSupportDirectory, cloud: .iCloud)

    static func reviewFile(_ name: String, in directory: URL, cloud: CloudStorage?,
                       removesMissing: Bool = false) -> SyncedFile<ReviewRecord> {
        SyncedFile(name, in: directory, cloud: cloud, removesMissing: removesMissing,
                   id: { String($0.kanjiID) }, firstTime: { $0.lastReviewedDay * dayInMilliseconds })
    }
    static func quizFile(_ name: String, in directory: URL, cloud: CloudStorage?) -> SyncedFile<QuizRecord> {
        // Nothing says when it was answered; the one that got further counts.
        SyncedFile(name, in: directory, cloud: cloud, removesMissing: false, id: { $0.id }, firstTime: { $0.box + 1 })
    }
    static func bookmarksFile(_ name: String, in directory: URL, cloud: CloudStorage?) -> SyncedFile<Int> {
        SyncedFile(name, in: directory, cloud: cloud, removesMissing: true, id: { String($0) }, firstTime: { _ in 1 })
    }
}

let dayInMilliseconds = 86_400_000

/// The study plan and the speed-quiz best, which live in UserDefaults.
struct PlanSync {
    struct Plan: Codable, Equatable, Sendable {
        var exam: ExamType
        var level: ExamLevel
        var startIndex: Int
        var perDay: Int

        var isValid: Bool { exam.levels.contains(level) && startIndex >= 0 && (1...50).contains(perDay) }
    }

    static let key = "plan"
    static let bestKey = "speedQuizBest"
    static let ledgerKey = "syncedPlan"
    private static let entry = "plan"

    let defaults: UserDefaults
    let cloud: CloudStorage
    var now: () -> Int = { Int(Date().timeIntervalSince1970 * 1000) }

    /// The plan as the screens read it.
    private var plan: Plan {
        let exam = defaults.string(forKey: "examType").flatMap(ExamType.init(rawValue:)) ?? .kanken
        let level = defaults.string(forKey: "targetLevel").flatMap(ExamLevel.init(rawValue:))
        return Plan(exam: exam, level: level.flatMap { exam.levels.contains($0) ? $0 : nil } ?? exam.defaultLevel,
                    startIndex: defaults.integer(forKey: "studyStartIndex"),
                    perDay: defaults.object(forKey: "newPerDay") as? Int ?? 7)
    }

    /// `lastStudiedDay` decides between two devices that both had a plan before they
    /// synced: the one studied on last keeps its own.
    func sync(lastStudiedDay: Int) {
        syncBest()
        let data = cloud.data(Self.key)
        let theirs = data.flatMap(SyncLedger<Plan>.init(packed:))
        if data != nil, theirs == nil { return }
        let theirPlan = theirs?.entries[Self.entry]?.value.flatMap { $0.isValid ? $0 : nil }

        // Nobody chose a plan here yet, so one from another device spares the setup.
        guard defaults.bool(forKey: "onboardingDone") || theirPlan != nil else { return }
        var ledger = defaults.data(forKey: Self.ledgerKey).flatMap(SyncLedger<Plan>.init(packed:)) ?? SyncLedger()
        if defaults.bool(forKey: "onboardingDone") {
            let mine = plan
            if ledger.entries.isEmpty {
                ledger.entries[Self.entry] = .init(time: lastStudiedDay * dayInMilliseconds, value: mine)
            } else if ledger.entries[Self.entry]?.value != mine {
                ledger.set(Self.entry, mine, now: now())
            }
        }
        if let theirs, theirPlan != nil { ledger.merge(theirs) }
        if let new = ledger.entries[Self.entry]?.value, new != plan || !defaults.bool(forKey: "onboardingDone") {
            defaults.set(new.exam.rawValue, forKey: "examType")
            defaults.set(new.level.rawValue, forKey: "targetLevel")
            defaults.set(new.startIndex, forKey: "studyStartIndex")
            defaults.set(new.perDay, forKey: "newPerDay")
            defaults.set(true, forKey: "onboardingDone")
        }
        guard let packed = ledger.packed() else { return }
        defaults.set(packed, forKey: Self.ledgerKey)
        if ledger != theirs { cloud.setData(packed, Self.key) }
    }

    private func syncBest() {
        let mine = defaults.integer(forKey: Self.bestKey)
        let theirs = cloud.data(Self.bestKey).flatMap { Int(String(decoding: $0, as: UTF8.self)) } ?? 0
        if theirs > mine { defaults.set(theirs, forKey: Self.bestKey) }
        if mine > theirs { cloud.setData(Data(String(mine).utf8), Self.bestKey) }
    }
}
