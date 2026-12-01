import Foundation

/// What the watch-face complication shows at one moment, made from the watch's latest snapshot.
/// Pure, so the rule is tested on the phone; compiled into the phone, the watch app and its widget.
/// The watch app writes the snapshot it shows into the App Group; the widget reads it from there.
struct WatchGlance: Equatable {
    enum State: Equatable {
        /// No snapshot has ever reached the watch.
        case noPhone
        /// The latest snapshot is from an earlier day: today's card hasn't come over yet.
        case notToday
        /// The phone is asking the morning question.
        case checkIn
        /// Today's card.
        case card
    }

    var state: State
    /// Whole minutes walked today, counting a walk being timed up to the moment shown.
    var walkedMinutes: Int
    /// Today's target in minutes. 0 with no card.
    var targetMinutes: Int
    /// When the running timer started, so the face can tick it. Nil with no timer running.
    var timerStart: Date?
    /// The plan pill's words, e.g. "Day 5 of 7". Nil with no card.
    var dayLabel: String?
    /// True once the recorded walks fill the card, as the phone and the watch app say it. A walk
    /// still being timed counts in the minutes but never makes the card done: it may yet be discarded.
    var done: Bool
    var look: Look

    /// How full the gauge is, 0...1.
    var fraction: Double {
        guard targetMinutes > 0 else { return 0 }
        return min(1, Double(walkedMinutes) / Double(targetMinutes))
    }

    init(snapshot: WatchSnapshot?, now: Date, calendar: Calendar = .current) {
        let look = snapshot?.chosenLook ?? .girlyPop
        let timerStart = snapshot?.activeBoutStart
        guard let snapshot else {
            self.init(state: .noPhone, look: look, timerStart: nil)
            return
        }
        guard snapshot.isCurrent(now: now, calendar: calendar) else {
            self.init(state: .notToday, look: look, timerStart: timerStart)
            return
        }
        guard let today = snapshot.today else {
            self.init(state: snapshot.checkIn != nil ? .checkIn : .notToday, look: look, timerStart: timerStart)
            return
        }
        let minutes = snapshot.minutes(now: now, calendar: calendar)
        let target = today.plan.totalMinutes
        self.init(state: .card, look: look, timerStart: timerStart, walkedMinutes: Int(minutes),
                  targetMinutes: target, dayLabel: snapshot.dayLabel ?? today.dayLabel,
                  done: today.targetMet)
    }

    init(state: State, look: Look, timerStart: Date?, walkedMinutes: Int = 0, targetMinutes: Int = 0,
         dayLabel: String? = nil, done: Bool = false) {
        self.state = state
        self.look = look
        self.timerStart = timerStart
        self.walkedMinutes = walkedMinutes
        self.targetMinutes = targetMinutes
        self.dayLabel = dayLabel
        self.done = done
    }

    /// The App Group the watch app and its widget share, and the key the shown snapshot is kept under.
    static let appGroup = "group.com.eddieland.walkies"
    static let snapshotKey = "shownSnapshot"

    /// True when the face would show something else for `new` than for `old`, so the phone should
    /// wake the watch to redraw it rather than wait for the app to be opened.
    static func differs(_ old: WatchSnapshot?, _ new: WatchSnapshot?, now: Date, calendar: Calendar = .current) -> Bool {
        WatchGlance(snapshot: old, now: now, calendar: calendar) != WatchGlance(snapshot: new, now: now, calendar: calendar)
    }

    /// How far ahead a running timer's minutes are drawn. The widget asks again after that.
    static let timerHorizon = 60

    /// The moments the complication should redraw by itself, starting with `now`: each time a running
    /// timer passes a whole minute (for the next hour), and the next midnight, when the card goes stale.
    static func timeline(for snapshot: WatchSnapshot?, now: Date, calendar: Calendar = .current) -> [Date] {
        var dates = [now]
        if let start = snapshot?.activeBoutStart {
            let ran = max(0, now.timeIntervalSince(start))
            let next = Int(ran / 60) + 1
            dates += (next..<(next + timerHorizon)).map { start.addingTimeInterval(Double($0) * 60) }
        }
        if let midnight = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) {
            dates.append(midnight)
        }
        return Array(Set(dates)).sorted()
    }

    /// When the widget should ask for a new timeline: after the last minute drawn for a running timer,
    /// so its minutes keep counting past the hour. Nil means once the timeline runs out.
    static func renewal(for snapshot: WatchSnapshot?, now: Date) -> Date? {
        guard let start = snapshot?.activeBoutStart else { return nil }
        let next = Int(max(0, now.timeIntervalSince(start)) / 60) + 1
        return start.addingTimeInterval(Double(next + timerHorizon - 1) * 60)
    }
}
