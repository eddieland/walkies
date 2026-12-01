import Foundation
import UserNotifications

/// Two local notifications for a walk that is being timed: one when it reaches its planned
/// length, and one when the timer has run so long it looks forgotten.
enum WalkReminder {
    struct Reminder: Equatable {
        let id: String
        let fireDate: Date
        let title: String
        let body: String
    }

    static let plannedLengthID = "walk.plannedLength"
    static let stillRunningID = "walk.stillRunning"
    static let ids = [plannedLengthID, stillRunningID]

    /// The reminders still to come for a timer started at `start`. One whose time has passed is
    /// left out, so opening the app late in a walk doesn't fire it at once. Pure: no clock, no I/O.
    static func reminders(start: Date, plannedWalkMinutes: Int, now: Date) -> [Reminder] {
        let planned = max(plannedWalkMinutes, 1)
        // The same point at which Stop starts asking whether the timer was forgotten.
        let review = Progression.timerReviewMinutes(plannedWalkMinutes: planned)
        return [
            Reminder(id: plannedLengthID,
                     fireDate: start.addingTimeInterval(Double(planned) * 60),
                     title: planned == 1 ? "That's your 1 minute." : "That's your \(planned) minutes.",
                     body: "Stop the walk when you're done."),
            Reminder(id: stillRunningID,
                     fireDate: start.addingTimeInterval(review * 60),
                     title: "Your walk timer is still running.",
                     body: "Open Walkies to stop it or set the right length."),
        ].filter { $0.fireDate > now }
    }

    /// Asks to send notifications. iOS shows the question once; later calls return the earlier answer.
    static func askPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    /// Makes the pending reminders match the timer: both set for a running one, none without.
    /// Without permission iOS drops the requests, which is the wanted result.
    static func sync(start: Date?, plannedWalkMinutes: Int, now: Date = .now) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ids)
        guard let start else {
            center.removeDeliveredNotifications(withIdentifiers: ids)
            return
        }
        for reminder in reminders(start: start, plannedWalkMinutes: plannedWalkMinutes, now: now) {
            let content = UNMutableNotificationContent()
            content.title = reminder.title
            content.body = reminder.body
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(
                timeInterval: max(1, reminder.fireDate.timeIntervalSince(now)), repeats: false)
            center.add(UNNotificationRequest(identifier: reminder.id, content: content, trigger: trigger))
        }
    }
}
