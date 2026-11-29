import Foundation

/// "Machine taken?": exercises from the person's own history that train the same movement, with
/// the weight they last used, plus the no-weights version.
public enum Alternatives {
    public struct Option: Hashable, Identifiable, Sendable {
        public var id: String { exercise.id }
        public var exercise: PlannedExercise
        /// "30 kg each · 3 × 8 · you did 8 · 8 · 8 on 12 Oct".
        public var detail: String
        public var isBodyweight: Bool
    }

    /// Movements that stand in for each other.
    static let families: [[String]] = [
        ["bench", "dbbench", "incline", "incdb", "pushup", "dip", "fly"],
        ["row", "dbrow", "crow", "invrow", "reardelt", "face"],
        ["pulldown", "pullup", "chinup"],
        ["ohp", "press", "pike", "lateral", "front", "uprow"],
        ["pushdown", "ohext", "diapush", "dip"],
        ["curl", "hammer", "bcurl", "ccurl"],
        ["squat", "fsquat", "goblet", "legpress", "bwsquat", "lunge", "lungebar", "bwlunge", "legext"],
        ["deadlift", "rdl", "hipthrust", "kbswing", "bridge", "legcurl"],
        ["calf", "bwcalf"], ["crunch", "legraise", "plank"], ["shrug", "dbshrug"],
    ]

    public static func options(for e: PlannedExercise, infos: [String: ExerciseInfo], history: ExerciseHistory,
                               catalog: Catalog = .shared, limit: Int = 2) -> [Option] {
        let family = Set(e.info.rig.map { rig in families.filter { $0.contains(rig) }.flatMap { $0 } } ?? [])
        let candidates = history.byTemplate.compactMap { id, sessions -> (ExerciseInfo, ExerciseHistory.Session)? in
            guard id != e.info.templateId, let info = infos[id], let last = sessions.first else { return nil }
            let related = info.rig.map { family.contains($0) } ?? false
                || (e.info.rig == nil && info.primaryMuscle != nil && info.primaryMuscle == e.info.primaryMuscle)
            return related && info.kind != .cardio ? (info, last) : nil
        }.sorted { a, b in
            let sameA = a.0.rig == e.info.rig, sameB = b.0.rig == e.info.rig
            return sameA != sameB ? sameA : a.1.date > b.1.date
        }

        var out: [Option] = candidates.prefix(limit).map { info, last in
            let lastTime = LastTime(last)
            let when = last.date.formatted(.dateTime.day().month(.abbreviated))
            var x = e
            x.id = e.id + "-alt-" + info.templateId
            x.info = info
            x.weight = info.kind.usesWeight ? lastTime.weight : 0
            x.reps = info.kind.usesWeight ? e.reps : (lastTime.reps.max() ?? e.reps)
            x.lowReps = nil
            x.rest = Planner.defaultRest(info.kind)
            x.last = lastTime
            x.best = history.best(info.templateId)
            x.routineWarmups = []
            x.replaces = e.title
            x.plannedReps = x.reps
            x.range = nil
            x.reason = info.kind.usesWeight
                ? "\(e.title) is taken. \(Format.kg(x.weight)) kg is what you used on \(when)."
                : "\(e.title) is taken. You did \(Format.reps(lastTime.reps)) on \(when)."
            let load = info.kind.usesWeight ? "\(Format.kg(x.weight)) \(info.kind.unit) · " : ""
            return Option(exercise: x, detail: "\(load)\(e.sets) × \(x.reps) · you did \(Format.reps(lastTime.reps)) on \(when)", isBodyweight: false)
        }

        if e.kind.usesWeight, var bw = Planner.bodyweight(for: e, infos: infos, history: history, catalog: catalog) {
            bw.reason = "No weights: \(bw.title) works the same muscles as \(e.title)."
            out.append(Option(exercise: bw, detail: "Bodyweight · \(e.sets) × \(bw.reps) · nothing to wait for", isBodyweight: true))
        }
        return out
    }
}
