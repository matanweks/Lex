import Foundation

/// What Spotter knows about movements, made from the design by scripts/spotter-catalog.mjs:
/// each movement demo ("rig") with its technique notes, the Hevy exercises that use each demo,
/// the no-weights version of each movement, and the cool-down stretches.
public struct Catalog: Codable, Sendable {
    public struct Rig: Codable, Hashable, Sendable {
        public var name: String
        public var cues: [String]
        public var mistake: String
        public var muscles: [String]
        public var tempo: String
    }

    /// A Hevy exercise (by its built-in title) and the demo it uses. `close` when the demo shows
    /// a similar movement rather than this exact one.
    public struct Row: Codable, Hashable, Sendable {
        public var title: String
        public var group: String
        public var rig: String?
        public var weight: Double
        public var close: Bool
    }

    public struct Bodyweight: Codable, Hashable, Sendable {
        public var title: String
        public var rig: String
        public var sets: Int
        public var reps: Int
    }

    public struct Stretch: Codable, Hashable, Sendable {
        public var name: String
        public var duration: String
    }

    public var rigs: [String: Rig]
    public var library: [Row]
    /// By the movement's rig: the bodyweight exercise that works the same muscles.
    public var bodyweight: [String: Bodyweight]
    /// "upper" and "lower".
    public var stretches: [String: [Stretch]]

    public static let shared: Catalog = {
        guard let url = Bundle.module.url(forResource: "catalog", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let catalog = try? JSONDecoder().decode(Catalog.self, from: data)
        else { fatalError("SpotterCore: catalog.json is missing or unreadable") }
        return catalog
    }()

    private static func key(_ title: String) -> String {
        title.lowercased().replacingOccurrences(of: "’", with: "'").trimmingCharacters(in: .whitespaces)
    }

    public func row(title: String) -> Row? {
        let k = Self.key(title)
        return library.first { Self.key($0.title) == k }
    }

    /// The Hevy built-in title of the exercise a demo shows exactly ("pushup" → "Push Up").
    public func hevyTitle(rig: String) -> String? {
        library.first { $0.rig == rig && !$0.close }?.title
    }

    public func stretches(lowerBody: Bool) -> [Stretch] {
        stretches[lowerBody ? "lower" : "upper"] ?? []
    }
}
