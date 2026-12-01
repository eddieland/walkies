import XCTest
@testable import Walkies

final class DayReminderTests: XCTestCase {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    private let base = Date(timeIntervalSince1970: 1_800_000_000)

    /// A time on the day `day` days from the base day.
    private func at(_ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
        calendar.date(byAdding: .day, value: day, to: calendar.startOfDay(for: base))!
            .addingTimeInterval(Double(hour * 60 + minute) * 60)
    }

    /// A walk that starts at the given time.
    private func walk(_ day: Int, _ hour: Int, _ minute: Int = 0, minutes: Int) -> Bout {
        Bout(start: at(day, hour, minute), end: at(day, hour, minute).addingTimeInterval(Double(minutes) * 60))
    }

    private func record(_ day: Int, planDay: Int, _ walks: [Bout] = [], limit: Int? = nil) -> DayRecord {
        DayRecord(date: at(day), planDay: planDay, bouts: walks, soreAtCheckIn: false, limitMinutes: limit)
    }

    /// A card filled with its planned walks, one every two hours from 07:00.
    private func full(_ day: Int, planDay: Int, limit: Int? = nil) -> DayRecord {
        let plan = Plan.plan(for: planDay, limit: limit)
        let walks = (0..<plan.bouts).map { walk(day, 7 + $0 * 2, minutes: plan.boutMinutes) }
        return record(day, planDay: planDay, walks, limit: limit)
    }

    private func input(_ days: [DayRecord], now: Date, finishBy: Int? = 21, timer: Date? = nil,
                       limit: Int? = nil) -> DayReminder.Input {
        DayReminder.Input(days: days, activeBoutStart: timer, dailyLimitMinutes: limit,
                          finishByHour: finishBy, now: now, calendar: calendar)
    }

