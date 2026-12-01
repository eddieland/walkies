import XCTest
@testable import Walkies

final class WatchGlanceTests: XCTestCase {
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    private let base = Date(timeIntervalSince1970: 1_800_000_000)

    private var day: Date { calendar.startOfDay(for: base) }
    private var noon: Date { day.addingTimeInterval(12 * 3600) }

    /// A snapshot of `day` on Day 5 (90 minutes), with walks of these lengths ending in turn before 11:00.
    private func snapshot(walked: [Int] = [], timerStart: Date? = nil, look: Look? = nil) -> WatchSnapshot {
        let bouts = walked.enumerated().map { index, minutes in
            let end = day.addingTimeInterval(Double(8 + index) * 3600)
            return Bout(start: end.addingTimeInterval(-Double(minutes) * 60), end: end)
        }
        let record = DayRecord(date: day, planDay: 5, bouts: bouts, soreAtCheckIn: false)
        return WatchSnapshot(madeAt: noon, day: day, today: record, dayLabel: record.dayLabel,
                             activeBoutStart: timerStart, timerReviewTime: nil, checkIn: nil,
                             streak: 2, level: 1, look: look?.rawValue, handled: [])
    }

    func testNoSnapshotSaysToOpenThePhone() {
        let glance = WatchGlance(snapshot: nil, now: noon, calendar: calendar)
        XCTAssertEqual(glance.state, .noPhone)
        XCTAssertEqual(glance.fraction, 0)
        XCTAssertEqual(glance.look, .girlyPop)
    }

    func testYesterdaysSnapshotIsNotToday() {
        let start = noon.addingTimeInterval(-600)
        let glance = WatchGlance(snapshot: snapshot(walked: [30], timerStart: start),
                                 now: noon.addingTimeInterval(24 * 3600), calendar: calendar)
        XCTAssertEqual(glance.state, .notToday)
        XCTAssertEqual(glance.walkedMinutes, 0)
        // A timer still running is still shown, so it isn't forgotten.
        XCTAssertEqual(glance.timerStart, start)
    }

    func testCheckInWhenThePhoneAsks() {
        var asking = snapshot()
        asking.today = nil
        asking.checkIn = .init(fineDay: 5, soreDay: 4, limitMinutes: nil, canChangeTarget: true, latestPlanDay: 4)
        XCTAssertEqual(WatchGlance(snapshot: asking, now: noon, calendar: calendar).state, .checkIn)
        asking.checkIn = nil
        XCTAssertEqual(WatchGlance(snapshot: asking, now: noon, calendar: calendar).state, .notToday)
    }

    func testCardShowsMinutesAgainstTarget() {
        let glance = WatchGlance(snapshot: snapshot(walked: [30, 15], look: .tealInk), now: noon, calendar: calendar)
        XCTAssertEqual(glance.state, .card)
        XCTAssertEqual(glance.walkedMinutes, 45)
        XCTAssertEqual(glance.targetMinutes, 90)
        XCTAssertEqual(glance.fraction, 0.5, accuracy: 0.0001)
        XCTAssertEqual(glance.dayLabel, "Day 5 of 7")
        XCTAssertFalse(glance.done)
        XCTAssertEqual(glance.look, .tealInk)
    }

    func testRunningTimerCountsTowardsTheTotal() {
        let start = noon.addingTimeInterval(-12 * 60 - 30)
        let glance = WatchGlance(snapshot: snapshot(walked: [30], timerStart: start), now: noon, calendar: calendar)
        XCTAssertEqual(glance.walkedMinutes, 42)
        XCTAssertEqual(glance.timerStart, start)
    }

    func testDoneAtTheCardsTolerance() {
        // 81 of 90 is the 90% the card counts as met; 80 is not.
        XCTAssertTrue(WatchGlance(snapshot: snapshot(walked: [30, 30, 21]), now: noon, calendar: calendar).done)
        XCTAssertFalse(WatchGlance(snapshot: snapshot(walked: [30, 30, 20]), now: noon, calendar: calendar).done)
        let over = WatchGlance(snapshot: snapshot(walked: [60, 60]), now: noon, calendar: calendar)
        XCTAssertEqual(over.fraction, 1)
    }

