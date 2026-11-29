import Foundation

/// A workout under way: the bike, then every warm-up and working set in order, rests between
/// them, then the cool-down. It's a value that's saved after every change, so the workout
/// survives the app being closed.
public struct WorkoutSession: Codable, Hashable, Identifiable, Sendable {
    public enum StepKind: String, Codable, Hashable, Sendable { case warmup, work }

    public struct Step: Codable, Hashable, Sendable {
        public var exercise: Int
        public var kind: StepKind
        /// 1-based, among this exercise's warm-ups or working sets.
        public var number: Int
        public var of: Int
        public var weight: Double
        public var reps: Int
        /// Seconds of rest after it (0 inside a superset).
        public var rest: Int

        public var key: String { "\(exercise)-\(kind.rawValue)-\(number)" }
    }

    public struct Logged: Codable, Hashable, Sendable {
        public var key: String
        public var exercise: Int
        public var kind: StepKind
        public var templateId: String
        public var title: String
        public var exerciseKind: Kind
        public var weight: Double
        public var reps: Int
        public var at: Date
    }

    public enum Phase: Codable, Hashable, Sendable {
        /// The easy bike ride every workout starts with.
        case warmup(until: Date)
        case set
        case rest(until: Date, total: Int)
        case cooldown
        case finished
    }

    struct Carry: Codable, Hashable, Sendable {
        var weight: Double
        var reps: Int
    }

    public static let warmupRest = 45

    public var id: UUID
    public var plan: Plan
    public private(set) var phase: Phase
    public private(set) var logs: [Logged] = []
    /// The set on screen, as the person set it.
    public var weight: Double = 0
    public var reps: Int = 0
    public private(set) var startedAt: Date
    public private(set) var finishedAt: Date?
    /// How long the warm-up took, once it's over.
    public private(set) var warmupSeconds: Int?
    public var stretchesDone: [Bool]
    private var carry: [Int: Carry] = [:]
    private var skipped: Set<Int> = []
    private var noWarmups: Set<Int> = []

    public init(plan: Plan, at date: Date, catalog: Catalog = .shared) {
        id = UUID()
        self.plan = plan
        startedAt = date
        phase = .warmup(until: date.addingTimeInterval(TimeInterval(plan.start.seconds)))
        stretchesDone = Array(repeating: false, count: catalog.stretches(lowerBody: plan.isLowerBody).count)
        load()
    }

    // MARK: Where we are

    public var steps: [Step] {
        let ex = plan.exercises
        let firstWeighted = ex.indices.first { !skipped.contains($0) && ex[$0].kind.usesWeight && ex[$0].kind != .assisted && ex[$0].weight > 0 }
        var out: [Step] = []
        var i = 0
        while i < ex.count {
            var group = [i]
            if let id = ex[i].supersetId {
                while let j = group.last.map({ $0 + 1 }), j < ex.count, ex[j].supersetId == id { group.append(j) }
            }
            let members = group.filter { !skipped.contains($0) }
            for m in members { out += warmups(m, first: m == firstWeighted) }
            let rounds = members.map { ex[$0].sets }.max() ?? 0
            if rounds > 0 {
                for k in 1...rounds {
                    let inRound = members.filter { ex[$0].sets >= k }
                    for (n, m) in inRound.enumerated() {
                        let e = ex[m]
                        out.append(Step(exercise: m, kind: .work, number: k, of: e.sets, weight: e.weight, reps: e.reps,
                                        rest: n == inRound.count - 1 ? e.rest : 0))
                    }
                }
            }
            i += group.count
        }
        // The cool-down follows the last set, not a rest.
        if !out.isEmpty { out[out.count - 1].rest = 0 }
        return out
    }

    private var doneKeys: Set<String> { Set(logs.map(\.key)) }

    /// The set to do now (during a rest: the next one).
    public var current: Step? {
        let done = doneKeys
        return steps.first { !done.contains($0.key) }
    }

    public var currentExercise: PlannedExercise? { current.map { plan.exercises[$0.exercise] } }

    /// The step after the current one.
    public var following: Step? {
        let done = doneKeys
        var seenCurrent = false
        for step in steps where !done.contains(step.key) {
            if seenCurrent { return step }
            seenCurrent = true
        }
        return nil
    }

    public var workLogs: [Logged] { logs.filter { $0.kind == .work } }
    public var hasWork: Bool { logs.contains { $0.kind == .work } }

    /// "Set 4 of 14" or "Warm-up set 2 of 3".
    public var label: String {
        guard let step = current else { return "Cool-down" }
        if case .warmup = phase { return "Warm-up ride" }
        if step.kind == .warmup { return "Warm-up set \(step.number) of \(step.of)" }
        let work = steps.filter { $0.kind == .work }.count
        return "Set \(workLogs.count + 1) of \(work)"
    }

    /// Done steps out of all, 0…1.
    public var progress: Double {
        let all = steps.count
        return all == 0 ? 1 : Double(logs.count) / Double(max(all, logs.count))
    }

    public var isFinished: Bool { phase == .finished }

    // MARK: Changes

    /// Off the bike: the first set.
    public mutating func startSets(at date: Date = Date()) {
        guard case .warmup(let until) = phase else { return }
        warmupSeconds = max(0, Int(min(date, until).timeIntervalSince(startedAt).rounded()))
        phase = .set
        load()
    }

    /// Ends the bike ride or a rest whose time is up. True when something changed.
    @discardableResult
    public mutating func tick(now: Date) -> Bool {
        switch phase {
        case .warmup(let until) where now >= until:
            startSets(at: now)
            return true
        case .rest(let until, _) where now >= until:
            phase = .set
            return true
        default:
            return false
        }
    }

