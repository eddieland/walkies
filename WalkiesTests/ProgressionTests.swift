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
}
