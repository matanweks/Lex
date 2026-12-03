import XCTest
@testable import SpotterCore

/// Routines shaped like real Hevy accounts (routines saved from Hevy's library): an opening "Warm
/// Up" exercise or a cardio block, rep ranges with no weights, rest 0 for "no timer", holds with
/// no time, and the exercise types Hevy uses beyond its spec.
final class RealShapesTests: XCTestCase {
    let now = Fixed.now

    static let templates: [HevyTemplate] = [
        .init(id: "WU", title: "Warm Up", type: "duration", primaryMuscleGroup: "full_body", equipment: "none"),
        .init(id: "CYC", title: "Cycling", type: "distance_duration", primaryMuscleGroup: "cardio", equipment: "machine"),
        .init(id: "EZ", title: "EZ Bar Biceps Curl", type: "weight_reps", primaryMuscleGroup: "biceps", equipment: "barbell"),
        .init(id: "SK", title: "Skullcrusher (Barbell)", type: "weight_reps", primaryMuscleGroup: "triceps", equipment: "barbell"),
        .init(id: "FP", title: "Face Pull", type: "weight_reps", primaryMuscleGroup: "shoulders", equipment: "machine"),
        .init(id: "SP", title: "Side Plank", type: "duration", primaryMuscleGroup: "abdominals", equipment: "none"),
        .init(id: "NPU", title: "Negative Pull Up", type: "bodyweight_weighted", primaryMuscleGroup: "lats", equipment: "none"),
        .init(id: "APU", title: "Assisted Pull Up", type: "bodyweight_assisted", primaryMuscleGroup: "lats", equipment: "machine"),
        .init(id: "NOR", title: "Nordic Hamstrings Curls", type: "reps_only", primaryMuscleGroup: "hamstrings", equipment: "none"),
    ]
    static let infos = Dictionary(uniqueKeysWithValues: templates.map { ($0.id, Classifier.info($0)) })

    static func ranged(_ n: Int, _ lo: Int, _ hi: Int) -> [HevyRoutineSet] {
        (0..<n).map { HevyRoutineSet(index: $0, repRange: .init(start: lo, end: hi)) }
    }

    static let arms = HevyRoutine(id: "arms", title: "Arm Blaster", folderId: nil, exercises: [
        .init(index: 0, title: "Warm Up", restSeconds: 0, exerciseTemplateId: "WU", sets: [.init(index: 0, durationSeconds: 300)]),
        .init(index: 1, title: "EZ Bar Biceps Curl", restSeconds: 0, exerciseTemplateId: "EZ", supersetId: 0, sets: ranged(2, 8, 10)),
        .init(index: 2, title: "Skullcrusher (Barbell)", restSeconds: 120, exerciseTemplateId: "SK", supersetId: 0, sets: ranged(2, 8, 10)),
        .init(index: 3, title: "Face Pull", restSeconds: 0, exerciseTemplateId: "FP", sets: ranged(3, 20, 25)),
        .init(index: 4, title: "Side Plank", restSeconds: 60, exerciseTemplateId: "SP", sets: [.init(index: 0, durationSeconds: 0)]),
    ])

    func testKindsHevyUsesBeyondTheSpec() {
        let i = Self.infos
        XCTAssertEqual(i["NPU"]?.kind, .bodyweight, "bodyweight_weighted: reps, weight optional")
        XCTAssertEqual(i["APU"]?.kind, .assisted)
        XCTAssertEqual(i["CYC"]?.kind, .cardio)
        XCTAssertEqual(i["NOR"]?.rig, "nordic", "its own demo: a hamstring curl, not a biceps curl")
    }

