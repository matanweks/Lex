import Foundation

/// Past workouts by exercise: what was done last time and the heaviest ever, for each Hevy
/// exercise template.
public struct ExerciseHistory: Sendable {
    public struct Session: Hashable, Sendable {
        public var date: Date
        public var workoutTitle: String
        public var routineId: String?
        /// The working sets (not warm-ups), in order.
        public var sets: [HevySet]

        /// The heaviest working weight.
        public var topWeight: Double { sets.compactMap(\.weightKg).max() ?? 0 }
        public var reps: [Int] { sets.map { $0.reps ?? Int(($0.durationSeconds ?? 0).rounded()) } }
    }

    /// Newest first.
    public private(set) var byTemplate: [String: [Session]] = [:]
    /// Newest first.
    public let workouts: [HevyWorkout]

    public init(workouts: [HevyWorkout]) {
        let sorted = workouts.sorted { $0.start > $1.start }
        self.workouts = sorted
        for workout in sorted {
            for exercise in workout.exercises {
                let sets = exercise.sets.filter { !$0.isWarmup }
                guard !sets.isEmpty else { continue }
                byTemplate[exercise.exerciseTemplateId, default: []].append(
                    Session(date: workout.start, workoutTitle: workout.title, routineId: workout.routineId, sets: sets))
            }
        }
    }

    public func last(_ templateId: String) -> Session? { byTemplate[templateId]?.first }

    /// The heaviest working weight ever lifted for at least one rep.
    public func best(_ templateId: String) -> Double? {
        byTemplate[templateId]?.flatMap(\.sets).filter { ($0.reps ?? 0) > 0 }.compactMap(\.weightKg).max()
    }

    /// When each routine was last done.
    public func lastDone(routine id: String) -> Date? {
        workouts.first { $0.routineId == id }?.start
    }
}

public enum Format {
    /// 80, 77.5, 1.25 (no trailing zeros).
    public static func kg(_ value: Double) -> String {
        let rounded = (value * 100).rounded() / 100
        if rounded == rounded.rounded() { return String(Int(rounded)) }
        var s = String(format: "%.2f", rounded)
        while s.hasSuffix("0") { s.removeLast() }
        return s
    }

    /// "8 · 8 · 7".
    public static func reps(_ reps: [Int]) -> String {
        reps.map(String.init).joined(separator: " · ")
    }

    /// "8, 8 and 7" for sentences.
    public static func list(_ reps: [Int]) -> String {
        let parts = reps.map(String.init)
        guard parts.count > 1 else { return parts.first ?? "" }
        return parts.dropLast().joined(separator: ", ") + " and " + parts.last!
    }

    /// "both sets", "all three sets", "every set".
    public static func allSets(_ count: Int) -> String {
        switch count {
        case 1: "the set"
        case 2: "both sets"
        case 3: "all three sets"
        case 4: "all four sets"
        case 5: "all five sets"
        default: "every set"
        }
    }

    /// "1:05" or "45 s".
    public static func seconds(_ s: Int) -> String {
        s >= 60 ? "\(s / 60):\(String(format: "%02d", s % 60))" : "\(s) s"
    }

    /// "Bench Press" from Hevy's "Bench Press (Barbell)".
    public static func shortTitle(_ title: String) -> String {
        guard let paren = title.range(of: " (") else { return title }
        return String(title[..<paren.lowerBound])
    }
}
