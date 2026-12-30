import ComposableArchitecture
import SharedModels
import SwiftUI
import UserNotifications
import WritingCanvas

/// The learner's reminder settings, under the keys the settings screen writes.
public enum ReminderSettings {
    public static let enabledKey = "reminderEnabled"
    public static let hoursKey = "reminderHours"

    /// "8,20" → [8, 20]. Empty falls back to the one hour older versions kept.
    public static func hours(_ text: String) -> [Int] {
        let hours = text.split(separator: ",").compactMap { Int($0) }.filter { (0..<24).contains($0) }
        guard hours.isEmpty else { return Array(Set(hours)).sorted() }
        return [UserDefaults.standard.object(forKey: "reminderHour") as? Int ?? 20]
    }

    public static func text(_ hours: [Int]) -> String { hours.sorted().map(String.init).joined(separator: ",") }
}

/// Schedules the study reminders. They are local: nothing leaves the device.
@DependencyClient
public struct NotificationClient: Sendable {
    public var requestAuthorization: @Sendable () async -> Bool = { false }
    /// Replaces what is scheduled with the coming days' reminders.
    public var schedule: @Sendable (_ hours: [Int]) async -> Void
    public var cancelReminders: @Sendable () async -> Void
}

extension NotificationClient: DependencyKey {
    public static let liveValue = NotificationClient(
        requestAuthorization: {
            (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
        },
        schedule: { hours in
            await cancelScheduled()
            var rng = SystemRandomNumberGenerator()
            let plan = StudyReminderPlan.make(StudySnapshotStore.loadOrSample(), hours: hours, from: Date(), using: &rng)
            // A question's answers are its own set of buttons, so each has a category.
            // Questions already on the lock screen, or waiting to be asked again, keep theirs.
            let shown = await openQuestions()
            UNUserNotificationCenter.current().setNotificationCategories(
                Set(Set(plan.map(\.options) + shown).filter { !$0.isEmpty }.map(category)))
            for reminder in plan {
                let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: reminder.date)
                await add(reminder, trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false))
            }
        },
        cancelReminders: {
            await cancelScheduled()
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [retryID])
        }
    )

    /// Lays the reminders out again from the kanji being studied now. Does nothing
    /// unless they are on and allowed, and never asks.
    public static func refresh() async {
        let defaults = UserDefaults.standard
        guard defaults.bool(forKey: ReminderSettings.enabledKey),
              await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .authorized
        else { return }
        await liveValue.schedule(ReminderSettings.hours(defaults.string(forKey: ReminderSettings.hoursKey) ?? ""))
    }

    /// The learner chose an answer on the notification: say whether it was right, and
    /// ask a missed question once more half an hour later. False if it was a plain tap.
    public static func answered(_ response: UNNotificationResponse) async -> Bool {
        let content = response.notification.request.content
        let info = content.userInfo
        guard response.actionIdentifier.hasPrefix(answerPrefix),
              let options = info["options"] as? [String], let answer = info["answer"] as? String,
              let index = Int(response.actionIdentifier.dropFirst(answerPrefix.count)), options.indices.contains(index)
        else { return false }
        let language = StudySnapshotStore.loadOrSample().appLanguage
        let isRight = options[index] == answer
        let result = UNMutableNotificationContent()
        result.title = "\((isRight ? L.quizCorrect : L.quizWrong)[language])  \(info["solution"] as? String ?? answer)"
        result.body = info["note"] as? String ?? ""
        result.userInfo = ["link": info["link"] as? String ?? ""]
        let center = UNUserNotificationCenter.current()
        try? await center.add(UNNotificationRequest(identifier: "study-answer", content: result, trigger: nil))
        if !isRight, info["isRetry"] == nil, let again = content.mutableCopy() as? UNMutableNotificationContent {
            again.userInfo["isRetry"] = true
            again.subtitle = L.reminderRetry[language]
            try? await center.add(UNNotificationRequest(
                identifier: retryID, content: again,
                trigger: UNTimeIntervalNotificationTrigger(timeInterval: 30 * 60, repeats: false)))
        }
        return true
    }

    private static let answerPrefix = "answer-"
    private static let retryID = "study-retry"
    private static let oldID = "daily-study-reminder"

    private static func cancelScheduled() async {
        let center = UNUserNotificationCenter.current()
        let ids = await center.pendingNotificationRequests().map(\.identifier)
            .filter { $0 == oldID || ($0.hasPrefix("study-") && $0 != retryID) }
        center.removePendingNotificationRequests(withIdentifiers: ids)
    }

    private static func openQuestions() async -> [[String]] {
        let center = UNUserNotificationCenter.current()
        let requests = await center.deliveredNotifications().map(\.request) + center.pendingNotificationRequests()
        return requests.compactMap { $0.content.userInfo["options"] as? [String] }
    }

    /// Named by the answers themselves, so new reminders never change old buttons.
    private static func categoryID(_ options: [String]) -> String { "quiz|" + options.joined(separator: "|") }

    private static func category(_ options: [String]) -> UNNotificationCategory {
        UNNotificationCategory(
            identifier: categoryID(options),
            actions: options.enumerated().map { index, option in
                UNNotificationAction(identifier: "\(answerPrefix)\(index)", title: option)
            },
            intentIdentifiers: [])
    }

    private static func add(_ reminder: StudyReminder, trigger: UNNotificationTrigger) async {
        let content = UNMutableNotificationContent()
        content.title = reminder.title
        content.body = reminder.body
        content.sound = .default
        content.userInfo = ["link": reminder.link]
        if !reminder.options.isEmpty {
            content.categoryIdentifier = categoryID(reminder.options)
            content.userInfo.merge(["options": reminder.options, "answer": reminder.answer,
                                    "solution": reminder.solution, "note": reminder.note]) { $1 }
        }
        if let picture = reminder.picture, let file = await pictureFile(picture),
           let attachment = try? UNNotificationAttachment(identifier: picture, url: file) {
            content.attachments = [attachment]
        }
        try? await UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: reminder.id, content: content, trigger: trigger))
    }

    /// The kanji's picture as a file; the system moves it into its own store.
    @MainActor private static func pictureFile(_ kanji: String) -> URL? {
        guard PictureBook.shared.pictures.has(kanji) else { return nil }
        let renderer = ImageRenderer(content: PictureView(kanji, size: 240, showsKanji: true))
        renderer.scale = 2
        guard let data = renderer.uiImage?.pngData() else { return nil }
        let file = URL.temporaryDirectory.appending(path: "reminder-\(UUID().uuidString).png")
        return (try? data.write(to: file)) == nil ? nil : file
    }
}

extension NotificationClient: TestDependencyKey {
    public static let testValue = NotificationClient()
}

extension DependencyValues {
    public var notificationClient: NotificationClient {
        get { self[NotificationClient.self] }
        set { self[NotificationClient.self] = newValue }
    }
}
