import SharedModels
import SwiftUI
import WatchConnectivity
import WidgetKit

/// The Watch companion: the kanji coming up in the plan as colour cards, and a quick
/// reading quiz. The iPhone app sends both ahead of time (`StudySnapshot`), so the
/// Watch works on its own afterwards.
@main
struct KanjiWatchApp: App {
    @StateObject private var sync = WatchSync()

    var body: some Scene {
        WindowGroup {
            WatchHomeView(snapshot: sync.snapshot, isSynced: sync.isSynced)
        }
    }
}

/// Receives snapshots from the paired iPhone and keeps the latest, for the next
/// launch and for the complication.
final class WatchSync: NSObject, ObservableObject, WCSessionDelegate {
    @Published private(set) var snapshot = StudySnapshotStore.loadOrSample()
    @Published private(set) var isSynced = StudySnapshotStore.load() != nil

    override init() {
        super.init()
        if WCSession.isSupported() {
            WCSession.default.delegate = self
            WCSession.default.activate()
        }
    }

    func session(_ session: WCSession,
                 activationDidCompleteWith activationState: WCSessionActivationState,
                 error: Error?) {
        // What the phone sent before this app was first opened.
        apply(session.receivedApplicationContext)
        askPhone(session)
    }

    func sessionReachabilityDidChange(_ session: WCSession) { askPhone(session) }

    /// Fetches the current snapshot when the iPhone is near, without waiting for its
    /// app to be opened.
    private func askPhone(_ session: WCSession) {
        guard session.activationState == .activated, session.isReachable else { return }
        session.sendMessage(["request": "snapshot"], replyHandler: { [weak self] in self?.apply($0) },
                            errorHandler: { _ in })
    }

    func session(_ session: WCSession, didReceiveApplicationContext context: [String: Any]) {
        apply(context)
    }

    private func apply(_ payload: [String: Any]) {
        guard let data = payload["snapshot"] as? Data,
              let received = try? JSONDecoder().decode(StudySnapshot.self, from: data),
              !received.cards.isEmpty else { return }
        DispatchQueue.main.async {
            guard received != self.snapshot else { return }
            self.snapshot = received
            self.isSynced = true
            StudySnapshotStore.save(received)
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}
