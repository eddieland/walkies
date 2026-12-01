import XCTest
@testable import Walkies

final class WatchSyncTests: XCTestCase {
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    private let base = Date(timeIntervalSince1970: 1_800_000_000)
    private var folder: URL!
    private var url: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("walkies-watch-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        url = folder.appendingPathComponent("walkies.json")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: folder)
    }

    /// Noon on the day `offset` days from the base day, plus `minutes`.
    private func noon(_ offset: Int, plus minutes: Double = 0) -> Date {
        calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: base))!
            .addingTimeInterval(12 * 3600 + minutes * 60)
    }

    /// A store on Day 1, on day 0, with the given minutes walked that morning.
    private func store(walked minutes: Int = 0) -> Store {
        let store = Store(url: url, calendar: calendar)
        store.startIfFirstLaunch(now: noon(0, plus: -180))
        if minutes > 0 { store.logBout(minutes: minutes, endingAt: noon(0, plus: -60)) }
        return store
    }

    private func command(_ action: WatchCommand.Action, at date: Date, timer: Date? = nil) -> WatchCommand {
        WatchCommand(action: action, tappedAt: date, timerStart: timer)
    }

    // MARK: - Snapshot

    func testSnapshotMatchesTheStore() {
        let store = store(walked: 20)
        store.startBout(now: noon(0))
        store.setLook(.tealInk)
        let now = noon(0, plus: 10)
        let snapshot = WatchSync.snapshot(of: store, ledger: WatchLedger(), now: now)

        XCTAssertEqual(snapshot.today, store.todayRecord(now: now))
        XCTAssertEqual(snapshot.day, calendar.startOfDay(for: now))
        XCTAssertEqual(snapshot.dayLabel, "Day 1 of 7")
        XCTAssertEqual(snapshot.activeBoutStart, noon(0))
        XCTAssertEqual(snapshot.timerReviewTime, store.timerReviewTime)
        XCTAssertEqual(snapshot.streak, store.streak(now: now))
        XCTAssertEqual(snapshot.level, store.level)
        XCTAssertEqual(snapshot.chosenLook, .tealInk)
        XCTAssertNil(snapshot.checkIn)
        XCTAssertEqual(snapshot.minutes(now: now, calendar: calendar), store.minutesToday(now: now))
        XCTAssertTrue(snapshot.isCurrent(now: now, calendar: calendar))
        XCTAssertFalse(snapshot.isCurrent(now: noon(1), calendar: calendar))
    }

    func testSnapshotOffersTheCheckInWithEachAnswersPlanDay() {
        let store = store(walked: 40)   // Day 1's card filled
        let now = noon(1)
        let snapshot = WatchSync.snapshot(of: store, ledger: WatchLedger(), now: now)

        XCTAssertNil(snapshot.today)
        XCTAssertNil(snapshot.dayLabel)
        XCTAssertEqual(snapshot.checkIn, WatchSnapshot.CheckIn(fineDay: 2, soreDay: 1, limitMinutes: nil,
                                                               canChangeTarget: true, latestPlanDay: 1))
    }

    func testSnapshotCheckInCarriesTheLimit() {
        let store = store(walked: 40)
        store.setDailyLimit(30, now: noon(0))
        let snapshot = WatchSync.snapshot(of: store, ledger: WatchLedger(), now: noon(1))
        XCTAssertEqual(snapshot.checkIn?.limitMinutes, 30)
    }

    func testSnapshotListsHandledCommands() {
        let store = store()
        var ledger = WatchLedger()
        let start = command(.start, at: noon(0))
        WatchSync.apply(start, to: store, ledger: &ledger)
        XCTAssertEqual(WatchSync.snapshot(of: store, ledger: ledger, now: noon(0)).handled, [start.id])
    }

    func testSameContentIgnoresWhenItWasMade() {
        let store = store(walked: 20)
        let a = WatchSync.snapshot(of: store, ledger: WatchLedger(), now: noon(0))
        var b = a
        b.madeAt = noon(0, plus: 5)
        XCTAssertTrue(a.sameContent(as: b))
        b.streak += 1
        XCTAssertFalse(a.sameContent(as: b))
        XCTAssertFalse(a.sameContent(as: nil))
    }

    // MARK: - Commands applied with the tap time

    func testStartUsesTheTapTime() {
        let store = store()
        var ledger = WatchLedger()
        XCTAssertEqual(WatchSync.apply(command(.start, at: noon(0, plus: -5)), to: store, ledger: &ledger), .applied)
        XCTAssertEqual(store.state.activeBoutStart, noon(0, plus: -5))
    }

    func testStopRecordsTheWalkUpToTheTap() {
        let store = store()
        var ledger = WatchLedger()
        WatchSync.apply(command(.start, at: noon(0)), to: store, ledger: &ledger)
        XCTAssertEqual(WatchSync.apply(command(.stop, at: noon(0, plus: 30), timer: noon(0)), to: store, ledger: &ledger), .applied)

        XCTAssertNil(store.state.activeBoutStart)
        let bout = store.todayRecord(now: noon(0))?.bouts.last
        XCTAssertEqual(bout?.start, noon(0))
        XCTAssertEqual(bout?.end, noon(0, plus: 30))
    }

    func testStopUnderAMinuteRecordsNothing() {
        let store = store()
        var ledger = WatchLedger()
        WatchSync.apply(command(.start, at: noon(0)), to: store, ledger: &ledger)
        WatchSync.apply(command(.stop, at: noon(0, plus: 0.5), timer: noon(0)), to: store, ledger: &ledger)
        XCTAssertNil(store.state.activeBoutStart)
        XCTAssertEqual(store.todayRecord(now: noon(0))?.bouts, [])
    }

    func testDiscardStopsWithoutAWalk() {
        let store = store()
        var ledger = WatchLedger()
        WatchSync.apply(command(.start, at: noon(0)), to: store, ledger: &ledger)
        XCTAssertEqual(WatchSync.apply(command(.discard, at: noon(0, plus: 40), timer: noon(0)), to: store, ledger: &ledger), .applied)
        XCTAssertNil(store.state.activeBoutStart)
        XCTAssertEqual(store.todayRecord(now: noon(0))?.bouts, [])
    }

    func testCheckInAppliesEachAnswerAsThePhoneWould() {
        for sore in [false, true] {
            let watched = store(walked: 40)
            var ledger = WatchLedger()
            XCTAssertEqual(WatchSync.apply(command(.checkIn(sore: sore), at: noon(1)), to: watched, ledger: &ledger, now: noon(1)), .applied)

            try? FileManager.default.removeItem(at: url)
            let tapped = store(walked: 40)
            tapped.checkIn(sore: sore, now: noon(1))
            XCTAssertEqual(watched.todayRecord(now: noon(1))?.planDay, tapped.todayRecord(now: noon(1))?.planDay)
            XCTAssertEqual(watched.todayRecord(now: noon(1))?.soreAtCheckIn, sore)
            try? FileManager.default.removeItem(at: url)
        }
    }

    func testCheckInWhenNotAskedDoesNothing() {
        let store = store(walked: 40)
        var ledger = WatchLedger()
        XCTAssertEqual(WatchSync.apply(command(.checkIn(sore: true), at: noon(0)), to: store, ledger: &ledger, now: noon(0)), .notNeeded)
        XCTAssertEqual(store.state.days.count, 1)
        XCTAssertNil(store.todayRecord(now: noon(0))?.soreAtCheckIn)
    }

    func testACheckInFromADayThatHasEndedDoesNothing() {
        // Tapped late on day 1 while the phone was out of reach, and only delivered on day 2.
        let store = store(walked: 40)
        var ledger = WatchLedger()
        let tap = command(.checkIn(sore: false), at: noon(1, plus: 11 * 60 + 50))
        XCTAssertEqual(WatchSync.apply(tap, to: store, ledger: &ledger, now: noon(2)), .stale)
        XCTAssertEqual(store.state.days.count, 1)
        XCTAssertTrue(ledger.handled.contains(tap.id))
    }

    func testACheckInFromBeforeTheLatestCardDoesNothing() {
        // She checked in on the phone on day 2; the watch's day-1 answer arrives after it.
        let store = store(walked: 40)
        store.checkIn(sore: false, now: noon(2))
        let before = store.state.days
        var ledger = WatchLedger()
        XCTAssertEqual(WatchSync.apply(command(.checkIn(sore: true), at: noon(1)), to: store, ledger: &ledger, now: noon(1)), .stale)
        XCTAssertEqual(store.state.days, before)
        XCTAssertNil(store.todayRecord(now: noon(1)))
    }

    // MARK: - Duplicates, stale and out-of-order commands

    func testTheSameCommandTwiceIsAppliedOnce() {
        let store = store()
        var ledger = WatchLedger()
        let start = command(.start, at: noon(0))
        let stop = command(.stop, at: noon(0, plus: 30), timer: noon(0))
        WatchSync.apply(start, to: store, ledger: &ledger)
        WatchSync.apply(stop, to: store, ledger: &ledger)

        XCTAssertEqual(WatchSync.apply(start, to: store, ledger: &ledger), .duplicate)
        XCTAssertEqual(WatchSync.apply(stop, to: store, ledger: &ledger), .duplicate)
        XCTAssertNil(store.state.activeBoutStart)
        XCTAssertEqual(store.todayRecord(now: noon(0))?.bouts.count, 1)
    }

    func testStartWhileATimerRunsDoesNothing() {
        let store = store()
        store.startBout(now: noon(0))
        var ledger = WatchLedger()
        XCTAssertEqual(WatchSync.apply(command(.start, at: noon(0, plus: 5)), to: store, ledger: &ledger), .timerRunning)
        XCTAssertEqual(store.state.activeBoutStart, noon(0))
    }

    func testStopWithNothingRunningDoesNothing() {
        let store = store(walked: 20)
        var ledger = WatchLedger()
        XCTAssertEqual(WatchSync.apply(command(.stop, at: noon(0), timer: noon(0, plus: -30)), to: store, ledger: &ledger), .noTimer)
        XCTAssertEqual(WatchSync.apply(command(.discard, at: noon(0, plus: 1), timer: noon(0, plus: -30)), to: store, ledger: &ledger), .noTimer)
        XCTAssertEqual(store.todayRecord(now: noon(0))?.bouts.count, 1)
    }

    func testStopForAnEarlierTimerLeavesTheRunningOneAlone() {
        // The watch stopped a timer the phone had already stopped, and the phone has since started another.
        let store = store()
        store.startBout(now: noon(0, plus: 10))
        var ledger = WatchLedger()
        XCTAssertEqual(WatchSync.apply(command(.stop, at: noon(0, plus: 20), timer: noon(0)), to: store, ledger: &ledger), .otherTimer)
        XCTAssertEqual(store.state.activeBoutStart, noon(0, plus: 10))
        XCTAssertEqual(store.todayRecord(now: noon(0))?.bouts, [])
    }

    func testACommandTappedBeforeOneAlreadyAppliedDoesNothing() {
        // Start and Stop arrived the wrong way round: applying the start late would leave a timer running.
        let store = store()
        var ledger = WatchLedger()
        let start = command(.start, at: noon(0))
        let stop = command(.stop, at: noon(0, plus: 30), timer: noon(0))
        XCTAssertEqual(WatchSync.apply(stop, to: store, ledger: &ledger), .noTimer)
        XCTAssertEqual(WatchSync.apply(start, to: store, ledger: &ledger), .outOfOrder)
        XCTAssertNil(store.state.activeBoutStart)
        // Both count as dealt with, so the watch stops waiting on them.
        XCTAssertEqual(ledger.handled, [stop.id, start.id])
        XCTAssertEqual(ledger.lastTap, noon(0, plus: 30))
    }

    func testAStartTappedBeforeThePhonesOwnWalkDoesNothing() {
        // Start on the watch at 12:00, queued; the phone starts at 12:01 and stops at 12:30;
        // then the watch's Start arrives. It must not start a timer back-dated to 12:00.
        let store = store()
        store.startBout(now: noon(0, plus: 1))
        store.stopBout(now: noon(0, plus: 30))
        var ledger = WatchLedger()
        XCTAssertEqual(WatchSync.apply(command(.start, at: noon(0)), to: store, ledger: &ledger), .stale)
        XCTAssertNil(store.state.activeBoutStart)
        XCTAssertEqual(store.todayRecord(now: noon(0))?.bouts.count, 1)
    }

    func testAStartTappedBeforeAPhoneDiscardDoesNothing() {
        let store = store()
        store.startBout(now: noon(0, plus: 1))
        store.discardBout(now: noon(0, plus: 5))
        var ledger = WatchLedger()
        XCTAssertEqual(WatchSync.apply(command(.start, at: noon(0)), to: store, ledger: &ledger), .stale)
        XCTAssertNil(store.state.activeBoutStart)
    }

    func testAStartTappedAfterThePhonesLastWalkStillApplies() {
        let store = store()
        store.startBout(now: noon(0, plus: -60))
        store.stopBout(now: noon(0, plus: -30))
        var ledger = WatchLedger()
        XCTAssertEqual(WatchSync.apply(command(.start, at: noon(0)), to: store, ledger: &ledger), .applied)
        XCTAssertEqual(store.state.activeBoutStart, noon(0))
    }

    func testTheLedgerKeepsTheLatestIds() {
        var ledger = WatchLedger()
        let commands = (0..<(WatchLedger.kept + 5)).map { command(.start, at: noon(0, plus: Double($0))) }
        for command in commands { ledger.note(command, inOrder: true) }
        XCTAssertEqual(ledger.handled, commands.suffix(WatchLedger.kept).map(\.id))
        XCTAssertEqual(ledger.lastTap, commands.last?.tappedAt)
    }

    // MARK: - A timer that looks forgotten

    func testAPlainStopOfAForgottenTimerIsNotCredited() {
        let store = store()
        var ledger = WatchLedger()
        WatchSync.apply(command(.start, at: noon(0, plus: -182)), to: store, ledger: &ledger)
        XCTAssertEqual(WatchSync.apply(command(.stop, at: noon(0), timer: noon(0, plus: -182)), to: store, ledger: &ledger), .needsReview)
        XCTAssertEqual(store.state.activeBoutStart, noon(0, plus: -182))
        XCTAssertEqual(store.todayRecord(now: noon(0))?.bouts, [])
    }

    func testKeepAfterReviewRecordsWhatThePhonesKeepAllWould() {
        // 182 minutes and 50 seconds: the phone's "Keep all" records the seconds too, so the watch's does.
        let start = noon(0, plus: -182)
        let tap = noon(0, plus: 50.0 / 60)
        let watched = store()
        var ledger = WatchLedger()
        WatchSync.apply(command(.start, at: start), to: watched, ledger: &ledger)
        XCTAssertEqual(WatchSync.apply(command(.keep, at: tap, timer: start), to: watched, ledger: &ledger), .applied)
        XCTAssertNil(watched.state.activeBoutStart)
        let kept = watched.todayRecord(now: noon(0))?.bouts

        try? FileManager.default.removeItem(at: url)
        let phone = store()
        phone.startBout(now: start)
        phone.stopBout(now: tap)
        XCTAssertEqual(kept?.map { [$0.start, $0.end] }, phone.todayRecord(now: noon(0))?.bouts.map { [$0.start, $0.end] })
        XCTAssertEqual(kept?.first?.end, tap)
    }

    func testAStopOfATimerStartedYesterdayNeedsReview() {
        let store = store()
        var ledger = WatchLedger()
        let start = noon(0, plus: 11 * 60 + 50)   // 23:50
        WatchSync.apply(command(.start, at: start), to: store, ledger: &ledger)
        let stop = command(.stop, at: start.addingTimeInterval(20 * 60), timer: start)
        XCTAssertEqual(WatchSync.apply(stop, to: store, ledger: &ledger), .needsReview)
        XCTAssertEqual(store.state.activeBoutStart, start)
    }

    func testTheReviewTimeIsWhenStopStartsToAsk() {
        for (start, planned) in [(noon(0), 30), (noon(0), 60), (noon(0, plus: 11 * 60), 30), (noon(0, plus: -12 * 60), 120)] {
            let review = Progression.timerReviewTime(start: start, plannedWalkMinutes: planned, calendar: calendar)
            func asks(_ at: Date) -> Bool {
                Progression.timerNeedsReview(
                    elapsedMinutes: at.timeIntervalSince(start) / 60, plannedWalkMinutes: planned,
                    startedOnEarlierDay: calendar.startOfDay(for: start) < calendar.startOfDay(for: at))
            }
            XCTAssertFalse(asks(review.addingTimeInterval(-1)), "\(start) \(planned)")
            XCTAssertTrue(asks(review.addingTimeInterval(1)), "\(start) \(planned)")
        }
    }

    func testTheSnapshotAsksWhenThePhoneWould() {
        let store = store()
        store.startBout(now: noon(0))
        let snapshot = WatchSync.snapshot(of: store, ledger: WatchLedger(), now: noon(0))
        for minutes in [0.5, 30, 89, 91, 200] {
            let at = noon(0, plus: minutes)
            XCTAssertEqual(snapshot.stopNeedsReview(now: at), store.stopNeedsReview(now: at) && minutes >= 1, "\(minutes)")
        }
    }

    // MARK: - What the watch shows before the phone answers

    func testTheWatchsGuessMatchesWhatThePhoneDoes() {
        let store = store(walked: 20)
        var ledger = WatchLedger()
        var guess = WatchSync.snapshot(of: store, ledger: ledger, now: noon(0))
        let commands = [command(.start, at: noon(0)), command(.stop, at: noon(0, plus: 25), timer: noon(0)),
                        command(.start, at: noon(0, plus: 60)),
                        command(.keep, at: noon(0, plus: 75), timer: noon(0, plus: 60)),
                        command(.start, at: noon(0, plus: 120)),
                        command(.discard, at: noon(0, plus: 130), timer: noon(0, plus: 120))]
        for command in commands {
            guess = guess.applying(command, calendar: calendar)
            WatchSync.apply(command, to: store, ledger: &ledger)
            let phone = WatchSync.snapshot(of: store, ledger: ledger, now: command.tappedAt)
            XCTAssertEqual(guess.activeBoutStart, phone.activeBoutStart)
            XCTAssertEqual(guess.timerReviewTime, phone.timerReviewTime)
            XCTAssertEqual(guess.today?.bouts.map { [$0.start, $0.end] }, phone.today?.bouts.map { [$0.start, $0.end] })
        }
    }

    func testTheWatchsGuessAtACheckInMatchesThePhone() {
        let store = store(walked: 40)
        var ledger = WatchLedger()
        let before = WatchSync.snapshot(of: store, ledger: ledger, now: noon(1))
        let tap = command(.checkIn(sore: false), at: noon(1))
        let guess = before.applying(tap, calendar: calendar)
        XCTAssertEqual(WatchSync.apply(tap, to: store, ledger: &ledger, now: noon(1)), .applied)
        let phone = WatchSync.snapshot(of: store, ledger: ledger, now: noon(1))

        XCTAssertEqual(guess.today, phone.today)
        XCTAssertEqual(guess.dayLabel, "Day 2 of 7")
        XCTAssertEqual(guess.dayLabel, phone.dayLabel)
        XCTAssertNil(guess.checkIn)
    }

    func testTheWatchDoesNotGuessACreditForAForgottenTimer() {
        let store = store()
        store.startBout(now: noon(0, plus: -182))
        let snapshot = WatchSync.snapshot(of: store, ledger: WatchLedger(), now: noon(0))
        let guess = snapshot.applying(command(.stop, at: noon(0), timer: noon(0, plus: -182)), calendar: calendar)
        XCTAssertEqual(guess, snapshot)
    }

    // MARK: - Encoding

    func testSnapshotsAndCommandsRoundTrip() throws {
        let store = store(walked: 20)
        store.startBout(now: noon(0))
        let snapshot = WatchSync.snapshot(of: store, ledger: WatchLedger(), now: noon(0, plus: 3))
        XCTAssertEqual(WatchSync.decode(WatchSnapshot.self, from: WatchSync.encode(snapshot)), snapshot)

        let checkIn = WatchSync.snapshot(of: self.store(walked: 40), ledger: WatchLedger(), now: noon(1))
        XCTAssertEqual(WatchSync.decode(WatchSnapshot.self, from: WatchSync.encode(checkIn)), checkIn)

        let actions: [WatchCommand.Action] = [.start, .stop, .keep, .discard,
                                              .checkIn(sore: true), .checkIn(sore: false)]
        for action in actions {
            let sent = command(action, at: noon(0, plus: 1.234), timer: noon(0).addingTimeInterval(0.123))
            let got = try XCTUnwrap(WatchSync.decode(WatchCommand.self, from: WatchSync.encode(sent)))
            XCTAssertEqual(got, sent)
            XCTAssertTrue(WatchSync.sameTimer(noon(0).addingTimeInterval(0.123), got.timerStart))
        }
        XCTAssertNil(WatchSync.decode(WatchCommand.self, from: "not data"))
    }

    // MARK: - Wording

    func testTheDayLabelFollowsThePhase() {
        XCTAssertEqual(Plan.dayLabel(planDay: 5, limit: nil), "Day 5 of 7")
        XCTAssertEqual(Plan.dayLabel(planDay: 9, limit: nil), "Day 9")
        XCTAssertEqual(Plan.dayLabel(planDay: Plan.current.firstSteadyDay, limit: nil), "Full plan")
        XCTAssertEqual(Plan.dayLabel(planDay: 5, limit: 30), "Your limit")
    }
}
