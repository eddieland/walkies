import XCTest
@testable import Walkies

final class StoreTests: XCTestCase {
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    private let base = Date(timeIntervalSince1970: 1_800_000_000)
    private var folder: URL!
    private var url: URL!

    override func setUpWithError() throws {
        // A folder per test, so a file set aside beside the save file is cleaned up too.
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("walkies-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        url = folder.appendingPathComponent("walkies.json")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: folder)
    }

    private func filesInFolder() throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted()
    }

    private func record(_ store: Store, _ offset: Int) -> DayRecord? {
        store.todayRecord(now: noon(offset))
    }

    /// A store on Day 1 with the given minutes walked on day 0.
    private func storeWithFirstDay(minutes: Int) -> Store {
        let store = Store(url: url, calendar: calendar)
        store.startIfFirstLaunch(now: noon(0))
        if minutes > 0 { store.logBout(minutes: minutes, endingAt: noon(0)) }
        return store
    }

    /// Noon on the day `offset` days from the base day.
    private func noon(_ offset: Int) -> Date {
        calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: base))!.addingTimeInterval(12 * 3600)
    }

    private func suggestion(day: Int, minutes: Double) -> WalkSuggestion {
        let start = noon(day).addingTimeInterval(3600)
        return WalkSuggestion(interval: DateInterval(start: start, end: start.addingTimeInterval(minutes * 60)))
    }

    func testAcceptedSuggestionCountsAsABout() {
        let store = Store(url: url, calendar: calendar)
        store.startIfFirstLaunch(now: noon(0))
        let walk = suggestion(day: 0, minutes: 25)
        store.accept(walk)

        XCTAssertEqual(store.todayRecord(now: noon(0))?.minutes, 25)
        XCTAssertEqual(WalkDetection.suggestions(walks: [walk.interval], claimed: store.claimedIntervals(now: noon(0)), asOf: .distantFuture), [])
    }

    func testDeclinedSuggestionStaysAwayAfterRelaunch() {
        let store = Store(url: url, calendar: calendar)
        store.startIfFirstLaunch(now: noon(0))
        let walk = suggestion(day: 0, minutes: 25)
        store.markAnswered(walk)

        let relaunched = Store(url: url, calendar: calendar)
        XCTAssertEqual(relaunched.todayRecord(now: noon(0))?.minutes, 0)
        XCTAssertEqual(WalkDetection.suggestions(walks: [walk.interval], claimed: relaunched.claimedIntervals(now: noon(0)), asOf: .distantFuture), [])
    }

    func testRunningBoutIsClaimed() {
        let store = Store(url: url, calendar: calendar)
        store.startIfFirstLaunch(now: noon(0))
        store.startBout(now: noon(0))
        let now = noon(0).addingTimeInterval(20 * 60)
        let found = WalkDetection.suggestions(walks: [DateInterval(start: noon(0), end: now)],
                                              claimed: store.claimedIntervals(now: now), asOf: .distantFuture)
        XCTAssertEqual(found, [])
    }

    func testStateSavedBeforeSuggestionsStillLoads() throws {
        let old = #"{"days":[{"date":\#(calendar.startOfDay(for: base).timeIntervalSinceReferenceDate),"planDay":3,"bouts":[]}]}"#
        try Data(old.utf8).write(to: url)
        let store = Store(url: url, calendar: calendar)
        XCTAssertEqual(store.state.days.first?.planDay, 3)
    }

    func testWalkLoggedForASkippedDayGetsItsOwnRecord() {
        let store = Store(url: url, calendar: calendar)
        store.startIfFirstLaunch(now: noon(0))
        store.logBout(minutes: 40, endingAt: noon(0))  // Day 1 met
        store.checkIn(sore: false, now: noon(2))       // day 1 of the gap was skipped

        store.logBout(minutes: 30, endingAt: noon(1))

        let skipped = store.todayRecord(now: noon(1))
        XCTAssertEqual(skipped?.minutes, 30)
        XCTAssertEqual(skipped?.planDay, 2)
        XCTAssertEqual(store.todayRecord(now: noon(2))?.minutes, 0)
        // Today was held at Day 1 for the skipped day. Now it follows the filled-in day:
        // that one is Day 2 and its 30 minutes miss the target, so today is Day 2 as well.
        XCTAssertEqual(store.todayRecord(now: noon(2))?.planDay, 2)
    }

    // MARK: - Unreadable save file

    func testUnreadableFileIsKeptAndNotOverwritten() throws {
        let garbage = Data("not json at all".utf8)
        try garbage.write(to: url)

        let store = Store(url: url, calendar: calendar)
        XCTAssertTrue(store.state.days.isEmpty)
        store.startIfFirstLaunch(now: noon(0))

        let files = try filesInFolder()
        XCTAssertEqual(files.count, 2)
        let aside = try XCTUnwrap(files.first { $0.hasPrefix("walkies-unreadable-") && $0.hasSuffix(".json") })
        XCTAssertEqual(try Data(contentsOf: folder.appendingPathComponent(aside)), garbage)

        // The new file is a normal save, and loading it sets nothing else aside.
        let relaunched = Store(url: url, calendar: calendar)
        XCTAssertEqual(relaunched.state.days.map(\.planDay), [1])
        XCTAssertEqual(try filesInFolder().count, 2)
    }

    func testFileInAnOlderShapeThatCannotDecodeIsKept() throws {
        // Valid JSON, wrong shape: the same rule applies as for garbage.
        let wrong = Data(#"{"days":"none"}"#.utf8)
        try wrong.write(to: url)
        let store = Store(url: url, calendar: calendar)
        store.startIfFirstLaunch(now: noon(0))
        let aside = try XCTUnwrap(try filesInFolder().first { $0.hasPrefix("walkies-unreadable-") })
        XCTAssertEqual(try Data(contentsOf: folder.appendingPathComponent(aside)), wrong)
    }

    func testNoFileStartsEmptyAndSetsNothingAside() throws {
        let store = Store(url: url, calendar: calendar)
        XCTAssertTrue(store.state.days.isEmpty)
        XCTAssertEqual(try filesInFolder(), [])
    }

    func testAFreshInstallHasNoCheckInToAnswer() {
        // Before Day 1 starts there is no record at all. That is not a morning waiting for its answer,
        // so the screen must not ask for one.
        let store = Store(url: url, calendar: calendar)
        XCTAssertFalse(store.needsCheckIn(now: noon(0)))

        store.startIfFirstLaunch(now: noon(0))
        XCTAssertFalse(store.needsCheckIn(now: noon(0)))
        XCTAssertTrue(store.needsCheckIn(now: noon(1)), "the first question comes the next morning")
    }

    // MARK: - Save file that can't be opened yet

    /// Saves one met day, then makes the file impossible to open, as it is before the phone's first unlock.
    private func lockedSaveFile() throws -> Data {
        let saved = Store(url: url, calendar: calendar)
        saved.startIfFirstLaunch(now: noon(0))
        saved.logBout(minutes: 40, endingAt: noon(0))
        let bytes = try Data(contentsOf: url)
        try setReadable(false, url)
        try XCTSkipIf((try? Data(contentsOf: url)) != nil, "this environment can read a file with no permissions")
        return bytes
    }

    private func setReadable(_ readable: Bool, _ file: URL) throws {
        try FileManager.default.setAttributes([.posixPermissions: readable ? 0o644 : 0o000], ofItemAtPath: file.path)
    }

    func testFileThatCannotBeOpenedYetIsLeftAloneAndLoadsLater() throws {
        let bytes = try lockedSaveFile()

        let store = Store(url: url, calendar: calendar)
        XCTAssertTrue(store.state.days.isEmpty)
        XCTAssertEqual(try filesInFolder(), ["walkies.json"], "not set aside while it may still open later")

        try setReadable(true, url)
        store.startIfFirstLaunch(now: noon(1))

        XCTAssertEqual(store.state.days.map(\.planDay), [1])
        XCTAssertEqual(store.state.days.first?.minutes, 40)
        XCTAssertTrue(store.needsCheckIn(now: noon(1)), "it carries on from the saved day, not a fresh Day 1")
        XCTAssertEqual(try filesInFolder(), ["walkies.json"])
        XCTAssertEqual(try Data(contentsOf: url), bytes)
    }

    func testFileThatStillCannotBeOpenedIsSetAsideBeforeStartingFresh() throws {
        let bytes = try lockedSaveFile()

        let store = Store(url: url, calendar: calendar)
        store.startIfFirstLaunch(now: noon(1))

        XCTAssertEqual(store.state.days.map(\.date), [calendar.startOfDay(for: noon(1))])
        let files = try filesInFolder()
        XCTAssertEqual(files.count, 2)
        let aside = folder.appendingPathComponent(try XCTUnwrap(files.first { $0.hasPrefix("walkies-unreadable-") }))
        try setReadable(true, aside)
        XCTAssertEqual(try Data(contentsOf: aside), bytes)
    }

    func testSavingNeverWritesOverAFileThatWasNotRead() throws {
        let bytes = try lockedSaveFile()

        let store = Store(url: url, calendar: calendar)
        store.logBout(minutes: 10, endingAt: noon(1))  // any change that saves, without startIfFirstLaunch

        let files = try filesInFolder()
        XCTAssertEqual(files.count, 2)
        let aside = folder.appendingPathComponent(try XCTUnwrap(files.first { $0.hasPrefix("walkies-unreadable-") }))
        try setReadable(true, aside)
        XCTAssertEqual(try Data(contentsOf: aside), bytes)
    }

    /// Pins the save format as of the MVP work. Later fields must be optional so this keeps loading.
    func testCurrentFormatFixtureStillLoads() throws {
        let day0 = calendar.startOfDay(for: base).timeIntervalSinceReferenceDate
        let day1 = day0 + 86_400
        let fixture = """
        {
          "days": [
            {
              "date": \(day0),
              "planDay": 1,
              "bouts": [
                {"id": "11111111-1111-1111-1111-111111111111", "start": \(day0 + 32_400), "end": \(day0 + 33_600)},
                {"id": "22222222-2222-2222-2222-222222222222", "start": \(day0 + 50_400), "end": \(day0 + 51_600)}
              ]
            },
            {
              "date": \(day1),
              "planDay": 2,
              "bouts": [
                {"id": "33333333-3333-3333-3333-333333333333", "start": \(day1 + 32_400), "end": \(day1 + 33_900)}
              ],
              "soreAtCheckIn": false
            }
          ],
          "activeBoutStart": \(day1 + 43_200),
          "answeredSuggestions": [
            {"start": \(day1 + 36_000), "duration": 1500}
          ]
        }
        """
        try Data(fixture.utf8).write(to: url)

        let store = Store(url: url, calendar: calendar)
        XCTAssertEqual(try filesInFolder(), ["walkies.json"], "the fixture must load, not be set aside")
        XCTAssertEqual(store.state.days.map(\.planDay), [1, 2])
        XCTAssertEqual(store.state.days[0].minutes, 40)
        XCTAssertNil(store.state.days[0].soreAtCheckIn)
        XCTAssertEqual(store.state.days[1].minutes, 25)
        XCTAssertEqual(store.state.days[1].soreAtCheckIn, false)
        XCTAssertEqual(store.state.days[1].bouts.first?.id, UUID(uuidString: "33333333-3333-3333-3333-333333333333"))
        XCTAssertEqual(store.state.activeBoutStart, noon(1))
        XCTAssertEqual(store.state.answeredSuggestions,
                       [DateInterval(start: noon(1).addingTimeInterval(-7200), duration: 1500)])
        // Written before the daily limit existed: no limit anywhere, and the targets are the table's.
        XCTAssertNil(store.state.dailyLimitMinutes)
        XCTAssertNil(store.state.look)
        XCTAssertEqual(store.look, .girlyPop, "a file with no look keeps the first one")
        XCTAssertEqual(store.state.days.map(\.limitMinutes), [nil, nil])
        XCTAssertEqual(store.state.days.map(\.plan.totalMinutes), [40, 60])
    }

    // MARK: - Check-in

    func testCheckInAdvancesAfterAMetDay() {
        let store = storeWithFirstDay(minutes: 40)
        store.checkIn(sore: false, now: noon(1))
        XCTAssertEqual(record(store, 1)?.planDay, 2)
        XCTAssertEqual(record(store, 1)?.soreAtCheckIn, false)
    }

    func testCheckInHoldsAfterAMissedDay() {
        let store = storeWithFirstDay(minutes: 20)
        store.checkIn(sore: false, now: noon(1))
        XCTAssertEqual(record(store, 1)?.planDay, 1)
    }

    func testCheckInHoldsAfterASkippedDay() {
        let store = storeWithFirstDay(minutes: 40)
        store.checkIn(sore: false, now: noon(2))
        XCTAssertEqual(record(store, 2)?.planDay, 1)
    }

    func testCheckInHoldsWhenSore() {
        let store = storeWithFirstDay(minutes: 40)
        store.checkIn(sore: true, now: noon(1))
        XCTAssertEqual(record(store, 1)?.planDay, 1)
        XCTAssertEqual(record(store, 1)?.soreAtCheckIn, true)
    }

    func testSecondCheckInTheSameDayIsIgnored() {
        let store = storeWithFirstDay(minutes: 40)
        store.checkIn(sore: true, now: noon(1))
        store.checkIn(sore: false, now: noon(1).addingTimeInterval(3600))
        XCTAssertEqual(store.state.days.count, 2)
        XCTAssertEqual(record(store, 1)?.planDay, 1)
        XCTAssertEqual(record(store, 1)?.soreAtCheckIn, true)
    }

    // MARK: - Changing the check-in answer

    func testChangeCheckInFromSoreToFineAdvances() {
        let store = storeWithFirstDay(minutes: 40)
        store.checkIn(sore: true, now: noon(1))
        store.logBout(minutes: 10, endingAt: noon(1))

        store.changeCheckIn(sore: false, now: noon(1))

        XCTAssertEqual(record(store, 1)?.planDay, 2)
        XCTAssertEqual(record(store, 1)?.soreAtCheckIn, false)
        XCTAssertEqual(record(store, 1)?.minutes, 10, "today's walks stay")
        XCTAssertEqual(Store(url: url, calendar: calendar).todayRecord(now: noon(1))?.planDay, 2, "and it is saved")
    }

    func testChangeCheckInFromFineToSoreHolds() {
        let store = storeWithFirstDay(minutes: 40)
        store.checkIn(sore: false, now: noon(1))
        store.changeCheckIn(sore: true, now: noon(1))
        XCTAssertEqual(record(store, 1)?.planDay, 1)
        XCTAssertEqual(record(store, 1)?.soreAtCheckIn, true)
    }

    func testChangeCheckInOnTheFirstDayDoesNothing() {
        let store = storeWithFirstDay(minutes: 0)
        store.changeCheckIn(sore: true, now: noon(0))
        XCTAssertEqual(record(store, 0)?.planDay, 1)
        XCTAssertNil(record(store, 0)?.soreAtCheckIn)
    }

    func testFirstDayStaysPutAfterAWalkIsLoggedForTheDayBefore() throws {
        // Day 0 is the first day, with no check-in. A full walk logged for the day before gives it
        // an earlier record, but there is still no answer to change and no repeat to explain.
        let store = storeWithFirstDay(minutes: 0)
        store.logBout(minutes: 40, endingAt: noon(-1))
        XCTAssertEqual(record(store, -1)?.planDay, 1)

        store.changeCheckIn(sore: true, now: noon(0))
        store.changeCheckIn(sore: false, now: noon(0))
        XCTAssertEqual(record(store, 0)?.planDay, 1)
        XCTAssertNil(record(store, 0)?.soreAtCheckIn)

        let short = Store(url: folder.appendingPathComponent("short.json"), calendar: calendar)
        short.startIfFirstLaunch(now: noon(0))
        short.logBout(minutes: 10, endingAt: noon(-1))
        XCTAssertNil(short.repeatReason(for: try XCTUnwrap(record(short, 0))))
    }

    // MARK: - Timer

    func testStopBoutFilesUnderTheDayItStarted() {
        let store = storeWithFirstDay(minutes: 0)
        let start = noon(0).addingTimeInterval(11.75 * 3600)  // 23:45
        store.startBout(now: start)
        store.checkIn(sore: false, now: noon(1))
        store.stopBout(now: start.addingTimeInterval(30 * 60))  // 00:15 the next day

        XCTAssertNil(store.state.activeBoutStart)
        XCTAssertEqual(record(store, 0)?.minutes, 30)
        XCTAssertEqual(record(store, 1)?.minutes, 0)
    }

    func testStopBoutCreditingMinutesCountsFromTheStart() {
        let store = storeWithFirstDay(minutes: 0)
        store.startBout(now: noon(0))
        store.stopBout(creditingMinutes: 25, now: noon(0).addingTimeInterval(3 * 3600))

        XCTAssertNil(store.state.activeBoutStart)
        let bouts = record(store, 0)?.bouts ?? []
        XCTAssertEqual(bouts.count, 1)
        XCTAssertEqual(bouts.first?.start, noon(0))
        XCTAssertEqual(bouts.first?.end, noon(0).addingTimeInterval(25 * 60))
    }

    func testStopBoutCreditingNothingRecordsNoWalk() {
        let store = storeWithFirstDay(minutes: 0)
        store.startBout(now: noon(0))
        store.stopBout(creditingMinutes: 0, now: noon(0).addingTimeInterval(3 * 3600))
        XCTAssertNil(store.state.activeBoutStart)
        XCTAssertEqual(record(store, 0)?.bouts, [])
    }

    func testDiscardBoutAddsNothing() {
        let store = storeWithFirstDay(minutes: 0)
        store.startBout(now: noon(0))
        store.discardBout()

        XCTAssertNil(store.state.activeBoutStart)
        XCTAssertEqual(record(store, 0)?.bouts, [])
        XCTAssertNil(Store(url: url, calendar: calendar).state.activeBoutStart, "and it is saved")
    }

    func testStopNeedsReview() {
        let store = storeWithFirstDay(minutes: 0)  // Day 1: 20-minute walks, so the 90-minute floor applies
        XCTAssertFalse(store.stopNeedsReview(now: noon(0)), "no timer running")

        store.startBout(now: noon(0))
        XCTAssertFalse(store.stopNeedsReview(now: noon(0).addingTimeInterval(90 * 60)))
        XCTAssertTrue(store.stopNeedsReview(now: noon(0).addingTimeInterval(91 * 60)))
    }

    func testStopNeedsReviewWhenTheTimerStartedYesterday() {
        let store = storeWithFirstDay(minutes: 0)
        let start = noon(0).addingTimeInterval(11.75 * 3600)  // 23:45
        store.startBout(now: start)
        XCTAssertFalse(store.stopNeedsReview(now: start.addingTimeInterval(10 * 60)))
        XCTAssertTrue(store.stopNeedsReview(now: start.addingTimeInterval(30 * 60)))
    }

    // MARK: - Deleting

    func testDeleteBoutFlipsTargetMetAndXP() throws {
        let store = storeWithFirstDay(minutes: 0)
        store.logBout(minutes: 20, endingAt: noon(0))
        store.logBout(minutes: 20, endingAt: noon(0).addingTimeInterval(3600))
        XCTAssertEqual(record(store, 0)?.targetMet, true)
        XCTAssertEqual(store.totalXP, 80 + 50 + 100)

        let id = try XCTUnwrap(record(store, 0)?.bouts.last?.id)
        store.deleteBout(id: id)

        XCTAssertEqual(record(store, 0)?.targetMet, false)
        XCTAssertEqual(store.totalXP, 40 + 25)
    }

    // MARK: - Small walks add up

    func testAWalkLoggedOverATimedOneCountsOnce() {
        let store = storeWithFirstDay(minutes: 0)   // Day 1: 2 × 20
        store.startBout(now: noon(0))
        store.stopBout(now: noon(0).addingTimeInterval(20 * 60))
        store.logBout(minutes: 20, endingAt: noon(0).addingTimeInterval(20 * 60))
        XCTAssertEqual(record(store, 0)?.minutes ?? 0, 20, accuracy: 0.001)
        XCTAssertEqual(record(store, 0)?.targetMet, false)
        XCTAssertEqual(store.totalXP, 40 + 25)
    }

    func testMinutesTodayCountTimeTheRunningWalkSharesOnce() {
        let store = storeWithFirstDay(minutes: 0)
        store.logBout(minutes: 20, endingAt: noon(0).addingTimeInterval(20 * 60))
        store.startBout(now: noon(0).addingTimeInterval(10 * 60))
        XCTAssertEqual(store.minutesToday(now: noon(0).addingTimeInterval(30 * 60)), 30, accuracy: 0.001)
    }

    func testATimedWalkIsRemindedOfWhatItsStampStillNeeds() throws {
        let store = storeWithFirstDay(minutes: 12)   // Day 1: 2 × 20, 12 walked by noon
        XCTAssertEqual(store.stampBeingFilled(by: noon(0).addingTimeInterval(3600)),
                       WalkReminder.Stamp(length: 20, carried: 12))
        store.logBout(minutes: 8, endingAt: noon(0).addingTimeInterval(1800))
        // 20 walked fill the first stamp, so the next walk starts the second.
        XCTAssertEqual(store.stampBeingFilled(by: noon(0).addingTimeInterval(3600)),
                       WalkReminder.Stamp(length: 20, carried: 0))
        // Walks after the timer started don't count toward what it has to make up.
        XCTAssertEqual(store.stampBeingFilled(by: noon(0).addingTimeInterval(-3600)),
                       WalkReminder.Stamp(length: 20, carried: 0))
        XCTAssertNil(store.stampBeingFilled(by: noon(5)))
    }

    // MARK: - Late walks

    func testLateWalkOnYesterdayAdvancesAnEmptyToday() {
        let store = storeWithFirstDay(minutes: 20)  // Day 1 not met
        store.checkIn(sore: false, now: noon(1))
        XCTAssertEqual(record(store, 1)?.planDay, 1)

        store.logBout(minutes: 20, endingAt: noon(0).addingTimeInterval(3600))

        XCTAssertEqual(record(store, 0)?.targetMet, true)
        XCTAssertEqual(record(store, 1)?.planDay, 2)
    }

    func testLateWalkOnYesterdayLeavesTodayAloneOnceItHasAWalk() {
        let store = storeWithFirstDay(minutes: 20)
        store.checkIn(sore: false, now: noon(1))
        store.logBout(minutes: 5, endingAt: noon(1))

        store.logBout(minutes: 20, endingAt: noon(0).addingTimeInterval(3600))

        XCTAssertEqual(record(store, 0)?.targetMet, true)
        XCTAssertEqual(record(store, 1)?.planDay, 1)
    }

    func testLateWalkOnYesterdayLeavesTodayAloneWhileAWalkIsRunning() {
        let store = storeWithFirstDay(minutes: 20)
        store.checkIn(sore: false, now: noon(1))
        store.startBout(now: noon(1))

        store.logBout(minutes: 20, endingAt: noon(0).addingTimeInterval(3600))

        XCTAssertEqual(record(store, 0)?.targetMet, true)
        XCTAssertEqual(record(store, 1)?.planDay, 1, "the target doesn't move in the middle of a walk")
    }

    func testTimerStillRunningFromYesterdayDoesNotHoldTodayBack() {
        let store = storeWithFirstDay(minutes: 20)
        store.startBout(now: noon(0).addingTimeInterval(11.5 * 3600))  // 23:30, then forgotten
        store.checkIn(sore: false, now: noon(1))

        store.logBout(minutes: 20, endingAt: noon(0).addingTimeInterval(3600))

        XCTAssertEqual(record(store, 1)?.planDay, 2)
    }

    func testLateWalkOnYesterdayStillHoldsWhenSore() {
        let store = storeWithFirstDay(minutes: 20)
        store.checkIn(sore: true, now: noon(1))
        store.logBout(minutes: 20, endingAt: noon(0).addingTimeInterval(3600))
        XCTAssertEqual(record(store, 1)?.planDay, 1)
    }

    func testTimerLeftRunningOverMidnightAdvancesTodayWhenStopped() {
        let store = storeWithFirstDay(minutes: 20)
        let start = noon(0).addingTimeInterval(11.5 * 3600)  // 23:30
        store.startBout(now: start)
        store.checkIn(sore: false, now: noon(1))
        XCTAssertEqual(record(store, 1)?.planDay, 1)

        store.stopBout(creditingMinutes: 20, now: noon(1))

        XCTAssertEqual(record(store, 0)?.minutes, 40)
        XCTAssertEqual(record(store, 1)?.planDay, 2)
    }

    func testWalkOnAnOlderDayDoesNotRecomputeToday() {
        let store = storeWithFirstDay(minutes: 20)   // day 0: Day 1 missed
        store.checkIn(sore: false, now: noon(1))     // day 1: Day 1 again
        store.logBout(minutes: 40, endingAt: noon(1))
        store.checkIn(sore: false, now: noon(2))     // day 2: Day 2
        store.logBout(minutes: 20, endingAt: noon(0).addingTimeInterval(3600))
        XCTAssertEqual(record(store, 2)?.planDay, 2)
    }

    func testRepeatReasonForADayUsesTheGapBetweenRecords() throws {
        // Day 0 met, then nothing until day 2: the skipped day is the cause, not the card.
        let skipped = storeWithFirstDay(minutes: 40)
        skipped.checkIn(sore: false, now: noon(2))
        XCTAssertEqual(skipped.repeatReason(for: try XCTUnwrap(record(skipped, 2))), .skippedDay)
        XCTAssertNil(skipped.repeatReason(for: try XCTUnwrap(record(skipped, 0))))

        try? FileManager.default.removeItem(at: url)
        let missed = storeWithFirstDay(minutes: 10)
        missed.checkIn(sore: false, now: noon(1))
        XCTAssertEqual(missed.repeatReason(for: try XCTUnwrap(record(missed, 1))), .missedTarget)
        missed.changeCheckIn(sore: true, now: noon(1))
        XCTAssertEqual(missed.repeatReason(for: try XCTUnwrap(record(missed, 1))), .sore)
    }

    func testAWalkCanBeLoggedFromTheStartOfYesterdayUpToNow() {
        let store = Store(url: url, calendar: calendar)
        let now = noon(3).addingTimeInterval(90 * 60)
        let range = store.loggableRange(now: now)

        XCTAssertEqual(range.lowerBound, calendar.startOfDay(for: noon(2)))
        XCTAssertEqual(range.upperBound, now)
    }

    func testALoggedWalkNeverStartsBeforeYesterdayOrEndsAfterNow() {
        let store = Store(url: url, calendar: calendar)
        let now = noon(3)
        let startOfYesterday = calendar.startOfDay(for: noon(2))

        // Ended ten minutes into yesterday: a 30-minute walk would start the day before.
        let justAfterMidnight = startOfYesterday.addingTimeInterval(10 * 60)
        XCTAssertEqual(store.loggableEnd(justAfterMidnight, minutes: 30, now: now),
                       startOfYesterday.addingTimeInterval(30 * 60))
        XCTAssertEqual(store.loggableEnd(now.addingTimeInterval(600), minutes: 30, now: now), now,
                       "not in the future")
        XCTAssertEqual(store.loggableEnd(noon(2), minutes: 30, now: now), noon(2), "an ordinary time is kept")

        // Logged with that end, the walk is filed under yesterday, not the day before.
        store.startIfFirstLaunch(now: noon(1))
        store.checkIn(sore: false, now: noon(2))
        store.checkIn(sore: false, now: now)
        store.logBout(minutes: 30, endingAt: store.loggableEnd(justAfterMidnight, minutes: 30, now: now))
        XCTAssertEqual(record(store, 2)?.bouts.count, 1)
        XCTAssertEqual(record(store, 1)?.bouts.count, 0)
    }

    func testPlannedWalkLengthComesFromThatDaysRecord() {
        let store = Store(url: url, calendar: calendar)
        XCTAssertEqual(store.plannedBoutMinutes(on: noon(0)), 20, "nothing recorded yet: Day 1")

        store.startIfFirstLaunch(now: noon(0))
        store.logBout(minutes: 40, endingAt: noon(0))
        store.checkIn(sore: false, now: noon(1))
        store.logBout(minutes: 60, endingAt: noon(1))
        store.checkIn(sore: false, now: noon(2))

        XCTAssertEqual(store.latestRecord?.planDay, 3)
        XCTAssertEqual(store.plannedBoutMinutes(on: noon(0)), 20)
        XCTAssertEqual(store.plannedBoutMinutes(on: noon(2)), 25)
        XCTAssertEqual(store.plannedBoutMinutes(on: noon(5)), 25, "no record that day: the latest day's plan")
    }

    // MARK: - After the build-up

    /// Fills the card and checks in fine each day until today is the given plan day.
    /// Returns the store and today's offset from the base day.
    private func storeOnPlanDay(_ planDay: Int) -> (Store, Int) {
        let store = Store(url: url, calendar: calendar)
        store.startIfFirstLaunch(now: noon(0))
        var today = 0
        while let latest = store.latestRecord, latest.planDay < planDay {
            store.logBout(minutes: latest.plan.totalMinutes, endingAt: noon(today))
            today += 1
            store.checkIn(sore: false, now: noon(today))
        }
        return (store, today)
    }

    func testFullCardsCarryOnPastTheBuildUpToTheCap() {
        let (store, today) = storeOnPlanDay(17)

        XCTAssertEqual(today, 16, "one plan day per calendar day, with nothing to stop it at the table's end")
        XCTAssertEqual(store.state.days.map(\.planDay), Array(1...17))
        XCTAssertEqual(store.state.days.suffix(4).map(\.plan.totalMinutes), [225, 240, 240, 240])
        XCTAssertEqual(store.streak(now: noon(today)), 16)
    }

    func testCheckInStopsDecidingTheTargetAtTheCap() throws {
        XCTAssertTrue(Store(url: url, calendar: calendar).checkInCanChangeTarget, "nothing recorded yet")

        let (store, today) = storeOnPlanDay(14)
        XCTAssertTrue(store.checkInCanChangeTarget, "Day 14 is the last day still growing")

        store.logBout(minutes: 225, endingAt: noon(today))
        store.checkIn(sore: false, now: noon(today + 1))
        XCTAssertEqual(record(store, today + 1)?.plan.totalMinutes, 240)
        XCTAssertFalse(store.checkInCanChangeTarget)

        // Sore at the cap: the plan day holds, but the target is the same and there is nothing to explain.
        store.logBout(minutes: 240, endingAt: noon(today + 1))
        store.checkIn(sore: true, now: noon(today + 2))
        let held = try XCTUnwrap(record(store, today + 2))
        XCTAssertEqual(held.planDay, 15)
        XCTAssertEqual(held.plan.totalMinutes, 240)
        XCTAssertNil(store.repeatReason(for: held))

        store.changeCheckIn(sore: false, now: noon(today + 2))
        XCTAssertEqual(record(store, today + 2)?.planDay, 16)
        XCTAssertEqual(record(store, today + 2)?.plan.totalMinutes, 240)
    }

    // MARK: - Daily limit

    func testSettingALimitChangesTodayAndLeavesEarlierDaysAsTheyWere() throws {
        let (store, today) = storeOnPlanDay(5)
        store.logBout(minutes: 60, endingAt: noon(today))
        let before = try XCTUnwrap(record(store, today - 1))
        let xpBefore = Progression.xp(for: before)
        XCTAssertEqual(record(store, today)?.targetMet, false, "60 of Day 5's 90 minutes")

        store.setDailyLimit(60, now: noon(today))

        let now = try XCTUnwrap(record(store, today))
        XCTAssertEqual(now.planDay, 5)
        XCTAssertEqual(now.limitMinutes, 60)
        XCTAssertEqual([now.plan.totalMinutes, now.plan.bouts, now.plan.boutMinutes], [60, 3, 20])
        XCTAssertTrue(now.targetMet)
        let after = try XCTUnwrap(record(store, today - 1))
        XCTAssertEqual(after, before)
        XCTAssertNil(after.limitMinutes)
        XCTAssertEqual(after.plan.totalMinutes, 60, "Day 4 keeps its own target")
        XCTAssertTrue(after.targetMet)
        XCTAssertEqual(Progression.xp(for: after), xpBefore)
        XCTAssertEqual(store.state.days.dropLast().map(\.plan.totalMinutes), [40, 60, 75, 60])
        XCTAssertEqual(store.streak(now: noon(today)), 5)
    }

    func testALowLimitDoesNotUnscoreADayWalkedBeforeIt() throws {
        let (store, today) = storeOnPlanDay(6)
        store.setDailyLimit(20, now: noon(today))
        XCTAssertEqual(store.state.days.dropLast().map(\.targetMet), Array(repeating: true, count: 5))
        XCTAssertEqual(store.state.days.dropLast().map(\.plan.totalMinutes), [40, 60, 75, 60, 90])
        XCTAssertEqual(record(store, today)?.plan.totalMinutes, 20)
    }

    func testTheLimitSurvivesARelaunch() {
        let (store, today) = storeOnPlanDay(3)
        store.setDailyLimit(45, now: noon(today))

        let reopened = Store(url: url, calendar: calendar)
        XCTAssertEqual(reopened.state.dailyLimitMinutes, 45)
        XCTAssertEqual(record(reopened, today)?.plan.totalMinutes, 45)
    }

    func testNewDaysTakeTheLimitAndHoldThere() throws {
        let store = Store(url: url, calendar: calendar)
        store.setDailyLimit(60, now: noon(0))  // set before the first day exists
        store.startIfFirstLaunch(now: noon(0))
        XCTAssertEqual(record(store, 0)?.limitMinutes, 60)
        XCTAssertEqual(record(store, 0)?.plan.totalMinutes, 40, "Day 1 is under the limit")

        for today in 0..<6 {
            let latest = try XCTUnwrap(store.latestRecord)
            store.logBout(minutes: latest.plan.totalMinutes, endingAt: noon(today))
            store.checkIn(sore: false, now: noon(today + 1))
        }
        XCTAssertEqual(store.state.days.map(\.planDay), [1, 2, 2, 2, 2, 2, 2], "Day 2 is 60 minutes: held there")
        XCTAssertEqual(store.state.days.map(\.plan.totalMinutes), [40, 60, 60, 60, 60, 60, 60])
        XCTAssertEqual(store.streak(now: noon(6)), 6)
        XCTAssertFalse(store.checkInCanChangeTarget)
        XCTAssertNil(store.repeatReason(for: try XCTUnwrap(record(store, 6))))
    }

    func testRaisingTheLimitCarriesOnFromTheHeldDay() throws {
        let (store, start) = storeOnPlanDay(2)
        store.setDailyLimit(60, now: noon(start))
        var today = start
        for _ in 0..<3 {
            store.logBout(minutes: 60, endingAt: noon(today))
            today += 1
            store.checkIn(sore: false, now: noon(today))
        }
        XCTAssertEqual(record(store, today)?.planDay, 2)

        store.setDailyLimit(90, now: noon(today))
        XCTAssertEqual(record(store, today)?.plan.totalMinutes, 60, "Day 2 itself is 60")
        XCTAssertTrue(store.checkInCanChangeTarget)
        while let latest = store.latestRecord, today < start + 10 {
            store.logBout(minutes: latest.plan.totalMinutes, endingAt: noon(today))
            today += 1
            store.checkIn(sore: false, now: noon(today))
        }
        XCTAssertEqual(store.state.days.suffix(4).map(\.planDay), [5, 5, 5, 5], "Day 5 is 90 minutes: held there")
        XCTAssertEqual(store.state.days.suffix(8).map(\.plan.totalMinutes), [60, 75, 60, 90, 90, 90, 90, 90])
    }

    func testTakingTheLimitOffCarriesOnFromTheHeldDayNotFromADayCount() throws {
        // A month at a 120-minute limit set on the ramp.
        let (store, start) = storeOnPlanDay(9)
        store.setDailyLimit(120, now: noon(start))
        var today = start
        for _ in 0..<30 {
            store.logBout(minutes: 120, endingAt: noon(today))
            today += 1
            store.checkIn(sore: false, now: noon(today))
        }
        let held = try XCTUnwrap(record(store, today))
        XCTAssertEqual([held.planDay, held.plan.totalMinutes, held.plan.bouts], [9, 120, 3])

        store.setDailyLimit(nil, now: noon(today))
        XCTAssertEqual(record(store, today)?.plan.totalMinutes, 150, "Day 9 as the plan has it, not a month further on")
        XCTAssertEqual(record(store, today - 1)?.plan.totalMinutes, 120)
        XCTAssertEqual(record(store, today - 1)?.targetMet, true)
    }

    func testALimitHoldsBelowTheCap() throws {
        let (store, start) = storeOnPlanDay(16)
        XCTAssertEqual(record(store, start)?.plan.totalMinutes, 240)
        store.setDailyLimit(90, now: noon(start))
        let today = try XCTUnwrap(record(store, start))
        XCTAssertEqual([today.plan.totalMinutes, today.plan.bouts, today.plan.boutMinutes], [90, 3, 30])

        store.logBout(minutes: 90, endingAt: noon(start))
        store.checkIn(sore: true, now: noon(start + 1))
        let next = try XCTUnwrap(record(store, start + 1))
        XCTAssertEqual([next.planDay, next.plan.totalMinutes], [16, 90])
        XCTAssertNil(store.repeatReason(for: next))
        XCTAssertEqual(store.streak(now: noon(start + 1)), start + 1)
    }

    func testAWalkLoggedForASkippedDayTakesTheCurrentLimit() throws {
        let store = storeWithFirstDay(minutes: 40)
        store.checkIn(sore: false, now: noon(3))
        store.setDailyLimit(30, now: noon(3))
        store.logBout(minutes: 30, endingAt: noon(2))
        XCTAssertEqual(record(store, 2)?.limitMinutes, 30)
        XCTAssertNil(record(store, 0)?.limitMinutes)
    }

    func testPlannedWalkLengthFollowsTheLimit() {
        let store = Store(url: url, calendar: calendar)
        store.setDailyLimit(20, now: noon(0))
        XCTAssertEqual(store.plannedBoutMinutes(on: noon(0)), 20, "nothing recorded yet: Day 1 under the limit")
        store.startIfFirstLaunch(now: noon(0))
        store.setDailyLimit(nil, now: noon(0))
        XCTAssertEqual(store.plannedBoutMinutes(on: noon(0)), 20, "Day 1 is two 20-minute walks")
        store.setDailyLimit(30, now: noon(0))
        XCTAssertEqual(store.plannedBoutMinutes(on: noon(0)), 15)
    }

    // MARK: - Look

    func testTheLookSurvivesARelaunch() {
        let store = storeWithFirstDay(minutes: 0)
        XCTAssertEqual(store.look, .girlyPop)
        store.setLook(.tealInk)
        XCTAssertEqual(Store(url: url, calendar: calendar).look, .tealInk)

        store.setLook(.girlyPop)
        XCTAssertEqual(Store(url: url, calendar: calendar).look, .girlyPop)
    }

    func testALookThisBuildDoesNotKnowLoadsAsTheFirstLook() throws {
        let store = storeWithFirstDay(minutes: 20)
        store.setLook(.tealInk)
        let saved = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(saved.contains("tealInk"))
        try saved.replacingOccurrences(of: "tealInk", with: "aLookFromLater").write(to: url, atomically: true, encoding: .utf8)

        let reopened = Store(url: url, calendar: calendar)
        XCTAssertEqual(reopened.look, .girlyPop)
        XCTAssertEqual(reopened.state.days.count, 1, "the rest of the file still loads")
        XCTAssertEqual(try filesInFolder(), ["walkies.json"], "the file is not set aside")
    }

    func testEveryLookHasItsOwnThemeAndIcon() {
        XCTAssertNil(Look.girlyPop.theme.alternateIcon, "the first look uses the app's main icon")
        XCTAssertEqual(Look.tealInk.theme.alternateIcon, "AppIcon-TealInk")
        XCTAssertEqual(Set(Look.allCases.map(\.title)).count, Look.allCases.count)
        XCTAssertEqual(Set(Look.allCases.map(\.theme.alternateIcon)).count, Look.allCases.count,
                       "no two looks share an icon")
    }

    /// iOS only switches to an icon the built app lists. These tests run inside the app, so its
    /// Info.plist is the one that counts: a renamed or missing icon set fails here, not on the phone.
    func testEveryLookIconIsOneTheAppShipsWith() throws {
        let icons = try XCTUnwrap(Bundle.main.object(forInfoDictionaryKey: "CFBundleIcons") as? [String: Any])
        let alternates = (icons["CFBundleAlternateIcons"] as? [String: Any]) ?? [:]
        for look in Look.allCases {
            guard let name = look.theme.alternateIcon else { continue }
            XCTAssertNotNil(alternates[name], "\(look.rawValue) asks for the icon \(name), which the app does not list")
        }
    }

    // MARK: - Time zones and clock changes

    private func calendar(in zone: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        return calendar
    }

    /// Noon on the given calendar date of 2027, in the given calendar's zone.
    private func noon(month: Int, day: Int, in calendar: Calendar) -> Date {
        calendar.date(from: DateComponents(year: 2027, month: month, day: day, hour: 12))!
    }

    /// Writes three full cards on 15, 16 and 17 January in one zone, then opens the file in another
    /// on the 17th there. Today's card must still be there, with nothing re-scored.
    private func assertThreeDaysSurviveAMove(from: String, to: String, line: UInt = #line) throws {
        let there = calendar(in: from), here = calendar(in: to)
        let written = Store(url: url, calendar: there)
        written.startIfFirstLaunch(now: noon(month: 1, day: 15, in: there))
        written.logBout(minutes: 40, endingAt: noon(month: 1, day: 15, in: there))
        written.checkIn(sore: false, now: noon(month: 1, day: 16, in: there))
        written.logBout(minutes: 60, endingAt: noon(month: 1, day: 16, in: there))
        written.checkIn(sore: false, now: noon(month: 1, day: 17, in: there))
        written.logBout(minutes: 75, endingAt: noon(month: 1, day: 17, in: there))
        XCTAssertEqual(written.state.days.map(\.planDay), [1, 2, 3], line: line)
        XCTAssertEqual(written.streak(now: noon(month: 1, day: 17, in: there)), 3, line: line)
        let xp = written.totalXP

        let store = Store(url: url, calendar: here)
        let now = noon(month: 1, day: 17, in: here)
        XCTAssertEqual(store.todayRecord(now: now)?.planDay, 3, line: line)
        XCTAssertFalse(store.needsCheckIn(now: now), line: line)
        XCTAssertEqual(store.state.days.map(\.planDay), [1, 2, 3], line: line)
        XCTAssertEqual(store.state.days.map(\.date),
                       (15...17).map { here.startOfDay(for: noon(month: 1, day: $0, in: here)) }, line: line)
        XCTAssertEqual(store.streak(now: now), 3, line: line)
        XCTAssertEqual(store.totalXP, xp, line: line)

        // A second check-in for the same date is not taken, and the next morning moves on once.
        store.checkIn(sore: false, now: now)
        XCTAssertEqual(store.state.days.count, 3, line: line)
        let tomorrow = noon(month: 1, day: 18, in: here)
        XCTAssertTrue(store.needsCheckIn(now: tomorrow), line: line)
        store.checkIn(sore: false, now: tomorrow)
        XCTAssertEqual(store.state.days.map(\.planDay), [1, 2, 3, 4], line: line)
        XCTAssertNil(store.repeatReason(for: try XCTUnwrap(store.todayRecord(now: tomorrow))), line: line)

        // The file now carries the new zone, so opening it again here moves nothing.
        let relaunched = Store(url: url, calendar: here)
        XCTAssertEqual(relaunched.state.days.map(\.date), store.state.days.map(\.date), line: line)
        XCTAssertEqual(relaunched.state.timeZone, to, line: line)
    }

    func testDaysSurviveAMoveFromNewYorkToLondon() throws {
        try assertThreeDaysSurviveAMove(from: "America/New_York", to: "Europe/London")
    }

    func testDaysSurviveAMoveFromNewYorkToTokyo() throws {
        try assertThreeDaysSurviveAMove(from: "America/New_York", to: "Asia/Tokyo")
    }

    func testDaysSurviveAMoveFromLondonToNewYork() throws {
        try assertThreeDaysSurviveAMove(from: "Europe/London", to: "America/New_York")
    }

    func testDaysSurviveAMoveFromTokyoToNewYork() throws {
        try assertThreeDaysSurviveAMove(from: "Asia/Tokyo", to: "America/New_York")
    }

    func testAFileWithNoTimeZoneSavedIsLeftAsItIs() throws {
        let day = calendar.startOfDay(for: base)
        let old = GameState(days: [DayRecord(date: day, planDay: 1)])
        XCTAssertNil(old.timeZone)
        try JSONEncoder().encode(old).write(to: url)

        let store = Store(url: url, calendar: calendar(in: "America/New_York"))
        XCTAssertEqual(store.state.days.map(\.date), [day])
    }

    /// Four full cards on four days in a row in New York, starting on the given date.
    /// Returns the store and noon on each day.
    private func fourDaysInNewYork(month: Int, from first: Int) -> (Store, [Date]) {
        let newYork = calendar(in: "America/New_York")
        let noons = (0..<4).map { noon(month: month, day: first + $0, in: newYork) }
        let store = Store(url: url, calendar: newYork)
        store.startIfFirstLaunch(now: noons[0])
        for (index, now) in noons.enumerated() {
            if index > 0 {
                XCTAssertTrue(store.needsCheckIn(now: now))
                store.checkIn(sore: false, now: now)
            }
            let record = store.todayRecord(now: now)
            store.logBout(minutes: record?.plan.totalMinutes ?? 0, endingAt: now)
        }
        return (store, noons)
    }

    func testCheckInsAndStreakCrossTheMarchClockChange() throws {
        // The clocks go forward on 14 March 2027, a 23-hour day.
        let (store, noons) = fourDaysInNewYork(month: 3, from: 12)
        XCTAssertEqual(store.state.days.map(\.planDay), [1, 2, 3, 4])
        XCTAssertEqual(store.streak(now: noons[3]), 4)
        for now in noons.dropFirst() {
            XCTAssertNil(store.repeatReason(for: try XCTUnwrap(store.todayRecord(now: now))))
        }
        // Late on the short day is still that day's card.
        XCTAssertEqual(store.todayRecord(now: noons[2].addingTimeInterval(11.5 * 3600))?.planDay, 3)
    }

    func testCheckInsAndStreakCrossTheNovemberClockChange() throws {
        // The clocks go back on 7 November 2027, a 25-hour day.
        let (store, noons) = fourDaysInNewYork(month: 11, from: 5)
        XCTAssertEqual(store.state.days.map(\.planDay), [1, 2, 3, 4])
        XCTAssertEqual(store.streak(now: noons[3]), 4)
        for now in noons.dropFirst() {
            XCTAssertNil(store.repeatReason(for: try XCTUnwrap(store.todayRecord(now: now))))
        }
        // Late on the long day is still that day's card, and no check-in is asked before midnight.
        let late = noons[2].addingTimeInterval(11.5 * 3600)
        XCTAssertEqual(store.todayRecord(now: late)?.planDay, 3)
        XCTAssertFalse(store.needsCheckIn(now: late))
    }

    // MARK: - Minutes today with a timer

    func testMinutesTodayIncludesATimerStartedToday() {
        let store = storeWithFirstDay(minutes: 20)
        let start = noon(0).addingTimeInterval(3600)
        store.startBout(now: start)
        XCTAssertEqual(store.minutesToday(now: start.addingTimeInterval(10 * 60)), 30)
    }

    func testMinutesTodayLeavesOutATimerStartedYesterday() {
        let store = storeWithFirstDay(minutes: 0)
        store.startBout(now: noon(0).addingTimeInterval(11.5 * 3600))  // 23:30
        let morning = noon(1).addingTimeInterval(-11 * 3600 - 40 * 60)  // 00:20 the next day
        store.checkIn(sore: false, now: morning)
        XCTAssertEqual(store.minutesToday(now: morning), 0)
    }

    // MARK: - Very short timers

    func testATimerStoppedWithinAMinuteRecordsNoWalk() {
        let store = storeWithFirstDay(minutes: 0)
        store.startBout(now: noon(0))
        store.stopBout(now: noon(0).addingTimeInterval(4))

        XCTAssertNil(store.state.activeBoutStart)
        XCTAssertEqual(record(store, 0)?.bouts, [])
        XCTAssertNil(Store(url: url, calendar: calendar).state.activeBoutStart)
    }

    func testATimerStoppedAfterAMinuteIsKept() {
        let store = storeWithFirstDay(minutes: 0)
        store.startBout(now: noon(0))
        store.stopBout(now: noon(0).addingTimeInterval(60))

        XCTAssertNil(store.state.activeBoutStart)
        XCTAssertEqual(record(store, 0)?.bouts.map(\.minutes), [1])
    }

    // MARK: - Changing the limit after a full card

    /// Day 2 held at a 45-minute limit, with its three 15-minute walks done.
    private func storeWithAFullCardAtALimit() -> Store {
        let store = storeWithFirstDay(minutes: 40)
        store.setDailyLimit(45, now: noon(0))
        store.checkIn(sore: false, now: noon(1))
        for hour in 0..<3 {
            store.logBout(minutes: 15, endingAt: noon(1).addingTimeInterval(Double(hour) * 3600))
        }
        return store
    }

    func testRaisingTheLimitAfterAFullCardLeavesTodayAsItWasWalked() throws {
        let store = storeWithAFullCardAtALimit()
        let before = try XCTUnwrap(record(store, 1))
        XCTAssertEqual([before.planDay, before.plan.totalMinutes, before.plan.bouts], [2, 45, 3])
        XCTAssertTrue(before.targetMet)
        let xp = store.totalXP

        store.setDailyLimit(90, now: noon(1))

        XCTAssertEqual(record(store, 1), before)
        XCTAssertEqual(store.totalXP, xp)
        XCTAssertEqual(store.streak(now: noon(1)), 2)
        XCTAssertEqual(store.state.dailyLimitMinutes, 90)

        // The next card takes the new limit and carries on from the held day.
        store.checkIn(sore: false, now: noon(2))
        let next = try XCTUnwrap(record(store, 2))
        XCTAssertEqual([next.planDay, next.plan.totalMinutes], [2, 60])
        XCTAssertEqual(next.limitMinutes, 90)
    }

    func testRemovingTheLimitAfterAFullCardLeavesTodayAsItWasWalked() throws {
        let store = storeWithAFullCardAtALimit()
        let before = try XCTUnwrap(record(store, 1))
        let xp = store.totalXP

        store.setDailyLimit(nil, now: noon(1))

        XCTAssertEqual(record(store, 1), before)
        XCTAssertEqual(record(store, 1)?.targetMet, true)
        XCTAssertEqual(store.totalXP, xp)
        XCTAssertEqual(store.streak(now: noon(1)), 2)
        XCTAssertNil(store.state.dailyLimitMinutes)

        store.checkIn(sore: false, now: noon(2))
        let next = try XCTUnwrap(record(store, 2))
        XCTAssertEqual([next.planDay, next.plan.totalMinutes], [2, 60])
        XCTAssertNil(next.limitMinutes)
    }

    // MARK: - Deleting a walk from an earlier day

    func testLogBoutReturnsTheNewWalksId() {
        let store = storeWithFirstDay(minutes: 0)
        let id = store.logBout(minutes: 20, endingAt: noon(0))
        XCTAssertEqual(record(store, 0)?.bouts.map(\.id), [id])
    }

    func testDeletingYesterdaysWalkTakesAnEmptyTodayBackADay() {
        let store = storeWithFirstDay(minutes: 20)
        store.checkIn(sore: false, now: noon(1))
        let id = store.logBout(minutes: 20, endingAt: noon(0).addingTimeInterval(3600))
        XCTAssertEqual(record(store, 1)?.planDay, 2)

        store.deleteBout(id: id)

        XCTAssertEqual(record(store, 0)?.minutes, 20)
        XCTAssertEqual(record(store, 1)?.planDay, 1)
        XCTAssertEqual(Store(url: url, calendar: calendar).todayRecord(now: noon(1))?.planDay, 1)
    }

    func testDeletingYesterdaysWalkLeavesAWalkedTodayAlone() {
        let store = storeWithFirstDay(minutes: 20)
        store.checkIn(sore: false, now: noon(1))
        let id = store.logBout(minutes: 20, endingAt: noon(0).addingTimeInterval(3600))
        store.logBout(minutes: 10, endingAt: noon(1))

        store.deleteBout(id: id)

        XCTAssertEqual(record(store, 1)?.planDay, 2)
    }

    func testDeletingTheOnlyWalkOnALateLoggedDayRemovesItsRecord() throws {
        let store = storeWithFirstDay(minutes: 40)
        store.checkIn(sore: false, now: noon(2))  // day 1 was skipped, so today holds at Day 1
        let id = store.logBout(minutes: 30, endingAt: noon(1))
        XCTAssertEqual(store.state.days.count, 3)
        XCTAssertEqual(record(store, 2)?.planDay, 2)

        store.deleteBout(id: id)

        XCTAssertNil(record(store, 1))
        XCTAssertEqual(store.state.days.count, 2)
        let today = try XCTUnwrap(record(store, 2))
        XCTAssertEqual(today.planDay, 1)
        XCTAssertEqual(store.repeatReason(for: today), .skippedDay)
    }

    func testDeletingEveryWalkKeepsTheFirstDayAndACheckedInDay() throws {
        let store = storeWithFirstDay(minutes: 0)
        let first = store.logBout(minutes: 40, endingAt: noon(0))
        store.checkIn(sore: false, now: noon(1))
        let second = store.logBout(minutes: 20, endingAt: noon(1))
        store.checkIn(sore: false, now: noon(2))

        store.deleteBout(id: second)
        store.deleteBout(id: first)

        XCTAssertEqual(store.state.days.count, 3)
        XCTAssertEqual(record(store, 0)?.bouts, [])
        XCTAssertEqual(record(store, 1)?.bouts, [])
    }

    // MARK: - Notices

    func testAnUnreadableFileRaisesANoticeOnce() throws {
        try Data("not json at all".utf8).write(to: url)

        let store = Store(url: url, calendar: calendar)
        XCTAssertEqual(store.notice, .oldDataSetAside)
        store.startIfFirstLaunch(now: noon(0))  // saving the fresh file doesn't clear it
        XCTAssertEqual(store.notice, .oldDataSetAside)

        store.clearNotice()
        XCTAssertNil(store.notice)
        XCTAssertNil(Store(url: url, calendar: calendar).notice)
    }

    func testAFreshInstallRaisesNoNotice() {
        let store = Store(url: url, calendar: calendar)
        store.startIfFirstLaunch(now: noon(0))
        XCTAssertNil(store.notice)
    }

    func testAFailedSaveRaisesANoticeOnceUntilSavingWorksAgain() throws {
        // A folder that doesn't exist, so every save fails.
        let missing = folder.appendingPathComponent("missing")
        let store = Store(url: missing.appendingPathComponent("walkies.json"), calendar: calendar)
        store.startIfFirstLaunch(now: noon(0))
        XCTAssertEqual(store.notice, .couldNotSave)

        // Once dismissed it doesn't come back on every action while saving keeps failing.
        store.clearNotice()
        store.logBout(minutes: 10, endingAt: noon(0))
        XCTAssertNil(store.notice)

        // A save that works ends the failure, so the next one is told again.
        try FileManager.default.createDirectory(at: missing, withIntermediateDirectories: true)
        store.logBout(minutes: 10, endingAt: noon(0))
        XCTAssertNil(store.notice)
        try FileManager.default.removeItem(at: missing)
        store.logBout(minutes: 10, endingAt: noon(0))
        XCTAssertEqual(store.notice, .couldNotSave)
    }

    func testASaveThatWorksClearsAFailedSaveNotice() throws {
        let missing = folder.appendingPathComponent("missing")
        let store = Store(url: missing.appendingPathComponent("walkies.json"), calendar: calendar)
        store.startIfFirstLaunch(now: noon(0))
        XCTAssertEqual(store.notice, .couldNotSave)

        try FileManager.default.createDirectory(at: missing, withIntermediateDirectories: true)
        store.logBout(minutes: 10, endingAt: noon(0))
        XCTAssertNil(store.notice)
    }

    // MARK: - Where a logged walk lands

    func testAWalkThatStartsBeforeMidnightLogsToYesterday() {
        let store = Store(url: url, calendar: calendar)
        let now = noon(0)
        let midnight = calendar.startOfDay(for: now)

        XCTAssertFalse(store.logsToYesterday(endingAt: now, minutes: 20, now: now))
        XCTAssertTrue(store.logsToYesterday(endingAt: noon(-1), minutes: 20, now: now))
        // It goes on the day it starts: ending ten minutes into today, a 20-minute walk began yesterday.
        XCTAssertTrue(store.logsToYesterday(endingAt: midnight.addingTimeInterval(600), minutes: 20, now: now))
        XCTAssertFalse(store.logsToYesterday(endingAt: midnight.addingTimeInterval(1200), minutes: 20, now: now))
        // An end time too early to fit in yesterday is moved later, and still lands on yesterday.
        XCTAssertTrue(store.logsToYesterday(endingAt: midnight.addingTimeInterval(-24 * 3600), minutes: 20, now: now))
    }

    // MARK: - After the review

    func testATimerThatRanUnderAMinuteIsNotCreditedWithALengthEither() {
        // Started just before midnight and stopped just after: Stop asks, but there is no walk to keep.
        let store = storeWithFirstDay(minutes: 0)
        let start = noon(0).addingTimeInterval(12 * 3600 - 20)  // 23:59:40
        store.startBout(now: start)
        store.stopBout(creditingMinutes: 1, now: start.addingTimeInterval(30))

        XCTAssertNil(store.state.activeBoutStart)
        XCTAssertEqual(store.state.days.flatMap(\.bouts), [])
    }

    func testALimitThatFillsTodaysCardCanBeTakenOffAgain() throws {
        let store = storeWithFirstDay(minutes: 25)  // Day 1: 25 of 40
        store.setDailyLimit(20, now: noon(0))
        XCTAssertEqual(record(store, 0)?.plan.totalMinutes, 20)
        XCTAssertEqual(record(store, 0)?.targetMet, true)

        store.setDailyLimit(30, now: noon(0))
        XCTAssertEqual(record(store, 0)?.limitMinutes, 30)

        store.setDailyLimit(nil, now: noon(0))
        let today = try XCTUnwrap(record(store, 0))
        XCTAssertNil(today.limitMinutes)
        XCTAssertEqual(today.plan.totalMinutes, 40)
        XCTAssertFalse(today.targetMet)
        XCTAssertEqual(store.streak(now: noon(0)), 0)

        // The same after a relaunch in between.
        store.setDailyLimit(20, now: noon(0))
        let relaunched = Store(url: url, calendar: calendar)
        relaunched.setDailyLimit(nil, now: noon(0))
        XCTAssertNil(record(relaunched, 0)?.limitMinutes)
        XCTAssertEqual(record(relaunched, 0)?.targetMet, false)
    }

    func testACardFilledByWalkingAfterALimitWasSetStaysAsItWasWalked() throws {
        let store = storeWithFirstDay(minutes: 10)
        store.setDailyLimit(30, now: noon(0))  // 10 of 30: the limit did not fill it
        store.logBout(minutes: 20, endingAt: noon(0).addingTimeInterval(3600))
        XCTAssertEqual(record(store, 0)?.targetMet, true)

        store.setDailyLimit(nil, now: noon(0))
        XCTAssertEqual(record(store, 0)?.limitMinutes, 30)
        XCTAssertEqual(record(store, 0)?.targetMet, true)
    }

    func testDeletingAWalkFromAFullCardBringsInTheLimitChangedSince() throws {
        let store = storeWithFirstDay(minutes: 20)
        let second = store.logBout(minutes: 20, endingAt: noon(0).addingTimeInterval(3600))
        store.setDailyLimit(30, now: noon(0))
        XCTAssertNil(record(store, 0)?.limitMinutes, "the card was full, so the limit waits")

        store.deleteBout(id: second, now: noon(0))

        let today = try XCTUnwrap(record(store, 0))
        XCTAssertEqual(today.limitMinutes, 30)
        XCTAssertEqual(today.plan.totalMinutes, 30)
        XCTAssertFalse(today.targetMet)
    }

    func testACardRefilledByWalkingAfterALimitFilledItStaysAsItWasWalked() throws {
        let store = storeWithFirstDay(minutes: 20)
        store.setDailyLimit(20, now: noon(0))  // the limit fills the card
        XCTAssertEqual(record(store, 0)?.filledByLimit, true)

        let first = try XCTUnwrap(record(store, 0)?.bouts.first?.id)
        store.deleteBout(id: first, now: noon(0))
        XCTAssertNil(record(store, 0)?.filledByLimit)
        store.logBout(minutes: 20, endingAt: noon(0))  // now walking fills it
        XCTAssertEqual(record(store, 0)?.targetMet, true)

        store.setDailyLimit(30, now: noon(0))
        XCTAssertEqual(record(store, 0)?.limitMinutes, 20)
        XCTAssertEqual(record(store, 0)?.targetMet, true)
    }

    func testChangingTheCheckInOnAFullCardBringsInTheLimitChangedSince() throws {
        let store = storeWithFirstDay(minutes: 40)
        store.checkIn(sore: true, now: noon(1))  // Day 1 again
        store.logBout(minutes: 38, endingAt: noon(1))
        store.setDailyLimit(20, now: noon(1))
        XCTAssertNil(record(store, 1)?.limitMinutes, "the card was full, so the limit waits")

        store.changeCheckIn(sore: false, now: noon(1))  // Day 2: 38 minutes no longer fill it

        let today = try XCTUnwrap(record(store, 1))
        XCTAssertEqual(today.planDay, 2)
        XCTAssertEqual(today.limitMinutes, 20)
        XCTAssertEqual(today.plan.totalMinutes, 20)
        XCTAssertTrue(today.targetMet)
    }

    func testDeletingAWalkFromYesterdayLeavesItsLimitAlone() throws {
        let store = storeWithFirstDay(minutes: 20)
        let second = store.logBout(minutes: 20, endingAt: noon(0).addingTimeInterval(3600))
        store.setDailyLimit(20, now: noon(1))  // set the next morning, before the check-in

        store.deleteBout(id: second, now: noon(1))

        let yesterday = try XCTUnwrap(record(store, 0))
        XCTAssertNil(yesterday.limitMinutes)
        XCTAssertFalse(yesterday.targetMet)
    }

    func testDeletingAWalkLoggedForTheDayBeforeTheFirstDayRemovesItsRecord() {
        let store = storeWithFirstDay(minutes: 0)
        let id = store.logBout(minutes: 40, endingAt: noon(-1))
        XCTAssertEqual(store.state.days.count, 2)

        store.deleteBout(id: id, now: noon(0))

        XCTAssertNil(record(store, -1))
        XCTAssertEqual(store.state.days.map(\.date), [calendar.startOfDay(for: noon(0))])
        XCTAssertEqual(Store(url: url, calendar: calendar).state.days.count, 1)
    }

    func testAFailedSaveIsStillToldAfterAnotherNoticeWasShowing() throws {
        try Data("not json at all".utf8).write(to: url)
        let store = Store(url: url, calendar: calendar)
        XCTAssertEqual(store.notice, .oldDataSetAside)

        // A folder that can't be written to, so every save fails from here.
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path) }
        try XCTSkipIf((try? Data().write(to: folder.appendingPathComponent("probe"))) != nil,
                      "this environment can write to a read-only folder")

        store.startIfFirstLaunch(now: noon(0))
        XCTAssertEqual(store.notice, .oldDataSetAside, "one notice at a time")

        store.clearNotice()
        store.logBout(minutes: 10, endingAt: noon(0))
        XCTAssertEqual(store.notice, .couldNotSave)
    }

    func testMovingTimeZoneWhileRunningKeepsTheSameCalendarDays() throws {
        let newYork = calendar(in: "America/New_York"), london = calendar(in: "Europe/London")
        let store = Store(url: url, calendar: newYork)
        store.startIfFirstLaunch(now: noon(month: 1, day: 15, in: newYork))
        store.logBout(minutes: 40, endingAt: noon(month: 1, day: 15, in: newYork))
        store.checkIn(sore: false, now: noon(month: 1, day: 16, in: newYork))

        store.move(to: london.timeZone)

        XCTAssertEqual(store.state.days.map(\.date),
                       [15, 16].map { london.startOfDay(for: noon(month: 1, day: $0, in: london)) })
        // 02:00 on the 17th in London is still the 16th in New York: the check-in is due here.
        let early = london.date(from: DateComponents(year: 2027, month: 1, day: 17, hour: 2))!
        XCTAssertTrue(store.needsCheckIn(now: early))
        XCTAssertFalse(store.needsCheckIn(now: noon(month: 1, day: 16, in: london)))
        store.checkIn(sore: false, now: early)
        XCTAssertEqual(store.state.days.map(\.planDay), [1, 2, 2])

        let relaunched = Store(url: url, calendar: london)
        XCTAssertEqual(relaunched.state.timeZone, "Europe/London")
        XCTAssertEqual(relaunched.state.days.map(\.date), store.state.days.map(\.date))
    }

    // MARK: - Day reminders

    func testAFileWithoutReminderFieldsLoadsWithRemindersOnAtNine() throws {
        let old = #"{"days":[{"date":\#(calendar.startOfDay(for: base).timeIntervalSinceReferenceDate),"planDay":3,"bouts":[]}]}"#
        try Data(old.utf8).write(to: url)
        let store = Store(url: url, calendar: calendar)
        XCTAssertEqual(store.state.days.first?.planDay, 3)
        XCTAssertNil(store.state.remindersOff)
        XCTAssertNil(store.state.finishByHour)
        XCTAssertEqual(store.reminderFinishByHour, 21)
    }

    func testSetRemindersRoundTrips() {
        let store = storeWithFirstDay(minutes: 0)
        store.setReminders(finishByHour: 22)
        XCTAssertEqual(store.reminderFinishByHour, 22)
        XCTAssertEqual(Store(url: url, calendar: calendar).reminderFinishByHour, 22)

        // Off keeps the hour, so turning them on again can offer it.
        store.setReminders(finishByHour: nil)
        XCTAssertNil(store.reminderFinishByHour)
        let reloaded = Store(url: url, calendar: calendar)
        XCTAssertNil(reloaded.reminderFinishByHour)
        XCTAssertEqual(reloaded.state.finishByHour, 22)

        reloaded.setReminders(finishByHour: 19)
        XCTAssertEqual(Store(url: url, calendar: calendar).reminderFinishByHour, 19)
    }

    func testDayReminderInputCarriesTheStoresCalendarAndTimer() {
        let tokyo = calendar(in: "Asia/Tokyo")
        let store = Store(url: url, calendar: tokyo)
        let now = noon(month: 1, day: 15, in: tokyo)
        store.startIfFirstLaunch(now: now)
        store.setDailyLimit(60, now: now)
        store.startBout(now: now)

        let input = store.dayReminderInput(now: now.addingTimeInterval(600))
        XCTAssertEqual(input.calendar, tokyo)
        XCTAssertEqual(input.activeBoutStart, now)
        XCTAssertEqual(input.days, store.state.days)
        XCTAssertEqual(input.dailyLimitMinutes, 60)
        XCTAssertEqual(input.finishByHour, 21)
        XCTAssertEqual(input.now, now.addingTimeInterval(600))

        store.setReminders(finishByHour: nil)
        XCTAssertNil(store.dayReminderInput(now: now).finishByHour)
        XCTAssertEqual(DayReminder.reminders(store.dayReminderInput(now: now)), [])
    }
}
