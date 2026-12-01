import XCTest
@testable import Walkies

final class ProgressionTests: XCTestCase {
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    private let base = Date(timeIntervalSince1970: 1_800_000_000)

    private func day(_ offset: Int) -> Date {
        calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: base))!
    }

    private func record(planDay: Int, minutes: Double, on date: Date? = nil) -> DayRecord {
        let recordDate = date ?? day(0)
        let start = recordDate.addingTimeInterval(9 * 3600)
        let bouts = minutes > 0 ? [Bout(start: start, end: start.addingTimeInterval(minutes * 60))] : []
        return DayRecord(date: recordDate, planDay: planDay, bouts: bouts)
    }

    func testFirstLaunchStartsAtDayOne() {
        XCTAssertEqual(Progression.planDay(after: nil, daysSinceLast: 0, sore: false), 1)
    }

    func testAdvancesWhenTargetMetAndNotSore() {
        XCTAssertEqual(Progression.planDay(after: record(planDay: 2, minutes: 60), daysSinceLast: 1, sore: false), 3)
    }

    func testNinetyPercentOfTargetCounts() {
        // Day 2 target is 60 min; 54 is 90%.
        XCTAssertEqual(Progression.planDay(after: record(planDay: 2, minutes: 54), daysSinceLast: 1, sore: false), 3)
    }

    func testRepeatsWhenSore() {
        XCTAssertEqual(Progression.planDay(after: record(planDay: 2, minutes: 60), daysSinceLast: 1, sore: true), 2)
    }

    func testRepeatsWhenTargetMissed() {
        XCTAssertEqual(Progression.planDay(after: record(planDay: 2, minutes: 30), daysSinceLast: 1, sore: false), 2)
    }

    func testHoldsAfterSkippedDay() {
        XCTAssertEqual(Progression.planDay(after: record(planDay: 2, minutes: 60), daysSinceLast: 2, sore: false), 2)
    }

    func testStreakIgnoresUnfinishedToday() {
        let days = [
            record(planDay: 1, minutes: 40, on: day(-2)),
            record(planDay: 2, minutes: 60, on: day(-1)),
            record(planDay: 3, minutes: 10, on: day(0)),
        ]
        XCTAssertEqual(Progression.streak(days, today: day(0), calendar: calendar), 2)
    }

    func testStreakBreaksOnMissedDay() {
        let days = [
            record(planDay: 1, minutes: 40, on: day(-3)),
            record(planDay: 2, minutes: 60, on: day(-1)),
        ]
        XCTAssertEqual(Progression.streak(days, today: day(0), calendar: calendar), 1)
    }

    func testXPForFullDay() {
        // Day 1: 2 × 20 min. Two full bouts = 40 min × 2 XP + 2 × 25 bonus + 100 daily bonus.
        let start = day(0).addingTimeInterval(9 * 3600)
        let record = DayRecord(date: day(0), planDay: 1, bouts: [
            Bout(start: start, end: start.addingTimeInterval(20 * 60)),
            Bout(start: start.addingTimeInterval(3600), end: start.addingTimeInterval(3600 + 20 * 60)),
        ])
        XCTAssertEqual(Progression.xp(for: record), 80 + 50 + 100)
    }

    // MARK: - The plan

    func testBuildUpTableIsSevenDays() {
        XCTAssertEqual(Plan.current.table.count, 7)
        XCTAssertEqual((1...7).map { Plan.plan(for: $0).totalMinutes }, [40, 60, 75, 60, 90, 120, 120])
        XCTAssertEqual((1...7).map { Plan.plan(for: $0).bouts }, [2, 3, 3, 2, 3, 4, 3])
        XCTAssertEqual(Plan.current.table.map(\.day), Array(1...7))
    }

    func testRampAddsFifteenMinutesADayFromDaySeven() {
        XCTAssertEqual((8...15).map { Plan.plan(for: $0).totalMinutes }, [135, 150, 165, 180, 195, 210, 225, 240])
    }

    func testRampWalksAreSixtyMinutesOrLess() {
        XCTAssertEqual((8...15).map { Plan.plan(for: $0).bouts }, [3, 3, 3, 3, 4, 4, 4, 4])
        for day in 8...40 {
            XCTAssertLessThanOrEqual(Plan.plan(for: day).boutMinutes, 60, "Day \(day)")
        }
    }

    func testTheStatedWalksAlwaysAddUpToTheTarget() {
        // Days 12 to 14 don't divide evenly, so the walk length rounds up: 49, 53 and 57 minutes.
        XCTAssertEqual((12...14).map { Plan.plan(for: $0).boutMinutes }, [49, 53, 57])
        for day in 1...Plan.current.firstSteadyDay {
            let plan = Plan.plan(for: day)
            XCTAssertGreaterThanOrEqual(plan.bouts * plan.boutMinutes, plan.totalMinutes, "Day \(day)")
            XCTAssertLessThan(plan.bouts * plan.boutMinutes, plan.totalMinutes + plan.bouts, "Day \(day)")
        }
    }

    func testWalksPhraseSpellsOutTheCount() {
        XCTAssertEqual(Plan.plan(for: 5).walksPhrase, "three 30-minute walks")
        XCTAssertEqual(Plan.plan(for: 5, limit: 20).walksPhrase, "one 20-minute walk")
        XCTAssertEqual(Plan.plan(for: 6).walksPhrase, "four 30-minute walks")
    }

    func testLengthWords() {
        XCTAssertEqual(DayPlan.length(1), "1 minute")
        XCTAssertEqual(DayPlan.length(15), "15 minutes")
        XCTAssertEqual(DayPlan.length(60), "1 hour")
        XCTAssertEqual(DayPlan.length(150), "150 minutes")
        XCTAssertEqual(DayPlan.length(240), "4 hours")
    }

    func testXPCountsWholeMinutesOfAWalk() {
        // 19.9 minutes is 19 whole minutes, and still a full walk on a 20-minute plan.
        XCTAssertEqual(Progression.xp(for: record(planDay: 1, minutes: 19.9)), 19 * 2 + 25)
    }

    func testPlanHoldsAtFourHoursForGood() {
        for day in [15, 16, 30, 400, 100_000, Int.max] {
            XCTAssertEqual(Plan.plan(for: day).totalMinutes, 240, "Day \(day)")
            XCTAssertEqual(Plan.plan(for: day).bouts, 4, "Day \(day)")
        }
        XCTAssertEqual(Plan.plan(for: 400).day, 400)
    }

    func testDayZeroOrLessIsTreatedAsDayOne() {
        XCTAssertEqual(Plan.plan(for: 0), Plan.plan(for: 1))
        XCTAssertEqual(Plan.phase(for: -3), .buildUp(day: 1, of: 7))
    }

    func testPhaseAtEachBoundary() {
        XCTAssertEqual(Plan.phase(for: 1), .buildUp(day: 1, of: 7))
        XCTAssertEqual(Plan.phase(for: 7), .buildUp(day: 7, of: 7))
        XCTAssertEqual(Plan.phase(for: 8), .ramp)
        XCTAssertEqual(Plan.phase(for: 14), .ramp)
        XCTAssertEqual(Plan.phase(for: 15), .steady)
        XCTAssertEqual(Plan.phase(for: 400), .steady)
        XCTAssertEqual(Plan.current.firstSteadyDay, 15)
    }

    func testWhatAFullCardLeadsTo() {
        XCTAssertEqual(Plan.next(after: 1), .tableDay(2))
        XCTAssertEqual(Plan.next(after: 6), .tableDay(7))
        XCTAssertEqual(Plan.next(after: 7), .adds(minutes: 15, finishedTable: true))
        XCTAssertEqual(Plan.next(after: 8), .adds(minutes: 15, finishedTable: false))
        XCTAssertEqual(Plan.next(after: 13), .adds(minutes: 15, finishedTable: false))
        XCTAssertEqual(Plan.next(after: 14), .reachesCap(minutes: 240))
        XCTAssertEqual(Plan.next(after: 15), .same)
        XCTAssertEqual(Plan.next(after: 400), .same)
    }

    /// The phase rules come from the programme's own numbers, not from the 7-day table.
    func testAProgrammeWhoseTableEndsAtTheCapHasNoRamp() {
        let short = Programme(name: "Short", table: [
            DayPlan(day: 1, totalMinutes: 20, bouts: 1, note: nil),
            DayPlan(day: 2, totalMinutes: 30, bouts: 1, note: nil),
        ], rampStepMinutes: 10, capMinutes: 30, longestBoutMinutes: 30)
        XCTAssertEqual(short.phase(for: 2), .buildUp(day: 2, of: 2))
        XCTAssertEqual(short.phase(for: 3), .steady)
        XCTAssertEqual(short.plan(for: 3).totalMinutes, 30)
        XCTAssertEqual(short.next(after: 1), .tableDay(2))
        // The table's last day is already the cap, so a full card there promises nothing bigger.
        XCTAssertEqual(short.next(after: 2), .same)
        XCTAssertEqual(short.next(after: 3), .same)
    }

    func testAProgrammeWithNoStepHoldsAtItsLastTableDay() {
        let flat = Programme(name: "Flat", table: [
            DayPlan(day: 1, totalMinutes: 20, bouts: 1, note: nil),
            DayPlan(day: 2, totalMinutes: 30, bouts: 1, note: nil),
        ], rampStepMinutes: 0, capMinutes: 60, longestBoutMinutes: 30)
        XCTAssertEqual(flat.firstSteadyDay, 2)
        XCTAssertEqual(flat.plan(for: 3).totalMinutes, 30)
        XCTAssertEqual(flat.plan(for: 400).totalMinutes, 30)
        XCTAssertEqual(flat.phase(for: 2), .buildUp(day: 2, of: 2))
        XCTAssertEqual(flat.phase(for: 3), .steady)
        XCTAssertEqual(flat.next(after: 2), .same)
    }

    func testWhatAFullCardLeadsToHasNoUpperBound() {
        XCTAssertEqual(Plan.next(after: Int.max), .same)
    }

    func testARampStepThatOvershootsStopsAtTheCap() {
        let uneven = Programme(name: "Uneven", table: [
            DayPlan(day: 1, totalMinutes: 20, bouts: 1, note: nil),
        ], rampStepMinutes: 25, capMinutes: 60, longestBoutMinutes: 30)
        XCTAssertEqual((2...4).map { uneven.plan(for: $0).totalMinutes }, [45, 60, 60])
        XCTAssertEqual(uneven.plan(for: 2).bouts, 2)
        XCTAssertEqual(uneven.phase(for: 2), .ramp)
        XCTAssertEqual(uneven.phase(for: 3), .steady)
        XCTAssertEqual(uneven.next(after: 1), .adds(minutes: 25, finishedTable: true))
        XCTAssertEqual(uneven.next(after: 2), .reachesCap(minutes: 60))
    }

    // MARK: - No upper bound on days

    func testAdvancingNeverStopsAndTheTargetStaysAtTheCap() {
        let far = record(planDay: 400, minutes: 240)
        XCTAssertTrue(far.targetMet)
        XCTAssertEqual(Progression.planDay(after: far, daysSinceLast: 1, sore: false), 401)
        XCTAssertEqual(Progression.planDay(after: far, daysSinceLast: 1, sore: true), 400)
        XCTAssertEqual(Plan.plan(for: 401).totalMinutes, Plan.plan(for: 400).totalMinutes)
    }

    func testXPLevelAndStreakKeepGrowingAtTheCap() {
        // 200 full days at the cap: four 60-minute walks each.
        let days = (0..<200).map { back -> DayRecord in
            let start = day(-back).addingTimeInterval(8 * 3600)
            let bouts = (0..<4).map { index in
                Bout(start: start.addingTimeInterval(Double(index) * 7200),
                     end: start.addingTimeInterval(Double(index) * 7200 + 3600))
            }
            return DayRecord(date: day(-back), planDay: 15 + (199 - back), bouts: bouts)
        }
        XCTAssertEqual(Progression.xp(for: days[0]), 480 + 100 + 100)
        XCTAssertEqual(Progression.totalXP(days), 200 * 680)
        XCTAssertEqual(Progression.level(forXP: Progression.totalXP(days)), 273)
        XCTAssertEqual(Progression.streak(days, today: day(0), calendar: calendar), 200)
    }

    func testARepeatAtTheCapHasNothingToExplain() {
        let previous = record(planDay: 20, minutes: 10, on: day(-1))
        XCTAssertNil(Progression.repeatReason(today: today(planDay: 20, sore: true), previous: previous, daysBetween: 1))
        XCTAssertNil(Progression.repeatReason(today: today(planDay: 20, sore: false), previous: previous, daysBetween: 1))
        XCTAssertNil(Progression.repeatReason(today: today(planDay: 20, sore: false), previous: previous, daysBetween: 3))
    }

    func testARepeatOnTheRampStillSaysWhy() {
        let previous = record(planDay: 14, minutes: 225, on: day(-1))
        XCTAssertEqual(Progression.repeatReason(today: today(planDay: 14, sore: true), previous: previous, daysBetween: 1), .sore)
    }

    // MARK: - Forgotten timer

    func testTimerReviewEdgesForATwentyMinutePlan() {
        // Twice 20 is under the 90-minute floor, so the floor applies.
        XCTAssertFalse(Progression.timerNeedsReview(elapsedMinutes: 90, plannedWalkMinutes: 20, startedOnEarlierDay: false))
        XCTAssertTrue(Progression.timerNeedsReview(elapsedMinutes: 90.5, plannedWalkMinutes: 20, startedOnEarlierDay: false))
    }

    func testTimerReviewEdgesForASixtyMinutePlan() {
        XCTAssertFalse(Progression.timerNeedsReview(elapsedMinutes: 120, plannedWalkMinutes: 60, startedOnEarlierDay: false))
        XCTAssertTrue(Progression.timerNeedsReview(elapsedMinutes: 120.5, plannedWalkMinutes: 60, startedOnEarlierDay: false))
    }

    func testTimerReviewLengthIsTheFloorOrTwiceThePlannedWalk() {
        XCTAssertEqual(Progression.timerReviewMinutes(plannedWalkMinutes: 20), 90)
        XCTAssertEqual(Progression.timerReviewMinutes(plannedWalkMinutes: 45), 90)
        XCTAssertEqual(Progression.timerReviewMinutes(plannedWalkMinutes: 60), 120)
    }

    func testTimerStartedOnAnEarlierDayAlwaysNeedsReview() {
        XCTAssertTrue(Progression.timerNeedsReview(elapsedMinutes: 5, plannedWalkMinutes: 20, startedOnEarlierDay: true))
    }

    // MARK: - Repeat reason

    private func today(planDay: Int, sore: Bool?) -> DayRecord {
        DayRecord(date: day(0), planDay: planDay, soreAtCheckIn: sore)
    }

    func testRepeatReasonSore() {
        let previous = record(planDay: 2, minutes: 60, on: day(-1))
        XCTAssertEqual(Progression.repeatReason(today: today(planDay: 2, sore: true), previous: previous, daysBetween: 1), .sore)
    }

    func testRepeatReasonSoreWinsOverASkippedDay() {
        let previous = record(planDay: 2, minutes: 10, on: day(-3))
        XCTAssertEqual(Progression.repeatReason(today: today(planDay: 2, sore: true), previous: previous, daysBetween: 3), .sore)
    }

    func testRepeatReasonSkippedDay() {
        let previous = record(planDay: 2, minutes: 60, on: day(-2))
        XCTAssertEqual(Progression.repeatReason(today: today(planDay: 2, sore: false), previous: previous, daysBetween: 2), .skippedDay)
    }

    func testRepeatReasonMissedTarget() {
        let previous = record(planDay: 2, minutes: 30, on: day(-1))
        XCTAssertEqual(Progression.repeatReason(today: today(planDay: 2, sore: false), previous: previous, daysBetween: 1), .missedTarget)
    }

    func testNoRepeatReasonWhenTheDayAdvanced() {
        let previous = record(planDay: 2, minutes: 60, on: day(-1))
        XCTAssertNil(Progression.repeatReason(today: today(planDay: 3, sore: false), previous: previous, daysBetween: 1))
    }

    func testNoRepeatReasonOnTheFirstDay() {
        XCTAssertNil(Progression.repeatReason(today: today(planDay: 1, sore: nil), previous: nil, daysBetween: 0))
    }

    func testNoRepeatReasonWhenNoCauseStillHolds() {
        // Same plan day, but the earlier card was filled afterwards: say nothing rather than something untrue.
        let previous = record(planDay: 2, minutes: 60, on: day(-1))
        XCTAssertNil(Progression.repeatReason(today: today(planDay: 2, sore: false), previous: previous, daysBetween: 1))
    }

    // MARK: - Level

    func testLevelBoundaries() {
        XCTAssertEqual(Progression.level(forXP: 0), 1)
        XCTAssertEqual(Progression.level(forXP: 499), 1)
        XCTAssertEqual(Progression.level(forXP: 500), 2)
    }

    func testNoPlanNoteAssumesATreadmill() {
        for day in 1...30 {
            let note = Plan.plan(for: day).note ?? ""
            XCTAssertFalse(note.localizedCaseInsensitiveContains("mph"), "Day \(day): \(note)")
        }
        XCTAssertEqual(Plan.plan(for: 7).note, "Add one brisk 10-minute stretch.")
        XCTAssertNil(Plan.plan(for: 8).note)
    }

    // MARK: - Daily limit

    private func limited(planDay: Int, limit: Int?, minutes: Double) -> DayRecord {
        var day = record(planDay: planDay, minutes: minutes)
        day.limitMinutes = limit
        return day
    }

    func testNoLimitLeavesEveryDayUnchanged() {
        for day in 1...25 {
            XCTAssertEqual(Plan.plan(for: day, limit: nil), Plan.plan(for: day), "Day \(day)")
            XCTAssertEqual(Plan.phase(for: day, limit: nil), Plan.phase(for: day), "Day \(day)")
            XCTAssertEqual(Plan.next(after: day, limit: nil), Plan.next(after: day), "Day \(day)")
            XCTAssertFalse(Plan.isHeld(day: day, limit: nil), "Day \(day)")
        }
    }

    func testLimitLowersTheTotalAndKeepsTheWalkCountWhenItCan() {
        // Day 9 is 150 minutes in three walks.
        let day9 = Plan.plan(for: 9, limit: 60)
        XCTAssertEqual([day9.day, day9.totalMinutes, day9.bouts, day9.boutMinutes], [9, 60, 3, 20])
    }

    func testLimitDropsWalksSoNoneIsUnderFifteenMinutes() {
        // Day 1 is 40 minutes in two walks; two 10-minute walks would be too short.
        let day1 = Plan.plan(for: 1, limit: 20)
        XCTAssertEqual([day1.totalMinutes, day1.bouts, day1.boutMinutes], [20, 1, 20])
        let day2 = Plan.plan(for: 2, limit: 30)
        XCTAssertEqual([day2.totalMinutes, day2.bouts, day2.boutMinutes], [30, 2, 15])
    }

    func testLimitedWalksSplitTheTotalEvenly() {
        // At the cap the day is four walks; 90 minutes in four would be 22 and a half each.
        let steady = Plan.plan(for: 40, limit: 90)
        XCTAssertEqual([steady.totalMinutes, steady.bouts, steady.boutMinutes], [90, 3, 30])
        for limit in Plan.limitChoices {
            for day in [1, 4, 7, 9, 14, 15, 100] {
                let plan = Plan.plan(for: day, limit: limit)
                XCTAssertEqual(plan.boutMinutes * plan.bouts, plan.totalMinutes, "Day \(day), limit \(limit)")
                XCTAssertLessThanOrEqual(plan.totalMinutes, limit)
                XCTAssertLessThanOrEqual(plan.bouts, Plan.plan(for: day).bouts)
                if plan.totalMinutes == limit {
                    XCTAssertGreaterThanOrEqual(plan.boutMinutes, 15, "Day \(day), limit \(limit)")
                }
            }
        }
    }

    func testALimitAboveTheTargetChangesNothing() {
        XCTAssertEqual(Plan.plan(for: 1, limit: 60), Plan.plan(for: 1))
        XCTAssertEqual(Plan.plan(for: 9, limit: 180), Plan.plan(for: 9))
        XCTAssertEqual(Plan.plan(for: 2, limit: 60), Plan.plan(for: 2), "a limit equal to the target leaves the day as it is")
        XCTAssertEqual(Plan.plan(for: 4, limit: 90).note, "Easy day: let it absorb.", "under the limit the day keeps its note")
    }

    func testAHeldDayHasNoNote() {
        // A held day comes round every day, so a note written for one day of the build-up would
        // show for as long as the limit stays.
        XCTAssertNotNil(Plan.plan(for: 4).note)
        XCTAssertNil(Plan.plan(for: 4, limit: 30).note)
        XCTAssertNil(Plan.plan(for: 4, limit: 60).note, "held with the day's own total")
        XCTAssertNil(Plan.plan(for: 7, limit: 120).note)
        // Nothing else about a day held at its own total changes.
        let day7 = Plan.plan(for: 7, limit: 120)
        XCTAssertEqual([day7.day, day7.totalMinutes, day7.bouts], [7, 120, 3])
        XCTAssertEqual(Plan.plan(for: 7, limit: 150).note, Plan.plan(for: 7).note, "not held: Day 7 is under 150")
    }

    func testALimitAtOrAboveTheCapIsNoLimit() {
        for limit in [240, 300] {
            XCTAssertEqual(Plan.plan(for: 40, limit: limit), Plan.plan(for: 40))
            XCTAssertEqual(Plan.phase(for: 40, limit: limit), .steady)
            XCTAssertFalse(Plan.isHeld(day: 40, limit: limit))
            XCTAssertEqual(Plan.next(after: 14, limit: limit), .reachesCap(minutes: 240))
        }
    }

    func testANonsenseLimitStillGivesOneWalk() {
        let plan = Plan.plan(for: 3, limit: 0)
        XCTAssertEqual([plan.totalMinutes, plan.bouts], [1, 1])
        XCTAssertEqual(Plan.plan(for: 3, limit: 10).bouts, 1)
    }

    func testADayIsHeldOnceItAsksForTheLimitOrMore() {
        XCTAssertFalse(Plan.isHeld(day: 1, limit: 60), "Day 1 is 40 minutes")
        XCTAssertTrue(Plan.isHeld(day: 2, limit: 60), "Day 2 is exactly 60")
        XCTAssertTrue(Plan.isHeld(day: 3, limit: 60))
        XCTAssertEqual(Plan.phase(for: 1, limit: 60), .buildUp(day: 1, of: 7))
        XCTAssertEqual(Plan.phase(for: 3, limit: 60), .held)
        XCTAssertEqual(Plan.phase(for: 8, limit: 180), .ramp)
        XCTAssertEqual(Plan.phase(for: 11, limit: 180), .held, "Day 11 is 180 minutes")
        XCTAssertEqual(Plan.phase(for: 40, limit: 180), .held, "a limit holds below the cap for good")
    }

    func testAHeldDayDoesNotAdvance() {
        let held = limited(planDay: 3, limit: 60, minutes: 60)
        XCTAssertTrue(held.targetMet)
        XCTAssertEqual(Progression.planDay(after: held, daysSinceLast: 1, sore: false), 3)
        XCTAssertEqual(Progression.planDay(after: limited(planDay: 40, limit: 120, minutes: 120), daysSinceLast: 1, sore: false), 40)
    }

    func testADayUnderTheLimitStillAdvances() {
        let under = limited(planDay: 1, limit: 60, minutes: 40)
        XCTAssertEqual(Progression.planDay(after: under, daysSinceLast: 1, sore: false), 2)
        // Day 8 is 135 minutes, under a 150 limit; Day 9 reaches it.
        XCTAssertEqual(Progression.planDay(after: limited(planDay: 8, limit: 150, minutes: 135), daysSinceLast: 1, sore: false), 9)
    }

    func testAFullCardSaysWhatTheNextCardIsWhenTheLimitChangedAfterIt() {
        // Day 5 (90 minutes) filled with no limit, then a 60-minute limit: Day 6 will be held at 60.
        XCTAssertEqual(Plan.next(after: 5, limit: nil, nextLimit: 60), .total(minutes: 60))
        // Held and filled at 60, then the limit taken off: the same day again, at its full 90.
        XCTAssertEqual(Plan.next(after: 5, limit: 60, nextLimit: nil), .total(minutes: 90))
        // Day 3 (75) held at 60, limit raised to 90: Day 3 again, now 75.
        XCTAssertEqual(Plan.next(after: 3, limit: 60, nextLimit: 90), .total(minutes: 75))
        // Day 6 and Day 7 are both 120, and a limit above them changes nothing.
        XCTAssertEqual(Plan.next(after: 6, limit: nil, nextLimit: 150), .same)
        XCTAssertEqual(Plan.next(after: 3, limit: 60, nextLimit: 60), Plan.next(after: 3, limit: 60))
        XCTAssertEqual(Plan.next(after: 5, limit: nil, nextLimit: nil), .tableDay(6))
        XCTAssertEqual(Plan.next(after: Int.max, limit: nil, nextLimit: 60), .total(minutes: 60))
    }

    func testAFullCardAtTheLimitLeadsToTheSameAgain() {
        XCTAssertEqual(Plan.next(after: 3, limit: 60), .same)
        XCTAssertEqual(Plan.next(after: 40, limit: 120), .same)
        XCTAssertEqual(Plan.next(after: 1, limit: 60), .tableDay(2))
        XCTAssertEqual(Plan.next(after: 8, limit: 150), .adds(minutes: 15, finishedTable: false))
        // Day 8 is 135; the next card stops at a limit of 140 instead of going to 150.
        XCTAssertEqual(Plan.next(after: 8, limit: 140), .adds(minutes: 5, finishedTable: false))
        XCTAssertEqual(Plan.next(after: 14, limit: 230), .adds(minutes: 5, finishedTable: false),
                       "the next card is her limit, not the full 4 hours")
    }

    func testARepeatAtTheLimitHasNothingToExplain() {
        let held = limited(planDay: 3, limit: 60, minutes: 20)
        var today = limited(planDay: 3, limit: 60, minutes: 0)
        today.soreAtCheckIn = true
        XCTAssertNil(Progression.repeatReason(today: today, previous: held, daysBetween: 1))
        XCTAssertNil(Progression.repeatReason(today: today, previous: held, daysBetween: 3))
        // A limit set today, after a repeat was already decided: the pill says "Your limit" and
        // the target is the limit either way, so there is no day number left to explain.
        let missed = limited(planDay: 5, limit: nil, minutes: 30)
        XCTAssertEqual(Progression.repeatReason(today: limited(planDay: 5, limit: nil, minutes: 0),
                                                previous: missed, daysBetween: 1), .missedTarget)
        XCTAssertNil(Progression.repeatReason(today: limited(planDay: 5, limit: 60, minutes: 0),
                                              previous: missed, daysBetween: 1))
        var soreToday = limited(planDay: 5, limit: 90, minutes: 0)
        soreToday.soreAtCheckIn = true
        XCTAssertNil(Progression.repeatReason(today: soreToday, previous: missed, daysBetween: 1),
                     "Day 5 is 90 minutes: held at a limit of 90")
        // Under the limit a repeat is still explained.
        XCTAssertEqual(Progression.repeatReason(today: limited(planDay: 1, limit: 60, minutes: 0),
                                                previous: limited(planDay: 1, limit: 60, minutes: 10), daysBetween: 1),
                       .missedTarget)
    }

    func testXPFollowsTheLimitedWalkLength() {
        // Day 5 is three 30-minute walks. Under a 60 limit it is three 20-minute walks.
        let start = day(0).addingTimeInterval(9 * 3600)
        let bouts = (0..<3).map { i in
            Bout(start: start.addingTimeInterval(Double(i) * 7200), end: start.addingTimeInterval(Double(i) * 7200 + 20 * 60))
        }
        let limitedDay = DayRecord(date: day(0), planDay: 5, bouts: bouts, limitMinutes: 60)
        let plainDay = DayRecord(date: day(0), planDay: 5, bouts: bouts)
        XCTAssertTrue(limitedDay.targetMet)
        XCTAssertEqual(Progression.xp(for: limitedDay), 3 * (40 + 25) + 100)
        XCTAssertFalse(plainDay.targetMet)
        // Unlimited, the 60 minutes fill two of the three 30-minute stamps.
        XCTAssertEqual(Progression.xp(for: plainDay), 3 * 40 + 2 * 25)
    }

    // MARK: - Small walks add up

    /// Walks of these lengths in minutes, one after another with a gap between, starting at 07:00.
    private func split(_ lengths: [Double], planDay: Int, limit: Int? = nil) -> DayRecord {
        var start = day(0).addingTimeInterval(7 * 3600)
        let bouts = lengths.map { length -> Bout in
            defer { start = start.addingTimeInterval(length * 60 + 600) }
            return Bout(start: start, end: start.addingTimeInterval(length * 60))
        }
        return DayRecord(date: day(0), planDay: planDay, bouts: bouts, limitMinutes: limit)
    }

    func testTheSameMinutesScoreTheSameHoweverTheyAreSplit() {
        // Day 1 is 2 × 20, Day 2 is 3 × 20, Day 5 is 3 × 30, the cap is 4 × 60.
        let cases: [(planDay: Int, splits: [[Double]])] = [
            (1, [[40], [20, 20], [10, 10, 10, 10], [5, 15, 20], [30, 10]]),
            (2, [[60], [30, 30], [20, 20, 20], [15, 15, 15, 15], [59.5, 0.5]]),
            (5, [[60], [30, 30], [15, 15, 15, 15], [45, 10, 5]]),
            (5, [[90], [45, 45], [30, 30, 30], [10, 10, 10, 10, 10, 10, 10, 10, 10]]),
            (Plan.current.firstSteadyDay, [[240], [60, 60, 60, 60], [30, 30, 30, 30, 30, 30, 30, 30], [120, 120], [54, 54, 54, 78]]),
            (Plan.current.firstSteadyDay, [[100], [50, 50], [25, 25, 25, 25], [99, 1]]),
        ]
        for (planDay, splits) in cases {
            let scores = splits.map { Progression.xp(for: split($0, planDay: planDay)) }
            XCTAssertEqual(Set(scores).count, 1, "Day \(planDay), \(splits): \(scores)")
            let met = splits.map { split($0, planDay: planDay).targetMet }
            XCTAssertEqual(Set(met).count, 1, "Day \(planDay), \(splits)")
        }
    }

    func testFourQuarterHourWalksScoreLikeOneHour() {
        // Day 2: 60 minutes = 120 XP, three full 20-minute stamps = 75, a complete card = 100.
        XCTAssertEqual(Progression.xp(for: split([15, 15, 15, 15], planDay: 2)), 120 + 75 + 100)
        XCTAssertEqual(Progression.xp(for: split([60], planDay: 2)), 120 + 75 + 100)
    }

    func testMinutesAreRoundedDownOnceForTheDayNotOncePerWalk() {
        // Two walks of 9.95 minutes are 19.9 minutes: 19 whole minutes, not 9 + 9.
        XCTAssertEqual(Progression.xp(for: split([9.95, 9.95], planDay: 1)), Progression.xp(for: split([19.9], planDay: 1)))
        XCTAssertEqual(Progression.xp(for: split([9.95, 9.95], planDay: 1)), 19 * 2 + 25)
    }

    func testAStampIsFullAtNinetyPercentOfTheMinutesUpToItsEnd() {
        let plan = Plan.plan(for: 5)   // 3 × 30
        XCTAssertEqual(Progression.fullStamps(minutes: 0, plan: plan), 0)
        XCTAssertEqual(Progression.fullStamps(minutes: 26.9, plan: plan), 0)
        XCTAssertEqual(Progression.fullStamps(minutes: 27, plan: plan), 1)
        XCTAssertEqual(Progression.fullStamps(minutes: 54, plan: plan), 2)
        XCTAssertEqual(Progression.fullStamps(minutes: 81, plan: plan), 3)
        // Past the day's total, a stamp is full at 90% of its own length: the fourth runs 90 to 120.
        XCTAssertEqual(Progression.fullStamps(minutes: 117, plan: plan), 4)
        XCTAssertEqual(Progression.fullStamps(minutes: 116.9, plan: plan), 3)
    }

    func testAStampPastThePlanAlwaysHoldsMostOfAWalk() {
        // However long the day, no stamp past the plan is full with less than 90% of its own minutes.
        for planDay in [1, 5, Plan.current.firstSteadyDay] {
            for limit in [nil, 20, 30] as [Int?] {
                let plan = Plan.plan(for: planDay, limit: limit)
                for minutes in stride(from: 0.0, through: 900, by: 0.5) {
                    let full = Progression.fullStamps(minutes: minutes, plan: plan)
                    guard full > plan.bouts else { continue }
                    let start = Double(Progression.stampEnd(full - 1, plan: plan))
                    let length = Double(Progression.stampEnd(full, plan: plan)) - start
                    XCTAssertGreaterThanOrEqual(minutes - start, length * Progression.targetTolerance - 1e-9,
                                                "Day \(planDay), limit \(String(describing: limit)), \(minutes) min")
                }
            }
        }
    }

    func testTheLastPlannedStampFillsJustAsTheCardDoes() {
        for planDay in 1...(Plan.current.firstSteadyDay + 1) {
            for limit in [nil, 20, 45, 60, 100, 180] as [Int?] {
                let plan = Plan.plan(for: planDay, limit: limit)
                XCTAssertEqual(Progression.stampEnd(plan.bouts, plan: plan), plan.totalMinutes, "Day \(planDay)")
                let atTarget = Double(plan.totalMinutes) * Progression.targetTolerance
                XCTAssertGreaterThanOrEqual(Progression.fullStamps(minutes: atTarget, plan: plan), plan.bouts, "Day \(planDay)")
                XCTAssertLessThan(Progression.fullStamps(minutes: atTarget - 0.01, plan: plan), plan.bouts, "Day \(planDay)")
            }
        }
    }

    func testSummedXPIsNeverBelowTheOldPerWalkXPWithinThePlan() {
        // So no day already walked within its plan loses XP when the rule changes. The old rule:
        // whole minutes and a bonus for each walk on its own.
        let splits: [[Double]] = [[20, 20], [18, 18, 18], [54, 54, 54, 54, 54], [19.9, 19.9], [36, 4], [100], [7, 7, 7]]
        for planDay in [1, 2, 5, 8, Plan.current.firstSteadyDay] {
            for lengths in splits {
                let record = split(lengths, planDay: planDay)
                guard record.minutes <= Double(record.plan.totalMinutes) else { continue }
                let full = Double(record.plan.boutMinutes) * Progression.targetTolerance
                let old = record.bouts.reduce(0) { $0 + Int($1.minutes) * 2 + ($1.minutes >= full ? 25 : 0) }
                    + (record.targetMet ? 100 : 0)
                XCTAssertGreaterThanOrEqual(Progression.xp(for: record), old, "Day \(planDay), \(lengths)")
            }
        }
    }

    func testTimeTwoWalksShareCountsOnce() {
        let start = day(0).addingTimeInterval(9 * 3600)
        let timed = Bout(start: start, end: start.addingTimeInterval(30 * 60))
        let loggedOver = Bout(start: start, end: start.addingTimeInterval(30 * 60))
        let overlapping = Bout(start: start.addingTimeInterval(20 * 60), end: start.addingTimeInterval(40 * 60))
        let inside = Bout(start: start.addingTimeInterval(5 * 60), end: start.addingTimeInterval(10 * 60))
        XCTAssertEqual(DayRecord(date: day(0), planDay: 2, bouts: [timed, loggedOver]).minutes, 30, accuracy: 0.001)
        XCTAssertEqual(DayRecord(date: day(0), planDay: 2, bouts: [overlapping, timed]).minutes, 40, accuracy: 0.001)
        XCTAssertEqual(DayRecord(date: day(0), planDay: 2, bouts: [timed, inside]).minutes, 30, accuracy: 0.001)
        XCTAssertEqual(Bout.coveredMinutes([timed, overlapping], until: start.addingTimeInterval(25 * 60)), 25, accuracy: 0.001)
        // A walk logged over a timed one completes nothing: Day 2's 60 minutes are not met by 30 walked.
        XCTAssertFalse(DayRecord(date: day(0), planDay: 2, bouts: [timed, loggedOver]).targetMet)
    }
}
