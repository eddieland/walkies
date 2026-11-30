import Foundation
import HealthKit
import Observation

/// Reads today's steps and walking workouts from Apple Health. Read-only.
@MainActor
@Observable
final class Health {
    private(set) var stepsToday: Int?
    /// Stretches of walking Health saw today, whether or not they were timed here.
    private(set) var walksToday: [DateInterval]
    /// When `walksToday` was read. Nil for walks handed in at init.
    private(set) var walksReadAt: Date?

    private let healthStore = HKHealthStore()
    @ObservationIgnored private var authorized = false

    init(walksToday: [DateInterval] = []) {
        self.walksToday = walksToday
    }

    func refresh() async {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        let steps = HKQuantityType(.stepCount)
        do {
            if !authorized {
                try await healthStore.requestAuthorization(toShare: [], read: [steps, HKObjectType.workoutType()])
                authorized = true
            }
            let now = Date.now
            let start = Calendar.current.startOfDay(for: now)
            let today = HKQuery.predicateForSamples(withStart: start, end: now)

            let buckets = try await stepBuckets(of: steps, from: start, to: now, matching: today)
            stepsToday = Int(buckets.reduce(0) { $0 + $1.steps })

            // Workouts are a bonus: if they can't be read, steps still drive suggestions.
            let workouts = (try? await walkingWorkouts(matching: today)) ?? []
            #if DEBUG
            let time = Date.FormatStyle(date: .omitted, time: .shortened)
            print("Walkies: steps by bucket:",
                  buckets.filter { $0.steps > 0 }.map { "\($0.start.formatted(time))=\(Int($0.steps))" }.joined(separator: " "))
            print("Walkies: workouts:", workouts.map { "\($0.start.formatted(time))-\($0.end.formatted(time))" })
            #endif
            walksToday = WalkDetection.walks(buckets: buckets, workouts: workouts).compactMap { walk in
                // Clip to today: the current bucket runs past now, and a workout can start before midnight.
                let from = max(walk.start, start), to = min(walk.end, now)
                return from < to ? DateInterval(start: from, end: to) : nil
            }
            walksReadAt = now
            #if DEBUG
            print("Walkies: walks today:", walksToday.map { "\($0.start.formatted(time))-\($0.end.formatted(time))" })
            #endif
        } catch {
            print("Walkies: HealthKit error: \(error)")
        }
    }

    /// Health merges the phone's and the watch's counts, so buckets don't double up.
    private func stepBuckets(of steps: HKQuantityType, from start: Date, to end: Date,
                             matching predicate: NSPredicate) async throws -> [StepBucket] {
        let query = HKStatisticsCollectionQueryDescriptor(
            predicate: .quantitySample(type: steps, predicate: predicate),
            options: .cumulativeSum,
            anchorDate: start,
            intervalComponents: DateComponents(minute: WalkDetection.bucketMinutes)
        )
        let collection = try await query.result(for: healthStore)
        var buckets: [StepBucket] = []
        collection.enumerateStatistics(from: start, to: end) { statistics, _ in
            let count = statistics.sumQuantity()?.doubleValue(for: .count()) ?? 0
            buckets.append(StepBucket(start: statistics.startDate, steps: count))
        }
        return buckets
    }

    /// Empty if the user didn't allow workouts; steps still work on their own.
    private func walkingWorkouts(matching predicate: NSPredicate) async throws -> [DateInterval] {
        let walking = NSCompoundPredicate(orPredicateWithSubpredicates: [
            HKQuery.predicateForWorkouts(with: .walking),
            HKQuery.predicateForWorkouts(with: .hiking),
        ])
        let query = HKSampleQueryDescriptor(
            predicates: [.workout(NSCompoundPredicate(andPredicateWithSubpredicates: [predicate, walking]))],
            sortDescriptors: [SortDescriptor(\.startDate)]
        )
        return try await query.result(for: healthStore).map {
            DateInterval(start: $0.startDate, end: max($0.startDate, $0.endDate))
        }
    }
}
