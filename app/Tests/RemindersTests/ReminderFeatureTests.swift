import ComposableArchitecture
import XCTest

@testable import Reminders

@MainActor
final class ReminderFeatureTests: XCTestCase {
    func testEnableRequestsAuthAndSchedules() async {
        let scheduled = LockIsolated<[Int]>([])
        let store = TestStore(initialState: ReminderFeature.State()) {
            ReminderFeature()
        } withDependencies: {
            $0.notificationClient.requestAuthorization = { true }
            $0.notificationClient.schedule = { hours in scheduled.setValue(hours) }
        }
        await store.send(.apply(enabled: true, hours: [8, 20]))
        await store.receive(.authorizationResult(true))
        XCTAssertEqual(scheduled.value, [8, 20])
    }

    func testEnableDeniedSetsFlagAndDoesNotSchedule() async {
        let scheduled = LockIsolated(false)
        let store = TestStore(initialState: ReminderFeature.State()) {
            ReminderFeature()
        } withDependencies: {
            $0.notificationClient.requestAuthorization = { false }
            $0.notificationClient.schedule = { _ in scheduled.setValue(true) }
        }
        await store.send(.apply(enabled: true, hours: [9]))
        await store.receive(.authorizationResult(false)) { $0.authorizationDenied = true }
        XCTAssertFalse(scheduled.value)
    }

    func testDisableCancels() async {
        let cancelled = LockIsolated(false)
        let store = TestStore(initialState: ReminderFeature.State()) {
            ReminderFeature()
        } withDependencies: {
            $0.notificationClient.cancelReminders = { cancelled.setValue(true) }
        }
        await store.send(.apply(enabled: false, hours: [20]))
        XCTAssertTrue(cancelled.value)
    }
}
