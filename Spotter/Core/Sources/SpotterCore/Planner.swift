import Foundation

/// What the person says about today on the Today screen.
public struct DayOptions: Codable, Hashable, Sendable {
    public enum Equipment: String, Codable, Hashable, Sendable, CaseIterable { case gym, none }
    public enum Feel: String, Codable, Hashable, Sendable, CaseIterable { case great, ok, sore, tired }

    public var equipment: Equipment
    public var feel: Feel
    /// The time there is, in minutes; nil for the whole routine.
    public var minutes: Int?
    /// What Apple Health says about last night, when Spotter may read it.
    public var readiness: Readiness?

    public init(equipment: Equipment = .gym, feel: Feel = .ok, minutes: Int? = nil, readiness: Readiness? = nil) {
        self.equipment = equipment
        self.feel = feel
        self.minutes = minutes
        self.readiness = readiness
    }
}

/// What was done last time on an exercise.
public struct LastTime: Codable, Hashable, Sendable {
    public var date: Date
    /// The top working weight.
    public var weight: Double
    public var weights: [Double]
    public var reps: [Int]

    public init(date: Date, weights: [Double], reps: [Int]) {
        self.date = date
        self.weights = weights
        self.reps = reps
        weight = weights.max() ?? 0
    }

    init(_ session: ExerciseHistory.Session) {
        self.init(date: session.date, weights: session.sets.map { $0.weightKg ?? 0 }, reps: session.reps)
    }
}

/// One exercise in today's session.
public struct PlannedExercise: Codable, Hashable, Identifiable, Sendable {
    public struct Warmup: Codable, Hashable, Sendable {
        public var weight: Double
        public var reps: Int
    }

    public var id: String
    public var info: ExerciseInfo
    public var sets: Int
    /// Reps per set (seconds for a hold, a cardio session's length in seconds).
    public var reps: Int
    /// The bottom of the routine's rep range, when it has one.
    public var lowReps: Int?
    /// Kilograms (per dumbbell; help for assisted).
    public var weight: Double
    /// Seconds after each set.
    public var rest: Int
    public var supersetId: Int?
    /// Why today's numbers, in one sentence.
    public var reason: String
    public var last: LastTime?
    /// The heaviest weight before today, for personal records.
    public var best: Double?
    public var notes: String?
    /// Warm-up sets the Hevy routine lists itself.
    public var routineWarmups: [Warmup]
    /// What the routine had here, when this one stands in for it.
    public var replaces: String?
    /// The routine's targets, for "next time".
    public var plannedSets: Int
    public var plannedReps: Int?
    public var range: [Int]?

    public var kind: Kind { info.kind }
    public var title: String { info.title }
}

/// How the workout starts. Spotter's own: 5 minutes on the bike. When a routine opens with a
/// warm-up or a cardio exercise, that becomes the warm-up, at the routine's length, and it's
/// saved to Hevy as that exercise.
public struct Warmup: Codable, Hashable, Sendable {
    /// The routine's exercise, or "" for Spotter's own bike ride.
    public var templateId: String
    public var title: String
    public var seconds: Int
    /// The demo to show (the bike when the exercise has none).
    public var rig: String

    public static let bike = Warmup(templateId: "", title: "Bike ride", seconds: 300, rig: "bike")

    public var minutes: Int { max(1, Int((Double(seconds) / 60).rounded())) }
}

public struct Plan: Codable, Hashable, Sendable {
    public var title: String
    public var routineId: String?
    public var exercises: [PlannedExercise]
    /// What changed for today, in a sentence or two ("" when nothing did).
    public var note: String
    public var options: DayOptions
    /// Nil for Spotter's own bike ride (and plans saved before there was a choice).
    public var warmup: Warmup?

    public var start: Warmup { warmup ?? .bike }
    /// The estimate already allows 5 minutes of warm-up; a longer one adds the rest.
    public var minutes: Int { Planner.estimate(exercises) + max(0, start.minutes - 5) }
    public var isLowerBody: Bool {
        let lower = exercises.filter(\.info.isLowerBody).count
        return lower * 2 > exercises.count
    }
}