    public mutating func endRest() {
        if case .rest = phase { phase = .set }
    }

    public mutating func addRest(_ seconds: Int) {
        if case .rest(let until, let total) = phase {
            phase = .rest(until: until.addingTimeInterval(TimeInterval(seconds)), total: total + seconds)
        }
    }

    public mutating func changeWeight(by steps: Int) {
        guard let e = currentExercise, e.kind.usesWeight else { return }
        let step = e.kind.step > 0 ? e.kind.step : 2.5
        let next = weight + Double(steps) * step
        weight = e.kind == .assisted ? max(0, next) : max(e.kind.minimum, next)
    }

    /// A weight typed in.
    public mutating func setWeight(_ kg: Double) {
        guard let e = currentExercise, e.kind.usesWeight, kg.isFinite else { return }
        weight = max(0, (kg * 100).rounded() / 100)
    }

    public mutating func setReps(_ n: Int) {
        reps = max(0, n)
    }

    public mutating func changeReps(by n: Int) {
        let step = currentExercise.map { $0.kind == .duration ? 5 : $0.kind == .cardio ? 60 : 1 } ?? 1
        reps = max(0, reps + n * step)
    }

    /// Logs the current set with what's on screen (or the given numbers), then rests or moves on.
    public mutating func logCurrent(at date: Date, weight w: Double? = nil, reps r: Int? = nil) {
        guard let step = current else { phase = .cooldown; return }
        let e = plan.exercises[step.exercise]
        let weight = w ?? self.weight, reps = r ?? self.reps
        logs.append(Logged(key: step.key, exercise: step.exercise, kind: step.kind, templateId: e.info.templateId, title: e.title,
                           exerciseKind: e.kind, weight: e.kind.usesWeight ? weight : 0, reps: reps, at: date))
        if step.kind == .work { carry[step.exercise] = Carry(weight: weight, reps: reps) }
        guard current != nil else {
            phase = .cooldown
            return
        }
        let rest = step.kind == .warmup ? Self.warmupRest : step.rest
        phase = rest > 0 ? .rest(until: date.addingTimeInterval(TimeInterval(rest)), total: rest) : .set
        load()
    }

    /// Takes back the last logged set.
    public mutating func undoLast() {
        guard let last = logs.popLast() else { return }
        if last.kind == .work {
            if let previous = logs.last(where: { $0.kind == .work && $0.exercise == last.exercise }) {
                carry[last.exercise] = Carry(weight: previous.weight, reps: previous.reps)
            } else {
                carry[last.exercise] = nil
            }
        }
        phase = .set
        load()
        weight = last.weight
        reps = last.reps
    }

    /// Does `replacement` instead of the exercise for the rest of today.
    public mutating func swap(exercise index: Int, to replacement: PlannedExercise) {
        var r = replacement
        r.sets = plan.exercises[index].sets
        r.supersetId = plan.exercises[index].supersetId
        if r.replaces == nil { r.replaces = plan.exercises[index].title }
        plan.exercises[index] = r
        carry[index] = nil
        if logs.contains(where: { $0.exercise == index }) { noWarmups.insert(index) }
        load()
    }

    /// Leaves an exercise out today.
    public mutating func skip(exercise index: Int) {
        skipped.insert(index)
        if current == nil { phase = hasWork ? .cooldown : .finished } else { load() }
    }

    /// The End button: on to the cool-down, or nothing to keep.
    public mutating func end(at date: Date) {
        if hasWork {
            phase = .cooldown
        } else {
            phase = .finished
            finishedAt = date
        }
    }

    public mutating func finish(at date: Date) {
        phase = .finished
        finishedAt = date
    }

    // MARK: Pieces

    private mutating func load() {
        guard let step = current else { return }
        if step.kind == .work, let c = carry[step.exercise] {
            weight = c.weight
            reps = c.reps
        } else {
            weight = step.weight
            reps = step.reps
        }
        // No weight from Hevy yet: start at the lightest there is (the empty bar) and let the
        // person set it.
        let e = plan.exercises[step.exercise]
        if weight == 0, e.kind.usesWeight, e.kind != .assisted { weight = e.kind.minimum }
    }

    private func warmups(_ i: Int, first: Bool) -> [Step] {
        let e = plan.exercises[i]
        guard !noWarmups.contains(i), e.kind.usesWeight, e.kind != .assisted, e.weight > 0 else { return [] }
        if (plan.options.minutes ?? .max) <= 30, !first { return [] }
        var sets: [(weight: Double, reps: Int)]
        if !e.routineWarmups.isEmpty {
            sets = e.routineWarmups.map { ($0.weight, $0.reps) }
        } else {
            let ramp: [(Double, Int)] = first ? (e.kind == .barbell ? [(0, 10), (0.5, 5), (0.75, 3)] : [(0.5, 8)])
                                              : (e.kind == .barbell ? [(0.6, 5)] : [])
            sets = ramp.map { pct, reps in
                (pct == 0 ? (e.kind == .barbell ? 20 : e.kind.round(e.weight * 0.4)) : e.kind.round(e.weight * pct), reps)
            }
        }
        var lighter: [(weight: Double, reps: Int)] = []
        for s in sets where s.weight < e.weight && s.weight != lighter.last?.weight { lighter.append(s) }
        return lighter.enumerated().map { n, s in
            Step(exercise: i, kind: .warmup, number: n + 1, of: lighter.count, weight: s.weight, reps: s.reps, rest: Self.warmupRest)
        }
    }
}
