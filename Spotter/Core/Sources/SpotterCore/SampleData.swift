import Foundation

/// A made-up Hevy account for tests and the simulator (the design's example lifter): the
/// built-in exercises Spotter knows plus three custom ones, two folders of routines, and eight
/// weeks of workouts that end the day before `now`.
public struct SampleData: Sendable {
    public var user: HevyUser
    public var templates: [HevyTemplate]
    public var folders: [HevyFolder]
    public var routines: [HevyRoutine]
    /// Newest first.
    public var workouts: [HevyWorkout]

    public init(now: Date, catalog: Catalog = .shared) {
        user = HevyUser(id: "sample-user", username: "spotter-sample", name: "Sample Lifter", url: nil, weightUnit: "kg", isPro: true)
        templates = catalog.library.map(Self.template) + [
            HevyTemplate(id: "C0570001", title: "Sled Push", type: "weight_reps", primaryMuscleGroup: "quadriceps", equipment: "other", isCustom: true),
            HevyTemplate(id: "C0570002", title: "Landmine Press", type: "weight_reps", primaryMuscleGroup: "shoulders", equipment: "barbell", isCustom: true),
            HevyTemplate(id: "C0570003", title: "Cable Y Raise", type: "weight_reps", primaryMuscleGroup: "shoulders", equipment: "machine", isCustom: true),
        ]
        folders = [HevyFolder(id: 101, index: 0, title: "Strength block"), HevyFolder(id: 102, index: 1, title: "Travel")]

        let r = Self.routineSpecs
        routines = r.map { spec in
            HevyRoutine(id: spec.id, title: spec.title, folderId: spec.folder, updatedAt: "2026-09-01T08:00:00Z", createdAt: "2026-09-01T08:00:00Z",
                        exercises: spec.exercises.enumerated().map { i, x in
                            HevyRoutineExercise(index: i, title: x.title, restSeconds: x.rest, exerciseTemplateId: Self.id(x.title), supersetId: x.superset,
                                                sets: (0..<x.sets).map { n in
                                                    HevyRoutineSet(index: n, weightKg: x.weight > 0 ? x.weight - x.step : nil,
                                                                   reps: x.seconds ? nil : x.reps,
                                                                   repRange: x.range.map { .init(start: $0.0, end: $0.1) },
                                                                   durationSeconds: x.seconds ? Double(x.reps) : nil)
                                                })
                        })
        }

        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        let today = cal.startOfDay(for: now)
        let rotation = ["lower-b", "upper-b", "lower-a", "upper-a"]
        var workouts: [HevyWorkout] = []
        for k in 0..<32 {
            let spec = r.first { $0.id == rotation[k % 4] }!
            let n = k / 4
            let start = today.addingTimeInterval(-Double(1 + 2 * k) * 86400 + 7.5 * 3600)
            workouts.append(HevyWorkout(
                id: "sample-\(k)", title: spec.title, routineId: spec.id, startTime: HevyDate.string(start),
                endTime: HevyDate.string(start.addingTimeInterval(55 * 60)), updatedAt: HevyDate.string(start.addingTimeInterval(56 * 60)),
                createdAt: HevyDate.string(start.addingTimeInterval(56 * 60)),
                exercises: spec.exercises.enumerated().map { i, x in Self.logged(x, index: i, sessionsAgo: n) }))
        }
        // A hotel week with dumbbells, so swaps have history to draw on.
        for (k, days) in [50, 58].enumerated() {
            let start = today.addingTimeInterval(-Double(days) * 86400 + 18 * 3600)
            let hotel: [Spec.Exercise] = [
                .init("Bench Press (Dumbbell)", 3, 8, 30, 2, hit: true), .init("Bent Over Row (Dumbbell)", 3, 10, 28, 2, hit: false),
                .init("Arnold Press (Dumbbell)", 3, 10, 18, 2, hit: true), .init("Chest Press (Machine)", 3, 10, 70, 2.5, hit: false),
                .init("Goblet Squat", 3, 12, 24, 2, hit: true),
            ]
            workouts.append(HevyWorkout(
                id: "sample-hotel-\(k)", title: "Hotel gym", startTime: HevyDate.string(start), endTime: HevyDate.string(start.addingTimeInterval(40 * 60)),
                updatedAt: HevyDate.string(start.addingTimeInterval(41 * 60)), exercises: hotel.enumerated().map { i, x in Self.logged(x, index: i, sessionsAgo: 0) }))
        }
        self.workouts = workouts.sorted { $0.start > $1.start }
    }

