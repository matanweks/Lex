import XCTest
@testable import SpotterCore

final class MusclesTests: XCTestCase {
    func by(_ title: String) -> ExerciseInfo { Fixed.infos.values.first { $0.title == title }! }

    func testExactDemoUsesTheCatalogsFinerNames() {
        let m = by("Bench Press (Barbell)").muscles
        XCTAssertEqual(m.primary, ["Chest"])
        XCTAssertEqual(m.secondary, ["Front shoulders", "Triceps"])
        XCTAssertEqual(by("Bent Over Row (Barbell)").muscles.primary, ["Upper back"])
    }

    func testOtherwiseHevysGroups() {
        // A custom exercise shown with a close demo keeps its own muscles, not the demo's.
        XCTAssertEqual(by("Cable Y Raise").muscles, Muscles(primary: ["Shoulders"]))
        XCTAssertEqual(by("Sled Push").muscles.primary, ["Quads"], "no demo at all")
        XCTAssertTrue(by("Running").muscles.isEmpty, "cardio lights nothing")

        let t = HevyTemplate(id: "x", title: "Machine Thing", type: "weight_reps", primaryMuscleGroup: "upper_back",
                             secondaryMuscleGroups: ["biceps", "upper_back", "lats", "full_body", "biceps"], equipment: "machine", isCustom: true)
        XCTAssertEqual(Classifier.info(t).muscles, Muscles(primary: ["Upper back"], secondary: ["Biceps", "Lats"]))
    }

    func testCloseDemoWithoutHevyGroupsFallsBackToTheDemo() {
        let info = ExerciseInfo(templateId: "", title: "Something Like A Row", kind: .barbell, rig: "row", match: .close, group: "Back")
        XCTAssertEqual(info.muscles.primary, ["Upper back"])
    }

    func testEveryNameTheBodyKnows() {
        // demo.html maps these names to regions of the body; a new one needs a region there too.
        let known: Set = ["Abs", "Adductors", "Biceps", "Calves", "Chest", "Core", "Forearms", "Front shoulders", "Glutes", "Hamstrings",
                          "Hip flexors", "Lats", "Lower back", "Obliques", "Quads", "Rear shoulders", "Side glutes", "Side shoulders", "Traps",
                          "Triceps", "Upper back", "Upper chest", "Shoulders", "Abductors", "Neck"]
        for (key, rig) in Catalog.shared.rigs { for m in rig.muscles { XCTAssertTrue(known.contains(m), "\(key): \(m)") } }
    }

    func testOldCachesStillDecode() throws {
        let old = #"{"templateId":"a","title":"Bench Press (Barbell)","kind":"barbell","rig":"bench","match":"exact","group":"Chest","primaryMuscle":"chest","isCustom":false}"#
        let info = try JSONDecoder().decode(ExerciseInfo.self, from: Data(old.utf8))
        XCTAssertNil(info.secondaryMuscles)
        XCTAssertEqual(info.muscles.primary, ["Chest"])
    }
}
