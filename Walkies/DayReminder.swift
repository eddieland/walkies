import Foundation
import UserNotifications

/// Local notifications about the day: a morning line with the day's target on a day the app has
/// not been opened, one nudge at midday, and one warning before it gets too late to finish.
/// A pure rule gives the times and words; a thin scheduler sets and clears them.
enum DayReminder {
    static let morningHour = 8
    static let nudgeHour = 13
    static let defaultFinishByHour = 21
    static let finishByChoices = [19, 20, 21, 22, 23]
    /// Offsets 0...3 from today. The last morning line is the sign-off.
    static let daysAhead = 3
    /// Allowed between walks still to do.
    static let restMinutes = 10
    /// How long before the last possible start the warning fires.
    static let headsUpMinutes = 30
    static let nudgeGapAfterWalkMinutes = 90
    static let nudgeGapBeforeWarningMinutes = 60
    /// The nudge and the warning are set for today and tomorrow only.
    static let lastNudgeOffset = 1

    struct Input: Equatable {
        var days: [DayRecord]
        /// When the running timer started, if one is running. It withholds only its own day's nudge and warning.
        var activeBoutStart: Date?
        var dailyLimitMinutes: Int?
        /// Nil means reminders are off.
        var finishByHour: Int?
        var now: Date
        var calendar: Calendar
    }

    struct Reminder: Equatable {
        let id: String
        let fireDate: Date
        let title: String
        let body: String
        let sound: Bool
    }

    static func morningID(_ offset: Int) -> String { "day.morning.\(offset)" }
    static func nudgeID(_ offset: Int) -> String { "day.nudge.\(offset)" }
    static func lowTimeID(_ offset: Int) -> String { "day.lowTime.\(offset)" }

    /// Every id this file ever sets, so a sync can clear them all.
    static let ids: [String] = (0...daysAhead).map(morningID)
        + (0...lastNudgeOffset).map(nudgeID) + (0...lastNudgeOffset).map(lowTimeID)

    /// "9 pm", "7:10 pm". English, like every other string in the app.
    static func clock(_ minuteOfDay: Int) -> String {
        let hour = minuteOfDay / 60 % 24, minute = minuteOfDay % 60
        let shown = hour % 12 == 0 ? 12 : hour % 12
        let half = hour < 12 ? "am" : "pm"
        return minute == 0 ? "\(shown) \(half)" : "\(shown):\(minute < 10 ? "0" : "")\(minute) \(half)"
    }

    /// What a day asks for, as far as can be known before its check-in.
    private struct Target {
        /// The plan the words use: the record's, or the one a "feeling fine" answer would give.
        let plan: DayPlan
        /// The plan a "sore" answer would give, when that differs. Nil when the target is certain.
        let ifSore: DayPlan?
        let record: DayRecord?

        var title: String {
            "Today: \(plan.walksPhrase)\(ifSore == nil ? "" : " if your legs feel fine")."
        }

        /// The latest minute of the day the walks still to do can start and fit before the finish-by
        /// hour, with a rest between them. An uncertain day takes the earlier of its two answers.
        func lastStart(walked: Int, finishByHour: Int) -> Int {
            [plan, ifSore].compactMap { $0 }.map { plan in
                let left = max(1, plan.totalMinutes - walked)
                let walks = (left + plan.boutMinutes - 1) / plan.boutMinutes
                return finishByHour * 60 - left - restMinutes * (walks - 1)
            }.min() ?? 0
        }
    }

    /// The reminders still to come. Pure: no clock, no I/O.
    static func reminders(_ input: Input) -> [Reminder] {
        guard let finishByHour = input.finishByHour,
              let latest = input.days.max(by: { $0.date < $1.date }) else { return [] }
        let calendar = input.calendar
        let today = calendar.startOfDay(for: input.now)
        var found: [Reminder] = []

        for offset in 0...daysAhead {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today).map(calendar.startOfDay(for:)),
                  let target = target(on: day, latest: latest, input: input) else { continue }
            func time(_ minuteOfDay: Int) -> Date? {
                let minute = max(0, minuteOfDay)
                return calendar.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: day)
            }
            let plan = target.plan, record = target.record

            // Morning: only on a day the app has not been opened, where the target has not been seen.
            if record == nil, let at = time(morningHour * 60) {
                if offset == daysAhead {
                    found.append(Reminder(
                        id: morningID(offset), fireDate: at, title: "Your stamp card is still here.",
                        body: "It's \(plan.walksPhrase) whenever you're ready. Walkies will stay quiet until you open it.",
                        sound: false))
                } else {
                    let body = target.ifSore != nil ? "One question sets today's card."
                        : plan.bouts == 1 ? "One question starts today's card."
                        : "\(DayPlan.length(plan.totalMinutes)) in all. One question starts today's card."
                    found.append(Reminder(id: morningID(offset), fireDate: at, title: target.title, body: body, sound: false))
                }
            }