    // MARK: The lifter

    struct Spec {
        struct Exercise {
            var title: String
            var sets: Int
            /// Reps, or seconds for a hold.
            var reps: Int
            /// The weight last time.
            var weight: Double
            var step: Double
            /// Whether last time every set hit the reps.
            var hit: Bool
            var rest: Int? = nil
            var superset: Int? = nil
            var range: (Int, Int)? = nil
            var seconds = false

            init(_ title: String, _ sets: Int, _ reps: Int, _ weight: Double, _ step: Double, hit: Bool, rest: Int? = nil,
                 superset: Int? = nil, range: (Int, Int)? = nil, seconds: Bool = false) {
                self.title = title
                self.sets = sets
                self.reps = reps
                self.weight = weight
                self.step = step
                self.hit = hit
                self.rest = rest
                self.superset = superset
                self.range = range
                self.seconds = seconds
            }
        }

        var id: String
        var title: String
        var folder: Int
        var exercises: [Exercise]
    }

    static let routineSpecs: [Spec] = [
        Spec(id: "upper-a", title: "Upper A", folder: 101, exercises: [
            .init("Bench Press (Barbell)", 3, 8, 77.5, 2.5, hit: true, rest: 150),
            .init("Bent Over Row (Barbell)", 3, 8, 70, 2.5, hit: false, rest: 120),
            .init("Seated Overhead Press (Dumbbell)", 3, 10, 22, 2, hit: true, rest: 90),
            .init("Lat Pulldown (Cable)", 3, 10, 60, 2.5, hit: false, rest: 90),
            .init("Triceps Pushdown", 2, 12, 25, 2.5, hit: true, rest: 60),
        ]),
        Spec(id: "lower-a", title: "Lower A", folder: 101, exercises: [
            .init("Front Squat", 3, 6, 70, 2.5, hit: true, rest: 180),
            .init("Romanian Deadlift (Barbell)", 3, 8, 80, 2.5, hit: false, rest: 120),
            .init("Leg Press (Machine)", 3, 10, 180, 2.5, hit: true, rest: 120),
            .init("Seated Leg Curl (Machine)", 3, 12, 45, 2.5, hit: false, rest: 90),
            .init("Standing Calf Raise (Dumbbell)", 3, 15, 20, 2, hit: true, rest: 60),
        ]),
        Spec(id: "upper-b", title: "Upper B", folder: 101, exercises: [
            .init("Incline Bench Press (Barbell)", 3, 8, 60, 2.5, hit: false, rest: 150),
            .init("Pull Up", 3, 6, 0, 0, hit: true, rest: 120),
            .init("Overhead Press (Barbell)", 3, 6, 40, 2.5, hit: true, rest: 150),
            .init("Seated Cable Row - V Grip (Cable)", 3, 10, 60, 2.5, hit: true, rest: 90),
            .init("Hammer Curl (Dumbbell)", 3, 12, 14, 2, hit: false, superset: 1),
            .init("Lateral Raise (Dumbbell)", 3, 15, 10, 2, hit: false, rest: 75, superset: 1, range: (12, 15)),
        ]),
        Spec(id: "lower-b", title: "Lower B", folder: 101, exercises: [
            // Like routines saved from Hevy's library: a cardio block first, which becomes the warm-up.
            .init("Cycling", 1, 300, 0, 0, hit: true, rest: 0, seconds: true),
            .init("Squat (Barbell)", 3, 5, 97.5, 2.5, hit: true, rest: 180),
            .init("Deadlift (Barbell)", 3, 5, 120, 2.5, hit: false, rest: 180),
            .init("Plank", 3, 45, 0, 0, hit: true, rest: 45, seconds: true),
        ]),
        Spec(id: "travel-upper", title: "Travel · Upper", folder: 102, exercises: [
            .init("Bench Press (Dumbbell)", 3, 10, 30, 2, hit: true), .init("Bent Over Row (Dumbbell)", 3, 10, 28, 2, hit: true),
            .init("Arnold Press (Dumbbell)", 3, 10, 18, 2, hit: true), .init("Hammer Curl (Dumbbell)", 3, 12, 14, 2, hit: true),
        ]),
        Spec(id: "travel-legs", title: "Travel · Legs", folder: 102, exercises: [
            .init("Goblet Squat", 3, 12, 24, 2, hit: true), .init("Romanian Deadlift (Dumbbell)", 3, 10, 30, 2, hit: true),
            .init("Split Squat (Dumbbell)", 3, 10, 16, 2, hit: true), .init("Standing Calf Raise (Dumbbell)", 3, 15, 20, 2, hit: true),
        ]),
    ]