public enum Planner {
    // MARK: Which routine

    /// The routine to do next: the one in the last workout's folder done longest ago.
    public static func nextRoutine(_ routines: [HevyRoutine], folders: [HevyFolder], history: ExerciseHistory) -> HevyRoutine? {
        let ordered = ordered(routines, folders: folders)
        guard let lastRoutine = history.workouts.lazy.compactMap({ w in routines.first { $0.id == w.routineId } }).first else {
            return ordered.first
        }
        let candidates = ordered.filter { $0.folderId == lastRoutine.folderId }
        return candidates.min { (history.lastDone(routine: $0.id) ?? .distantPast) < (history.lastDone(routine: $1.id) ?? .distantPast) }
    }

    /// Routines by folder order, keeping Hevy's order inside a folder.
    public static func ordered(_ routines: [HevyRoutine], folders: [HevyFolder]) -> [HevyRoutine] {
        let index = Dictionary(folders.map { ($0.id, $0.index) }, uniquingKeysWith: { a, _ in a })
        return routines.enumerated().sorted { a, b in
            let fa = a.element.folderId.flatMap { index[$0] } ?? Int.max
            let fb = b.element.folderId.flatMap { index[$0] } ?? Int.max
            return fa != fb ? fa < fb : a.offset < b.offset
        }.map(\.element)
    }

    // MARK: Today's plan

    public static func plan(routine: HevyRoutine, infos: [String: ExerciseInfo], history: ExerciseHistory,
                            options: DayOptions, catalog: Catalog = .shared) -> Plan {
        var ordered = routine.exercises.sorted { $0.index < $1.index }
        var warmup: Warmup?
        if let first = ordered.first, let w = openingWarmup(first, info: infos[first.exerciseTemplateId]) {
            warmup = w
            ordered.removeFirst()
        }
        var exercises = ordered.enumerated().map { i, re in
            planned(re, position: i, info: infos[re.exerciseTemplateId] ?? fallbackInfo(re, catalog: catalog), history: history)
        }
        var notes: [String] = []
        let noWeights = options.equipment == .none

        if noWeights {
            var left: [String] = []
            exercises = exercises.compactMap { e in
                if !e.kind.usesWeight { return e }
                if let swapped = bodyweight(for: e, infos: infos, history: history, catalog: catalog) { return swapped }
                left.append(e.title)
                return nil
            }
            notes.append("No weights today: every exercise is swapped for a bodyweight version that works the same muscles.")
            if !left.isEmpty { notes.append("\(names(left)) \(left.count == 1 ? "has" : "have") no bodyweight version, so \(left.count == 1 ? "it's" : "they're") left out today.") }
        }

        // When the feel is the one Apple Health suggested, say what Health saw instead of "you're tired".
        let health = options.readiness.flatMap { $0.feel == options.feel && !$0.why.isEmpty ? $0.because : nil }
        switch options.feel {
        case .sore, .tired:
            let why = options.feel == .sore ? "You said you’re sore" : health ?? "You’re tired"
            for i in exercises.indices {
                var e = exercises[i]
                if e.sets > 2 { e.sets -= 1 }
                let held = e.kind.usesWeight && e.kind != .assisted && e.last.map { e.weight > $0.weight } == true
                if held, let last = e.last { e.weight = last.weight }
                e.reason = e.kind.usesWeight ? "\(why), so no weight increase and one set less." : "\(why), so one set less."
                exercises[i] = e
            }
            if options.feel == .sore {
                notes.append(noWeights ? "You’re sore, so one set less on each." : "You’re sore, so weights stay at last time with one set less on each.")
            } else {
                let lead = health ?? "You’re tired"
                notes.append(noWeights ? "\(lead), so one set less on each." : "\(lead), so weights stay put with one set less on each.")
            }
        case .great:
            let opener = health.map { $0 + "." } ?? "Feeling great."
            if !noWeights { notes.append(opener + " If every set feels easy, it goes up next time.") }
        case .ok:
            break
        }

        if let budget = options.minutes {
            if budget <= 30 {
                for i in exercises.indices where exercises[i].sets > 2 { exercises[i].sets = 2 }
            }
            var dropped: [String] = []
            while estimate(exercises) > budget, exercises.count > 2 {
                dropped.insert(exercises.removeLast().title, at: 0)
            }
            var changes: [String] = []
            if budget <= 30 { changes.append("two sets of each exercise") }
            if !dropped.isEmpty { changes.append("\(names(dropped)) \(dropped.count == 1 ? "moves" : "move") to next time") }
            if !changes.isEmpty { notes.append("\(budget) minutes: \(changes.joined(separator: ", and ")).") }
        }

        return Plan(title: routine.title + (noWeights ? " · no weights" : ""), routineId: routine.id, exercises: exercises,
                    note: notes.joined(separator: " "), options: options, warmup: warmup)
    }

