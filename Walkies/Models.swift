import Foundation

struct Bout: Codable, Identifiable, Hashable {
    var id = UUID()
    var start: Date
    var end: Date

    var minutes: Double { max(0, end.timeIntervalSince(start) / 60) }

    /// Minutes walked across these walks, with time that two walks share counted once, so a walk
    /// logged by hand over a timed one adds nothing twice. Time after `until`, if given, is left out.
    /// Every walked total in the app comes from here.
    static func coveredMinutes(_ bouts: [Bout], until: Date? = nil) -> Double {
        newMinutes(bouts, until: until).reduce(0) { $0 + $1.added }
    }

    /// The walks in start order, each with the minutes it adds to the ones before it. A walk lying
    /// wholly inside earlier ones adds nothing. Time after `until`, if given, adds nothing.
    static func newMinutes(_ bouts: [Bout], until: Date? = nil) -> [(bout: Bout, added: Double)] {
        var reach = Date.distantPast
        return bouts.sorted { ($0.start, $0.id.uuidString) < ($1.start, $1.id.uuidString) }.map { bout in
            let end = until.map { min(bout.end, $0) } ?? bout.end
            let from = max(bout.start, reach)
            reach = max(reach, end)
            return (bout, max(0, end.timeIntervalSince(from) / 60))
        }
    }
}

struct DayRecord: Codable, Identifiable, Hashable {
    /// Start of the calendar day this record covers.
    var date: Date
    var planDay: Int
    var bouts: [Bout] = []
    /// Answer from that morning's check-in. Nil on the very first day.
    var soreAtCheckIn: Bool?
    /// Her daily limit as it stood on this day, in minutes. Kept on the day so changing the limit
    /// later never re-scores a day already walked. Optional so files saved before this existed still load.
    var limitMinutes: Int?
    /// True when setting a limit, not a walk, is what filled this day's card. Such a card still
    /// follows a change of limit that day. Optional so files saved before this existed still load.
    var filledByLimit: Bool?

    var id: Date { date }
    var plan: DayPlan { Plan.plan(for: planDay, limit: limitMinutes) }
    /// True when this day's target was set by her limit, so the plan day stays put after it.
    var limitHolds: Bool { Plan.isHeld(day: planDay, limit: limitMinutes) }
    /// The day's walked minutes. How they were split into walks makes no difference, and time two walks share counts once.
    var minutes: Double { Bout.coveredMinutes(bouts) }
    var targetMet: Bool { minutes >= Double(plan.totalMinutes) * Progression.targetTolerance }
}

struct GameState: Codable {
    var days: [DayRecord] = []
    var activeBoutStart: Date?
    /// Suggested walks the user has already answered, so they aren't offered again.
    /// Optional so files saved before this existed still load.
    var answeredSuggestions: [DateInterval]?
    /// The most minutes a day she wants the plan to ask for. Nil means no limit.
    /// Optional so files saved before this existed still load.
    var dailyLimitMinutes: Int?
    /// The look chosen on this phone, as a `Look` raw value. Nil means the first look, pink gingham.
    /// Optional so files saved before this existed still load; a string so an unknown value can't stop a load.
    var look: String?
    /// Identifier of the time zone the days were recorded in, e.g. "America/New_York". Written on
    /// every save, so a file opened in another zone can have its days moved to the same calendar
    /// dates there. Optional so files saved before this existed still load.
    var timeZone: String?
    /// True when she turned the day reminders off. Nil means on.
    /// Optional so files saved before this existed still load.
    var remindersOff: Bool?
    /// The hour she wants the day's walking done by, 19...23. Nil means 21.
    /// Optional so files saved before this existed still load.
    var finishByHour: Int?
    /// When the timer was last started, stopped or discarded, as of the tap that did it. A watch tap
    /// from before it reached the phone late, so it does nothing. Optional so older files still load.
    var timerChangedAt: Date?
}
