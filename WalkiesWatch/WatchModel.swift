import Foundation
import Observation
import WatchConnectivity
import WidgetKit

/// The watch's end of the link. It keeps the phone's last snapshot (cached, so the app opens on it)
/// and the commands tapped here that the phone hasn't dealt with yet. What is shown is the snapshot
/// with those commands laid over it, until the phone's next snapshot says how they went.
@Observable
final class WatchModel: NSObject, WCSessionDelegate {
    /// The phone's latest snapshot. Nil until one has ever arrived.
    private(set) var snapshot: WatchSnapshot?
    /// Commands tapped here that the phone hasn't dealt with yet, oldest first.
    private(set) var pending: [WatchCommand] = []
    /// True for a demo launch: seeded data, and commands change only what is drawn here.
    let isDemo: Bool

    /// Ids handed to WatchConnectivity since launch, so a command is not sent twice from here.
    @ObservationIgnored private var sent: Set<UUID> = []

    /// A command the phone hasn't dealt with after this long is dropped, so the watch can't stay out of step.
    static let pendingLifetime: TimeInterval = 24 * 3600

    /// The real link: the cached snapshot and waiting commands, then WatchConnectivity.
    override init() {
        isDemo = false
        super.init()
        snapshot = Self.cached(WatchSnapshot.self, Self.snapshotKey)
        pending = Self.cached([WatchCommand].self, Self.pendingKey) ?? []
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    /// A demo: seeded data, nothing read from the cache, nothing sent. `pending` shows commands
    /// waiting for the phone, for a screenshot.
    init(demo snapshot: WatchSnapshot?, pending: [WatchCommand] = []) {
        isDemo = true
        super.init()
        self.snapshot = snapshot
        self.pending = pending
    }

    /// What to draw: the phone's snapshot with the commands it hasn't answered yet applied over it.
    var shown: WatchSnapshot? {
        guard let snapshot else { return nil }
        return pending.reduce(snapshot) { $0.applying($1) }
    }

    /// True while something tapped here hasn't reached the phone, or the phone hasn't answered.
    var waitingForPhone: Bool { !pending.isEmpty }

    /// Sends a tap to the phone and shows its effect at once.
    func send(_ action: WatchCommand.Action, timerStart: Date? = nil, now: Date = .now) {
        let command = WatchCommand(action: action, tappedAt: now, timerStart: timerStart)
        if isDemo {
            // A demo never sends anything: the tap only changes what is drawn.
            snapshot = snapshot?.applying(command)
            return
        }
        pending.append(command)
        save()
        deliver(command)
    }

    /// Asks the phone for its latest snapshot, e.g. when the app comes to the front.
    func refresh() {
        guard !isDemo else { return }
        dropExpired()
        shareWithComplication()
        let session = WCSession.default
        guard session.activationState == .activated else { return }
        for command in pending where !sent.contains(command.id) { deliver(command) }
        guard session.isReachable else { return }
        session.sendMessage([WatchSync.helloKey: true], replyHandler: { [weak self] reply in
            self?.received(reply)
        }, errorHandler: { _ in })
    }

    /// Called when watchOS wakes the app in the background because the phone sent something (a
    /// new snapshot, or one meant to redraw the face). Takes what is waiting and hands it to the
    /// complication before the app is put back to sleep.
    @MainActor
    func catchUp() async {
        guard !isDemo, WCSession.isSupported() else { return }
        let session = WCSession.default
        if session.activationState == .notActivated { session.activate() }
        // Let the session finish activating and deliver what is waiting to the delegate. watchOS
        // allows a background task a little time, not much, so give up after a few seconds.
        let deadline = Date.now.addingTimeInterval(Self.catchUpLimit)
        while session.activationState != .activated || session.hasContentPending, Date.now < deadline {
            try? await Task.sleep(for: .milliseconds(100))
        }
        if let snapshot = WatchSync.decode(WatchSnapshot.self, from: session.receivedApplicationContext[WatchSync.snapshotKey]) {
            take(snapshot)
        }
        dropExpired()
        shareWithComplication()
    }

    /// The longest `catchUp` waits for WatchConnectivity before handing the face what it has.
    static let catchUpLimit: TimeInterval = 8

    // MARK: - Sending

    /// By message when the phone can be reached and nothing is queued ahead of it, otherwise queued,
    /// so commands always reach the phone in the order they were tapped.
    private func deliver(_ command: WatchCommand) {
        let session = WCSession.default
        guard session.activationState == .activated, let data = WatchSync.encode(command) else { return }
        sent.insert(command.id)
        let payload: [String: Any] = [WatchSync.commandKey: data]
        if session.isReachable, session.outstandingUserInfoTransfers.isEmpty {
            session.sendMessage(payload, replyHandler: { [weak self] reply in
                self?.received(reply)
            }, errorHandler: { _ in
                // The phone may or may not have it; a second copy is ignored there.
                session.transferUserInfo(payload)
            })
        } else {
            session.transferUserInfo(payload)
        }
    }

    // MARK: - Receiving

    private func received(_ message: [String: Any]) {
        guard let snapshot = WatchSync.decode(WatchSnapshot.self, from: message[WatchSync.snapshotKey]) else { return }
        DispatchQueue.main.async { self.take(snapshot) }
    }

    /// Keeps a snapshot newer than the one held, and forgets the commands it has dealt with.
    private func take(_ new: WatchSnapshot) {
        if let snapshot, new.madeAt < snapshot.madeAt { return }
        snapshot = new
        pending.removeAll { new.handled.contains($0.id) }
        dropExpired()
        save()
    }

    private func dropExpired(now: Date = .now) {
        pending.removeAll { now.timeIntervalSince($0.tappedAt) > Self.pendingLifetime }
    }

    // MARK: - Cache

    private static let snapshotKey = "snapshot"
    private static let pendingKey = "pendingCommands"

    private static func cached<T: Decodable>(_ type: T.Type, _ key: String) -> T? {
        WatchSync.decode(type, from: UserDefaults.standard.data(forKey: key))
    }

    private func save() {
        UserDefaults.standard.set(snapshot.flatMap(WatchSync.encode), forKey: Self.snapshotKey)
        UserDefaults.standard.set(WatchSync.encode(pending), forKey: Self.pendingKey)
        shareWithComplication()
    }

    /// Hands what the app shows to the complication through the App Group, and asks it to redraw
    /// only when that changed, so the face's reload budget isn't spent on nothing. Never in a demo.
    private func shareWithComplication() {
        guard !isDemo, let group = UserDefaults(suiteName: WatchGlance.appGroup) else { return }
        let data = shown.flatMap(WatchSync.encode)
        guard data != group.data(forKey: WatchGlance.snapshotKey) else { return }
        group.set(data, forKey: WatchGlance.snapshotKey)
        WidgetCenter.shared.reloadAllTimelines()
    }

    // MARK: - WCSessionDelegate (called off the main thread)

    func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) {
        let context = session.receivedApplicationContext
        DispatchQueue.main.async {
            self.received(context)
            self.refresh()
        }
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        received(applicationContext)
    }

    /// The phone's snapshot sent to redraw the face. Taken like any other.
    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        received(userInfo)
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        guard session.isReachable else { return }
        DispatchQueue.main.async { self.refresh() }
    }
}
