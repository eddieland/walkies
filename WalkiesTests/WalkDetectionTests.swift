import XCTest
@testable import Walkies

final class WalkDetectionTests: XCTestCase {
    private let base = Date(timeIntervalSince1970: 1_800_000_000)

    /// Long after every walk in these tests, so nothing counts as still going.
    private var later: Date { at(600) }

    private func at(_ minutes: Double) -> Date { base.addingTimeInterval(minutes * 60) }
    private func span(_ from: Double, _ to: Double) -> DateInterval { DateInterval(start: at(from), end: at(to)) }

    /// One 5-minute bucket per entry, starting at `base`.
    private func buckets(_ steps: [Double]) -> [StepBucket] {
        steps.enumerated().map { StepBucket(start: at(Double($0.offset) * 5), steps: $0.element) }
    }

    func testBackToBackWalkingBucketsBecomeOneStretch() {
        let found = WalkDetection.stretches(in: buckets([0, 400, 420, 380, 30, 0]))
        XCTAssertEqual(found, [span(5, 20)])
    }

    func testSlowBucketSplitsStretches() {
        let found = WalkDetection.stretches(in: buckets([400, 400, 50, 400, 400]))
        XCTAssertEqual(found, [span(0, 10), span(15, 25)])
    }

    func testPotteringAboutIsNotWalking() {
        XCTAssertEqual(WalkDetection.stretches(in: buckets([60, 90, 80, 70])), [])
    }

    func testBusyButSlowStretchIsNotWalking() {
        // Every bucket is active, but the whole thing averages about 23 steps a minute.
        XCTAssertEqual(WalkDetection.stretches(in: buckets([110, 120, 130, 110])), [])
    }

    func testUndercountedTreadmillDeskWalkIsFound() {
        // Real Health readings from a 25-minute desk walk: about 34 steps a minute.
        XCTAssertEqual(WalkDetection.stretches(in: buckets([24, 103, 126, 262, 189, 167, 14])), [span(5, 30)])
    }

    func testSlowWalkOffTheBucketEdgesIsFound() {
        // About 1,000 steps in 20 minutes, starting partway through a bucket.
        XCTAssertEqual(WalkDetection.stretches(in: buckets([0, 100, 250, 250, 250, 150, 0])), [span(5, 30)])
    }

    func testShortStretchIsNotSuggested() {
        let walks = WalkDetection.walks(buckets: buckets([0, 400, 0]), workouts: [])
        XCTAssertEqual(WalkDetection.suggestions(walks: walks, claimed: [], asOf: later), [])
    }

    func testUnrecordedStretchIsSuggestedInMinutes() {
        let walks = WalkDetection.walks(buckets: buckets([400, 400, 400, 400, 400]), workouts: [])
        let found = WalkDetection.suggestions(walks: walks, claimed: [], asOf: later)
        XCTAssertEqual(found.map(\.interval), [span(0, 25)])
        XCTAssertEqual(found.first?.minutes, 25)
    }

    func testWorkoutReplacesStepsForTheSamePeriod() {
        // Steps say 0–30; the watch workout says 2–27. Only the workout is kept.
        let walks = WalkDetection.walks(buckets: buckets([400, 400, 400, 400, 400, 400]), workouts: [span(2, 27)])
        XCTAssertEqual(WalkDetection.suggestions(walks: walks, claimed: [], asOf: later).map(\.interval), [span(2, 27)])
    }

    func testWorkoutWithFewStepsIsStillSuggested() {
        // Treadmill desk with a watch workout running: steps undercount, the workout doesn't.
        let walks = WalkDetection.walks(buckets: buckets([20, 30, 10, 0]), workouts: [span(0, 20)])
        XCTAssertEqual(WalkDetection.suggestions(walks: walks, claimed: [], asOf: later).map(\.interval), [span(0, 20)])
    }

    func testRecordedWalkIsNotSuggestedAgain() {
        let found = WalkDetection.suggestions(walks: [span(0, 30)], claimed: [span(-1, 31)], asOf: later)
        XCTAssertEqual(found, [])
    }

