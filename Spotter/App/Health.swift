import Foundation
import HealthKit
import SpotterCore

/// Saves each finished workout to Apple Health as strength training, so it counts toward the
/// rings. Spotter only writes; it reads nothing from Health yet.
enum Health {
    static let store = HKHealthStore()

    static var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    /// Asks once; afterwards iOS answers on its own.
    static func authorize() async throws {
        try await store.requestAuthorization(toShare: [HKObjectType.workoutType()], read: [])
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
}
