import XCTest
@testable import Walkies

final class StampCardTests: XCTestCase {
    private let plan = DayPlan(day: 2, totalMinutes: 60, bouts: 3, note: nil)
    private let morning = Date(timeIntervalSince1970: 1_800_000_000)

    private func bout(minutes: Double, startingAfter offset: TimeInterval = 0) -> Bout {
        let start = morning.addingTimeInterval(offset)
        return Bout(start: start, end: start.addingTimeInterval(minutes * 60))
    }

    func testEmptyDayShowsNextThenEmptySlots() {
        let slots = StampCard.slots(for: plan, bouts: [], walking: false, targetMet: false)
        XCTAssertEqual(slots.map(\.state), [.next, .empty, .empty])
    }

    func testFinishedWalksFillSlotsInTimeOrder() {
        let later = bout(minutes: 20, startingAfter: 7200)
        let earlier = bout(minutes: 12)
        let slots = StampCard.slots(for: plan, bouts: [later, earlier], walking: false, targetMet: false)
        XCTAssertEqual(slots.map(\.state), [
            .stamped(minutes: 12, full: false),
            .stamped(minutes: 20, full: true),
            .next,
        ])
    }

    func testNinetyPercentOfABoutCountsAsFull() {
        let slots = StampCard.slots(for: plan, bouts: [bout(minutes: 18)], walking: false, targetMet: false)
        XCTAssertEqual(slots.first?.state, .stamped(minutes: 18, full: true))
    }

    func testWalkingTakesTheNextSlot() {
        let slots = StampCard.slots(for: plan, bouts: [bout(minutes: 20)], walking: true, targetMet: false)
        XCTAssertEqual(slots.map(\.state), [.stamped(minutes: 20, full: true), .walking, .empty])
    }

    func testExtraWalksAddSlots() {
        let bouts = (0..<4).map { bout(minutes: 20, startingAfter: Double($0) * 3600) }
        XCTAssertEqual(StampCard.slots(for: plan, bouts: bouts, walking: false, targetMet: false).count, 4)
        XCTAssertEqual(StampCard.slots(for: plan, bouts: bouts, walking: true, targetMet: false).last?.state, .walking)
    }

    func testAMetTargetInFewerWalksShowsOnlyTheStamps() {
        let slots = StampCard.slots(for: plan, bouts: [bout(minutes: 182)], walking: false, targetMet: true)
        XCTAssertEqual(slots.map(\.state), [.stamped(minutes: 182, full: true)])
    }

    func testAnUnmetTargetKeepsItsNextAndEmptySlots() {
        let slots = StampCard.slots(for: plan, bouts: [bout(minutes: 20)], walking: false, targetMet: false)
        XCTAssertEqual(slots.map(\.state), [.stamped(minutes: 20, full: true), .next, .empty])
    }

    func testAMetTargetStillShowsAWalkBeingTimed() {
        let slots = StampCard.slots(for: plan, bouts: [bout(minutes: 182)], walking: true, targetMet: true)
        XCTAssertEqual(slots.map(\.state), [.stamped(minutes: 182, full: true), .walking, .empty])
    }
}
