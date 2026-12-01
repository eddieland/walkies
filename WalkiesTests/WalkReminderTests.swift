import XCTest
@testable import Walkies

final class WalkReminderTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    private func minutesAfterStart(_ reminders: [WalkReminder.Reminder]) -> [Double] {
        reminders.map { $0.fireDate.timeIntervalSince(start) / 60 }
    }

    func testAThirtyMinuteWalkRemindsAtThirtyMinutesAndAtTheReviewFloor() {
        let reminders = WalkReminder.reminders(start: start, plannedWalkMinutes: 30, now: start)
        XCTAssertEqual(reminders.map(\.id), [WalkReminder.plannedLengthID, WalkReminder.stillRunningID])
        XCTAssertEqual(minutesAfterStart(reminders), [30, Progression.timerReviewFloorMinutes])
        XCTAssertEqual(reminders.first?.title, "That's your 30 minutes.")
    }

    func testALongWalkRemindsAtTwiceItsLength() {
        let reminders = WalkReminder.reminders(start: start, plannedWalkMinutes: 60, now: start)
        XCTAssertEqual(minutesAfterStart(reminders), [60, 120])
    }

    func testTheSecondReminderComesWhenStopStartsAsking() {
        for planned in [15, 20, 45, 60, 80] {
            let late = WalkReminder.reminders(start: start, plannedWalkMinutes: planned, now: start).last!
            let elapsed = late.fireDate.timeIntervalSince(start) / 60
            XCTAssertFalse(Progression.timerNeedsReview(elapsedMinutes: elapsed, plannedWalkMinutes: planned, startedOnEarlierDay: false))
            XCTAssertTrue(Progression.timerNeedsReview(elapsedMinutes: elapsed + 0.5, plannedWalkMinutes: planned, startedOnEarlierDay: false))
        }
    }

    func testATimeAlreadyPastIsLeftOut() {
        let later = WalkReminder.reminders(start: start, plannedWalkMinutes: 30, now: start.addingTimeInterval(45 * 60))
        XCTAssertEqual(later.map(\.id), [WalkReminder.stillRunningID])
        let exactly = WalkReminder.reminders(start: start, plannedWalkMinutes: 30, now: start.addingTimeInterval(30 * 60))
        XCTAssertEqual(exactly.map(\.id), [WalkReminder.stillRunningID])
        let forgotten = WalkReminder.reminders(start: start, plannedWalkMinutes: 30, now: start.addingTimeInterval(200 * 60))
        XCTAssertTrue(forgotten.isEmpty)
    }

    func testAWalkOnlyMakesUpWhatTheStampStillNeeds() {
        // 20 minutes already in a 30-minute stamp: the reminder comes after 10 more.
        let stamp = WalkReminder.Stamp(length: 30, carried: 20)
        let reminders = WalkReminder.reminders(start: start, plannedWalkMinutes: 30, filling: stamp, now: start)
        XCTAssertEqual(minutesAfterStart(reminders), [10, Progression.timerReviewFloorMinutes])
        XCTAssertEqual(reminders.first?.title, "That fills your stamp.")
        XCTAssertEqual(reminders.first?.body, "With the 20 minutes from earlier, that's 30. Stop the walk when you're done.")
    }

    func testAnEmptyStampRemindsAtItsOwnLength() {
        // The last stamp of a day that doesn't divide evenly is shorter than the others.
        let reminders = WalkReminder.reminders(start: start, plannedWalkMinutes: 49,
                                               filling: WalkReminder.Stamp(length: 48, carried: 0), now: start)
        XCTAssertEqual(minutesAfterStart(reminders).first, 48)
        XCTAssertEqual(reminders.first?.title, "That's your 48 minutes.")
    }

    func testOneMinuteIsSingular() {
        let reminders = WalkReminder.reminders(start: start, plannedWalkMinutes: 1, now: start)
        XCTAssertEqual(reminders.first?.title, "That's your 1 minute.")
    }

    func testTheWordsSayWalkAndNeverBout() {
        let words = WalkReminder.reminders(start: start, plannedWalkMinutes: 30, now: start)
            .flatMap { [$0.title, $0.body] } + HowItWorks.lines.flatMap { [$0.title, $0.text] }
        XCTAssertFalse(words.contains { $0.localizedCaseInsensitiveContains("bout") })
    }

    // MARK: - How it works

    func testTheXPLineCountsTowardTheNextLevel() {
        XCTAssertEqual(HowItWorks.xpLine(totalXP: 0), "0 of 500 XP toward Level 2")
        XCTAssertEqual(HowItWorks.xpLine(totalXP: 1240), "240 of 500 XP toward Level 4")
        XCTAssertEqual(HowItWorks.xpLine(totalXP: 1500), "0 of 500 XP toward Level 5")
    }

    func testTheRulesQuoteTheRealNumbers() {
        let text = HowItWorks.lines.map(\.text).joined(separator: " ")
        for number in [Progression.xpPerMinute, Progression.fullBoutBonus, Progression.dailyTargetBonus, Progression.xpPerLevel] {
            XCTAssertTrue(text.contains("\(number) "), "\(number) is missing")
        }
        XCTAssertTrue(text.contains("90%"))
    }
}
