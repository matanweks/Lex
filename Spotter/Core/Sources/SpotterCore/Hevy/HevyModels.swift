import Foundation

// Hevy's public API, as its OpenAPI spec describes it (developers.hevy.com/openapi.json). Field
// names are the spec's in camelCase: the client decodes with .convertFromSnakeCase.

public struct HevyUser: Codable, Hashable, Sendable {
    public var id: String
    public var username: String?
    public var name: String?
    public var url: String?
    /// "kg" or "lbs". The API itself always speaks kilograms.
    public var weightUnit: String?
    public var isPro: Bool?
}

public struct HevyWorkout: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var title: String
    public var routineId: String?
    public var description: String?
    public var startTime: String
    public var endTime: String
    public var updatedAt: String?
    public var createdAt: String?
    public var exercises: [HevyExercise]

    public init(id: String, title: String, routineId: String? = nil, description: String? = nil, startTime: String, endTime: String,
                updatedAt: String? = nil, createdAt: String? = nil, exercises: [HevyExercise]) {
        self.id = id
        self.title = title
        self.routineId = routineId
        self.description = description
        self.startTime = startTime
        self.endTime = endTime
        self.updatedAt = updatedAt
        self.createdAt = createdAt
        self.exercises = exercises
    }

    public var start: Date { HevyDate.parse(startTime) ?? .distantPast }
    public var end: Date { HevyDate.parse(endTime) ?? start }
}

public struct HevyExercise: Codable, Hashable, Sendable {
    public var index: Int
    public var title: String
    public var notes: String?
    public var exerciseTemplateId: String
    public var supersetId: Int?
    public var sets: [HevySet]

    public init(index: Int, title: String, notes: String? = nil, exerciseTemplateId: String, supersetId: Int? = nil, sets: [HevySet]) {
        self.index = index
        self.title = title
        self.notes = notes
        self.exerciseTemplateId = exerciseTemplateId
        self.supersetId = supersetId
        self.sets = sets
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        index = try c.flexibleInt(.index) ?? 0
        title = try c.decode(String.self, forKey: .title)
        notes = try c.decodeIfPresent(String.self, forKey: .notes)
        exerciseTemplateId = try c.decode(String.self, forKey: .exerciseTemplateId)
        supersetId = try c.flexibleInt(.supersetId)
        sets = try c.decodeIfPresent([HevySet].self, forKey: .sets) ?? []
    }
}

public struct HevySet: Codable, Hashable, Sendable {
    public var index: Int
    /// "normal", "warmup", "dropset" or "failure".
    public var type: String
    public var weightKg: Double?
    public var reps: Int?
    public var distanceMeters: Double?
    public var durationSeconds: Double?
    public var rpe: Double?
    public var customMetric: Double?

    public init(index: Int, type: String = "normal", weightKg: Double? = nil, reps: Int? = nil, distanceMeters: Double? = nil,
                durationSeconds: Double? = nil, rpe: Double? = nil, customMetric: Double? = nil) {
        self.index = index
        self.type = type
        self.weightKg = weightKg
        self.reps = reps
        self.distanceMeters = distanceMeters
        self.durationSeconds = durationSeconds
        self.rpe = rpe
        self.customMetric = customMetric
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        index = try c.flexibleInt(.index) ?? 0
        type = try c.decodeIfPresent(String.self, forKey: .type) ?? "normal"
        weightKg = try c.decodeIfPresent(Double.self, forKey: .weightKg)
        reps = try c.flexibleInt(.reps)
        distanceMeters = try c.decodeIfPresent(Double.self, forKey: .distanceMeters)
        durationSeconds = try c.decodeIfPresent(Double.self, forKey: .durationSeconds)
        rpe = try c.decodeIfPresent(Double.self, forKey: .rpe)
        customMetric = try c.decodeIfPresent(Double.self, forKey: .customMetric)
    }

    public var isWarmup: Bool { type == "warmup" }
}