    /// A routine's opening exercise as the warm-up: one called a warm-up, or cardio (cycling,
    /// treadmill) before the lifting. Nil when it's a lift.
    static func openingWarmup(_ re: HevyRoutineExercise, info: ExerciseInfo?) -> Warmup? {
        let title = re.title.lowercased()
        let named = title.contains("warm up") || title.contains("warm-up") || title.contains("warmup")
        guard named || info?.kind == .cardio else { return nil }
        let seconds = re.sets.compactMap(\.durationSeconds).reduce(0, +)
        return Warmup(templateId: re.exerciseTemplateId, title: re.title, seconds: seconds > 0 ? Int(seconds) : 300, rig: info?.rig ?? "bike")
    }

    /// Rough minutes: 3 a set (4.5 for heavy lower-body lifts), plus 10 for the bike and the stretches.
    public static func estimate(_ exercises: [PlannedExercise]) -> Int {
        let sets = exercises.reduce(0.0) { total, e in
            if e.kind == .cardio { return total + Double(e.reps) / 60 }
            return total + Double(e.sets) * (e.info.isHeavyLower ? 4.5 : 3)
        }
        return Int((sets + 10).rounded())
    }

    public static func defaultRest(_ kind: Kind) -> Int {
        switch kind {
        case .barbell: 150
        case .dumbbell, .kettlebell, .machine, .plate, .assisted: 90
        case .bodyweight: 60
        case .duration: 45
        case .cardio: 0
        }
    }

    // MARK: Progression

    public struct Target: Hashable, Sendable {
        public var weight: Double
        public var reps: Int
        public var lowReps: Int?
        public var reason: String
    }

