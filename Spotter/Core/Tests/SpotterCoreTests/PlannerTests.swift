import XCTest
@testable import SpotterCore

enum Fixed {
    static let now = HevyDate.parse("2026-11-29T10:00:00Z")!
    static let data = SampleData(now: now)
    static let history = ExerciseHistory(workouts: data.workouts)
    static let infos = Dictionary(uniqueKeysWithValues: data.templates.map { ($0.id, Classifier.info($0)) })

    static func routine(_ id: String) -> HevyRoutine { data.routines.first { $0.id == id }! }

    static func plan(_ id: String, _ options: DayOptions = DayOptions()) -> Plan {
        Planner.plan(routine: routine(id), infos: infos, history: history, options: options)
    }

    static func session(_ id: String, _ options: DayOptions = DayOptions()) -> WorkoutSession {
        WorkoutSession(plan: plan(id, options), at: now)
    }
}

final class CatalogTests: XCTestCase {
    func testCatalogLoads() {
        let c = Catalog.shared
        XCTAssertEqual(c.rigs.count, 97)
        XCTAssertEqual(c.library.count, 136)
        for row in c.library { if let rig = row.rig { XCTAssertNotNil(c.rigs[rig], row.title) } }
        for (key, rig) in c.rigs {
            XCTAssertEqual(rig.cues.count, 3, key)
            XCTAssertFalse(rig.setup?.isEmpty ?? true, key)
            XCTAssertEqual(rig.rep?.count, 2, key)
            XCTAssertFalse(rig.breathing?.isEmpty ?? true, key)
            XCTAssertGreaterThanOrEqual(rig.mistakes?.count ?? 0, 2, key)
            for other in (rig.easier ?? []) + (rig.harder ?? []) {
                XCTAssertNotNil(c.rigs[other], "\(key) links to \(other)")
                XCTAssertNotEqual(other, key)
            }
        }
        XCTAssertEqual(c.hevyTitle(rig: "pushup"), "Push Up")
        XCTAssertEqual(c.hevyTitle(rig: "pike"), "Pike Pushup")
        XCTAssertEqual(c.stretches.count, 14)
        XCTAssertEqual(c.stretches.last, "childpose")
        for key in c.stretches {
            XCTAssertNotNil(c.rigs[key]?.hold, key)
            XCTAssertNotNil(c.rigs[key]?.sides, key)
        }
    }

    func testClassifier() {
        let info = Fixed.infos
        func by(_ title: String) -> ExerciseInfo { info.values.first { $0.title == title }! }
        XCTAssertEqual(by("Bench Press (Barbell)").rig, "bench")
        XCTAssertEqual(by("Bench Press (Barbell)").match, .exact)
        XCTAssertEqual(by("Bench Press (Barbell)").kind, .barbell)
        XCTAssertEqual(by("Butterfly (Pec Deck)").match, .close)
        XCTAssertEqual(by("Seated Overhead Press (Dumbbell)").kind, .dumbbell)
        XCTAssertEqual(by("Pull Up (Assisted)").kind, .assisted)
        XCTAssertEqual(by("Plank").kind, .duration)
        XCTAssertEqual(by("Running").kind, .cardio)
        XCTAssertEqual(by("Running").match, .none)
        XCTAssertEqual(by("Cycling").rig, "bike")
        XCTAssertEqual(by("Cable Y Raise").rig, "lateral")
        XCTAssertEqual(by("Cable Y Raise").match, .close)
        XCTAssertEqual(by("Sled Push").match, .none)
        XCTAssertEqual(by("Landmine Press").match, .none)
        XCTAssertTrue(by("Squat (Barbell)").isHeavyLower)
    }

    func testKindRounding() {
        XCTAssertEqual(Kind.barbell.round(42), 42.5)
        XCTAssertEqual(Kind.barbell.round(10), 20, "never below the empty bar")
        XCTAssertEqual(Kind.dumbbell.round(23), 24)
        XCTAssertEqual(Plates.perSide(80), [25, 5])
        XCTAssertEqual(Plates.perSide(102.5), [25, 15, 1.25])
        XCTAssertEqual(Plates.perSide(20), [])
    }
}

final class PlannerTests: XCTestCase {
    func testNextRoutineIsTheOneDoneLongestAgo() {
        let next = Planner.nextRoutine(Fixed.data.routines, folders: Fixed.data.folders, history: Fixed.history)
        XCTAssertEqual(next?.id, "upper-a")
    }