public struct HevyTemplate: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var title: String
    /// weight_reps, reps_only, bodyweight_reps, bodyweight_assisted_reps, duration, weight_duration,
    /// distance_duration or short_distance_weight.
    public var type: String
    public var primaryMuscleGroup: String?
    public var secondaryMuscleGroups: [String]?
    /// none, barbell, dumbbell, kettlebell, machine, plate, resistance_band, suspension or other.
    public var equipment: String?
    public var isCustom: Bool?
    public var thumbnailUrl: String?

    public init(id: String, title: String, type: String, primaryMuscleGroup: String?, secondaryMuscleGroups: [String]? = nil,
                equipment: String?, isCustom: Bool? = false, thumbnailUrl: String? = nil) {
        self.id = id
        self.title = title
        self.type = type
        self.primaryMuscleGroup = primaryMuscleGroup
        self.secondaryMuscleGroups = secondaryMuscleGroups
        self.equipment = equipment
        self.isCustom = isCustom
        self.thumbnailUrl = thumbnailUrl
    }
}

public struct HevyFolder: Codable, Hashable, Identifiable, Sendable {
    public var id: Int
    public var index: Int
    public var title: String

    public init(id: Int, index: Int, title: String) {
        self.id = id
        self.index = index
        self.title = title
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.flexibleInt(.id) ?? 0
        index = try c.flexibleInt(.index) ?? 0
        title = try c.decode(String.self, forKey: .title)
    }
}

public struct HevyRoutine: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var title: String
    public var folderId: Int?
    public var updatedAt: String?
    public var createdAt: String?
    public var exercises: [HevyRoutineExercise]

    public init(id: String, title: String, folderId: Int?, updatedAt: String? = nil, createdAt: String? = nil, exercises: [HevyRoutineExercise]) {
        self.id = id
        self.title = title
        self.folderId = folderId
        self.updatedAt = updatedAt
        self.createdAt = createdAt
        self.exercises = exercises
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        folderId = try c.flexibleInt(.folderId)
        updatedAt = try c.decodeIfPresent(String.self, forKey: .updatedAt)
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt)
        exercises = try c.decodeIfPresent([HevyRoutineExercise].self, forKey: .exercises) ?? []
    }
}

public struct HevyRoutineExercise: Codable, Hashable, Sendable {
    public var index: Int
    public var title: String
    public var restSeconds: Int?
    public var notes: String?
    public var exerciseTemplateId: String
    public var supersetId: Int?
    public var sets: [HevyRoutineSet]

    public init(index: Int, title: String, restSeconds: Int? = nil, notes: String? = nil, exerciseTemplateId: String, supersetId: Int? = nil, sets: [HevyRoutineSet]) {
        self.index = index
        self.title = title
        self.restSeconds = restSeconds
        self.notes = notes
        self.exerciseTemplateId = exerciseTemplateId
        self.supersetId = supersetId
        self.sets = sets
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        index = try c.flexibleInt(.index) ?? 0
        title = try c.decode(String.self, forKey: .title)
        restSeconds = try c.flexibleInt(.restSeconds)
        notes = try c.decodeIfPresent(String.self, forKey: .notes)
        exerciseTemplateId = try c.decode(String.self, forKey: .exerciseTemplateId)
        supersetId = try c.flexibleInt(.supersetId)
        sets = try c.decodeIfPresent([HevyRoutineSet].self, forKey: .sets) ?? []
    }
}

public struct HevyRoutineSet: Codable, Hashable, Sendable {
    public struct RepRange: Codable, Hashable, Sendable {
        public var start: Int?
        public var end: Int?

        public init(start: Int?, end: Int?) {
            self.start = start
            self.end = end
        }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            start = try c.flexibleInt(.start)
            end = try c.flexibleInt(.end)
        }
    }

    public var index: Int
    public var type: String
    public var weightKg: Double?
    public var reps: Int?
    public var repRange: RepRange?
    public var distanceMeters: Double?
    public var durationSeconds: Double?
    public var customMetric: Double?

    public init(index: Int, type: String = "normal", weightKg: Double? = nil, reps: Int? = nil, repRange: RepRange? = nil,
                distanceMeters: Double? = nil, durationSeconds: Double? = nil) {
        self.index = index
        self.type = type
        self.weightKg = weightKg
        self.reps = reps
        self.repRange = repRange
        self.distanceMeters = distanceMeters
        self.durationSeconds = durationSeconds
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        index = try c.flexibleInt(.index) ?? 0
        type = try c.decodeIfPresent(String.self, forKey: .type) ?? "normal"
        weightKg = try c.decodeIfPresent(Double.self, forKey: .weightKg)
        reps = try c.flexibleInt(.reps)
        repRange = try c.decodeIfPresent(RepRange.self, forKey: .repRange)
        distanceMeters = try c.decodeIfPresent(Double.self, forKey: .distanceMeters)
        durationSeconds = try c.decodeIfPresent(Double.self, forKey: .durationSeconds)
        customMetric = try c.decodeIfPresent(Double.self, forKey: .customMetric)
    }

    public var isWarmup: Bool { type == "warmup" }
}

