import Foundation

/// A training program Spotter can add to the person's Hevy: a folder of routines, each built from
/// exercises their account already has. Today's rotation then stays inside that folder.
public struct Program: Hashable, Sendable {
    public struct Item: Hashable, Sendable {
        /// Hevy's built-in exercise title.
        public var title: String
        public var sets: Int
        public var low: Int
        public var high: Int
        /// Seconds after each set (0 for the first exercise of a superset).
        public var rest: Int
        public var superset: Int?

        public init(_ title: String, _ sets: Int, _ low: Int, _ high: Int, rest: Int, superset: Int? = nil) {
            self.title = title
            self.sets = sets
            self.low = low
            self.high = high
            self.rest = rest
            self.superset = superset
        }

        /// "3 × 6–8".
        public var line: String { "\(sets) × \(low)–\(high)" }
    }

    public struct Day: Hashable, Identifiable, Sendable {
        public var id: String { title }
        public var title: String
        /// What the day is for, in a sentence.
        public var focus: String
        public var items: [Item]
    }

    public var title: String
    public var summary: String
    public var days: [Day]

    /// Push · Pull · Legs: three days that cover everything, done in order as often as there's
    /// time (three days a week, or twice through in six). Big lifts first in the 6–8 range, then
    /// accessories in 8–15 with the small ones paired as supersets.
    public static let pushPullLegs = Program(
        title: "Push Pull Legs",
        summary: "Three days in a row that cover the whole body: pressing, pulling, then legs. Do them in order as often as you have time: three days a week, or twice through in six. Each starts with a big lift in the 6–8 range, then lighter work in 8–15, with the small exercises paired as supersets.",
        days: [
            Day(title: "Push", focus: "Chest, shoulders and triceps.", items: [
                Item("Bench Press (Barbell)", 3, 6, 8, rest: 150),
                Item("Seated Overhead Press (Dumbbell)", 3, 8, 10, rest: 120),
                Item("Incline Bench Press (Dumbbell)", 3, 8, 12, rest: 90),
                Item("Lateral Raise (Dumbbell)", 3, 12, 15, rest: 0, superset: 0),
                Item("Triceps Rope Pushdown", 3, 10, 12, rest: 90, superset: 0),
            ]),
            Day(title: "Pull", focus: "Back, rear shoulders and biceps.", items: [
                Item("Bent Over Row (Barbell)", 3, 6, 8, rest: 150),
                Item("Lat Pulldown (Cable)", 3, 8, 10, rest: 120),
                Item("Chest Supported Incline Row (Dumbbell)", 3, 10, 12, rest: 90),
                Item("Face Pull", 3, 12, 15, rest: 0, superset: 0),
                Item("Bicep Curl (Dumbbell)", 3, 10, 12, rest: 90, superset: 0),
            ]),
            Day(title: "Legs", focus: "Quads, hamstrings, glutes, calves and abs.", items: [
                Item("Squat (Barbell)", 3, 6, 8, rest: 180),
                Item("Romanian Deadlift (Barbell)", 3, 8, 10, rest: 150),
                Item("Bulgarian Split Squat (Dumbbell)", 3, 8, 10, rest: 90),
                Item("Lying Leg Curl (Machine)", 3, 10, 12, rest: 0, superset: 0),
                Item("Seated Calf Raise", 3, 12, 15, rest: 90, superset: 0),
                Item("Cable Crunch", 3, 12, 15, rest: 60),
            ]),
        ])

    /// The titles the account doesn't have (nothing can be added until it does).
    public func missing(in templates: [HevyTemplate]) -> [String] {
        let have = Set(templates.map { Self.key($0.title) })
        return days.flatMap(\.items).map(\.title).filter { !have.contains(Self.key($0)) }
    }

    /// The routines to create, one a day, in the folder.
    public func routines(templates: [HevyTemplate], folderId: Int) -> [HevyNewRoutine] {
        let byTitle = Dictionary(templates.map { (Self.key($0.title), $0.id) }, uniquingKeysWith: { a, _ in a })
        return days.map { day in
            HevyNewRoutine(routine: .init(
                title: day.title, folderId: folderId,
                notes: "\(day.focus) From Spotter's \(title) program.",
                exercises: day.items.compactMap { item in
                    guard let id = byTitle[Self.key(item.title)] else { return nil }
                    return .init(exerciseTemplateId: id, supersetId: item.superset, restSeconds: item.rest, notes: nil,
                                 sets: (0..<item.sets).map { _ in
                                     .init(type: "normal", weightKg: nil, reps: nil, durationSeconds: nil,
                                           repRange: .init(start: item.low, end: item.high))
                                 })
                }))
        }
    }

    static func key(_ title: String) -> String { title.lowercased().trimmingCharacters(in: .whitespaces) }
}
