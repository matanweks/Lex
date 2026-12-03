import Foundation

/// The muscles an exercise works: primary (lit red on the demo body) and secondary (amber). Names
/// are the catalog's ("Front shoulders", "Upper back"); the demo body also reads Hevy's keys.
public struct Muscles: Codable, Hashable, Sendable {
    public var primary: [String]
    public var secondary: [String]

    public init(primary: [String] = [], secondary: [String] = []) {
        self.primary = primary
        self.secondary = secondary
    }

    public var isEmpty: Bool { primary.isEmpty && secondary.isEmpty }

    /// A Hevy muscle group as a name ("upper_back" → "Upper back"); nil for cardio, full_body, other.
    public static func name(hevy key: String) -> String? {
        switch key {
        case "chest": "Chest"
        case "shoulders": "Shoulders"
        case "biceps": "Biceps"
        case "triceps": "Triceps"
        case "forearms": "Forearms"
        case "lats": "Lats"
        case "upper_back": "Upper back"
        case "traps": "Traps"
        case "lower_back": "Lower back"
        case "abdominals": "Abs"
        case "glutes": "Glutes"
        case "quadriceps": "Quads"
        case "hamstrings": "Hamstrings"
        case "calves": "Calves"
        case "abductors": "Abductors"
        case "adductors": "Adductors"
        case "neck": "Neck"
        default: nil
        }
    }

    /// The parts of the body a muscle name covers, as the demo body's regions: "Shoulders" is the
    /// front, side and rear of the shoulder; "Upper back" is just that.
    public static func regions(_ name: String) -> Set<String> {
        let k = name.lowercased().trimmingCharacters(in: .whitespaces).replacingOccurrences(of: " ", with: "_")
        switch k {
        case "chest": return ["chest", "upper_chest"]
        case "shoulders": return ["front_delts", "side_delts", "rear_delts"]
        case "front_shoulders": return ["front_delts"]
        case "side_shoulders": return ["side_delts"]
        case "rear_shoulders": return ["rear_delts"]
        case "abdominals", "abs", "core": return ["abs", "obliques"]
        case "quadriceps": return ["quads"]
        case "abductors": return ["side_glutes"]
        default: return [k]
        }
    }

    /// The demo's own muscles when it shows this exact exercise (the catalog names them more finely
    /// than Hevy); otherwise Hevy's groups for the exercise; otherwise the close demo's.
    public static func of(_ info: ExerciseInfo, catalog: Catalog = .shared) -> Muscles {
        let demo = info.rig.flatMap { catalog.rigs[$0]?.muscles } ?? []
        if info.match == .exact, let first = demo.first { return Muscles(primary: [first], secondary: Array(demo.dropFirst())) }
        if let key = info.primaryMuscle, let p = name(hevy: key) {
            var secondary: [String] = []
            for s in (info.secondaryMuscles ?? []).compactMap(name(hevy:)) where s != p && !secondary.contains(s) { secondary.append(s) }
            return Muscles(primary: [p], secondary: secondary)
        }
        if let first = demo.first { return Muscles(primary: [first], secondary: Array(demo.dropFirst())) }
        return Muscles()
    }
}
