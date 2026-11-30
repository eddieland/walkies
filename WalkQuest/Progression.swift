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
    ///   - sore: answer to "any shin, arch or heel ache still there this morning?"
    static func planDay(after last: DayRecord?, daysSinceLast: Int, sore: Bool) -> Int {
        guard let last else { return 1 }
        if sore { return last.planDay }             // repeat the day
        if daysSinceLast > 1 { return last.planDay } // skipped a day: hold
        return last.targetMet ? last.planDay + 1 : last.planDay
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
