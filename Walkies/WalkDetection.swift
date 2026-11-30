import Foundation

/// Steps counted by Health in one fixed-length slice of the day.
struct StepBucket: Hashable {
    var start: Date
    var steps: Double
}

/// A stretch of walking Health saw that isn't recorded as a walk yet.
struct WalkSuggestion: Identifiable, Hashable {
    var interval: DateInterval

    var id: Date { interval.start }
    var minutes: Int { max(1, Int((interval.duration / 60).rounded())) }
}

/// Pure rules for spotting walks that were never timed. No I/O here.
///
/// Steps are only used to notice a walk and estimate its length. The user confirms it,
/// and what gets credited is minutes, the same as any other bout.
enum WalkDetection {
    static let bucketMinutes = 5
    /// A bucket this busy can be part of a walk. Low, because a walk rarely lines up with
    /// bucket edges and a treadmill desk undercounts.
    static let activeStepsPerMinute = 20.0
    /// The stretch as a whole must average this. Set from a real treadmill-desk walk that
    /// Health counted at about 34 steps a minute; pottering about stays under it.
    static let walkingStepsPerMinute = 25.0
    /// Shorter stretches aren't worth asking about.
    static let minimumMinutes = 10.0

    /// Runs of back-to-back active buckets that average walking pace.
    static func stretches(in buckets: [StepBucket]) -> [DateInterval] {
        let length = TimeInterval(bucketMinutes * 60)
        let active = activeStepsPerMinute * Double(bucketMinutes)
        var runs: [(interval: DateInterval, steps: Double)] = []
        for bucket in buckets.sorted(by: { $0.start < $1.start }) where bucket.steps >= active {
            let end = bucket.start.addingTimeInterval(length)
            if let last = runs.last, abs(last.interval.end.timeIntervalSince(bucket.start)) < 1 {
                runs[runs.count - 1] = (DateInterval(start: last.interval.start, end: end), last.steps + bucket.steps)
            } else {
                runs.append((DateInterval(start: bucket.start, end: end), bucket.steps))
            }
        }
        return runs
            .filter { $0.steps / ($0.interval.duration / 60) >= walkingStepsPerMinute }
            .map(\.interval)
    }

    /// Everything Health knows about. A workout has exact times, so it replaces
    /// whatever the step counts suggest for the same period.
    static func walks(buckets: [StepBucket], workouts: [DateInterval]) -> [DateInterval] {
        let fromSteps = stretches(in: buckets).flatMap { subtract(workouts, from: $0) }
        return (workouts + fromSteps).sorted { $0.start < $1.start }
    }

    /// The parts of those walks not already claimed by a recorded walk or an earlier answer.
    /// - Parameter asOf: when Health was read. A stretch that ends within one bucket of that
    ///   may still be going, so it isn't offered until a later read shows it has ended.
    static func suggestions(walks: [DateInterval], claimed: [DateInterval], asOf: Date) -> [WalkSuggestion] {
        let settled = asOf.addingTimeInterval(-settleTime)
        return walks
            .flatMap { subtract(claimed, from: $0) }
            .filter { $0.duration >= minimumMinutes * 60 && $0.end <= settled }
            .sorted { $0.start < $1.start }
            .map { WalkSuggestion(interval: $0) }
    }

    /// When Health should be read again: the earliest moment an unclaimed stretch that was still
    /// going at the last read could count as ended. Nil when no stretch was still going.
    /// A short one counts too, because it may have grown into a walk by then.
    /// - Parameter asOf: when Health was read, as for `suggestions`.
    static func nextReadTime(walks: [DateInterval], claimed: [DateInterval], asOf: Date) -> Date? {
        let settled = asOf.addingTimeInterval(-settleTime)
        return walks
            .flatMap { subtract(claimed, from: $0) }
            .filter { $0.end > settled }
            .map { $0.end.addingTimeInterval(settleTime) }
            .min()
    }

    /// How long after its last busy bucket a stretch is taken to have ended: one bucket.
    private static var settleTime: TimeInterval { TimeInterval(bucketMinutes * 60) }

    static func subtract(_ holes: [DateInterval], from interval: DateInterval) -> [DateInterval] {
        var pieces = [interval]
        for hole in holes {
            pieces = pieces.flatMap { piece -> [DateInterval] in
                guard hole.start < piece.end, hole.end > piece.start else { return [piece] }
                var left: [DateInterval] = []
                if hole.start > piece.start { left.append(DateInterval(start: piece.start, end: hole.start)) }
                if hole.end < piece.end { left.append(DateInterval(start: hole.end, end: piece.end)) }
                return left
            }
        }
        return pieces
    }
}
