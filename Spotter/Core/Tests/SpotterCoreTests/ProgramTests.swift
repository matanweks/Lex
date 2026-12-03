import XCTest
@testable import SpotterCore

final class ProgramTests: XCTestCase {
    static func templates() -> [HevyTemplate] { Fixed.data.templates }

    func testEveryExerciseExistsAndBodiesMatchTheSpec() throws {
        let p = Program.pushPullLegs
        XCTAssertEqual(p.missing(in: Self.templates()), [])
        XCTAssertEqual(p.missing(in: Fixed.data.templates.filter { !$0.title.hasPrefix("Bulgarian") }), ["Bulgarian Split Squat (Dumbbell)"])
        let bodies = p.routines(templates: Self.templates(), folderId: 7)
        XCTAssertEqual(bodies.map(\.routine.title), ["Push", "Pull", "Legs"])
        XCTAssertEqual(bodies.map { $0.routine.exercises.count }, [5, 5, 6])
        let json = String(decoding: try HevyClient.encoder.encode(bodies[0]), as: UTF8.self)
        XCTAssertTrue(json.contains(#""folder_id":7"#), json)
        XCTAssertTrue(json.contains(#""rep_range":{"end":8,"start":6}"#), json)
        XCTAssertTrue(json.contains(#""rest_seconds":150"#), json)
        XCTAssertTrue(json.contains(#""superset_id":0"#), json)
        XCTAssertFalse(json.contains("weight_kg"), "no weights: the planner uses history")
    }

    func testCreatesFolderAndRoutinesThenPlansInsideTheFolder() async throws {
        let stub = HevyStub(now: Fixed.now)
        StubProtocol.stub = stub
        let client = HevyClient(apiKey: "test", session: StubProtocol.session())
        // The stub's account gets the two exercises the program needs.
        let templates = Self.templates()
        let folder = try await client.createFolder("Push Pull Legs")
        XCTAssertEqual(folder.title, "Push Pull Legs")
        XCTAssertEqual(folder.index, 0)
        var created: [HevyRoutine] = []
        for body in Program.pushPullLegs.routines(templates: templates, folderId: folder.id) {
            created.append(try await client.createRoutine(body))
        }
        XCTAssertEqual(created.map(\.title), ["Push", "Pull", "Legs"])
        XCTAssertEqual(created.map(\.folderId), [folder.id, folder.id, folder.id])
        XCTAssertEqual(created[0].exercises.first?.sets.first?.repRange, .init(start: 6, end: 8))
        XCTAssertEqual(created.map { $0.exercises.count }, [5, 5, 6])

        let routines = try await client.routines()
        let folders = try await client.folders()
        XCTAssertEqual(folders.first?.title, "Push Pull Legs")
        // A workout from the new folder keeps the rotation inside it.
        var history = Fixed.data.workouts
        let pushId = created[0].id
        history.insert(HevyWorkout(id: "w-push", title: "Push", routineId: pushId, startTime: HevyDate.string(Fixed.now), endTime: HevyDate.string(Fixed.now), exercises: []), at: 0)
        let next = Planner.nextRoutine(routines, folders: folders, history: ExerciseHistory(workouts: history))
        XCTAssertEqual(next?.title, "Pull")
    }
}
