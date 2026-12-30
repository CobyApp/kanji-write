import AppFeature
import ComposableArchitecture
import Reminders
import SharedModels
import SwiftUI
import UserNotifications

@main
struct KanjiApp: App {
    @MainActor static let store = Store(initialState: RootFeature.State()) {
        RootFeature()
    }
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            RootView(store: KanjiApp.store)
        }
        #if targetEnvironment(macCatalyst)
        .defaultSize(width: 1180, height: 860)
        .commands { MacCommands(store: KanjiApp.store) }
        #endif
    }
}

#if targetEnvironment(macCatalyst)
/// The Mac's menus: only what this app has.
private struct MacCommands: Commands {
    let store: StoreOf<RootFeature>
    @AppStorage("appLanguage") private var appLanguage: AppLanguage = .en

    var body: some Commands {
        CommandGroup(replacing: .appSettings) {
            Button("\(L.settings[appLanguage])…") {
                guard store.session == nil else { return }
                store.send(.setShowSettings(true))
            }
            .keyboardShortcut(",")
        }
        // One learner, one window: a second one would only mirror the first.
        CommandGroup(replacing: .newItem) {
            Button(L.search[appLanguage]) {
                guard store.session == nil, !store.showSettings, store.path.isEmpty else { return }
                store.send(.openSearch)
            }
            .keyboardShortcut("f")
            Button(L.back[appLanguage]) {
                if store.session != nil {
                    if let id = store.sessionPath.ids.last { store.send(.sessionPath(.popFrom(id: id))) }
                } else if let id = store.path.ids.last {
                    store.send(.path(.popFrom(id: id)))
                }
            }
            .keyboardShortcut("[")
        }
        CommandGroup(replacing: .textFormatting) {}
        CommandGroup(replacing: .toolbar) {}
        CommandGroup(replacing: .sidebar) {}
        CommandGroup(replacing: .help) {
            Link(L.appWebsite[appLanguage], destination: URL(string: "https://cobyapp.github.io/kanji-write/")!)
        }
    }
}
#endif

/// Routes a tapped reminder to the screen it is about, and marks one answered on the spot.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        startWatchSync()
        #if targetEnvironment(macCatalyst)
        NotificationCenter.default.addObserver(
            self, selector: #selector(setUpWindow), name: UIScene.willConnectNotification, object: nil)
        #endif
        return true
    }

    #if targetEnvironment(macCatalyst)
    /// Room for the narrowest layout, and a title bar without the app's name on it.
    @objc private func setUpWindow(_ note: Notification) {
        guard let scene = note.object as? UIWindowScene else { return }
        scene.sizeRestrictions?.minimumSize = CGSize(width: 520, height: 720)
        scene.titlebar?.titleVisibility = .hidden
        scene.titlebar?.toolbar = nil
    }
    #endif

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse) async {
        // Answered on the notification: the app stays closed.
        if await NotificationClient.answered(response) { return }
        guard let link = response.notification.request.content.userInfo["link"] as? String,
              let url = URL(string: link) else { return }
        await MainActor.run { _ = KanjiApp.store.send(.openLink(url)) }
    }

    /// Show the reminder even if the app happens to be open.
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
