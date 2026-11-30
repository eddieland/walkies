import Foundation

/// One day of the build-up plan.
struct DayPlan: Codable, Hashable {
    let day: Int
    let totalMinutes: Int
    let bouts: Int
    let note: String?

    var boutMinutes: Int { totalMinutes / bouts }
}

enum Plan {
    /// The 9-day build-up from a sedentary start.
    static let days: [DayPlan] = [
        DayPlan(day: 1, totalMinutes: 40, bouts: 2, note: nil),
        DayPlan(day: 2, totalMinutes: 60, bouts: 3, note: nil),
        DayPlan(day: 3, totalMinutes: 75, bouts: 3, note: nil),
        DayPlan(day: 4, totalMinutes: 60, bouts: 2, note: "Easy day: let it absorb."),
        DayPlan(day: 5, totalMinutes: 90, bouts: 3, note: nil),
        DayPlan(day: 6, totalMinutes: 120, bouts: 4, note: nil),
        DayPlan(day: 7, totalMinutes: 120, bouts: 3, note: "Add one brisk 10-minute stretch."),
        DayPlan(day: 8, totalMinutes: 150, bouts: 3, note: nil),
        DayPlan(day: 9, totalMinutes: 180, bouts: 3, note: "Add one brisk 10-minute stretch."),
    ]

    /// After day 9, keep adding 15 min/day up to 4 hours, in bouts of 60 min or less.
    static let postPlanStepMinutes = 15
    static let postPlanCapMinutes = 240

    static func plan(for day: Int) -> DayPlan {
        let day = max(day, 1)
        if day <= days.count { return days[day - 1] }
        let last = days[days.count - 1]
        let total = min(last.totalMinutes + (day - days.count) * postPlanStepMinutes, postPlanCapMinutes)
        let bouts = Int((Double(total) / 60).rounded(.up))
        return DayPlan(day: day, totalMinutes: total, bouts: bouts, note: nil)
    }
}
