import XCTest
@testable import Walkies

final class StampCardTests: XCTestCase {
    private let plan = DayPlan(day: 2, totalMinutes: 60, bouts: 3, note: nil)
    private let morning = Date(timeIntervalSince1970: 1_800_000_000)

    private func bout(minutes: Double, startingAfter offset: TimeInterval = 0) -> Bout {
        let start = morning.addingTimeInterval(offset)
        return Bout(start: start, end: start.addingTimeInterval(minutes * 60))
    }

    /// Walks of these lengths, one every two hours.
    private func walks(_ lengths: [Double]) -> [Bout] {
        lengths.enumerated().map { bout(minutes: $1, startingAfter: Double($0) * 7200) }
    }

    private func states(_ lengths: [Double], walking: Bool = false) -> [StampSlot.State] {
        let bouts = walks(lengths)
        let met = DayRecord(date: morning, planDay: 2, bouts: bouts).minutes >= Double(plan.totalMinutes) * Progression.targetTolerance
        return StampCard.slots(for: plan, bouts: bouts, walking: walking, targetMet: met).map(\.state)
    }

    func testEmptyDayShowsNextThenEmptySlots() {
        let slots = StampCard.slots(for: plan, bouts: [], walking: false, targetMet: false)
        XCTAssertEqual(slots.map(\.state), [.next, .empty, .empty])
        XCTAssertEqual(slots.map(\.length), [20, 20, 20])
    }

    func testSmallWalksAddUpToAStamp() {
        XCTAssertEqual(states([12, 8]), [.stamped(minutes: 20, full: true), .next, .empty])
        XCTAssertEqual(states([5, 5, 5, 5]), states([20]))
    }

    func testTheSameMinutesGiveTheSameCardHoweverTheyAreSplit() {
        let splits: [[Double]] = [[60], [30, 30], [20, 20, 20], [15, 15, 15, 15], [10, 10, 10, 10, 10, 10], [45, 15]]
        let cards = splits.map { states($0) }
        for card in cards { XCTAssertEqual(card, cards[0]) }
        XCTAssertEqual(cards[0], Array(repeating: .stamped(minutes: 20, full: true), count: 3))
        XCTAssertEqual(states([25, 7]), states([32]))
        XCTAssertEqual(states([25, 7], walking: true), states([32], walking: true))
    }

    func testAStampPartlyFilledIsTheNextOne() {
        XCTAssertEqual(states([12]), [.stamped(minutes: 12, full: false), .empty, .empty])
        XCTAssertEqual(states([20, 12]), [.stamped(minutes: 20, full: true), .stamped(minutes: 12, full: false), .empty])
    }

    func testNinetyPercentOfAStampCountsAsFull() {
        XCTAssertEqual(states([18]).first, .stamped(minutes: 18, full: true))
        XCTAssertEqual(states([9, 9]).first, .stamped(minutes: 18, full: true))
        XCTAssertEqual(states([17.9]).first, .stamped(minutes: 17, full: false))
    }

    func testALongWalkFillsMoreThanOneStamp() {
        let long = bout(minutes: 45)
        let slots = StampCard.slots(for: plan, bouts: [long], walking: false, targetMet: false)
        XCTAssertEqual(slots.map(\.state), [.stamped(minutes: 20, full: true), .stamped(minutes: 20, full: true),
                                            .stamped(minutes: 5, full: false)])
        // The one walk is in all three stamps, so any of them can delete it.
        XCTAssertEqual(slots.map(\.bouts), [[long], [long], [long]])
    }

    func testEachStampListsTheWalksThatWentIntoIt() {
        let bouts = walks([12, 12, 10])
        let slots = StampCard.slots(for: plan, bouts: bouts.reversed(), walking: false, targetMet: false)
        XCTAssertEqual(slots.map(\.state), [.stamped(minutes: 20, full: true), .stamped(minutes: 14, full: false), .empty])
        XCTAssertEqual(slots[0].bouts, [bouts[0], bouts[1]])
        XCTAssertEqual(slots[1].bouts, [bouts[1], bouts[2]])
        XCTAssertEqual(slots[2].bouts, [])
    }

    func testStampMinutesAddUpToTheDaysWholeMinutes() {
        for lengths in [[19.7, 19.7, 19.7], [15.8, 15.8, 15.8, 15.8], [7.5, 7.5, 7.5], [59.99], [33.3, 40.4]] {
            let bouts = walks(lengths)
            let total = Int(Bout.coveredMinutes(bouts))
            let stamped = StampCard.slots(for: plan, bouts: bouts, walking: false, targetMet: false).reduce(0) { sum, slot in
                if case .stamped(let minutes, _) = slot.state { return sum + minutes }
                return sum
            }
            XCTAssertEqual(stamped, total, "\(lengths)")
        }
    }

