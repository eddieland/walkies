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
    /// A slow treadmill walk is around 70–90 steps a minute; pottering about is well under this.
    static let walkingStepsPerMinute = 50.0
    /// Shorter stretches aren't worth asking about.
    static let minimumMinutes = 10.0

    /// Runs of back-to-back buckets at walking pace.
    static func stretches(in buckets: [StepBucket]) -> [DateInterval] {
        let length = TimeInterval(bucketMinutes * 60)
        let threshold = walkingStepsPerMinute * Double(bucketMinutes)
        var result: [DateInterval] = []
        for bucket in buckets.sorted(by: { $0.start < $1.start }) where bucket.steps >= threshold {
            let end = bucket.start.addingTimeInterval(length)
            if let last = result.last, abs(last.end.timeIntervalSince(bucket.start)) < 1 {
                result[result.count - 1] = DateInterval(start: last.start, end: end)
            } else {
                result.append(DateInterval(start: bucket.start, end: end))
            }
        }
        return result
    }

    /// Everything Health knows about. A workout has exact times, so it replaces
    /// whatever the step counts suggest for the same period.
    static func walks(buckets: [StepBucket], workouts: [DateInterval]) -> [DateInterval] {
        let fromSteps = stretches(in: buckets).flatMap { subtract(workouts, from: $0) }
        return (workouts + fromSteps).sorted { $0.start < $1.start }
    }

    /// The parts of those walks not already claimed by a recorded walk or an earlier answer.
    static func suggestions(walks: [DateInterval], claimed: [DateInterval]) -> [WalkSuggestion] {
        walks
            .flatMap { subtract(claimed, from: $0) }
            .filter { $0.duration >= minimumMinutes * 60 }
            .sorted { $0.start < $1.start }
            .map { WalkSuggestion(interval: $0) }
    }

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