    /// The reminders for an input, by id.
    private func found(_ days: [DayRecord], now: Date, finishBy: Int? = 21, timer: Date? = nil,
                       limit: Int? = nil) -> [String: DayReminder.Reminder] {
        let list = DayReminder.reminders(input(days, now: now, finishBy: finishBy, timer: timer, limit: limit))
        return Dictionary(list.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    // MARK: - Nothing at all

    func testOffGivesNothing() {
        XCTAssertEqual(DayReminder.reminders(input([record(0, planDay: 5)], now: at(0, 7), finishBy: nil)), [])
    }

    func testNoDaysGivesNothing() {
        XCTAssertEqual(DayReminder.reminders(input([], now: at(0, 7))), [])
    }

    // MARK: - Morning

    func testACheckedInTodayHasNoMorningLine() {
        let all = found([record(0, planDay: 5)], now: at(0, 6))
        XCTAssertNil(all["day.morning.0"])
        for offset in 1...3 {
            XCTAssertEqual(all["day.morning.\(offset)"]?.fireDate, at(offset, 8), "offset \(offset)")
        }
    }

    func testAnUncheckedTodayGetsAMorningLineBeforeEight() {
        XCTAssertEqual(found([record(-1, planDay: 5)], now: at(0, 7))["day.morning.0"]?.fireDate, at(0, 8))
        XCTAssertNil(found([record(-1, planDay: 5)], now: at(0, 8))["day.morning.0"])
    }

    func testMorningWordsForACertainTarget() {
        let morning = found([record(-1, planDay: 5)], now: at(0, 7))["day.morning.0"]
        XCTAssertEqual(morning?.title, "Today: three 30-minute walks.")
        XCTAssertEqual(morning?.body, "90 minutes in all. One question starts today's card.")
    }

    func testMorningWordsAfterAFullCardSayIfYourLegsFeelFine() {
        let morning = found([full(0, planDay: 5)], now: at(0, 18))["day.morning.1"]
        XCTAssertEqual(morning?.title, "Today: four 30-minute walks if your legs feel fine.")
        XCTAssertEqual(morning?.body, "One question sets today's card.")
    }

    func testAtTheCapAndAtALimitTheTargetIsCertain() {
        let steady = Plan.current.firstSteadyDay
        let atCap = found([full(0, planDay: steady)], now: at(0, 18))["day.morning.1"]
        XCTAssertEqual(atCap?.title, "Today: four 60-minute walks.")
        XCTAssertEqual(atCap?.body, "4 hours in all. One question starts today's card.")

        let held = full(0, planDay: 5, limit: 60)
        XCTAssertTrue(held.targetMet)
        XCTAssertTrue(held.limitHolds)
        let atLimit = found([held], now: at(0, 18), limit: 60)["day.morning.1"]
        XCTAssertEqual(atLimit?.title, "Today: three 20-minute walks.")
        XCTAssertEqual(atLimit?.body, "1 hour in all. One question starts today's card.")
    }

    func testFromTheSecondUnopenedDayTheTargetIsTheHeldDay() {
        let today = full(0, planDay: 5)
        let all = found([today], now: at(0, 18))
        let held = Plan.plan(for: Progression.planDay(after: today, daysSinceLast: 2, sore: false))
        XCTAssertEqual(held.day, 5)
        XCTAssertEqual(all["day.morning.2"]?.title, "Today: \(held.walksPhrase).")
        XCTAssertEqual(all["day.morning.2"]?.title, "Today: three 30-minute walks.")
        XCTAssertEqual(all["day.morning.2"]?.body, "90 minutes in all. One question starts today's card.")
    }

    /// Where the clocks go forward at midnight the day starts at 01:00, and the next midnight is
    /// 23 hours later. That is still one day on, not none.
    func testADayWhoseMidnightIsSkippedStillCountsAsOneDay() throws {
        for (zone, month, day) in [("America/Santiago", 9, 5), ("Asia/Beirut", 3, 28)] {
            var local = Calendar(identifier: .gregorian)
            local.timeZone = try XCTUnwrap(TimeZone(identifier: zone))
            let start = local.startOfDay(for: try XCTUnwrap(
                local.date(from: DateComponents(year: 2027, month: month, day: day, hour: 12))))
            XCTAssertEqual(local.component(.hour, from: start), 1, "\(zone): midnight is skipped on this day")
            let plan = Plan.plan(for: 5)
            let walks = (0..<plan.bouts).map { index -> Bout in
                let begin = start.addingTimeInterval(Double(6 + index * 2) * 3600)
                return Bout(start: begin, end: begin.addingTimeInterval(Double(plan.boutMinutes) * 60))
            }
            let today = DayRecord(date: start, planDay: 5, bouts: walks, soreAtCheckIn: false, limitMinutes: nil)
            let list = DayReminder.reminders(DayReminder.Input(
                days: [today], activeBoutStart: nil, dailyLimitMinutes: nil, finishByHour: 21,
                now: start.addingTimeInterval(17 * 3600), calendar: local))
            let all = Dictionary(list.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            XCTAssertEqual(all["day.morning.1"]?.title, "Today: four 30-minute walks if your legs feel fine.", zone)
            XCTAssertEqual(all["day.morning.1"]?.fireDate,
                           local.date(from: DateComponents(year: 2027, month: month, day: day + 1, hour: 8)), zone)
            XCTAssertNotNil(all["day.nudge.1"], zone)
            XCTAssertNotNil(all["day.lowTime.1"], zone)
            XCTAssertEqual(all["day.morning.2"]?.title, "Today: three 30-minute walks.", zone)
            XCTAssertEqual(all["day.morning.3"]?.title, "Your stamp card is still here.", zone)
        }
    }

    func testTheLastMorningLineSignsOff() {
        let all = found([record(0, planDay: 5)], now: at(0, 6))
        XCTAssertEqual(all["day.morning.3"]?.title, "Your stamp card is still here.")
        XCTAssertEqual(all["day.morning.3"]?.body,
                       "It's three 30-minute walks whenever you're ready. Walkies will stay quiet until you open it.")
        XCTAssertTrue(all["day.morning.3"]?.body.contains("stay quiet") ?? false)
        XCTAssertEqual(all["day.morning.3"]?.fireDate, at(3, 8))
        for id in all.keys {
            XCTAssertLessThanOrEqual(Int(id.split(separator: ".").last ?? "") ?? 99, 3, id)
        }
        // An unopened today still ends the run on the fourth morning.
        let unopened = found([record(-1, planDay: 5)], now: at(0, 6))
        XCTAssertEqual(unopened["day.morning.2"]?.title, "Today: three 30-minute walks.")
        XCTAssertEqual(unopened["day.morning.3"]?.title, "Your stamp card is still here.")
    }

    func testOneWalkIsSingular() {
        let all = found([record(-1, planDay: 5, limit: 20)], now: at(0, 7), limit: 20)
        XCTAssertEqual(all["day.morning.0"]?.title, "Today: one 20-minute walk.")
        XCTAssertEqual(all["day.morning.0"]?.body, "One question starts today's card.")
        XCTAssertEqual(all["day.nudge.0"]?.title, "Today: one 20-minute walk.")
        XCTAssertEqual(all["day.nudge.0"]?.body, "Good time for it?")
        XCTAssertEqual(all["day.morning.3"]?.body,
                       "It's one 20-minute walk whenever you're ready. Walkies will stay quiet until you open it.")
    }

    // MARK: - Nudge

    func testNudgeOnAnEmptyCardLeadsWithTheTarget() {
        let nudge = found([record(0, planDay: 5)], now: at(0, 9))["day.nudge.0"]
        XCTAssertEqual(nudge?.fireDate, at(0, 13))
        XCTAssertEqual(nudge?.title, "Today: three 30-minute walks.")
        XCTAssertEqual(nudge?.body, "Good time for the first?")

        // Tomorrow has no record, so its nudge leads with the target as well.
        let tomorrow = found([full(0, planDay: 5)], now: at(0, 18))["day.nudge.1"]
        XCTAssertEqual(tomorrow?.fireDate, at(1, 13))
        XCTAssertEqual(tomorrow?.title, "Today: four 30-minute walks if your legs feel fine.")
        XCTAssertEqual(tomorrow?.body, "Good time for the first?")
    }

    func testNudgeAfterSomeWalking() {
        let some = found([record(0, planDay: 5, [walk(0, 9, minutes: 30)])], now: at(0, 10))["day.nudge.0"]
        XCTAssertEqual(some?.title, "30 of 90 minutes walked.")
        XCTAssertEqual(some?.body, "Good time for the next walk?")

        let hour = found([record(0, planDay: 6, [walk(0, 8, 30, minutes: 60)])], now: at(0, 10))["day.nudge.0"]
        XCTAssertEqual(hour?.title, "60 of 120 minutes walked.")

        let walks = [walk(0, 7, minutes: 60), walk(0, 8, 30, minutes: 60), walk(0, 10, minutes: 30)]
        let cap = found([record(0, planDay: Plan.current.firstSteadyDay, walks)], now: at(0, 11))["day.nudge.0"]
        XCTAssertEqual(cap?.title, "150 of 240 minutes walked.")
    }

    func testNoNudgeSoonAfterAWalk() {
        XCTAssertNil(found([record(0, planDay: 5, [walk(0, 11, 30, minutes: 30)])], now: at(0, 12, 5))["day.nudge.0"])
        // Ninety minutes before is not "less than ninety".
        XCTAssertNotNil(found([record(0, planDay: 5, [walk(0, 11, minutes: 30)])], now: at(0, 12, 5))["day.nudge.0"])
    }

    func testNoNudgeWhenTheWarningIsWithinTheHour() {
        let cap = record(0, planDay: Plan.current.firstSteadyDay)
        let early = found([cap], now: at(0, 9), finishBy: 19)
        XCTAssertEqual(early["day.lowTime.0"]?.fireDate, at(0, 14))
        XCTAssertNil(early["day.nudge.0"])
        // An hour later to finish, and the nudge has room again.
        let later = found([cap], now: at(0, 9), finishBy: 20)
        XCTAssertEqual(later["day.lowTime.0"]?.fireDate, at(0, 15))
        XCTAssertNotNil(later["day.nudge.0"])
    }

    // MARK: - Low on time

    func testWarningTimes() {
        func fires(_ day: DayRecord) -> Date? { found([day], now: at(0, 12))["day.lowTime.0"]?.fireDate }
        // 30 left: one walk, last start 20:30.
        XCTAssertEqual(fires(record(0, planDay: 5, [walk(0, 9, minutes: 30), walk(0, 11, minutes: 30)])), at(0, 20))
        // 75 left in walks of 30: three walks, last start 19:25.
        XCTAssertEqual(fires(record(0, planDay: 5, [walk(0, 9, minutes: 15)])), at(0, 18, 55))
        // 90 left: three walks, last start 19:10.
        XCTAssertEqual(fires(record(0, planDay: 5)), at(0, 18, 40))
        // 240 left in walks of 60: four walks, last start 16:30.
        XCTAssertEqual(fires(record(0, planDay: Plan.current.firstSteadyDay)), at(0, 16))
    }

    func testAnUncertainDayTakesTheEarlierWarning() {
        // After a full Day 3, tomorrow is Day 4 (60 in two walks, last start 19:50) if she feels
        // fine, or Day 3 again (75 in three walks of 25, last start 19:25) if she is sore.
        let warning = found([full(0, planDay: 3)], now: at(0, 18))["day.lowTime.1"]
        XCTAssertEqual(warning?.fireDate, at(1, 18, 55))
        XCTAssertNotEqual(warning?.fireDate, at(1, 19, 20))
        XCTAssertTrue(warning?.body.contains("start by 7:25 pm") ?? false)
    }

    func testAWalkBeforeTheWarningMovesItLater() {
        let day = record(0, planDay: 5, [walk(0, 17, minutes: 30)])
        XCTAssertEqual(found([day], now: at(0, 17, 31))["day.lowTime.0"]?.fireDate, at(0, 19, 20))
    }

    func testNoSecondWarningAfterAWalkThatFollowedTheFirst() {
        // The warning fired at 18:40. The walk it asked for must not set another at 19:20.
        let day = record(0, planDay: 5, [walk(0, 18, 45, minutes: 30)])
        XCTAssertNil(found([day], now: at(0, 19, 16))["day.lowTime.0"])
    }

    func testAWalkTimedThroughTheWarningTimeCountsLikeTheSameMinutesInTwoWalks() {
        // Day 5 is 90 minutes. Walking 18:35 to 19:05 leaves an hour, and the last start for it is
        // 19:50, so the warning is at 19:20, whether the half hour came in one walk or two.
        let one = record(0, planDay: 5, [walk(0, 18, 35, minutes: 30)])
        let two = record(0, planDay: 5, [walk(0, 18, 35, minutes: 10), walk(0, 18, 45, minutes: 20)])
        let warning = found([one], now: at(0, 19, 6))["day.lowTime.0"]
        XCTAssertEqual(warning?.fireDate, at(0, 19, 20))
        XCTAssertEqual(warning?.title, "1 hour left on today's card.")
        XCTAssertEqual(found([two], now: at(0, 19, 6))["day.lowTime.0"], warning)
    }

    func testALongWalkThroughTheWarningStillLeavesOneWhenMinutesRemain() {
        // At the cap (4 hours) the first warning is at 16:00. One walk from 15:20 to 16:20 leaves
        // 3 hours; it must not cancel the warning when two walks of the same minutes would not.
        let cap = Plan.current.firstSteadyDay
        let one = record(0, planDay: cap, [walk(0, 15, 20, minutes: 60)])
        let two = record(0, planDay: cap, [walk(0, 15, 20, minutes: 30), walk(0, 15, 50, minutes: 30)])
        let warning = found([one], now: at(0, 16, 21))["day.lowTime.0"]
        XCTAssertNotNil(warning)
        XCTAssertEqual(warning?.title, "3 hours left on today's card.")
        XCTAssertEqual(found([two], now: at(0, 16, 21))["day.lowTime.0"], warning)
    }

    func testFinishByMovesTheWarning() throws {
        let nine = try XCTUnwrap(found([record(0, planDay: 5)], now: at(0, 9))["day.lowTime.0"])
        let seven = try XCTUnwrap(found([record(0, planDay: 5)], now: at(0, 9), finishBy: 19)["day.lowTime.0"])
        XCTAssertEqual(nine.fireDate.timeIntervalSince(seven.fireDate), 2 * 3600)
        XCTAssertEqual(seven.body, "Start by 5:10 pm and it still fits before 7 pm.")
    }

    func testWarningWordsWithAndWithoutARecord() {
        let all = found([record(0, planDay: 5, [walk(0, 9, minutes: 15)])], now: at(0, 10))
        XCTAssertEqual(all["day.lowTime.0"]?.title, "75 minutes left on today's card.")
        XCTAssertEqual(all["day.lowTime.0"]?.body, "Start by 7:25 pm and it still fits before 9 pm.")
        // Tomorrow repeats Day 5 whatever she answers, because today's card is not full.
        XCTAssertEqual(all["day.lowTime.1"]?.title, "Nothing on today's card yet.")
        XCTAssertEqual(all["day.lowTime.1"]?.body,
                       "Add a walk you've done, or start by 7:10 pm to fit 90 minutes in before 9 pm.")

        let uncertain = found([full(0, planDay: 3)], now: at(0, 18))["day.lowTime.1"]
        XCTAssertEqual(uncertain?.title, "Nothing on today's card yet.")
        XCTAssertEqual(uncertain?.body,
                       "Add a walk you've done, or start by 7:25 pm to fit today's walks in before 9 pm.")
    }

    func testWarningLengthWords() {
        func title(_ day: DayRecord) -> String? { found([day], now: at(0, 10))["day.lowTime.0"]?.title }
        // Only a very small limit leaves a single minute on a card that is not yet full.
        let nearly = record(0, planDay: 5, [walk(0, 9, minutes: 4)], limit: 5)
        XCTAssertFalse(nearly.targetMet)
        XCTAssertEqual(title(nearly), "1 minute left on today's card.")
        XCTAssertEqual(title(record(0, planDay: 4)), "1 hour left on today's card.")
        XCTAssertEqual(title(record(0, planDay: 6)), "2 hours left on today's card.")
    }

    func testClockWords() {
        XCTAssertEqual(DayReminder.clock(21 * 60), "9 pm")
        XCTAssertEqual(DayReminder.clock(19 * 60 + 10), "7:10 pm")
        XCTAssertEqual(DayReminder.clock(14 * 60 + 5), "2:05 pm")
        XCTAssertEqual(DayReminder.clock(12 * 60), "12 pm")
        XCTAssertEqual(DayReminder.clock(8 * 60 + 30), "8:30 am")
    }

    // MARK: - What withholds them

    func testAFullCardHasNoNudgeOrWarningToday() {
        // 81 of 90 minutes is the 90% that fills a card.
        let ninety = record(0, planDay: 5, (0..<3).map { walk(0, 6 + $0, minutes: 27) })
        var byLimit = record(0, planDay: 5, [walk(0, 8, minutes: 30)], limit: 30)
        byLimit.filledByLimit = true
        for (day, limit) in [(ninety, Int?.none), (byLimit, 30)] {
            XCTAssertTrue(day.targetMet)
            let all = found([day], now: at(0, 10), limit: limit)
            XCTAssertNil(all["day.nudge.0"])
            XCTAssertNil(all["day.lowTime.0"])
            XCTAssertNotNil(all["day.morning.1"])
            XCTAssertNotNil(all["day.nudge.1"])
            XCTAssertNotNil(all["day.lowTime.1"])
        }
    }

    func testATimerStartedTodayWithholdsTodaysTwoOnly() {
        let all = found([record(0, planDay: 5)], now: at(0, 9, 10), timer: at(0, 9))
        XCTAssertNil(all["day.nudge.0"])
        XCTAssertNil(all["day.lowTime.0"])
        XCTAssertEqual(Set(all.keys),
                       ["day.morning.1", "day.morning.2", "day.morning.3", "day.nudge.1", "day.lowTime.1"])
    }

    func testATimerLeftFromYesterdayWithholdsNothingToday() {
        let all = found([record(-1, planDay: 5), record(0, planDay: 5)], now: at(0, 9), timer: at(-1, 23, 40))
        XCTAssertNotNil(all["day.nudge.0"])
        XCTAssertNotNil(all["day.lowTime.0"])
    }

    func testTheFirstDay() {
        // Day 1 is made at first launch, with no check-in.
        let first = DayRecord(date: at(0), planDay: 1)
        let all = found([first], now: at(0, 9))
        XCTAssertEqual(Set(all.keys.filter { $0.hasSuffix(".0") }), ["day.nudge.0", "day.lowTime.0"])
        XCTAssertEqual(Set(all.keys.filter { $0.hasSuffix(".1") }), ["day.morning.1", "day.nudge.1", "day.lowTime.1"])
        // Day 1 is 40 minutes in two walks: last start 20:10.
        XCTAssertEqual(all["day.lowTime.0"]?.fireDate, at(0, 19, 40))
        XCTAssertEqual(all["day.morning.1"]?.title, "Today: two 20-minute walks.")
    }

    func testPastTimesAreLeftOut() {
        let all = found([record(0, planDay: 5)], now: at(0, 19))
        XCTAssertEqual(all.keys.filter { $0.hasSuffix(".0") }, [])
        XCTAssertFalse(all.isEmpty)
        // A time that is exactly now is past too.
        XCTAssertNil(found([record(0, planDay: 5)], now: at(0, 13))["day.nudge.0"])
        XCTAssertNil(found([record(0, planDay: 5)], now: at(0, 18, 40))["day.lowTime.0"])
    }

    // MARK: - The whole set

    /// A spread of days and times that between them reach every line.
    private var spread: [DayReminder.Input] {
        let steady = Plan.current.firstSteadyDay
        return [
            input([DayRecord(date: at(0), planDay: 1)], now: at(0, 6)),
            input([record(-1, planDay: 5)], now: at(0, 6)),
            input([record(0, planDay: 5)], now: at(0, 6)),
            input([record(0, planDay: 5, [walk(0, 9, minutes: 30)])], now: at(0, 10)),
            input([full(0, planDay: 3)], now: at(0, 18)),
            input([full(0, planDay: 5)], now: at(0, 18), finishBy: 23),
            input([full(0, planDay: steady)], now: at(0, 18), finishBy: 19),
            input([record(-3, planDay: 7)], now: at(0, 6)),
            input([record(-1, planDay: 5, limit: 20)], now: at(0, 6), limit: 20),
            input([record(0, planDay: 5)], now: at(0, 9, 10), timer: at(0, 9)),
        ]
    }

    func testOnlyTheWarningHasSound() {
        for reminder in spread.flatMap(DayReminder.reminders) {
            XCTAssertEqual(reminder.sound, reminder.id.hasPrefix("day.lowTime."), reminder.id)
        }
    }

    func testIdsAreUniqueAndKnown() {
        XCTAssertEqual(DayReminder.ids, ["day.morning.0", "day.morning.1", "day.morning.2", "day.morning.3",
                                         "day.nudge.0", "day.nudge.1", "day.lowTime.0", "day.lowTime.1"])
        var seen: Set<String> = []
        for (index, input) in spread.enumerated() {
            let ids = DayReminder.reminders(input).map(\.id)
            XCTAssertLessThanOrEqual(ids.count, 8, "input \(index)")
            XCTAssertEqual(Set(ids).count, ids.count, "input \(index)")
            XCTAssertTrue(Set(ids).isSubset(of: DayReminder.ids), "input \(index)")
            seen.formUnion(ids)
        }
        XCTAssertEqual(seen, Set(DayReminder.ids), "the spread reaches every id")
        // An unopened day before 08:00 is the fullest case: all eight.
        XCTAssertEqual(DayReminder.reminders(spread[1]).count, 8)
    }

    func testTheWordsSayWalkAndNeverBout() {
        let all = spread.flatMap(DayReminder.reminders)
        XCTAssertFalse(all.isEmpty)
        for reminder in all {
            XCTAssertFalse((reminder.title + " " + reminder.body).localizedCaseInsensitiveContains("bout"), reminder.id)
        }
    }
}
