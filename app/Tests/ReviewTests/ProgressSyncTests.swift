import ComposableArchitecture
import Foundation
import SharedModels
import XCTest

@testable import Review

/// Two devices sharing one iCloud, each with its own files.
final class ProgressSyncTests: XCTestCase {
    private let cloud = LockIsolated<[String: Data]>([:])
    private let clock = LockIsolated(20_000 * dayInMilliseconds)
    private var folders: [URL] = []

    override func tearDown() {
        folders.forEach { try? FileManager.default.removeItem(at: $0) }
        super.tearDown()
    }

    private var storage: CloudStorage {
        CloudStorage(data: { [cloud] key in cloud.value[key] },
                     setData: { [cloud] data, key in cloud.withValue { $0[key] = data } })
    }

    private func folder() -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "sync-\(UUID().uuidString)")
        folders.append(url)
        return url
    }

    private func device(in directory: URL? = nil, removesMissing: Bool = false) -> SyncedFile<ReviewRecord> {
        SyncedFile("r.json", in: directory ?? folder(), cloud: storage, removesMissing: removesMissing,
                   id: { String($0.kanjiID) }, firstTime: { $0.lastReviewedDay * dayInMilliseconds },
                   now: { [clock] in clock.withValue { $0 += 1000; return $0 } })
    }

    private func record(_ id: Int, day: Int = 19_999, reps: Int = 1) -> ReviewRecord {
        ReviewRecord(kanjiID: id, stability: 3.17, difficulty: 5.3, due: day + 3, lastReviewedDay: day, reps: reps)
    }

    private func ids(_ file: SyncedFile<ReviewRecord>) async -> [Int] { await file.load().map(\.kanjiID).sorted() }

    func testStudyingOnOneDeviceShowsOnTheOther() async {
        let phone = device(), pad = device()
        await phone.save([record(1), record(2)])
        let changed = await pad.sync()
        XCTAssertTrue(changed)
        let onPad = await pad.load()
        XCTAssertEqual(onPad, [record(1), record(2)])
        let again = await pad.sync()
        XCTAssertFalse(again)
    }

    func testBothStudiedApart() async {
        let phone = device(), pad = device()
        await phone.save([record(1)])
        _ = await pad.sync()
        await phone.save([record(1, reps: 2), record(2)])
        await pad.save([record(1, reps: 5), record(3)])   // later, so its 1 counts
        _ = await phone.sync()
        _ = await pad.sync()
        let a = await phone.load().sorted { $0.kanjiID < $1.kanjiID }
        let b = await pad.load().sorted { $0.kanjiID < $1.kanjiID }
        XCTAssertEqual(a, [record(1, reps: 5), record(2), record(3)])
        XCTAssertEqual(a, b)
    }

    /// iCloud keeps one device's upload when two arrive together. The other must bring
    /// its own back.
    func testAnUploadThatLostIsSentAgain() async {
        let phone = device(), pad = device()
        await phone.save([record(1)])
        let fromPhone = cloud.value
        cloud.setValue([:])
        await pad.save([record(2)])
        cloud.setValue(fromPhone)
        _ = await pad.sync()
        _ = await phone.sync()
        let onPhone = await ids(phone), onPad = await ids(pad)
        XCTAssertEqual(onPhone, [1, 2])
        XCTAssertEqual(onPad, [1, 2])
    }

    func testProgressFromBeforeSyncingIsPutTogether() async throws {
        let old = folder(), new = folder()
        try write([record(1, day: 19_990), record(2)], to: old)
        try write([record(1, day: 19_995, reps: 4), record(3)], to: new)
        let phone = device(in: old), pad = device(in: new)
        _ = await phone.sync()
        _ = await pad.sync()
        _ = await phone.sync()
        let onPhone = await phone.load().sorted { $0.kanjiID < $1.kanjiID }
        XCTAssertEqual(onPhone, [record(1, day: 19_995, reps: 4), record(2), record(3)])
    }

    func testAWordRemovedIsRemovedEverywhere() async {
        let phone = device(removesMissing: true), pad = device(removesMissing: true)
        await phone.save([record(1), record(2)])
        _ = await pad.sync()
        await pad.save([record(2)])
        _ = await phone.sync()
        let left = await ids(phone)
        XCTAssertEqual(left, [2])
        await phone.save([record(2), record(1)])   // saved again
        _ = await pad.sync()
        let back = await ids(pad)
        XCTAssertEqual(back, [1, 2])
    }

    /// A screen that loaded before another device's records came in saves without them.
    func testSavingAnOlderListKeepsWhatCameIn() async {
        let phone = device(), pad = device()
        await phone.save([record(1)])
        await pad.save([record(2)])
        _ = await phone.sync()
        await phone.save([record(1), record(3)])
        let onPhone = await ids(phone)
        XCTAssertEqual(onPhone, [1, 2, 3])
    }

    func testResetReachesADeviceWithOlderProgress() async throws {
        let old = folder()
        try write([record(7), record(8)], to: old)
        let phone = device(), pad = device(in: old)
        await phone.save([record(1)])
        await phone.removeAll()
        _ = await pad.sync()
        let onPad = await ids(pad)
        XCTAssertEqual(onPad, [])
        await pad.save([record(9)])
        _ = await phone.sync()
        let onPhone = await ids(phone)
        XCTAssertEqual(onPhone, [9])
    }

    func testALaterVersionsDataIsLeftAlone() async {
        let data = Data("later".utf8)
        cloud.setValue(["r.json": data])
        let phone = device()
        await phone.save([record(1)])
        let changed = await phone.sync()
        XCTAssertFalse(changed)
        XCTAssertEqual(cloud.value["r.json"], data)
        let kept = await ids(phone)
        XCTAssertEqual(kept, [1])
    }

    /// Everything studied: iCloud takes 1 MB per app.
    func testEverythingStudiedFitsInICloud() async {
        var rng = SystemRandomNumberGenerator()
        let kanji = (1...6400).map {
            ReviewRecord(kanjiID: $0, stability: .random(in: 1...400, using: &rng), difficulty: .random(in: 1...10, using: &rng),
                         due: .random(in: 20_000...20_400, using: &rng), lastReviewedDay: .random(in: 19_500...20_000, using: &rng),
                         reps: .random(in: 1...20, using: &rng))
        }
        await device().save(kanji)
        let quiz = SyncedFiles.quizFile("q.json", in: folder(), cloud: storage)
        await quiz.save((1...19_400).map {
            QuizRecord(id: "q:\(Int.random(in: 1...6400, using: &rng)):\($0)", box: .random(in: 0...6, using: &rng),
                       due: .random(in: 20_000...20_400, using: &rng))
        })
        let size = cloud.value.values.map(\.count).reduce(0, +)
        print("everything studied: \(size) bytes")
        XCTAssertLessThan(size, 900_000)
    }

    // MARK: Plan

    private func defaults(_ values: [String: Any] = [:]) -> UserDefaults {
        let name = "sync-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        addTeardownBlock { UserDefaults.standard.removePersistentDomain(forName: name) }
        values.forEach { defaults.set($1, forKey: $0) }
        return defaults
    }
    private func plan(_ defaults: UserDefaults) -> PlanSync {
        PlanSync(defaults: defaults, cloud: storage, now: { [clock] in clock.withValue { $0 += 1000; return $0 } })
    }
    private let n2: [String: Any] = ["onboardingDone": true, "examType": "jlpt", "targetLevel": "N2",
                                     "studyStartIndex": 120, "newPerDay": 10]

    func testANewDeviceTakesThePlanAndSkipsSetup() {
        plan(defaults(n2)).sync(lastStudiedDay: 19_999)
        let pad = defaults()
        plan(pad).sync(lastStudiedDay: 0)
        XCTAssertEqual(pad.string(forKey: "targetLevel"), "N2")
        XCTAssertEqual(pad.string(forKey: "examType"), "jlpt")
        XCTAssertEqual(pad.integer(forKey: "studyStartIndex"), 120)
        XCTAssertEqual(pad.integer(forKey: "newPerDay"), 10)
        XCTAssertTrue(pad.bool(forKey: "onboardingDone"))
    }

    func testNothingIsSentBeforeSetup() {
        plan(defaults()).sync(lastStudiedDay: 0)
        XCTAssertNil(cloud.value[PlanSync.key])
    }

    func testAPlanChangedLaterWins() {
        let phone = defaults(n2), pad = defaults(["onboardingDone": true])
        plan(phone).sync(lastStudiedDay: 19_999)
        plan(pad).sync(lastStudiedDay: 0)   // set up a moment before iCloud answered
        XCTAssertEqual(pad.string(forKey: "targetLevel"), "N2")
        pad.set("N1", forKey: "targetLevel")
        pad.set(0, forKey: "studyStartIndex")
        plan(pad).sync(lastStudiedDay: 0)
        plan(phone).sync(lastStudiedDay: 19_999)
        XCTAssertEqual(phone.string(forKey: "targetLevel"), "N1")
        XCTAssertEqual(phone.integer(forKey: "studyStartIndex"), 0)
    }

    func testTheBetterSpeedScoreCounts() {
        let phone = defaults(["speedQuizBest": 12]), pad = defaults(["speedQuizBest": 20])
        plan(phone).sync(lastStudiedDay: 0)
        plan(pad).sync(lastStudiedDay: 0)
        plan(phone).sync(lastStudiedDay: 0)
        XCTAssertEqual(phone.integer(forKey: "speedQuizBest"), 20)
        XCTAssertEqual(pad.integer(forKey: "speedQuizBest"), 20)
    }

    private func write(_ records: [ReviewRecord], to folder: URL) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try JSONEncoder().encode(records).write(to: folder.appending(path: "r.json"))
    }
}
