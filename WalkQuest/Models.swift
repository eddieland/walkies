import Foundation

struct Bout: Codable, Identifiable, Hashable {
    var id = UUID()
    var start: Date
    var end: Date

    var minutes: Double { max(0, end.timeIntervalSince(start) / 60) }
}

struct DayRecord: Codable, Identifiable, Hashable {
    /// Start of the calendar day this record covers.
    var date: Date
    var planDay: Int
    var bouts: [Bout] = []
    /// Answer from that morning's check-in. Nil on the very first day.
    var soreAtCheckIn: Bool?

    var id: Date { date }
    var plan: DayPlan { Plan.plan(for: planDay) }
    var minutes: Double { bouts.reduce(0) { $0 + $1.minutes } }
    var targetMet: Bool { minutes >= Double(plan.totalMinutes) * Progression.targetTolerance }
}

struct GameState: Codable {
    var days: [DayRecord] = []
    var activeBoutStart: Date?
    /// Suggested walks the user has already answered, so they aren't offered again.
    /// Optional so files saved before this existed still load.
    var answeredSuggestions: [DateInterval]?
}