    /// Today's weight and reps from last time, by double progression: once every set reaches the
    /// top reps, the weight goes up one step; until then it stays.
    public static func target(kind: Kind, sets: Int, plannedReps: Int?, range: [Int]?, routineWeight: Double?, last: LastTime?) -> Target {
        let low = range?.first, high = range?.last
        switch kind {
        case .cardio:
            let secs = positive(plannedReps) ?? positive(last?.reps.max()) ?? 600
            return Target(weight: 0, reps: secs, lowReps: nil, reason: "Easy pace: breathing harder, still able to talk.")
        case .duration:
            let goal = positive(high) ?? positive(plannedReps) ?? positive(last?.reps.max()) ?? 30
            guard let last, !last.reps.isEmpty else { return Target(weight: 0, reps: goal, lowReps: nil, reason: "Hold for \(goal) seconds.") }
            if hit(last, sets: sets, reps: goal, weight: nil) {
                return Target(weight: 0, reps: goal + 5, lowReps: nil, reason: "You held \(seconds(last.reps)) last time, so 5 seconds longer.")
            }
            return Target(weight: 0, reps: goal, lowReps: nil, reason: "Last time \(seconds(last.reps)). Same until \(Format.allSets(sets)) reach \(goal) seconds.")
        case .bodyweight:
            let goal = positive(high) ?? positive(plannedReps) ?? positive(last?.reps.max()) ?? 10
            guard let last, !last.reps.isEmpty else {
                let from = positive(high) ?? positive(plannedReps) == nil ? "Your Hevy routine has no target here, so aim for \(goal)." : "From your Hevy routine."
                return Target(weight: 0, reps: goal, lowReps: low, reason: "\(from) When \(Format.allSets(sets)) hit \(goal), it gets harder next time.")
            }
            if hit(last, sets: sets, reps: goal, weight: nil) {
                return Target(weight: 0, reps: goal + 1, lowReps: low, reason: "You got \(commas(last.reps)) last time, so aim for \(goal + 1).")
            }
            return Target(weight: 0, reps: goal, lowReps: low, reason: "Last time \(commas(last.reps)). Same target until \(Format.allSets(sets)) hit \(goal).")
        default:
            let goal = positive(high) ?? positive(plannedReps) ?? positive(last?.reps.max()) ?? 8
            guard let last, last.weight > 0 || kind == .assisted, !last.reps.isEmpty else {
                if let w = routineWeight, w > 0 {
                    return Target(weight: w, reps: goal, lowReps: low, reason: "From your Hevy routine. When \(Format.allSets(sets)) hit \(goal), the weight goes up.")
                }
                return Target(weight: 0, reps: goal, lowReps: low, reason: "First time: pick a weight you can lift \(goal) times with two reps to spare.")
            }
            let kg = Format.kg(last.weight)
            if hit(last, sets: sets, reps: goal, weight: last.weight) {
                if kind == .assisted {
                    let help = max(0, last.weight - kind.step)
                    return Target(weight: help, reps: low ?? goal, lowReps: low, reason: "You got \(commas(last.reps)) with \(kg) kg of help last time, so the help goes down \(Format.kg(last.weight - help)) kg.")
                }
                let up = kind.round(last.weight + kind.step)
                return Target(weight: up, reps: low ?? goal, lowReps: low, reason: "You got \(commas(last.reps)) at \(kg) kg last time, so it goes up \(Format.kg(up - last.weight)) kg.")
            }
            return Target(weight: last.weight, reps: goal, lowReps: low, reason: "Last time \(commas(last.reps)). Same weight until \(Format.allSets(sets)) hit \(goal).")
        }
    }

    /// What changes next time after today's sets: "82.5 kg ↑", "stay at 70 kg", "13 reps ↑".
    public static func nextTime(_ e: PlannedExercise, today: LastTime) -> String {
        let t = target(kind: e.kind, sets: e.plannedSets, plannedReps: e.plannedReps, range: e.range, routineWeight: nil, last: today)
        switch e.kind {
        case .cardio: return "same"
        case .duration: return t.reps > (today.reps.max() ?? 0) ? "\(t.reps) s ↑" : "same time"
        case .bodyweight: return t.reps > (e.range?.last ?? e.plannedReps ?? today.reps.max() ?? 0) ? "\(t.reps) reps ↑" : "same reps"
        case .assisted: return t.weight < today.weight ? "\(Format.kg(t.weight)) kg help ↓" : "stay at \(Format.kg(today.weight)) kg help"
        default: return t.weight > today.weight ? "\(Format.kg(t.weight)) kg ↑" : "stay at \(Format.kg(today.weight)) kg"
        }
    }

    // MARK: Pieces

    static func planned(_ re: HevyRoutineExercise, position: Int, info: ExerciseInfo, history: ExerciseHistory) -> PlannedExercise {
        let working = re.sets.filter { !$0.isWarmup }
        let first = working.first
        let sets = max(1, working.count)
        let range: [Int]? = {
            guard let r = first?.repRange, let s = r.start, let e = r.end, e >= s else { return nil }
            return [s, e]
        }()
        let plannedReps = info.kind == .duration || info.kind == .cardio ? first?.durationSeconds.map { Int($0) } : first?.reps
        let last = history.last(re.exerciseTemplateId).map(LastTime.init)
        let t = target(kind: info.kind, sets: sets, plannedReps: plannedReps, range: range, routineWeight: first?.weightKg, last: last)
        return PlannedExercise(
            id: "\(position)-\(re.exerciseTemplateId)", info: info, sets: sets, reps: t.reps, lowReps: t.lowReps, weight: t.weight,
            rest: positive(re.restSeconds) ?? defaultRest(info.kind), supersetId: re.supersetId, reason: t.reason, last: last,
            best: history.best(re.exerciseTemplateId), notes: re.notes?.isEmpty == false ? re.notes : nil,
            routineWarmups: re.sets.filter(\.isWarmup).compactMap { s in s.weightKg.map { PlannedExercise.Warmup(weight: $0, reps: s.reps ?? 5) } },
            replaces: nil, plannedSets: sets, plannedReps: plannedReps, range: range)
    }

