import XCTest
@testable import WalkQuest

final class WalkDetectionTests: XCTestCase {
    private let base = Date(timeIntervalSince1970: 1_800_000_000)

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
        XCTAssertEqual(WalkDetection.suggestions(walks: walks, claimed: []), [])
    }

    func testUnrecordedStretchIsSuggestedInMinutes() {
        let walks = WalkDetection.walks(buckets: buckets([400, 400, 400, 400, 400]), workouts: [])
        let found = WalkDetection.suggestions(walks: walks, claimed: [])
        XCTAssertEqual(found.map(\.interval), [span(0, 25)])
        XCTAssertEqual(found.first?.minutes, 25)
    }

    func testWorkoutReplacesStepsForTheSamePeriod() {
        // Steps say 0–30; the watch workout says 2–27. Only the workout is kept.
        let walks = WalkDetection.walks(buckets: buckets([400, 400, 400, 400, 400, 400]), workouts: [span(2, 27)])
        XCTAssertEqual(WalkDetection.suggestions(walks: walks, claimed: []).map(\.interval), [span(2, 27)])
    }

    func testWorkoutWithFewStepsIsStillSuggested() {
        // Treadmill desk with a watch workout running: steps undercount, the workout doesn't.
        let walks = WalkDetection.walks(buckets: buckets([20, 30, 10, 0]), workouts: [span(0, 20)])
        XCTAssertEqual(WalkDetection.suggestions(walks: walks, claimed: []).map(\.interval), [span(0, 20)])
    }

    func testRecordedWalkIsNotSuggestedAgain() {
        let found = WalkDetection.suggestions(walks: [span(0, 30)], claimed: [span(-1, 31)])
        XCTAssertEqual(found, [])
    }

    func testOnlyTheUnrecordedPartIsSuggested() {
        // Timer started 15 minutes into a 40-minute walk.
        let found = WalkDetection.suggestions(walks: [span(0, 40)], claimed: [span(15, 40)])
        XCTAssertEqual(found.map(\.interval), [span(0, 15)])
    }

    func testLeftoverSliverIsDropped() {
        let found = WalkDetection.suggestions(walks: [span(0, 30)], claimed: [span(4, 26)])
        XCTAssertEqual(found, [])
    }
}
