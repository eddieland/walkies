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

    /// Steps for each whole day around the first Walkies day, keyed by the local start of the day.
    /// Days with nothing counted are left out. Nil until read; read for the "Your walking" sheet
    /// each time it opens, and never saved.
    private(set) var dailySteps: [Date: Int]?

    private let healthStore = HKHealthStore()
    @ObservationIgnored private var authorized = false
    /// True when the daily steps were handed in at init. Such a Health never calls HealthKit for them.
    @ObservationIgnored private let seeded: Bool

    init(walksToday: [DateInterval] = [], dailySteps: [Date: Int]? = nil) {
        self.walksToday = walksToday
        self.dailySteps = dailySteps
        seeded = dailySteps != nil
    }

    private var steps: HKQuantityType { HKQuantityType(.stepCount) }

    /// iOS asks once; after that this returns at once.
    private func authorize() async throws {
        guard !authorized else { return }
        try await healthStore.requestAuthorization(toShare: [], read: [steps, HKObjectType.workoutType()])
        authorized = true
    }

    /// Reads a day's steps for every whole day from one window before `start` (the first Walkies
    /// day) up to, and not counting, today. If Health can't be read the result is empty, not nil,
    /// so the sheet stops waiting.
    func readDailySteps(from start: Date) async {
        guard !seeded else { return }
        guard HKHealthStore.isHealthDataAvailable() else { dailySteps = [:]; return }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        guard let from = calendar.date(byAdding: .day, value: -WalkingGains.windowDays,
                                       to: calendar.startOfDay(for: start)), from < today else {
            dailySteps = [:]
            return
        }
        do {
            try await authorize()
            let query = HKStatisticsCollectionQueryDescriptor(
                predicate: .quantitySample(type: steps, predicate: HKQuery.predicateForSamples(withStart: from, end: today)),
                options: .cumulativeSum,
                anchorDate: from,
                intervalComponents: DateComponents(day: 1)
            )
            let collection = try await query.result(for: healthStore)
            var days: [Date: Int] = [:]
            collection.enumerateStatistics(from: from, to: today) { statistics, _ in
                let count = Int(statistics.sumQuantity()?.doubleValue(for: .count()) ?? 0)
                if count > 0, statistics.startDate < today {
                    days[calendar.startOfDay(for: statistics.startDate)] = count
                }
            }
            dailySteps = days
        } catch {
            print("Walkies: HealthKit error reading daily steps: \(error)")
            dailySteps = [:]
        }
    }

    func refresh() async {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        do {
            try await authorize()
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