    func testDoubleProgression() {
        let plan = Fixed.plan("upper-a")
        let e = plan.exercises
        XCTAssertEqual(e.map(\.title), ["Bench Press (Barbell)", "Bent Over Row (Barbell)", "Seated Overhead Press (Dumbbell)", "Lat Pulldown (Cable)", "Triceps Pushdown"])
        XCTAssertEqual(e.map(\.weight), [80, 70, 24, 60, 27.5])
        XCTAssertEqual(e[0].reps, 8)
        XCTAssertEqual(e[0].sets, 3)
        XCTAssertEqual(e[0].rest, 150)
        XCTAssertEqual(e[0].reason, "You got 8, 8, 8 at 77.5 kg last time, so it goes up 2.5 kg.")
        XCTAssertEqual(e[1].reason, "Last time 8, 8, 7. Same weight until all three sets hit 8.")
        XCTAssertEqual(e[0].best, 77.5)
        XCTAssertEqual(plan.note, "")
        XCTAssertEqual(plan.minutes, 52)
    }

    func testLowerBodyRoutine() {
        let plan = Fixed.plan("lower-b")
        XCTAssertEqual(plan.exercises.map(\.weight), [100, 120, 0])
        XCTAssertEqual(plan.exercises[1].reason, "Last time 5, 5, 4. Same weight until all three sets hit 5.")
        XCTAssertEqual(plan.exercises[2].kind, .duration)
        XCTAssertEqual(plan.exercises[2].reps, 50, "held 45 s on every set, so 5 s longer")
        XCTAssertTrue(plan.isLowerBody)
        XCTAssertEqual(plan.warmup?.title, "Cycling", "the opening cycling block is the warm-up")
        XCTAssertEqual(plan.warmup?.seconds, 300)
    }

    func testRepRangeAndBodyweight() {
        let plan = Fixed.plan("upper-b")
        let pull = plan.exercises.first { $0.title == "Pull Up" }!
        XCTAssertEqual(pull.reps, 7, "6, 6, 6 last time, so aim for 7")
        let lateral = plan.exercises.first { $0.title == "Lateral Raise (Dumbbell)" }!
        XCTAssertEqual(lateral.range, [12, 15])
        XCTAssertEqual(lateral.weight, 10)
        XCTAssertEqual(lateral.reps, 15)
        XCTAssertEqual(lateral.supersetId, 1)
    }

    func testSoreMeansOneSetLessAndNoIncrease() {
        let plan = Fixed.plan("upper-a", DayOptions(feel: .sore))
        XCTAssertEqual(plan.exercises[0].sets, 2)
        XCTAssertEqual(plan.exercises[0].weight, 77.5)
        XCTAssertEqual(plan.exercises[4].sets, 2, "two sets stay two")
        XCTAssertEqual(plan.exercises[0].reason, "You said you’re sore, so no weight increase and one set less.")
        XCTAssertTrue(plan.note.contains("sore"))
    }

    func testTimeBudget() {
        let p45 = Fixed.plan("upper-a", DayOptions(minutes: 45))
        XCTAssertEqual(p45.exercises.count, 3)
        XCTAssertEqual(p45.note, "45 minutes: Lat Pulldown (Cable) and Triceps Pushdown move to next time.")
        let p30 = Fixed.plan("upper-a", DayOptions(minutes: 30))
        XCTAssertEqual(p30.exercises.map(\.sets), [2, 2, 2])
        XCTAssertLessThanOrEqual(p30.minutes, 30)
    }

    func testNoWeights() {
        let plan = Fixed.plan("upper-a", DayOptions(equipment: .none))
        XCTAssertEqual(plan.exercises.map(\.title), ["Push Up", "Inverted Row", "Pike Pushup", "Pull Up", "Diamond Push Up"])
        XCTAssertTrue(plan.exercises.allSatisfy { $0.kind == .bodyweight && $0.weight == 0 })
        XCTAssertEqual(plan.exercises[0].replaces, "Bench Press (Barbell)")
        XCTAssertFalse(plan.exercises[0].info.templateId.isEmpty, "Push Up is a Hevy exercise")
        XCTAssertEqual(plan.exercises[3].reps, 7, "Pull Up uses its own history")
        XCTAssertEqual(plan.title, "Upper A · no weights")
    }

    func testAlternativesComeFromHistory() {
        let plan = Fixed.plan("upper-a")
        let options = Alternatives.options(for: plan.exercises[1], infos: Fixed.infos, history: Fixed.history)
        XCTAssertEqual(options.map(\.exercise.title), ["Seated Cable Row - V Grip (Cable)", "Bent Over Row (Dumbbell)", "Inverted Row"])
        XCTAssertEqual(options[0].exercise.weight, 60)
        XCTAssertTrue(options[2].isBodyweight)
    }
}
