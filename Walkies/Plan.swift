import Foundation

/// One day's target: a total, split into walks of equal length.
struct DayPlan: Codable, Hashable {
    let day: Int
    let totalMinutes: Int
    let bouts: Int
    let note: String?

    var boutMinutes: Int { totalMinutes / bouts }
}

/// A walking programme: a table of opening days, then a ramp that adds a fixed step each day
/// until it reaches a cap, where it holds for good. Day numbers have no upper bound.
/// Nothing outside this file should know the table's length or the ramp's numbers.
struct Programme {
    let name: String
    /// The opening days, in order, numbered from 1.
    let table: [DayPlan]
    /// Minutes added each day once the table has ended.
    let rampStepMinutes: Int
    /// The total the ramp stops at.
    let capMinutes: Int
    /// After the table, a day is split into as few equal walks as fit under this length.
    let longestBoutMinutes: Int

    /// Where a plan day sits in the programme.
    enum Phase: Equatable {
        /// One of the table days, with the table's length for "Day 5 of 7".
        case buildUp(day: Int, of: Int)
        /// Past the table and still growing.
        case ramp
        /// At the cap. Every day from here has the same target.
        case steady
    }

    /// What a full card leads to, for telling her what comes next.
    enum Next: Equatable {
        /// The next day of the table.
        case tableDay(Int)
        /// The total grows. `finishedTable` is true when the day just done was the table's last.
        case adds(minutes: Int, finishedTable: Bool)
        /// The next day is the first one at the cap.
        case reachesCap(minutes: Int)
        /// Already at the cap: the same target again.
        case same
    }

    private var lastTableTotal: Int { table.last?.totalMinutes ?? capMinutes }

    /// The first day whose total has stopped growing. From this day on the programme is steady.
    /// That is the day the ramp reaches the cap, or the table's last day when there is no ramp.
    var firstSteadyDay: Int {
        let toGo = max(0, capMinutes - lastTableTotal)
        // A programme with no step never grows past its table.
        guard rampStepMinutes > 0 else { return table.count }
        return table.count + Int((Double(toGo) / Double(rampStepMinutes)).rounded(.up))
    }

    func plan(for day: Int) -> DayPlan {
        let day = max(day, 1)
        if day <= table.count { return table[day - 1] }
        // Clamped before multiplying, so a very large day number can't overflow.
        let stepsTaken = min(day, firstSteadyDay) - table.count
        let total = min(lastTableTotal + stepsTaken * rampStepMinutes, capMinutes)
        let bouts = max(1, Int((Double(total) / Double(longestBoutMinutes)).rounded(.up)))
        return DayPlan(day: day, totalMinutes: total, bouts: bouts, note: nil)
    }

    func phase(for day: Int) -> Phase {
        let day = max(day, 1)
        if day <= table.count { return .buildUp(day: day, of: table.count) }
        return day >= firstSteadyDay ? .steady : .ramp
    }

    /// What comes after a full card on the given day.
    func next(after day: Int) -> Next {
        let day = min(max(day, 1), Int.max - 1)
        if day < table.count { return .tableDay(day + 1) }
        let today = plan(for: day), tomorrow = plan(for: day + 1)
        if phase(for: day + 1) == .steady {
            // A table that ends on the cap has nothing bigger to promise either.
            return tomorrow.totalMinutes == today.totalMinutes ? .same : .reachesCap(minutes: tomorrow.totalMinutes)
        }
        return .adds(minutes: tomorrow.totalMinutes - today.totalMinutes, finishedTable: day == table.count)
    }
}

enum Plan {
    /// The 7-day build-up from a sedentary start. After it the total grows by 15 minutes a day
    /// up to 4 hours, in walks of 60 minutes or less, and then stays there.
    static let buildUp = Programme(
        name: "Build-up",
        table: [
            DayPlan(day: 1, totalMinutes: 40, bouts: 2, note: nil),
            DayPlan(day: 2, totalMinutes: 60, bouts: 3, note: nil),
            DayPlan(day: 3, totalMinutes: 75, bouts: 3, note: nil),
            DayPlan(day: 4, totalMinutes: 60, bouts: 2, note: "Easy day: let it absorb."),
            DayPlan(day: 5, totalMinutes: 90, bouts: 3, note: nil),
            DayPlan(day: 6, totalMinutes: 120, bouts: 4, note: nil),
            DayPlan(day: 7, totalMinutes: 120, bouts: 3, note: "Add one brisk 10-minute stretch."),
        ],
        rampStepMinutes: 15,
        capMinutes: 240,
        longestBoutMinutes: 60
    )

    /// The programme in use. There is one for now; nothing is stored for it yet.
    static var current: Programme { buildUp }

    static func plan(for day: Int) -> DayPlan { current.plan(for: day) }
    static func phase(for day: Int) -> Programme.Phase { current.phase(for: day) }
    static func next(after day: Int) -> Programme.Next { current.next(after: day) }
}
