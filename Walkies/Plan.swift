import Foundation

/// One day's target: a total, split into walks of equal length.
struct DayPlan: Codable, Hashable {
    let day: Int
    let totalMinutes: Int
    let bouts: Int
    let note: String?

    /// Length of one walk, rounded up so the walks never add up to less than the total.
    var boutMinutes: Int { (totalMinutes + bouts - 1) / bouts }
}

extension DayPlan {
    /// "three 30-minute walks", "one 20-minute walk". The plan pill and the day reminders share it.
    var walksPhrase: String {
        let count = Self.spellOut.string(from: bouts as NSNumber) ?? "\(bouts)"
        return "\(count) \(boutMinutes)-minute \(bouts == 1 ? "walk" : "walks")"
    }

    /// "1 minute", "15 minutes", "1 hour", "4 hours". Other lengths stay in minutes ("150 minutes").
    static func length(_ minutes: Int) -> String {
        if minutes == 1 { return "1 minute" }
        guard minutes >= 60, minutes % 60 == 0 else { return "\(minutes) minutes" }
        return minutes == 60 ? "1 hour" : "\(minutes / 60) hours"
    }

    /// English, like every other string in the app, whatever the phone's language.
    private static let spellOut: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.numberStyle = .spellOut
        return formatter
    }()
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
        /// At her own daily limit. The target and the plan day stay here until she changes the limit.
        case held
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
        /// The limit was changed after the card was filled, so the next card has this total.
        case total(minutes: Int)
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

    /// The shortest walk a daily limit will split a day into.
    static let shortestLimitedBoutMinutes = 15

    /// A limit only counts when it is below the most the programme ever asks for.
    private func effective(_ limit: Int?) -> Int? {
        let most = max(capMinutes, table.map(\.totalMinutes).max() ?? 0)
        guard let limit, limit < most else { return nil }
        return max(limit, 1)
    }

    /// True when her daily limit sets the day's target: the day asks for the limit or more.
    /// A held day does not advance, so taking the limit off later carries on from this day
    /// instead of jumping to wherever the day count had run to.
    func isHeld(day: Int, limit: Int?) -> Bool {
        guard let limit = effective(limit) else { return false }
        return limit <= plan(for: day).totalMinutes
    }

    /// The day's plan under a daily limit: the lesser total, in no more walks than the day had.
    /// It takes the most walks that are each at least `shortestLimitedBoutMinutes` and split the
    /// total evenly, so "three 30-minute walks" is never "four 22-minute walks".
    /// A held day has no note: the note belongs to one day of the programme, and a held day
    /// comes round every day for as long as the limit stays.
    func plan(for day: Int, limit: Int?) -> DayPlan {
        let full = plan(for: day)
        guard let limit = effective(limit), limit <= full.totalMinutes else { return full }
        guard limit < full.totalMinutes else {
            return DayPlan(day: full.day, totalMinutes: full.totalMinutes, bouts: full.bouts, note: nil)
        }
        let most = max(1, min(full.bouts, limit / Self.shortestLimitedBoutMinutes))
        let bouts = (1...most).last { limit % $0 == 0 } ?? 1
        return DayPlan(day: full.day, totalMinutes: limit, bouts: bouts, note: nil)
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

    func phase(for day: Int, limit: Int? = nil) -> Phase {
        let day = max(day, 1)
        if isHeld(day: day, limit: limit) { return .held }
        if day <= table.count { return .buildUp(day: day, of: table.count) }
        return day >= firstSteadyDay ? .steady : .ramp
    }

    /// What comes after a full card on the given day.
    func next(after day: Int, limit: Int? = nil) -> Next {
        let day = min(max(day, 1), Int.max - 1)
        // A day held at her limit is done again, whatever the programme has after it.
        if isHeld(day: day, limit: limit) { return .same }
        if day < table.count { return .tableDay(day + 1) }
        let today = plan(for: day, limit: limit), tomorrow = plan(for: day + 1, limit: limit)
        if phase(for: day + 1, limit: limit) == .steady {
            // A table that ends on the cap has nothing bigger to promise either.
            return tomorrow.totalMinutes == today.totalMinutes ? .same : .reachesCap(minutes: tomorrow.totalMinutes)
        }
        return .adds(minutes: tomorrow.totalMinutes - today.totalMinutes, finishedTable: day == table.count)
    }

    /// What comes after a full card on a day walked under one limit when the next day will be
    /// under another. With the same limit both days this is `next(after:limit:)`.
    func next(after day: Int, limit: Int?, nextLimit: Int?) -> Next {
        guard limit != nextLimit else { return next(after: day, limit: limit) }
        let day = min(max(day, 1), Int.max - 1)
        // A held day does not advance, so the next card is the same day under the new limit.
        let nextDay = isHeld(day: day, limit: limit) ? day : day + 1
        let today = plan(for: day, limit: limit), tomorrow = plan(for: nextDay, limit: nextLimit)
        return tomorrow.totalMinutes == today.totalMinutes ? .same : .total(minutes: tomorrow.totalMinutes)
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

    /// The daily limits she can pick from, in minutes. All are below the programme's cap.
    static let limitChoices = [20, 30, 45, 60, 90, 120, 150, 180]

    static func plan(for day: Int, limit: Int? = nil) -> DayPlan { current.plan(for: day, limit: limit) }
    static func phase(for day: Int, limit: Int? = nil) -> Programme.Phase { current.phase(for: day, limit: limit) }
    static func next(after day: Int, limit: Int? = nil) -> Programme.Next { current.next(after: day, limit: limit) }
    static func next(after day: Int, limit: Int?, nextLimit: Int?) -> Programme.Next {
        current.next(after: day, limit: limit, nextLimit: nextLimit)
    }
    static func isHeld(day: Int, limit: Int?) -> Bool { current.isHeld(day: day, limit: limit) }

    /// Where the day sits, in the words the plan pill and the watch use: "Day 5 of 7" in the build-up,
    /// "Day 9" while the target still grows, "Full plan" at the cap, "Your limit" when her limit sets it.
    static func dayLabel(planDay: Int, limit: Int?) -> String {
        switch phase(for: planDay, limit: limit) {
        // Held at her own limit, the day number stops meaning anything: the limit sets the card.
        case .held: "Your limit"
        case .buildUp(let number, let count): "Day \(number) of \(count)"
        // Past the table the day number still names the target, but there is no total to count against.
        case .ramp: "Day \(planDay)"
        // At the cap every day is the same, so a day number would only be a tally.
        case .steady: "Full plan"
        }
    }
}

extension DayRecord {
    /// The plan pill's first half for this day: "Day 5 of 7", "Day 9", "Full plan" or "Your limit".
    var dayLabel: String { Plan.dayLabel(planDay: planDay, limit: limitMinutes) }
}
