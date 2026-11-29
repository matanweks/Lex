import XCTest
@testable import SpotterCore

final class SessionTests: XCTestCase {
    let t0 = Fixed.now

    func testStepsAndWarmups() {
        let s = Fixed.session("upper-a")
        let steps = s.steps
        let bench = steps.filter { $0.exercise == 0 }
        XCTAssertEqual(bench.filter { $0.kind == .warmup }.map(\.weight), [20, 40, 60])
        XCTAssertEqual(bench.filter { $0.kind == .warmup }.map(\.reps), [10, 5, 3])
        XCTAssertEqual(steps.filter { $0.exercise == 1 && $0.kind == .warmup }.map(\.weight), [42.5], "60% of 70, on a real plate")
        XCTAssertTrue(steps.filter { $0.exercise >= 2 }.allSatisfy { $0.kind == .work }, "only barbell lifts warm up after the first")
        XCTAssertEqual(steps.filter { $0.kind == .work }.count, 14)
        XCTAssertEqual(steps.count, 18)
    }

    func testFlow() {
        var s = Fixed.session("upper-a")
        guard case .warmup = s.phase else { return XCTFail("starts on the bike") }
        XCTAssertTrue(s.tick(now: t0.addingTimeInterval(301)), "the bike ends after 5 minutes")
        XCTAssertEqual(s.phase, .set)
        XCTAssertEqual(s.label, "Warm-up set 1 of 3")
        XCTAssertEqual(s.weight, 20)

        s.logCurrent(at: t0.addingTimeInterval(400))
        XCTAssertEqual(s.phase, .rest(until: t0.addingTimeInterval(445), total: 45))
        XCTAssertEqual(s.weight, 40, "the next set is loaded during the rest")
        s.addRest(30)
        XCTAssertEqual(s.phase, .rest(until: t0.addingTimeInterval(475), total: 75))
        XCTAssertFalse(s.tick(now: t0.addingTimeInterval(460)))
        XCTAssertTrue(s.tick(now: t0.addingTimeInterval(476)))
        s.logCurrent(at: t0.addingTimeInterval(500))
        s.endRest()
        s.logCurrent(at: t0.addingTimeInterval(600))
        s.endRest()

        XCTAssertEqual(s.label, "Set 1 of 14")
        XCTAssertEqual(s.weight, 80)
        XCTAssertEqual(s.reps, 8)
        s.changeWeight(by: 1)
        XCTAssertEqual(s.weight, 82.5)
        s.logCurrent(at: t0.addingTimeInterval(700))
        XCTAssertEqual(s.phase, .rest(until: t0.addingTimeInterval(850), total: 150))
        XCTAssertEqual(s.weight, 82.5, "an edited weight carries to the next set")
        XCTAssertEqual(s.label, "Set 2 of 14")

        // Log everything else as it comes.
        var t = t0.addingTimeInterval(900)
        while s.current != nil {
            s.endRest()
            s.logCurrent(at: t)
            t += 60
        }
        XCTAssertEqual(s.phase, .finished, "the last set ends the workout: no cool-down")
        XCTAssertEqual(s.finishedAt, t - 60)
        s.finish(at: t0.addingTimeInterval(3600))

        let summary = s.summary(now: t0.addingTimeInterval(3600))
        XCTAssertEqual(summary.sets, 14)
        XCTAssertEqual(summary.minutes, 60)
        XCTAssertEqual(summary.records.map(\.title), ["Bench Press (Barbell)", "Seated Overhead Press (Dumbbell)", "Triceps Pushdown"])
        XCTAssertEqual(summary.next.first?.text, "85 kg ↑")
        XCTAssertEqual(summary.next[1].text, "72.5 kg ↑", "8, 8, 8 at 70 this time")
        // Dumbbells count twice: 24 kg × 10 × 3 × 2.
        let parts: [Double] = [82.5 * 8 * 3, 70 * 8 * 3, 24 * 10 * 3 * 2, 60 * 10 * 3, 27.5 * 12 * 2]
        let expected = parts.reduce(0, +)
        XCTAssertEqual(summary.volume, expected, accuracy: 0.001)

        let hevy = s.hevyWorkout(isPrivate: true).workout
        XCTAssertTrue(hevy.isPrivate)
        XCTAssertEqual(hevy.title, "Upper A")
        XCTAssertEqual(hevy.exercises.count, 5)
        XCTAssertEqual(hevy.exercises[0].exerciseTemplateId, SampleData.id("Bench Press (Barbell)"))
        XCTAssertEqual(hevy.exercises[0].sets.map(\.type), ["warmup", "warmup", "warmup", "normal", "normal", "normal"])
        XCTAssertEqual(hevy.exercises[0].sets.map(\.weightKg), [20, 40, 60, 82.5, 82.5, 82.5])
        XCTAssertEqual(hevy.startTime, "2026-11-29T10:00:00Z")
        XCTAssertEqual(hevy.endTime, "2026-11-29T11:00:00Z")

        let local = s.asHevyWorkout(id: "local-1")
        let again = ExerciseHistory(workouts: [local] + Fixed.data.workouts)
        XCTAssertEqual(again.last(SampleData.id("Bench Press (Barbell)"))?.topWeight, 82.5, "today counts as last time before Hevy has it")
    }

