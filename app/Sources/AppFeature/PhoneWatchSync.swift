import Foundation
import SharedModels

// WatchConnectivity is unavailable on Mac Catalyst, so the whole phone→watch
// sync is compiled only for iOS/iPadOS. On Catalyst `PhoneWatchSync.send` is a
// no-op (see the fallback below).
#if !targetEnvironment(macCatalyst)
import WatchConnectivity

/// Pushes the latest study snapshot to the paired Apple Watch as the session's
/// application context (the watch always sees the most recent state).
final class PhoneWatchSync: NSObject, WCSessionDelegate {
    static let shared = PhoneWatchSync()

    /// The latest snapshot, kept because the session is still activating when the
    /// first one arrives, and the Watch app may be installed later. Main thread only.
    private var latest: StudySnapshot?

    override init() {
        super.init()
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func send(_ snapshot: StudySnapshot) {
        latest = snapshot
        push()
    }

    private func push() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated, session.isWatchAppInstalled,
              let latest, let data = try? JSONEncoder().encode(latest) else { return }
        try? session.updateApplicationContext(["snapshot": data])
    }

    func session(_ session: WCSession,
                 activationDidCompleteWith activationState: WCSessionActivationState,
                 error: Error?) {
        DispatchQueue.main.async { self.push() }
    }
    func sessionWatchStateDidChange(_ session: WCSession) {
        DispatchQueue.main.async { self.push() }
    }
    /// The Watch asks when it opens, which wakes this app in the background if needed.
    func session(_ session: WCSession, didReceiveMessage message: [String: Any],
                 replyHandler: @escaping ([String: Any]) -> Void) {
        let stored = StudySnapshotStore.load().flatMap { try? JSONEncoder().encode($0) }
        replyHandler(stored.map { ["snapshot": $0] } ?? [:])
    }
    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) { session.activate() }
}
#else
/// Mac Catalyst stub — WatchConnectivity isn't available there.
enum PhoneWatchSync {
    static let shared = PhoneWatchSync.self
    static func send(_ snapshot: StudySnapshot) {}
}
#endif

/// Starts listening to the Watch. Called at launch, before any view: the Watch can
/// wake the app without its window ever appearing.
public func startWatchSync() { _ = PhoneWatchSync.shared }