    func testOpeningWarmUpBecomesTheWarmUp() {
        let plan = Planner.plan(routine: Self.arms, infos: Self.infos, history: ExerciseHistory(workouts: []), options: DayOptions())
        XCTAssertEqual(plan.warmup, Warmup(templateId: "WU", title: "Warm Up", seconds: 300, rig: "bike"))
        XCTAssertEqual(plan.exercises.map(\.title), ["EZ Bar Biceps Curl", "Skullcrusher (Barbell)", "Face Pull", "Side Plank"])
        XCTAssertEqual(plan.exercises[2].rest, 90, "rest 0 means Hevy's timer is off: the usual rest")
        XCTAssertEqual(plan.exercises[3].reps, 30, "a hold with no time gets 30 seconds")
        XCTAssertEqual(plan.exercises[0].weight, 0, "no weight anywhere yet")
        XCTAssertEqual(plan.exercises[0].reps, 10)
        XCTAssertEqual(plan.exercises[0].lowReps, 8)
    }

    func testCardioFirstIsTheWarmUpAtItsLength() {
        let routine = HevyRoutine(id: "core", title: "Core Strength Workout", folderId: nil, exercises: [
            .init(index: 0, title: "Cycling", restSeconds: 0, exerciseTemplateId: "CYC", sets: [.init(index: 0, durationSeconds: 1800)]),
            .init(index: 1, title: "Face Pull", restSeconds: 0, exerciseTemplateId: "FP", sets: Self.ranged(3, 12, 15)),
        ])
        let plan = Planner.plan(routine: routine, infos: Self.infos, history: ExerciseHistory(workouts: []), options: DayOptions())
        XCTAssertEqual(plan.start.title, "Cycling")
        XCTAssertEqual(plan.start.minutes, 30)
        XCTAssertEqual(plan.minutes, Planner.estimate(plan.exercises) + 25, "a 30-minute warm-up instead of 5")
        XCTAssertNil(Planner.plan(routine: Fixed.routine("upper-a"), infos: Fixed.infos, history: Fixed.history, options: DayOptions()).warmup,
                     "a routine that starts with a lift keeps Spotter's own bike ride")
    }

    func testSessionStartsAtTheLightestWeightAndSavesTheWarmUp() throws {
        let plan = Planner.plan(routine: Self.arms, infos: Self.infos, history: ExerciseHistory(workouts: []), options: DayOptions())
        var s = WorkoutSession(plan: plan, at: now)
        XCTAssertEqual(s.phase, .warmup(until: now.addingTimeInterval(300)))
        s.startSets(at: now.addingTimeInterval(200))
        XCTAssertEqual(s.warmupSeconds, 200)
        XCTAssertEqual(s.currentExercise?.title, "EZ Bar Biceps Curl")
        XCTAssertEqual(s.current?.kind, .work, "no warm-up sets without a working weight")
        XCTAssertEqual(s.weight, 20, "the empty bar, not 0 kg")
        s.setWeight(27.5)
        XCTAssertEqual(s.weight, 27.5)
        s.logCurrent(at: now.addingTimeInterval(300))
        XCTAssertEqual(s.currentExercise?.title, "Skullcrusher (Barbell)", "superset partner next")
        XCTAssertEqual(s.phase, .set, "no rest inside the superset")
        s.end(at: now.addingTimeInterval(400))
        s.finish(at: now.addingTimeInterval(500))
        let hevy = s.hevyWorkout(isPrivate: true).workout
        XCTAssertEqual(hevy.exercises.first?.exerciseTemplateId, "WU")
        XCTAssertEqual(hevy.exercises.first?.sets.first?.durationSeconds, 200)
        XCTAssertEqual(hevy.exercises[1].sets.map(\.weightKg), [27.5])
        XCTAssertEqual(s.hevyWorkout(isPrivate: true).workout.exercises[1].supersetId, 0)
    }

    func testOwnBikeRideIsntSentToHevy() {
        var s = Fixed.session("upper-a")
        s.startSets(at: Fixed.now.addingTimeInterval(120))
        s.logCurrent(at: Fixed.now.addingTimeInterval(200))
        s.finish(at: Fixed.now.addingTimeInterval(300))
        XCTAssertEqual(s.hevyWorkout(isPrivate: true).workout.exercises.first?.exerciseTemplateId, SampleData.id("Bench Press (Barbell)"))
    }
}
