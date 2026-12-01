import Foundation
import Observation
import WatchConnectivity

/// The phone's end of the link to the watch. It sends the watch a snapshot whenever what the
/// watch shows changes, and applies the watch's commands through the Store, saving as it goes,
/// even when a command wakes the app in the background. The rules are in `WatchSync`; this is glue.
/// Demo launches never start it.
final class WatchLink: NSObject, WCSessionDelegate {
    static let shared = WatchLink()

    private var store: Store?
    private var ledger = WatchLink.loadLedger()
    /// The last snapshot handed to WatchConnectivity, so an unchanged one isn't sent again.
    private var lastSent: WatchSnapshot?
    /// Commands that came while the saved file couldn't be opened yet, applied once it can.
    private var waiting: [WatchCommand] = []

    /// Called once at launch with the app's store.
    @MainActor
    func start(store: Store) {
        guard WCSession.isSupported(), self.store == nil else { return }
        self.store = store
        WCSession.default.delegate = self
        WCSession.default.activate()
        observe()
    }

    /// Called when the app comes to the front: the day may have changed, and a file that
    /// couldn't be opened may open now.
    @MainActor
    func refresh() {
        guard let store, store.isLoaded else { return }
        let held = waiting
        waiting = []
        for command in held { apply(command) }
        push()
    }

    /// Re-reads the snapshot whenever anything it was made from changes, and sends it.
    @MainActor
    private func observe() {
        guard let store else { return }
        withObservationTracking {
            _ = WatchSync.snapshot(of: store, ledger: ledger)
        } onChange: { [weak self] in
            // Called before the change lands, so the new snapshot is made on the next turn.
            DispatchQueue.main.async {
                self?.push()
                self?.observe()
            }
        }
    }

    @MainActor
    private func push() {
        guard let snapshot = currentSnapshot() else { return }
        let session = WCSession.default
        guard session.activationState == .activated, session.isPaired, session.isWatchAppInstalled,
              !snapshot.sameContent(as: lastSent), let data = WatchSync.encode(snapshot) else { return }
        do {
            try session.updateApplicationContext([WatchSync.snapshotKey: data])
            lastSent = snapshot
        } catch {
            print("Walkies: couldn't send the watch a snapshot: \(error)")
        }
        wakeComplication(snapshot, data: data, session: session)
    }

    /// The application context waits until the watch app runs. When the face shows Walkies and what
    /// it shows has changed (a timer started or stopped, a walk added or removed, a new day's card,
    /// the look), the snapshot also goes as complication user info, which wakes the watch app to
    /// redraw the face. Those are rationed by watchOS, so only real changes are sent.
    @MainActor
    private func wakeComplication(_ snapshot: WatchSnapshot, data: Data, session: WCSession) {
        guard session.isComplicationEnabled, session.remainingComplicationUserInfoTransfers > 0 else { return }
        let last = WatchSync.decode(WatchSnapshot.self, from: UserDefaults.standard.data(forKey: Self.faceKey))
        guard WatchGlance.differs(last, snapshot, now: snapshot.madeAt) else { return }
        session.transferCurrentComplicationUserInfo([WatchSync.snapshotKey: data])
        UserDefaults.standard.set(data, forKey: Self.faceKey)
    }

    @MainActor
    private func currentSnapshot() -> WatchSnapshot? {
        guard let store, store.isLoaded else { return nil }
        return WatchSync.snapshot(of: store, ledger: ledger)
    }

    @MainActor
    private func apply(_ command: WatchCommand) {
        guard let store else { return }
        guard store.isLoaded else {
            waiting.append(command)
            return
        }
        let outcome = WatchSync.apply(command, to: store, ledger: &ledger)
        Self.saveLedger(ledger)
        if outcome != .applied { print("Walkies: watch command \(command.action) did nothing: \(outcome)") }
        guard outcome == .applied else { return }
        // The Today screen sets these too when it is on screen; this covers a command that woke the app.
        syncReminders(store)
    }

    @MainActor
    private func syncReminders(_ store: Store) {
        let start = store.state.activeBoutStart
        WalkReminder.sync(start: start, plannedWalkMinutes: start.map { store.plannedBoutMinutes(on: $0) } ?? 0,
                          filling: start.flatMap { store.stampBeingFilled(by: $0) })
        let input = store.dayReminderInput(now: .now)
        DayReminder.sync(DayReminder.reminders(input), calendar: input.calendar)
    }

    // MARK: - Ledger

    private static let ledgerKey = "watchLedger"
    /// The last snapshot sent to wake the complication, so an unchanged face isn't woken again.
    private static let faceKey = "watchFaceSnapshot"

    private static func loadLedger() -> WatchLedger {
        WatchSync.decode(WatchLedger.self, from: UserDefaults.standard.data(forKey: ledgerKey)) ?? WatchLedger()
    }

    private static func saveLedger(_ ledger: WatchLedger) {
        UserDefaults.standard.set(WatchSync.encode(ledger), forKey: ledgerKey)
    }

    // MARK: - WCSessionDelegate (called off the main thread)

    func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) {
        if let error { print("Walkies: watch link didn't start: \(error)") }
        DispatchQueue.main.async {
            self.lastSent = nil
            self.push()
        }
    }

    func sessionWatchStateDidChange(_ session: WCSession) {
        DispatchQueue.main.async {
            self.lastSent = nil
            self.push()
        }
    }

    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) {
        // The watch was switched: start again with the new one.
        session.activate()
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any],
                 replyHandler: @escaping ([String: Any]) -> Void) {
        let command = WatchSync.decode(WatchCommand.self, from: message[WatchSync.commandKey])
        DispatchQueue.main.async {
            if let command { self.apply(command) }
            // Every message is answered with the latest snapshot, so the watch catches up at once.
            guard let snapshot = self.currentSnapshot(), let data = WatchSync.encode(snapshot) else {
                return replyHandler([:])
            }
            replyHandler([WatchSync.snapshotKey: data])
            self.push()
        }
    }

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        guard let command = WatchSync.decode(WatchCommand.self, from: userInfo[WatchSync.commandKey]) else { return }
        DispatchQueue.main.async {
            self.apply(command)
            self.push()
        }
    }
}
