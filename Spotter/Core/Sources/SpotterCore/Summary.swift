import Foundation

public struct WorkoutSummary: Hashable, Sendable {
    public struct Record: Hashable, Sendable {
        public var title: String
        public var weight: Double
        public var reps: Int
    }

    public struct Next: Hashable, Sendable {
        public var title: String
        public var text: String
    }

    /// Working sets.
    public var sets: Int
    public var reps: Int
    /// Kilograms lifted in working sets (both dumbbells counted).
    public var volume: Double
    public var minutes: Int
    public var records: [Record]
    public var next: [Next]
    /// No weighted sets at all, so reps say more than kilograms.
    public var bodyweightOnly: Bool
}

extension WorkoutSession {
    public func summary(now: Date) -> WorkoutSummary {
        let work = workLogs
        let volume = work.reduce(0.0) { total, l in
            guard l.exerciseKind.usesWeight, l.exerciseKind != .assisted else { return total }
            let pair: Double = l.exerciseKind == .dumbbell || l.exerciseKind == .kettlebell ? 2 : 1
            return total + l.weight * Double(l.reps) * pair
        }
        var records: [WorkoutSummary.Record] = []
        var next: [WorkoutSummary.Next] = []
        for (i, e) in plan.exercises.enumerated() {
            let mine = work.filter { $0.exercise == i && $0.templateId == e.info.templateId }
            guard !mine.isEmpty else { continue }
            if e.kind.usesWeight, e.kind != .assisted, let best = e.best,
               let top = mine.filter({ $0.reps > 0 }).max(by: { $0.weight < $1.weight }), top.weight > best {
                records.append(.init(title: e.title, weight: top.weight, reps: top.reps))
            }
            let today = LastTime(date: now, weights: mine.map(\.weight), reps: mine.map(\.reps))
            next.append(.init(title: e.title, text: Planner.nextTime(e, today: today)))
        }
        let end = finishedAt ?? now
        return WorkoutSummary(sets: work.count, reps: work.reduce(0) { $0 + $1.reps }, volume: volume,
                              minutes: max(1, Int((end.timeIntervalSince(startedAt) / 60).rounded())),
                              records: records, next: next,
                              bodyweightOnly: !work.contains { $0.exerciseKind.usesWeight && $0.exerciseKind != .assisted })
    }

    /// The finished workout, for POST /v1/workouts. Exercises Hevy doesn't have (a no-weights swap
    /// missing from the account) go in the description instead.
    public func hevyWorkout(isPrivate: Bool) -> HevyNewWorkout {
        var description = ["Logged with Spotter."]
        var exercises: [HevyNewWorkout.Exercise] = []
        // The routine's warm-up exercise, for as long as it took.
        if let w = plan.warmup, !w.templateId.isEmpty, let secs = warmupSeconds, secs > 0 {
            exercises.append(.init(exerciseTemplateId: w.templateId, supersetId: nil, notes: nil,
                                   sets: [.init(type: "normal", weightKg: nil, reps: nil, durationSeconds: secs, rpe: nil)]))
        }
        for group in groups() {
            let sets = group.logs.map { l -> HevyNewWorkout.Set in
                let timed = l.exerciseKind == .duration || l.exerciseKind == .cardio
                return .init(type: l.kind == .warmup ? "warmup" : "normal", weightKg: l.exerciseKind.usesWeight ? l.weight : nil,
                             reps: timed ? nil : l.reps, durationSeconds: timed ? l.reps : nil, rpe: nil)
            }
            if group.templateId.isEmpty {
                let reps = group.logs.filter { $0.kind == .work }.map(\.reps)
                description.append("Also: \(group.title), \(Format.list(reps)) reps.")
                continue
            }
            exercises.append(.init(exerciseTemplateId: group.templateId, supersetId: group.supersetId, notes: nil, sets: sets))
        }
        return HevyNewWorkout(workout: .init(
            title: plan.title, description: description.joined(separator: " "),
            startTime: HevyDate.string(startedAt), endTime: HevyDate.string(finishedAt ?? logs.last?.at ?? startedAt),
            isPrivate: isPrivate, exercises: exercises))
    }

    /// The workout as it'll look in Hevy, for planning before Hevy has it.
    public func asHevyWorkout(id: String) -> HevyWorkout {
        HevyWorkout(id: id, title: plan.title, routineId: plan.routineId, description: "Logged with Spotter.",
                    startTime: HevyDate.string(startedAt), endTime: HevyDate.string(finishedAt ?? logs.last?.at ?? startedAt),
                    exercises: groups().filter { !$0.templateId.isEmpty }.enumerated().map { i, g in
                        HevyExercise(index: i, title: g.title, exerciseTemplateId: g.templateId, supersetId: g.supersetId,
                                     sets: g.logs.enumerated().map { n, l in
                                         let timed = l.exerciseKind == .duration || l.exerciseKind == .cardio
                                         return HevySet(index: n, type: l.kind == .warmup ? "warmup" : "normal",
                                                        weightKg: l.exerciseKind.usesWeight ? l.weight : nil, reps: timed ? nil : l.reps,
                                                        durationSeconds: timed ? Double(l.reps) : nil)
                                     })
                    })
    }

    struct Group {
        var templateId: String
        var title: String
        var supersetId: Int?
        var logs: [Logged]
    }

    /// Logged sets by exercise, in the order exercises were started.
    func groups() -> [Group] {
        var out: [Group] = []
        for l in logs {
            if let i = out.firstIndex(where: { $0.templateId == l.templateId && $0.title == l.title }) {
                out[i].logs.append(l)
            } else {
                let e = plan.exercises.indices.contains(l.exercise) ? plan.exercises[l.exercise] : nil
                let superset = e?.info.templateId == l.templateId ? e?.supersetId : nil
                out.append(Group(templateId: l.templateId, title: l.title, supersetId: superset, logs: [l]))
            }
        }
        return out
    }
}

public enum Plates {
    public static let sizes: [Double] = [25, 20, 15, 10, 5, 2.5, 1.25]

    /// The plates on each side of a 20 kg bar for `total` kilograms, heaviest first.
    public static func perSide(_ total: Double, bar: Double = 20) -> [Double] {
        var side = (total - bar) / 2
        var out: [Double] = []
        for plate in sizes {
            while side >= plate - 1e-9 {
                out.append(plate)
                side -= plate
            }
        }
        return out
    }
}
