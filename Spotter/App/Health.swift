import Foundation
import HealthKit
import SpotterCore

/// Apple Health, both ways. Spotter saves each finished workout as strength training, so it counts
/// toward the rings, and reads last night's sleep, resting heart rate and heart rate variability so
/// Today can fit the plan to how rested you are.
enum Health {
    static let store = HKHealthStore()

    static var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    private static var reads: Set<HKObjectType> {
        [HKCategoryType(.sleepAnalysis), HKQuantityType(.restingHeartRate), HKQuantityType(.heartRateVariabilitySDNN)]
    }

    /// Asks once; afterwards iOS answers on its own.
    static func authorize() async throws {
        try await store.requestAuthorization(toShare: [HKObjectType.workoutType()], read: [])
    }

    /// Asks once to read sleep and heart, on the same sheet as saving workouts. iOS never says
    /// whether reading was allowed: when it wasn't, the reads just come back empty.
    static func authorizeReading() async throws {
        try await store.requestAuthorization(toShare: [HKObjectType.workoutType()], read: reads)
    }

    static func save(_ session: WorkoutSession) async throws {
        guard isAvailable else { return }
        try await authorize()
        let config = HKWorkoutConfiguration()
        config.activityType = .traditionalStrengthTraining
        config.locationType = .indoor
        let builder = HKWorkoutBuilder(healthStore: store, configuration: config, device: .local())
        let start = session.startedAt
        let end = session.finishedAt ?? Date()
        try await builder.beginCollection(at: start)
        try await builder.addMetadata([HKMetadataKeyWorkoutBrandName: "Spotter", "SpotterWorkoutID": session.id.uuidString])
        try await builder.endCollection(at: max(end, start.addingTimeInterval(60)))
        _ = try await builder.finishWorkout()
    }

    // MARK: Readiness

    /// Last night and the last day, next to your usual over the month before. Whatever Health
    /// doesn't have (no Watch, no sleep tracking, reading not allowed) stays empty.
    static func readiness(now: Date = .now) async -> Readiness {
        let bpm = HKUnit.count().unitDivided(by: .minute())
        let ms = HKUnit.secondUnit(with: .milli)
        let dayAgo = now.addingTimeInterval(-24 * 3600)
        let monthAgo = now.addingTimeInterval(-31 * 24 * 3600)
        var r = Readiness()
        r.sleepMinutes = try? await sleepMinutes(lastNightBefore: now)
        // Apple Watch works out resting heart rate once a day; take the newest from the last day and a half.
        r.restingHeartRate = try? await latest(.restingHeartRate, unit: bpm, from: now.addingTimeInterval(-36 * 3600), to: now)
        r.usualRestingHeartRate = try? await average(.restingHeartRate, unit: bpm, from: monthAgo, to: dayAgo)
        // HRV comes in several readings a day, mostly overnight; average the last day's.
        r.hrv = try? await average(.heartRateVariabilitySDNN, unit: ms, from: dayAgo, to: now)
        r.usualHRV = try? await average(.heartRateVariabilitySDNN, unit: ms, from: monthAgo, to: dayAgo)
        return r
    }

    /// Minutes asleep between 6 pm yesterday and 6 pm today (or now). The Watch, the iPhone and
    /// sleep apps can all record the same night, so overlapping stretches count once.
    private static func sleepMinutes(lastNightBefore now: Date) async throws -> Int? {
        let cal = Calendar.current
        let today = cal.startOfDay(for: now)
        guard let from = cal.date(byAdding: .hour, value: -6, to: today),
              let evening = cal.date(byAdding: .hour, value: 18, to: today) else { return nil }
        let to = min(now, evening)
        let query = HKSampleQueryDescriptor(
            predicates: [.categorySample(type: HKCategoryType(.sleepAnalysis), predicate: HKQuery.predicateForSamples(withStart: from, end: to))],
            sortDescriptors: [SortDescriptor(\.startDate)])
        let asleep = Set(HKCategoryValueSleepAnalysis.allAsleepValues.map(\.rawValue))
        let spans = try await query.result(for: store)
            .filter { asleep.contains($0.value) }
            .map { (start: max($0.startDate, from), end: min($0.endDate, to)) }
            .filter { $0.start < $0.end }
            .sorted { $0.start < $1.start }
        var total: TimeInterval = 0
        var open: (start: Date, end: Date)?
        for span in spans {
            if let current = open, span.start <= current.end {
                open = (current.start, max(current.end, span.end))
            } else {
                if let current = open { total += current.end.timeIntervalSince(current.start) }
                open = span
            }
        }
        if let current = open { total += current.end.timeIntervalSince(current.start) }
        return total > 0 ? Int(total / 60) : nil
    }

    private static func latest(_ id: HKQuantityTypeIdentifier, unit: HKUnit, from: Date, to: Date) async throws -> Double? {
        let query = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: HKQuantityType(id), predicate: HKQuery.predicateForSamples(withStart: from, end: to))],
            sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)],
            limit: 1)
        return try await query.result(for: store).first?.quantity.doubleValue(for: unit)
    }

    /// Nil when there's nothing in the window (HealthKit answers that with an error).
    private static func average(_ id: HKQuantityTypeIdentifier, unit: HKUnit, from: Date, to: Date) async throws -> Double? {
        let query = HKStatisticsQueryDescriptor(
            predicate: .quantitySample(type: HKQuantityType(id), predicate: HKQuery.predicateForSamples(withStart: from, end: to)),
            options: .discreteAverage)
        return try await query.result(for: store)?.averageQuantity()?.doubleValue(for: unit)
    }
}
