import Foundation

/// One stretch of a stretch session.
public struct StretchPick: Codable, Hashable, Sendable {
    public var rig: String
    public var name: String
    /// Seconds to hold, on each side.
    public var seconds: Int
    public var sides: Int

    public init(rig: String, name: String, seconds: Int, sides: Int) {
        self.rig = rig
        self.name = name
        self.seconds = seconds
        self.sides = sides
    }

    public var total: Int { seconds * sides }
}

/// About five minutes of stretching, any time: for what a workout trained, or for a part of the body.
public enum StretchRoutine {
    public enum Area: String, CaseIterable, Sendable {
        case fullBody = "Full body"
        case upper = "Upper body"
        case lower = "Lower body"
    }

    /// For what these exercises trained: each one's main muscle counts 2, the others 1 (a name that
    /// covers several parts shares its weight between them), and holds and cardio count half. A
    /// little of the whole body under that fills the five minutes when the workout was short.
    public static func pick(after exercises: [ExerciseInfo], catalog: Catalog = .shared) -> [StretchPick] {
        var need = wholeBody.mapValues { $0 * 0.1 }
        for e in exercises {
            let m = e.muscles, k = [.duration, .cardio].contains(e.kind) ? 0.5 : 1.0
            for (names, w) in [(m.primary, 2.0), (m.secondary, 1.0)] {
                for n in names { let rs = Muscles.regions(n); for r in rs { need[r, default: 0] += w * k / Double(rs.count) } }
            }
        }
        return fill(need, catalog: catalog)
    }

    public static func pick(_ area: Area, catalog: Catalog = .shared) -> [StretchPick] {
        switch area {
        case .upper: fill(upper, catalog: catalog)
        case .lower: fill(lower, catalog: catalog)
        case .fullBody: fill(wholeBody, catalog: catalog)
        }
    }

    static let upper: [String: Double] = ["chest": 1, "upper_chest": 1, "front_delts": 1, "rear_delts": 1, "lats": 1, "upper_back": 1, "triceps": 1]
    static let lower: [String: Double] = ["hamstrings": 1, "hip_flexors": 1, "quads": 1, "glutes": 1,
                                          "calves": 0.6, "side_glutes": 0.6, "adductors": 0.6, "lower_back": 0.6]
    static let wholeBody = upper.merging(lower) { max($0, $1) }

    /// The stretches that cover most of what needs it, each counting less of what an earlier one
    /// already covered, until there are about four minutes of them; in the order they're done
    /// (standing, kneeling, floor), then child's pose to finish.
    static func fill(_ need: [String: Double], catalog: Catalog) -> [StretchPick] {
        var need = need
        let finisher = "childpose"
        func regions(_ key: String) -> [(String, Double)] {
            (catalog.rigs[key]?.muscles ?? []).enumerated().flatMap { i, n in
                let rs = Muscles.regions(n)
                return rs.map { ($0, (i == 0 ? 1.0 : 0.6) / Double(rs.count)) }
            }
        }
        func seconds(_ key: String) -> Int { (catalog.rigs[key]?.hold ?? 30) * (catalog.rigs[key]?.sides ?? 1) }
        var picked: [String] = []
        let candidates = catalog.stretches.filter { $0 != finisher }
        while picked.reduce(0, { $0 + seconds($1) }) < 210, picked.count < 5 {
            let scored = candidates.filter { !picked.contains($0) }.map { key in (key, regions(key).reduce(0) { $0 + (need[$1.0] ?? 0) * $1.1 }) }
            guard let best = scored.max(by: { $0.1 < $1.1 }), best.1 > 0 else { break }
            picked.append(best.0)
            for (r, _) in regions(best.0) { need[r] = (need[r] ?? 0) * 0.35 }
        }
        // Nothing trained that a stretch reaches (or nothing at all): the whole body.
        if picked.isEmpty { return pick(.fullBody, catalog: catalog) }
        let order = catalog.stretches
        picked.sort { (order.firstIndex(of: $0) ?? 0) < (order.firstIndex(of: $1) ?? 0) }
        picked.append(finisher)
        return picked.compactMap { key in
            guard let r = catalog.rigs[key] else { return nil }
            return StretchPick(rig: key, name: r.name, seconds: r.hold ?? 30, sides: r.sides ?? 1)
        }
    }
}