    func testSupersetsAlternateWithoutRest() {
        let s = Fixed.session("upper-b")
        let tail = s.steps.filter { $0.exercise >= 4 }
        XCTAssertEqual(tail.map(\.exercise), [4, 5, 4, 5, 4, 5])
        XCTAssertEqual(tail.map(\.rest), [0, 75, 0, 75, 0, 0], "rest after each pair; none after the last set")
    }

    func testSwapMidExercise() {
        var s = Fixed.session("upper-a")
        s.startSets()
        while s.currentExercise?.title != "Bent Over Row (Barbell)" || s.current?.kind != .work {
            s.logCurrent(at: t0)
            s.endRest()
        }
        s.logCurrent(at: t0)
        s.endRest()
        let options = Alternatives.options(for: s.plan.exercises[1], infos: Fixed.infos, history: Fixed.history)
        s.swap(exercise: 1, to: options[0].exercise)
        XCTAssertEqual(s.currentExercise?.title, "Seated Cable Row - V Grip (Cable)")
        XCTAssertEqual(s.current?.number, 2, "the set already done stays done")
        XCTAssertEqual(s.weight, 60)
        XCTAssertEqual(s.plan.exercises[1].replaces, "Bent Over Row (Barbell)")
        s.logCurrent(at: t0)
        let hevy = s.hevyWorkout(isPrivate: true).workout
        XCTAssertEqual(hevy.exercises.map(\.exerciseTemplateId),
                       [SampleData.id("Bench Press (Barbell)"), SampleData.id("Bent Over Row (Barbell)"), SampleData.id("Seated Cable Row - V Grip (Cable)")])
    }

    func testUndoAndEnd() {
        var s = Fixed.session("upper-a")
        s.startSets()
        s.end(at: t0)
        XCTAssertEqual(s.phase, .finished, "nothing done: nothing to keep")

        var r = Fixed.session("upper-a")
        r.startSets()
        r.changeWeight(by: -1)
        XCTAssertEqual(r.weight, 20, "never below the empty bar")
        r.logCurrent(at: t0)
        r.undoLast()
        XCTAssertEqual(r.logs.count, 0)
        XCTAssertEqual(r.phase, .set)
        XCTAssertEqual(r.label, "Warm-up set 1 of 3")
    }

    func testSessionSurvivesBeingSaved() throws {
        var s = Fixed.session("upper-b")
        s.startSets()
        s.changeWeight(by: 2)
        s.logCurrent(at: t0.addingTimeInterval(100))
        let data = try JSONEncoder().encode(s)
        let back = try JSONDecoder().decode(WorkoutSession.self, from: data)
        XCTAssertEqual(back, s)
        XCTAssertEqual(back.current, s.current)
    }

    func testNoWeightsSessionHasNoWarmups() {
        let s = Fixed.session("upper-a", DayOptions(equipment: .none))
        XCTAssertTrue(s.steps.allSatisfy { $0.kind == .work })
        let hevy = s.hevyWorkout(isPrivate: true)
        XCTAssertEqual(hevy.workout.title, "Upper A · no weights")
    }
}