    /// The no-weights version of an exercise, with the same muscles.
    public static func bodyweight(for e: PlannedExercise, infos: [String: ExerciseInfo], history: ExerciseHistory, catalog: Catalog = .shared) -> PlannedExercise? {
        guard let rig = e.info.rig, let swap = catalog.bodyweight[rig] else { return nil }
        let info = info(rig: swap.rig, fallbackTitle: swap.title, kind: .bodyweight, infos: infos, catalog: catalog)
        let last = info.templateId.isEmpty ? nil : history.last(info.templateId).map(LastTime.init)
        let sets = min(e.sets, swap.sets)
        var t = target(kind: .bodyweight, sets: sets, plannedReps: swap.reps, range: nil, routineWeight: nil, last: last)
        t.reason = "No weights today. \(info.title) works the same muscles as \(e.title)."
        return PlannedExercise(
            id: e.id + "-bw", info: info, sets: sets, reps: t.reps, lowReps: nil, weight: 0, rest: defaultRest(.bodyweight),
            supersetId: e.supersetId, reason: t.reason, last: last, best: nil, notes: nil, routineWarmups: [], replaces: e.title,
            plannedSets: sets, plannedReps: swap.reps, range: nil)
    }

    /// The person's Hevy exercise for a demo (Hevy's "Push Up" for the push-up demo), or one Spotter makes up.
    static func info(rig: String, fallbackTitle: String, kind: Kind, infos: [String: ExerciseInfo], catalog: Catalog) -> ExerciseInfo {
        if let title = catalog.hevyTitle(rig: rig), let found = infos.values.first(where: { $0.title.caseInsensitiveCompare(title) == .orderedSame }) {
            return found
        }
        let title = catalog.hevyTitle(rig: rig) ?? fallbackTitle
        return ExerciseInfo(templateId: "", title: title, kind: kind, rig: rig, match: .exact, group: catalog.row(title: title)?.group ?? "Other")
    }

    /// When the exercise isn't in the synced templates: from its title alone.
    static func fallbackInfo(_ re: HevyRoutineExercise, catalog: Catalog) -> ExerciseInfo {
        let t = re.title.lowercased()
        let equipment = t.contains("(barbell)") ? "barbell" : t.contains("(dumbbell)") ? "dumbbell" : t.contains("kettlebell") ? "kettlebell" : "machine"
        let weighted = re.sets.contains { ($0.weightKg ?? 0) > 0 }
        let template = HevyTemplate(id: re.exerciseTemplateId, title: re.title, type: weighted ? "weight_reps" : "reps_only", primaryMuscleGroup: nil, equipment: equipment)
        return Classifier.info(template, catalog: catalog)
    }

    static func hit(_ last: LastTime, sets: Int, reps: Int, weight: Double?) -> Bool {
        guard last.reps.count >= sets else { return false }
        if let weight, zip(last.weights, last.reps).contains(where: { $0.0 < weight - 0.01 }) { return false }
        return last.reps.allSatisfy { $0 >= reps }
    }

    /// Hevy writes 0 for "not set".
    static func positive(_ n: Int?) -> Int? { n.flatMap { $0 > 0 ? $0 : nil } }

    static func commas(_ reps: [Int]) -> String { reps.map(String.init).joined(separator: ", ") }
    static func seconds(_ reps: [Int]) -> String { reps.map { "\($0) s" }.joined(separator: ", ") }

    static func names(_ titles: [String]) -> String {
        guard titles.count > 1 else { return titles.first ?? "" }
        return titles.dropLast().joined(separator: ", ") + " and " + titles.last!
    }
}
