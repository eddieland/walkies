import Foundation

/// One position on today's stamp card.
struct StampSlot: Identifiable, Equatable {
    enum State: Equatable {
        /// A finished walk. `full` is false when it fell short of a full bout.
        case stamped(minutes: Int, full: Bool)
        /// The walk being timed right now.
        case walking
        /// The next walk to do.
        case next
        case empty
    }

    let id: Int
    let state: State
    /// The walk behind a stamped slot, so the stamp can show its time and be deleted.
    var bout: Bout? = nil
}

/// Pure layout rule for the stamp card. No I/O or UI.
enum StampCard {
    /// One slot per planned bout, filled in the order the bouts were walked.
    /// Extra bouts beyond the plan add slots rather than being dropped.
    static func slots(for plan: DayPlan, bouts: [Bout], walking: Bool) -> [StampSlot] {
        let fullBout = Double(plan.boutMinutes) * Progression.targetTolerance
        let walked = bouts.sorted { $0.start < $1.start }
        var states: [StampSlot.State] = walked
            .map { .stamped(minutes: Int($0.minutes), full: $0.minutes >= fullBout) }
        if walking {
            states.append(.walking)
        } else if states.count < plan.bouts {
            states.append(.next)
        }
        while states.count < plan.bouts {
            states.append(.empty)
        }
        return states.enumerated().map { index, state in
            StampSlot(id: index, state: state, bout: index < walked.count ? walked[index] : nil)
        }
    }
}