/// A change to a workout since a given time (GET /v1/workouts/events).
public enum HevyWorkoutEvent: Codable, Hashable, Sendable {
    case updated(HevyWorkout)
    case deleted(id: String)

    private enum CodingKeys: String, CodingKey { case type, workout, id }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        switch try c.decode(String.self, forKey: .type) {
        case "deleted": self = .deleted(id: try c.decode(String.self, forKey: .id))
        default: self = .updated(try c.decode(HevyWorkout.self, forKey: .workout))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .updated(let workout):
            try c.encode("updated", forKey: .type)
            try c.encode(workout, forKey: .workout)
        case .deleted(let id):
            try c.encode("deleted", forKey: .type)
            try c.encode(id, forKey: .id)
        }
    }
}

/// The body of POST /v1/workouts.
public struct HevyNewWorkout: Codable, Hashable, Sendable {
    public struct Body: Codable, Hashable, Sendable {
        public var title: String
        public var description: String?
        public var startTime: String
        public var endTime: String
        public var isPrivate: Bool
        public var exercises: [Exercise]
    }

    public struct Exercise: Codable, Hashable, Sendable {
        public var exerciseTemplateId: String
        public var supersetId: Int?
        public var notes: String?
        public var sets: [Set]
    }

    public struct Set: Codable, Hashable, Sendable {
        /// "warmup" or "normal".
        public var type: String
        public var weightKg: Double?
        public var reps: Int?
        public var durationSeconds: Int?
        public var rpe: Double?
    }

    public var workout: Body
}

/// The body of POST /v1/routine_folders.
public struct HevyNewFolder: Codable, Hashable, Sendable {
    public struct Body: Codable, Hashable, Sendable { public var title: String }
    public var routineFolder: Body

    public init(title: String) { routineFolder = Body(title: title) }
}

/// The body of POST /v1/routines.
public struct HevyNewRoutine: Codable, Hashable, Sendable {
    public struct Body: Codable, Hashable, Sendable {
        public var title: String
        public var folderId: Int?
        public var notes: String?
        public var exercises: [Exercise]
    }

    public struct Exercise: Codable, Hashable, Sendable {
        public var exerciseTemplateId: String
        public var supersetId: Int?
        public var restSeconds: Int?
        public var notes: String?
        public var sets: [Set]
    }

    public struct Set: Codable, Hashable, Sendable {
        /// "warmup" or "normal".
        public var type: String
        public var weightKg: Double?
        public var reps: Int?
        public var durationSeconds: Int?
        public var repRange: HevyRoutineSet.RepRange?
    }

    public var routine: Body
}

// MARK: - Pages

struct HevyWorkoutsPage: Codable { var page: Int; var pageCount: Int; var workouts: [HevyWorkout] }
struct HevyRoutinesPage: Codable { var page: Int; var pageCount: Int; var routines: [HevyRoutine] }
struct HevyTemplatesPage: Codable { var page: Int; var pageCount: Int; var exerciseTemplates: [HevyTemplate] }
struct HevyFoldersPage: Codable { var page: Int; var pageCount: Int; var routineFolders: [HevyFolder] }
struct HevyEventsPage: Codable { var page: Int; var pageCount: Int; var events: [HevyWorkoutEvent] }
struct HevyUserResponse: Codable { var data: HevyUser }
struct HevyCountResponse: Codable { var workoutCount: Int }

// MARK: - Dates

public enum HevyDate {
    nonisolated(unsafe) private static let plain: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()
    nonisolated(unsafe) private static let fractional: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
    private static let lock = NSLock()

    public static func parse(_ string: String) -> Date? {
        lock.lock()
        defer { lock.unlock() }
        return plain.date(from: string) ?? fractional.date(from: string)
    }

    public static func string(_ date: Date) -> String {
        lock.lock()
        defer { lock.unlock() }
        return plain.string(from: date)
    }
}

extension KeyedDecodingContainer {
    /// Hevy's spec types some whole numbers as "number": accept 3 or 3.0.
    func flexibleInt(_ key: Key) throws -> Int? {
        if let int = try? decodeIfPresent(Int.self, forKey: key) { return int }
        if let double = try decodeIfPresent(Double.self, forKey: key) { return Int(double.rounded()) }
        return nil
    }
}