    func testWalkingTakesTheStampBeingFilled() {
        XCTAssertEqual(states([20], walking: true), [.stamped(minutes: 20, full: true), .walking, .empty])
        XCTAssertEqual(states([12], walking: true), [.walking, .empty, .empty])
        // The earlier short walk is still listed on the stamp the timer is filling.
        let short = bout(minutes: 12)
        XCTAssertEqual(StampCard.slots(for: plan, bouts: [short], walking: true, targetMet: false).first?.bouts, [short])
    }

    func testMinutesPastTheTargetAddStamps() {
        XCTAssertEqual(states([20, 20, 20, 20]), Array(repeating: .stamped(minutes: 20, full: true), count: 4))
        XCTAssertEqual(states([20, 20, 20, 20], walking: true).last, .walking)
        XCTAssertEqual(states([60, 5]).last, .stamped(minutes: 5, full: false))
    }

    func testAMetTargetInFewerWalksFillsEveryStamp() {
        XCTAssertEqual(states([30, 30]), Array(repeating: .stamped(minutes: 20, full: true), count: 3))
        // 54 minutes complete the 60-minute card, so all three stamps are full and nothing waits.
        XCTAssertEqual(states([54]), [.stamped(minutes: 20, full: true), .stamped(minutes: 20, full: true),
                                      .stamped(minutes: 14, full: true)])
    }

    func testAMetTargetStillShowsAWalkBeingTimed() {
        XCTAssertEqual(states([182], walking: true).suffix(2),
                       [.stamped(minutes: 20, full: true), .walking])
        XCTAssertEqual(states([60], walking: true), Array(repeating: .stamped(minutes: 20, full: true), count: 3) + [.walking])
    }

    func testAnUnevenDayEndsOnAShorterStamp() {
        // Day 12: 195 minutes as four 49-minute walks; the last stamp holds the 48 left.
        let uneven = DayPlan(day: 12, totalMinutes: 195, bouts: 4, note: nil)
        let slots = StampCard.slots(for: uneven, bouts: [], walking: false, targetMet: false)
        XCTAssertEqual(slots.map(\.length), [49, 49, 49, 48])
    }

    func testNoStampPastThePlanIsFullWithoutMostOfItsMinutes() {
        // Planned stamps share the day's 90% allowance, so the last fills with the card; stamps past
        // the plan each need 90% of their own minutes.
        for minutes in stride(from: 0.0, through: 400, by: 0.25) {
            let slots = StampCard.slots(for: plan, bouts: [bout(minutes: minutes)], walking: false,
                                        targetMet: minutes >= 54)
            for slot in slots where slot.id >= plan.bouts {
                if case .stamped(let held, true) = slot.state {
                    XCTAssertGreaterThanOrEqual(Double(held), Double(slot.length) * 0.9 - 1, "\(minutes) min, stamp \(slot.id + 1)")
                }
            }
        }
    }

    func testEveryWalkIsOnAStampThatShowsMinutes() {
        // A walk adding under a minute, because it overlaps the end of one that filled the card.
        let long = bout(minutes: 60)
        let overlapping = Bout(start: morning.addingTimeInterval(59 * 60), end: morning.addingTimeInterval(60.5 * 60))
        let slots = StampCard.slots(for: plan, bouts: [long, overlapping], walking: false, targetMet: true)
        XCTAssertEqual(slots.count, 3)
        XCTAssertEqual(slots.last?.bouts, [long, overlapping])
    }

    func testTheNextStampHoldsNoWalks() {
        // 29.5 then 1.2 minutes on a 3 × 30 day: 30 whole minutes, all in the first stamp.
        let three = DayPlan(day: 5, totalMinutes: 90, bouts: 3, note: nil)
        let bouts = [bout(minutes: 29.5), bout(minutes: 1.2, startingAfter: 3600)]
        let slots = StampCard.slots(for: three, bouts: bouts, walking: false, targetMet: false)
        XCTAssertEqual(slots.map(\.state), [.stamped(minutes: 30, full: true), .next, .empty])
        XCTAssertEqual(slots[0].bouts, bouts)
        XCTAssertEqual(slots[1].bouts, [])
    }

    func testAWalkLoggedOverAnotherAddsNothing() {
        let timed = bout(minutes: 20)
        let logged = bout(minutes: 20)
        let slots = StampCard.slots(for: plan, bouts: [timed, logged], walking: false, targetMet: false)
        XCTAssertEqual(slots.map(\.state), [.stamped(minutes: 20, full: true), .next, .empty])
        // Both are on the stamp, so the doubled entry can be found and deleted.
        XCTAssertEqual(Set(slots[0].bouts), [timed, logged])
    }
}
