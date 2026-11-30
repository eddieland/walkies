import XCTest
@testable import WalkQuest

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

    func testPlanContinuesPastDayNine() {
        XCTAssertEqual(Plan.plan(for: 10).totalMinutes, 195)
        XCTAssertEqual(Plan.plan(for: 10).bouts, 4)
        XCTAssertEqual(Plan.plan(for: 30).totalMinutes, 240)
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
        XCTAssertEqual(Plan.plan(for: 9).note, "Add one brisk 10-minute stretch.")
    }
}