    /// The exercise as logged `sessionsAgo` sessions back: misses and hits alternate, and the
    /// weight steps down every other session going back.
    static func logged(_ x: Spec.Exercise, index: Int, sessionsAgo n: Int) -> HevyExercise {
        let hit = x.hit ? n % 2 == 0 : n % 2 == 1
        let stepsBack = x.hit ? n / 2 : (n + 1) / 2
        let weight = x.weight > 0 ? x.weight - x.step * Double(stepsBack) : 0
        let top = x.range?.1 ?? x.reps
        let reps: [Int] = (0..<x.sets).map { s in hit ? top : max(1, top - (x.weight > 0 ? (s == x.sets - 1 ? 1 : 0) : s)) }
        var sets = reps.enumerated().map { s, r in
            HevySet(index: s, weightKg: x.weight > 0 ? weight : nil, reps: x.seconds ? nil : r, durationSeconds: x.seconds ? Double(r) : nil)
        }
        if x.weight >= 40, x.step == 2.5, index < 2 {
            sets.insert(HevySet(index: 0, type: "warmup", weightKg: 20, reps: 10), at: 0)
            for i in sets.indices { sets[i].index = i }
        }
        return HevyExercise(index: index, title: x.title, exerciseTemplateId: id(x.title), supersetId: x.superset, sets: sets)
    }

    // MARK: Exercises

    static func template(_ row: Catalog.Row) -> HevyTemplate {
        let t = row.title.lowercased()
        let type: String
        if row.group == "Cardio" { type = "distance_duration" }
        else if t.contains("plank") { type = "duration" }
        else if t.contains("assisted") { type = "bodyweight_assisted_reps" }
        else if row.weight == 0 { type = "bodyweight_reps" }
        else { type = "weight_reps" }
        let barbell = ["front squat", "sumo deadlift", "trap bar deadlift", "rack pull", "t bar row", "push press", "ez bar biceps curl", "close grip bench press"]
        let dumbbell = ["goblet squat", "concentration curl", "bulgarian split squat", "dumbbell row"]
        let equipment: String
        if row.weight == 0 && type != "bodyweight_assisted_reps" { equipment = "none" }
        else if t.contains("(barbell)") || barbell.contains(t) { equipment = "barbell" }
        else if t.contains("(dumbbell)") || dumbbell.contains(t) { equipment = "dumbbell" }
        else if t.contains("kettlebell") { equipment = "kettlebell" }
        else if t.contains("(plate)") { equipment = "plate" }
        else { equipment = "machine" }
        return HevyTemplate(id: id(row.title), title: row.title, type: type, primaryMuscleGroup: muscle(row), equipment: equipment, isCustom: false)
    }

    static func muscle(_ row: Catalog.Row) -> String {
        switch row.group {
        case "Chest": return "chest"
        case "Shoulders": return "shoulders"
        case "Core": return "abdominals"
        case "Cardio": return "cardio"
        case "Back":
            switch row.rig {
            case "pulldown", "pullup", "chinup", "negpull": return "lats"
            case "deadlift", "rdl", "superman": return "lower_back"
            case "shrug", "dbshrug": return "traps"
            default: return "upper_back"
            }
        case "Arms":
            if row.rig == "wristcurl" { return "forearms" }
            return ["curl", "hammer", "bcurl", "ccurl", "ezcurl", "preacher"].contains(row.rig ?? "") ? "biceps" : "triceps"
        default:
            switch row.rig {
            case "legcurl", "lylegcurl", "nordic", "rdl": return "hamstrings"
            case "calf", "bwcalf", "seatcalf": return "calves"
            case "hipthrust", "bridge", "slbridge", "kbswing": return "glutes"
            case "abduct": return "abductors"
            case "adduct": return "adductors"
            default: return "quadriceps"
            }
        }
    }

    /// A stable 8-character id like Hevy's, from the title.
    public static func id(_ title: String) -> String {
        var hash: UInt32 = 2166136261
        for byte in title.utf8 {
            hash ^= UInt32(byte)
            hash = hash &* 16777619
        }
        return String(format: "%08X", hash)
    }
}
