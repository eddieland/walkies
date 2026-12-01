import Foundation

/// Pure game rules. No I/O here so it stays easy to test.
enum Progression {
    /// 90% of the target counts as done, so a bout cut short by a meeting doesn't stall you.
    static let targetTolerance = 0.9

    static let xpPerMinute = 2
    static let fullBoutBonus = 25
    static let dailyTargetBonus = 100
    static let xpPerLevel = 500

    /// Plan day for today, decided at the morning check-in.
    /// - Parameters:
    ///   - last: the most recent day with a record (nil on first launch)
    ///   - daysSinceLast: calendar days between that record and today
    ///   - sore: answer to "any ache in your shins or feet that's still there this morning?"
    static func planDay(after last: DayRecord?, daysSinceLast: Int, sore: Bool) -> Int {
        guard let last else { return 1 }
        if last.limitHolds { return last.planDay }  // at her own limit: stay until she changes it
        if sore { return last.planDay }             // repeat the day
        if daysSinceLast > 1 { return last.planDay } // skipped a day: hold
        return last.targetMet ? last.planDay + 1 : last.planDay
    }

    /// Why today repeats the previous plan day, for telling her the true cause.
    enum RepeatReason: Equatable {
        case sore, skippedDay, missedTarget
    }

    /// The cause of a repeated day, in the same order `planDay(after:daysSinceLast:sore:)` decides it.
    /// Nil when today isn't a repeat, when no cause still holds (a late walk filled the earlier card),
    /// or when the plan has stopped growing (at the cap or at her own limit) and a repeat changes nothing.
    /// - Parameter daysBetween: calendar days from the previous record to today
    static func repeatReason(today: DayRecord, previous: DayRecord?, daysBetween: Int) -> RepeatReason? {
        guard let previous, today.planDay == previous.planDay else { return nil }
        // At the cap a repeat is the same target as moving up, so there is nothing to explain.
        if Plan.phase(for: today.planDay) == .steady { return nil }
        // A day held at her limit would have repeated whatever she answered. And when today is held
        // (the limit was set or lowered since), its target is the limit whether it repeats or not.
        if previous.limitHolds || today.limitHolds { return nil }
        if today.soreAtCheckIn == true { return .sore }
        if daysBetween > 1 { return .skippedDay }
        return previous.targetMet ? nil : .missedTarget
    }

    /// A timer is treated as forgotten once it runs past this, or past twice the planned walk if that's longer.
    static let timerReviewFloorMinutes = 90.0

    /// True when a stopped timer is implausible and the app should ask before crediting it.
    static func timerNeedsReview(elapsedMinutes: Double, plannedWalkMinutes: Int, startedOnEarlierDay: Bool) -> Bool {
        if startedOnEarlierDay { return true }
        return elapsedMinutes > timerReviewMinutes(plannedWalkMinutes: plannedWalkMinutes)
    }

    /// How long a timer may run before it looks forgotten: the floor, or twice the planned walk if that's longer.
    static func timerReviewMinutes(plannedWalkMinutes: Int) -> Double {
        max(timerReviewFloorMinutes, Double(plannedWalkMinutes) * 2)
    }

    static func xp(for day: DayRecord) -> Int {
        let fullBout = Double(day.plan.boutMinutes) * targetTolerance
        var xp = 0
        for bout in day.bouts {
            xp += Int(bout.minutes) * xpPerMinute
            if bout.minutes >= fullBout { xp += fullBoutBonus }
        }
        if day.targetMet { xp += dailyTargetBonus }
        return xp
    }

    static func totalXP(_ days: [DayRecord]) -> Int {
        days.reduce(0) { $0 + xp(for: $1) }
    }

    static func level(forXP xp: Int) -> Int { xp / xpPerLevel + 1 }

    /// Consecutive calendar days with the target met, counting back from today.
    /// An unfinished today doesn't break the streak.
    static func streak(_ days: [DayRecord], today: Date, calendar: Calendar = .current) -> Int {
        var metByDay: [Date: Bool] = [:]
        for day in days {
            metByDay[calendar.startOfDay(for: day.date)] = day.targetMet
        }
        var cursor = calendar.startOfDay(for: today)
        var count = metByDay[cursor] == true ? 1 : 0
        while let previous = calendar.date(byAdding: .day, value: -1, to: cursor),
              metByDay[previous] == true {
            count += 1
            cursor = previous
        }
        return count
    }
}
