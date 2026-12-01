import Foundation

/// One position on today's stamp card: one planned walk's worth of minutes.
struct StampSlot: Identifiable, Equatable {
    enum State: Equatable {
        /// Minutes in this stamp. `full` is false while it holds less than a full walk's worth.
        case stamped(minutes: Int, full: Bool)
        /// The stamp the walk being timed is filling.
        case walking
        /// The next stamp to fill.
        case next
        case empty
    }

    let id: Int
    let state: State
    /// How many minutes the stamp holds when complete.
    var length: Int = 0
    /// The walks whose minutes went into this stamp, in the order they were walked, so the stamp can
    /// show their times and each can be deleted. A long walk can be in two stamps, and a stamp can
    /// hold several short walks.
    var bouts: [Bout] = []
}

/// Pure layout rule for the stamp card. No I/O or UI.
enum StampCard {
    /// One stamp per planned walk, filled in order from the day's minutes, however many walks
    /// they came in: small walks add up to a stamp, and a long walk fills more than one. Minutes
    /// past the day's total add stamps rather than being dropped. Each stamp's minutes are the
    /// day's total rounded down at its end less the same at its start, so they add up to the numeral.
    /// Once the day's target is met there is nothing left to do, so the card shows only what was
    /// walked, plus a walk being timed.
    static func slots(for plan: DayPlan, bouts: [Bout], walking: Bool, targetMet: Bool) -> [StampSlot] {
        let added = Bout.newMinutes(bouts)
        let minutes = added.reduce(0) { $0 + $1.added }
        let full = Progression.fullStamps(minutes: minutes, plan: plan)
        let finished = targetMet && !walking

        // Which stamps each walk's minutes fall in, counted in the same whole minutes as the stamps'
        // labels, so a walk only goes in a stamp that shows minutes. A walk that adds no whole minute
        // goes with the stamp holding the last minute before it, so it can still be found and deleted.
        var holders: [Int: [Bout]] = [:]
        var before = 0.0
        func stamp(holdingMinute minute: Int) -> Int {
            var index = 1
            while Progression.stampEnd(index, plan: plan) <= minute { index += 1 }
            return index
        }
        for (bout, add) in added {
            let after = before + add
            let first = Int(before), last = Int(after)
            if last > first {
                for index in stamp(holdingMinute: first)...stamp(holdingMinute: last - 1) {
                    holders[index, default: []].append(bout)
                }
            } else {
                holders[stamp(holdingMinute: max(first - 1, 0)), default: []].append(bout)
            }
            before = after
        }

        var slots: [StampSlot] = []
        var index = 1
        while true {
            let start = Progression.stampEnd(index - 1, plan: plan)
            let end = Progression.stampEnd(index, plan: plan)
            let held = Int(min(minutes, Double(end))) - min(Int(minutes), start)
            let state: StampSlot.State
            if index <= full {
                state = .stamped(minutes: held, full: true)
            } else if index == full + 1, walking {
                state = .walking
            } else if index == full + 1, held > 0 {
                state = .stamped(minutes: held, full: false)
            } else if index == full + 1, !finished {
                state = .next
            } else if index <= plan.bouts, !finished {
                state = .empty
            } else {
                break
            }
            slots.append(StampSlot(id: index - 1, state: state, length: end - start,
                                   bouts: holders[index] ?? []))
            index += 1
        }
        return slots
    }
}
