import Foundation
import HealthKit
import Observation

/// Reads today's step count from Apple Health. Read-only for now.
@MainActor
@Observable
final class Health {
    private(set) var stepsToday: Int?

    private let healthStore = HKHealthStore()
    @ObservationIgnored private var authorized = false

    func refresh() async {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        let steps = HKQuantityType(.stepCount)
        do {
            if !authorized {
                try await healthStore.requestAuthorization(toShare: [], read: [steps])
                authorized = true
            }
            let start = Calendar.current.startOfDay(for: .now)
            let predicate = HKQuery.predicateForSamples(withStart: start, end: .now)
            let query = HKStatisticsQueryDescriptor(
                predicate: .quantitySample(type: steps, predicate: predicate),
                options: .cumulativeSum
            )
            let result = try await query.result(for: healthStore)
            stepsToday = Int(result?.sumQuantity()?.doubleValue(for: .count()) ?? 0)
        } catch {
            print("WalkQuest: HealthKit error: \(error)")
        }
    }
}