    func testARunningTimerNeverMakesTheCardDone() {
        // 60 recorded and 25 being timed is past 81, but the timer may yet be discarded: the phone
        // and the watch app don't call the card complete, so neither does the face.
        let start = noon.addingTimeInterval(-25 * 60)
        let glance = WatchGlance(snapshot: snapshot(walked: [30, 30], timerStart: start), now: noon, calendar: calendar)
        XCTAssertEqual(glance.walkedMinutes, 85)
        XCTAssertFalse(glance.done)
        // Once it is recorded, it is.
        XCTAssertTrue(WatchGlance(snapshot: snapshot(walked: [30, 30, 25]), now: noon, calendar: calendar).done)
    }

    func testTheFaceNeedsWakingOnlyWhenWhatItShowsChanges() {
        let walking = snapshot(walked: [30], timerStart: noon.addingTimeInterval(-600))
        var later = walking
        later.madeAt = noon.addingTimeInterval(60)
        later.streak += 1   // not on the face
        XCTAssertFalse(WatchGlance.differs(walking, later, now: noon, calendar: calendar))

        var stopped = walking
        stopped.activeBoutStart = nil
        XCTAssertTrue(WatchGlance.differs(walking, stopped, now: noon, calendar: calendar))
        XCTAssertTrue(WatchGlance.differs(snapshot(walked: [30]), snapshot(walked: [30, 10]), now: noon, calendar: calendar))
        XCTAssertTrue(WatchGlance.differs(snapshot(), snapshot(look: .tealInk), now: noon, calendar: calendar))
        XCTAssertTrue(WatchGlance.differs(nil, snapshot(), now: noon, calendar: calendar))

        // A new day's check-in after yesterday's card.
        var asking = snapshot()
        asking.day = day.addingTimeInterval(24 * 3600)
        asking.today = nil
        asking.checkIn = .init(fineDay: 6, soreDay: 5, limitMinutes: nil, canChangeTarget: true, latestPlanDay: 5)
        XCTAssertTrue(WatchGlance.differs(snapshot(walked: [30]), asking, now: noon.addingTimeInterval(24 * 3600), calendar: calendar))
    }

    func testTimelineWithoutTimerIsNowAndMidnight() {
        let dates = WatchGlance.timeline(for: snapshot(walked: [30]), now: noon, calendar: calendar)
        XCTAssertEqual(dates, [noon, day.addingTimeInterval(24 * 3600)])
        XCTAssertEqual(WatchGlance.timeline(for: nil, now: noon, calendar: calendar).count, 2)
    }

    func testTimelineTicksOnTheTimersWholeMinutes() {
        let start = noon.addingTimeInterval(-90)
        let dates = WatchGlance.timeline(for: snapshot(timerStart: start), now: noon, calendar: calendar)
        XCTAssertEqual(dates.first, noon)
        // The next whole minute of the timer is 2 minutes after its start, then each minute for an hour.
        XCTAssertEqual(dates[1], start.addingTimeInterval(120))
        XCTAssertEqual(dates[WatchGlance.timerHorizon], start.addingTimeInterval(Double(WatchGlance.timerHorizon + 1) * 60))
        XCTAssertEqual(dates.last, day.addingTimeInterval(24 * 3600))
        XCTAssertEqual(dates.count, WatchGlance.timerHorizon + 2)
        XCTAssertEqual(dates, dates.sorted())
        // Each moment shows one more minute than the one before.
        let minutes = dates.dropLast().map {
            WatchGlance(snapshot: snapshot(timerStart: start), now: $0, calendar: calendar).walkedMinutes
        }
        XCTAssertEqual(Array(minutes.dropFirst()), Array(2...(WatchGlance.timerHorizon + 1)))
    }

    func testRenewalAfterTheLastTimerMinute() {
        let start = noon.addingTimeInterval(-90)
        let dates = WatchGlance.timeline(for: snapshot(timerStart: start), now: noon, calendar: calendar)
        XCTAssertEqual(WatchGlance.renewal(for: snapshot(timerStart: start), now: noon), dates[WatchGlance.timerHorizon])
        XCTAssertNil(WatchGlance.renewal(for: snapshot(), now: noon))
    }
}
