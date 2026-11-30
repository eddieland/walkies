import XCTest
@testable import WalkQuest

final class StoreTests: XCTestCase {
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    private let base = Date(timeIntervalSince1970: 1_800_000_000)
    private var url: URL!

    override func setUp() {
        url = FileManager.default.temporaryDirectory.appendingPathComponent("walkquest-test-\(UUID().uuidString).json")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: url)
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
        XCTAssertEqual(WalkDetection.suggestions(walks: [walk.interval], claimed: store.claimedIntervals(now: noon(0))), [])
    }

    func testDeclinedSuggestionStaysAwayAfterRelaunch() {
        let store = Store(url: url, calendar: calendar)
        store.startIfFirstLaunch(now: noon(0))
        let walk = suggestion(day: 0, minutes: 25)
        store.markAnswered(walk)

        let relaunched = Store(url: url, calendar: calendar)
        XCTAssertEqual(relaunched.todayRecord(now: noon(0))?.minutes, 0)
        XCTAssertEqual(WalkDetection.suggestions(walks: [walk.interval], claimed: relaunched.claimedIntervals(now: noon(0))), [])
    }

    func testRunningBoutIsClaimed() {
        let store = Store(url: url, calendar: calendar)
        store.startIfFirstLaunch(now: noon(0))
        store.startBout(now: noon(0))
        let now = noon(0).addingTimeInterval(20 * 60)
        let found = WalkDetection.suggestions(walks: [DateInterval(start: noon(0), end: now)],
                                              claimed: store.claimedIntervals(now: now))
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
    }
}