            // A full card, or a walk being timed that started on this day, needs neither of the other two.
            let timerRunsThisDay = input.activeBoutStart.map { calendar.startOfDay(for: $0) == day } ?? false
            guard offset <= lastNudgeOffset, record?.targetMet != true, !timerRunsThisDay else { continue }

            // One warning a day: its time counts only the minutes walked up to it, so a walk taken
            // because of the warning does not bring a second one. Minutes count the same whether
            // they came in one walk or several, including the part of a walk still going at that time.
            // Each pass can only move the time later, so this settles.
            let walks = (record?.bouts ?? []).sorted { $0.end < $1.end }
            var walked = 0.0
            var lastStart = target.lastStart(walked: 0, finishByHour: finishByHour)
            while let fire = time(lastStart - headsUpMinutes) {
                let upToFire = Bout.coveredMinutes(walks, until: fire)
                let later = target.lastStart(walked: Int(upToFire), finishByHour: finishByHour)
                walked = upToFire
                guard later > lastStart else { break }
                lastStart = later
            }
            let warningMinute = lastStart - headsUpMinutes
            let finishBy = clock(finishByHour * 60)
            if let at = time(warningMinute) {
                if record != nil {
                    let left = max(1, plan.totalMinutes - Int(walked))
                    found.append(Reminder(
                        id: lowTimeID(offset), fireDate: at, title: "\(DayPlan.length(left)) left on today's card.",
                        body: "Start by \(clock(lastStart)) and it still fits before \(finishBy).", sound: true))
                } else {
                    let what = target.ifSore == nil ? DayPlan.length(plan.totalMinutes) : "today's walks"
                    found.append(Reminder(
                        id: lowTimeID(offset), fireDate: at, title: "Nothing on today's card yet.",
                        body: "Add a walk you've done, or start by \(clock(lastStart)) to fit \(what) in before \(finishBy).",
                        sound: true))
                }
            }

            // Nudge: not soon after a walk, and not when the warning is due within the hour.
            guard warningMinute > nudgeHour * 60 + nudgeGapBeforeWarningMinutes,
                  let at = time(nudgeHour * 60) else { continue }
            if let lastEnd = walks.last?.end,
               lastEnd > at.addingTimeInterval(-Double(nudgeGapAfterWalkMinutes) * 60) { continue }
            let done = Int(record?.minutes ?? 0)
            if done == 0 {
                found.append(Reminder(id: nudgeID(offset), fireDate: at, title: target.title,
                                      body: plan.bouts == 1 ? "Good time for it?" : "Good time for the first?",
                                      sound: false))
            } else {
                found.append(Reminder(id: nudgeID(offset), fireDate: at,
                                      title: "\(done) of \(plan.totalMinutes) minutes walked.",
                                      body: "Good time for the next walk?", sound: false))
            }
        }
        // Nothing fires late or at once.
        return found.filter { $0.fireDate > input.now }
    }

    /// A day with a record has the record's plan. A day without one gets what the check-in would
    /// give: certain when sore and fine lead to the same plan, and the "fine" plan otherwise.
    private static func target(on day: Date, latest: DayRecord, input: Input) -> Target? {
        if let record = input.days.first(where: { $0.date == day }) {
            return Target(plan: record.plan, ifSore: nil, record: record)
        }
        // Counted in calendar dates, not elapsed time: where the clocks go forward at midnight a day
        // starts at 01:00, and the next midnight is only 23 hours on.
        func dayNumber(_ date: Date) -> Int { input.calendar.ordinality(of: .day, in: .era, for: date) ?? 0 }
        let gap = dayNumber(day) - dayNumber(latest.date)
        // A day before the newest record (the clock was set back) has nothing to say.
        guard gap >= 1 else { return nil }
        func plan(sore: Bool) -> DayPlan {
            Plan.plan(for: Progression.planDay(after: latest, daysSinceLast: gap, sore: sore),
                      limit: input.dailyLimitMinutes)
        }
        let fine = plan(sore: false), sore = plan(sore: true)
        let certain = fine.totalMinutes == sore.totalMinutes && fine.bouts == sore.bouts
        return Target(plan: fine, ifSore: certain ? nil : sore, record: nil)
    }

    /// Makes the pending day reminders match the list. Without permission iOS drops them.
    static func sync(_ reminders: [Reminder], calendar: Calendar) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ids)
        center.removeDeliveredNotifications(withIdentifiers: ids)
        for reminder in reminders {
            let content = UNMutableNotificationContent()
            content.title = reminder.title
            content.body = reminder.body
            content.threadIdentifier = "day"
            if reminder.sound { content.sound = .default }
            // Year to minute with no time zone, so the trigger follows the wall clock.
            let at = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: reminder.fireDate)
            center.add(UNNotificationRequest(identifier: reminder.id, content: content,
                                             trigger: UNCalendarNotificationTrigger(dateMatching: at, repeats: false)))
        }
    }
}