    func testOnlyTheUnrecordedPartIsSuggested() {
        // Timer started 15 minutes into a 40-minute walk.
        let found = WalkDetection.suggestions(walks: [span(0, 40)], claimed: [span(15, 40)], asOf: later)
        XCTAssertEqual(found.map(\.interval), [span(0, 15)])
    }

    func testLeftoverSliverIsDropped() {
        let found = WalkDetection.suggestions(walks: [span(0, 30)], claimed: [span(4, 26)], asOf: later)
        XCTAssertEqual(found, [])
    }

    func testStretchThatMayStillBeGoingIsNotSuggested() {
        // Health was read 3 minutes after the last busy bucket: she may still be walking.
        let found = WalkDetection.suggestions(walks: [span(0, 30)], claimed: [], asOf: at(33))
        XCTAssertEqual(found, [])
    }

    func testStretchIsSuggestedOnceItHasEnded() {
        // One whole bucket has passed with no walking.
        let found = WalkDetection.suggestions(walks: [span(0, 30)], claimed: [], asOf: at(35))
        XCTAssertEqual(found.map(\.interval), [span(0, 30)])
    }

    func testEarlierUntimedPartIsSuggestedWhileTheTimerRuns() {
        // The timer started 15 minutes into a walk that is still going at minute 40.
        let found = WalkDetection.suggestions(walks: [span(0, 40)], claimed: [span(15, 40)], asOf: at(40))
        XCTAssertEqual(found.map(\.interval), [span(0, 15)])
    }

    func testEarlierWalkIsStillSuggestedWhileAnotherIsGoing() {
        let found = WalkDetection.suggestions(walks: [span(0, 20), span(60, 80)], claimed: [], asOf: at(80))
        XCTAssertEqual(found.map(\.interval), [span(0, 20)])
    }

    // MARK: - Reading Health again

    func testHeldStretchAsksForAnotherReadOneBucketAfterItsEnd() {
        let next = WalkDetection.nextReadTime(walks: [span(0, 30)], claimed: [], asOf: at(33))
        XCTAssertEqual(next, at(35))
    }

    func testStretchIsOfferedAtThatReadIfItHasNotGrown() {
        // The second read, at the time asked for, shows the same walk: it is offered and nothing is pending.
        let walks = [span(0, 30)]
        let next = WalkDetection.nextReadTime(walks: walks, claimed: [], asOf: at(33))!
        XCTAssertEqual(WalkDetection.suggestions(walks: walks, claimed: [], asOf: next).map(\.interval), walks)
        XCTAssertNil(WalkDetection.nextReadTime(walks: walks, claimed: [], asOf: next))
    }

    func testStretchThatKeepsGrowingKeepsAskingForAnotherRead() {
        // Still walking at the second read: the stretch now runs up to it, so it waits again.
        let next = WalkDetection.nextReadTime(walks: [span(0, 35)], claimed: [], asOf: at(35))
        XCTAssertEqual(next, at(40))
        XCTAssertEqual(WalkDetection.suggestions(walks: [span(0, 35)], claimed: [], asOf: at(35)), [])
    }

    func testShortStretchStillGoingAsksForAnotherRead() {
        // Four minutes in is too short to offer, but it may be a walk by the next read.
        XCTAssertEqual(WalkDetection.nextReadTime(walks: [span(0, 4)], claimed: [], asOf: at(4)), at(9))
    }

    func testNoReadIsAskedForOnceWalkingHasEnded() {
        XCTAssertNil(WalkDetection.nextReadTime(walks: [span(0, 30)], claimed: [], asOf: later))
        XCTAssertNil(WalkDetection.nextReadTime(walks: [], claimed: [], asOf: later))
    }

    func testNoReadIsAskedForWhileTheTimerCoversTheWalk() {
        // The timer has claimed everything up to the read, so nothing unclaimed is still going.
        let next = WalkDetection.nextReadTime(walks: [span(0, 40)], claimed: [span(15, 40)], asOf: at(40))
        XCTAssertNil(next)
    }
}
