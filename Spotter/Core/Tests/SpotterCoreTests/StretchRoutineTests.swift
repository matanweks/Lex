import XCTest
@testable import SpotterCore

final class StretchRoutineTests: XCTestCase {
    func seconds(_ picks: [StretchPick]) -> Int { picks.reduce(0) { $0 + $1.total } }

    func assertRoutine(_ picks: [StretchPick], _ name: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(picks.last?.rig, "childpose", "\(name) ends with child's pose", file: file, line: line)
        XCTAssertTrue((240...360).contains(seconds(picks)), "\(name): about five minutes, got \(seconds(picks)) s \(picks.map(\.rig))", file: file, line: line)
        XCTAssertEqual(Set(picks.map(\.rig)).count, picks.count, "\(name): no stretch twice", file: file, line: line)
        let order = Catalog.shared.stretches
        XCTAssertEqual(picks.map(\.rig), picks.map(\.rig).sorted { order.firstIndex(of: $0)! < order.firstIndex(of: $1)! },
                       "\(name): standing first, floor last", file: file, line: line)
    }

    func testAfterAWorkoutStretchesWhatItTrained() {
        let upper = StretchRoutine.pick(after: Fixed.plan("upper-a").exercises.map(\.info))
        XCTAssertTrue(upper.contains { $0.rig == "chestdoor" }, "bench press day: \(upper.map(\.rig))")
        XCTAssertTrue(upper.contains { ["latstretch", "crossbody", "tricepstretch"].contains($0.rig) }, "\(upper.map(\.rig))")

        let lower = StretchRoutine.pick(after: Fixed.plan("lower-b").exercises.map(\.info))
        XCTAssertTrue(lower.contains { ["hipflexor", "quadstretch"].contains($0.rig) }, "squat day: \(lower.map(\.rig))")
        XCTAssertFalse(lower.contains { $0.rig == "chestdoor" }, "no chest stretch after legs")

        assertRoutine(upper, "upper-a")
        assertRoutine(lower, "lower-b")
    }

    func testByPartOfTheBody() {
        let upper = StretchRoutine.pick(.upper), lower = StretchRoutine.pick(.lower), full = StretchRoutine.pick(.fullBody)
        let legs: Set = ["quadstretch", "calfstretch", "hipflexor", "hamstretch", "figure4", "butterfly", "downdog"]
        XCTAssertFalse(upper.contains { legs.contains($0.rig) }, "upper body: \(upper.map(\.rig))")
        XCTAssertTrue(lower.dropLast().allSatisfy { legs.contains($0.rig) }, "lower body: \(lower.map(\.rig))")
        XCTAssertTrue(full.contains { legs.contains($0.rig) } && full.contains { !legs.contains($0.rig) && $0.rig != "childpose" },
                      "full body has both: \(full.map(\.rig))")
        for (picks, name) in [(upper, "upper"), (lower, "lower"), (full, "full")] { assertRoutine(picks, name) }
    }

    func testNothingTrainedStillGivesARoutine() {
        assertRoutine(StretchRoutine.pick(after: []), "empty")
    }

    func testAShortWorkoutStillGetsFiveMinutes() {
        let bench = Fixed.plan("upper-a").exercises.map(\.info).filter { $0.title == "Bench Press (Barbell)" }
        XCTAssertEqual(bench.count, 1)
        let picks = StretchRoutine.pick(after: bench)
        XCTAssertTrue(picks.contains { $0.rig == "chestdoor" } && picks.contains { $0.rig == "tricepstretch" }, "\(picks.map(\.rig))")
        assertRoutine(picks, "bench only")
    }
}
