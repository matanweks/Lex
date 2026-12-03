import ActivityKit
import Observation
import SpotterCore
import SwiftUI
import UserNotifications

/// Everything the screens show and do: the Hevy data, today's plan, the workout under way and
/// the finished workouts on their way to Hevy and Apple Health.
@MainActor
@Observable
final class Trainer {
    static let shared = Trainer()

    // MARK: Hevy

    private(set) var cache = HevyCache()
    private(set) var infos: [String: ExerciseInfo] = [:]
    private(set) var history = ExerciseHistory(workouts: [])
    private(set) var syncing = false
    private(set) var syncStatus: String?
    private(set) var syncError: String?
    private(set) var hasKey = false

    // MARK: Today

    var routineId: String? {
        didSet {
            guard oldValue != routineId else { return }
            options.minutes = nil
            replan()
        }
    }

    var options = DayOptions() {
        didSet { if oldValue != options { replan() } }
    }

    private(set) var plan: Plan?

    // MARK: The workout

    private(set) var session: WorkoutSession?
    private(set) var outbox: [OutboxItem] = []

    // MARK: Settings

    var saveToHevy: Bool {
        didSet { UserDefaults.standard.set(saveToHevy, forKey: "saveToHevy") }
    }

    var saveToHealth: Bool {
        didSet { UserDefaults.standard.set(saveToHealth, forKey: "saveToHealth") }
    }

    // MARK: Apple Health

    /// Plan with last night's sleep and heart rate from Apple Health.
    var readFromHealth: Bool {
        didSet {
            guard oldValue != readFromHealth else { return }
            UserDefaults.standard.set(readFromHealth, forKey: "readFromHealth")
            healthReadAt = nil
            if readFromHealth {
                Task { await refreshHealth() }
            } else {
                readiness = nil
                applyReadiness()
            }
        }
    }

    /// What Health had the last time Spotter looked (empty when it had nothing).
    private(set) var readiness: Readiness?
    private var healthReadAt: Date?
    /// When you last picked how you feel yourself. Health leaves that alone for the rest of the day.
    private var feelPickedAt: Date?

    private var ticker: Task<Void, Never>?
    private let live = RestLive()

    private init() {
        let d = UserDefaults.standard
        saveToHevy = d.object(forKey: "saveToHevy") as? Bool ?? true
        saveToHealth = d.object(forKey: "saveToHealth") as? Bool ?? true
        readFromHealth = d.object(forKey: "readFromHealth") as? Bool ?? true
        cache = Files.read(HevyCache.self, "hevy.json") ?? HevyCache()
        outbox = Files.read([OutboxItem].self, "outbox.json") ?? []
        session = Files.read(WorkoutSession.self, "session.json")
        // Saved by an older version in its cool-down: that workout is over.
        if var s = session, s.phase == .cooldown {
            s.finish(at: s.logs.last?.at ?? Date())
            session = s
            Files.write(s, "session.json")
        }
        hasKey = StubHevy.isOn || !(Keychain.apiKey ?? "").isEmpty
        rebuild()
        if let session, session.phase == .finished, outbox.contains(where: { $0.id == session.id }) == false, session.hasWork {
            outbox.append(OutboxItem(session: session, wantsHevy: saveToHevy, wantsHealth: saveToHealth))
        }
        RestActions.logSet = { [weak self] in self?.logAsPlanned() }
        RestActions.addRest = { [weak self] seconds in self?.addRest(seconds) }
        startTicking()
    }

    // MARK: Derived

    /// Routines in Hevy's folder order.
    var routines: [HevyRoutine] { Planner.ordered(cache.routines, folders: cache.folders) }

    var nextRoutine: HevyRoutine? { Planner.nextRoutine(cache.routines, folders: cache.folders, history: history) }

    /// The last workout, when it ended in the last 12 hours: what a stretch now is for.
    var recentWorkout: (title: String, exercises: [ExerciseInfo])? {
        guard let w = cache.workouts.max(by: { $0.end < $1.end }), Date().timeIntervalSince(w.end) < 12 * 3600 else { return nil }
        let exercises = w.exercises.compactMap { infos[$0.exerciseTemplateId] }
        return exercises.isEmpty ? nil : (w.title, exercises)
    }

    var selectedRoutine: HevyRoutine? { cache.routines.first { $0.id == routineId } }

    var folderTitle: (HevyRoutine) -> String? {
        { r in self.cache.folders.first { $0.id == r.folderId }?.title }
    }

    /// The whole routine's estimate in minutes (before any time limit).
    var fullMinutes: Int? {
        guard let r = selectedRoutine else { return nil }
        var o = options
        o.minutes = nil
        return Planner.plan(routine: r, infos: infos, history: history, options: o).minutes
    }

    /// This week (Monday on): workouts done, newest first.
    var thisWeek: [HevyWorkout] {
        var cal = Calendar(identifier: .iso8601)
        cal.timeZone = .current
        guard let start = cal.dateInterval(of: .weekOfYear, for: Date())?.start else { return [] }
        return history.workouts.filter { $0.start >= start }
    }

    private func rebuild() {
        infos = Dictionary(cache.templates.map { ($0.id, Classifier.info($0)) }, uniquingKeysWith: { a, _ in a })
        let pending = outbox.filter { $0.hevyId == nil && $0.session.hasWork }.map { $0.session.asHevyWorkout(id: "local-\($0.id.uuidString)") }
        history = ExerciseHistory(workouts: cache.workoutsWithRoutines + pending)
        if routineId == nil || selectedRoutine == nil { routineId = nextRoutine?.id }
        replan()
    }

    private func replan() {
        guard let r = selectedRoutine else {
            plan = nil
            return
        }
        plan = Planner.plan(routine: r, infos: infos, history: history, options: options)
    }

    // MARK: Hevy sync

    private func client() -> HevyClient? {
        if StubHevy.isOn { return HevyClient(apiKey: "stub", session: StubHevy.session()) }
        guard let key = Keychain.apiKey, !key.isEmpty else { return nil }
        return HevyClient(apiKey: key)
    }

    /// Checks the key with Hevy, keeps it, then loads everything.
    func connect(apiKey: String) async throws {
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let user = try await HevyClient(apiKey: key, session: StubHevy.isOn ? StubHevy.session() : .shared).user()
        Keychain.apiKey = key
        hasKey = true
        cache = HevyCache()
        cache.user = user
        await sync()
    }

    func disconnect() {
        Keychain.apiKey = nil
        hasKey = StubHevy.isOn
        cache = HevyCache()
        Files.write(cache, "hevy.json")
        rebuild()
    }

    /// Everything the first time, then only what changed. Also sends finished workouts waiting to go.
    func sync() async {
        guard !syncing, let client = client() else { return }
        syncing = true
        syncError = nil
        defer {
            syncing = false
            syncStatus = nil
        }
        let started = Date().addingTimeInterval(-60)
        do {
            if cache.user == nil { cache.user = try await client.user() }
            syncStatus = "Exercises…"
            cache.templates = try await client.templates()
            syncStatus = "Routines…"
            cache.folders = try await client.folders()
            cache.routines = try await client.routines()
            if let since = cache.syncedFrom {
                syncStatus = "New workouts…"
                for event in try await client.events(since: since).reversed() {
                    switch event {
                    case .updated(let w):
                        cache.workouts.removeAll { $0.id == w.id }
                        cache.workouts.append(w)
                    case .deleted(let id):
                        cache.workouts.removeAll { $0.id == id }
                    }
                }
                cache.workouts.sort { $0.start > $1.start }
            } else {
                syncStatus = "Workouts…"
                cache.workouts = try await client.workouts { page, pages in
                    Task { @MainActor in Trainer.shared.syncStatus = "Workouts: page \(page) of \(pages)…" }
                }
            }
            cache.syncedFrom = started
            cache.syncedAt = Date()
            Files.write(cache, "hevy.json")
        } catch {
            syncError = error.localizedDescription
        }
        rebuild()
        await flushOutbox()
    }

    /// Adds a program to Hevy: its folder (reused if one with the same title exists) and the
    /// routines it doesn't have yet, then syncs and makes its first day next.
    func add(_ program: Program) async throws {
        guard let client = client() else { throw HevyError.unauthorized }
        let missing = program.missing(in: cache.templates)
        guard missing.isEmpty else { throw ProgramError.missing(missing) }
        let folder: HevyFolder
        if let existing = cache.folders.first(where: { $0.title == program.title }) {
            folder = existing
        } else {
            folder = try await client.createFolder(program.title)
        }
        let have = Set(cache.routines.filter { $0.folderId == folder.id }.map(\.title))
        var first: String?
        for body in program.routines(templates: cache.templates, folderId: folder.id) where !have.contains(body.routine.title) {
            let routine = try await client.createRoutine(body)
            if first == nil { first = routine.id }
        }
        await sync()
        if let firstDay = program.days.first?.title,
           let r = cache.routines.first(where: { $0.folderId == folder.id && $0.title == firstDay }) ?? cache.routines.first(where: { $0.id == first }) {
            routineId = r.id
        }
    }

    /// Whether a program's folder already holds all its days.
    func has(_ program: Program) -> Bool {
        guard let folder = cache.folders.first(where: { $0.title == program.title }) else { return false }
        let titles = Set(cache.routines.filter { $0.folderId == folder.id }.map(\.title))
        return program.days.allSatisfy { titles.contains($0.title) }
    }

    /// Syncs if the last one is more than 15 minutes old.
    func syncIfStale() async {
        guard hasKey, (cache.syncedAt ?? .distantPast) < Date().addingTimeInterval(-15 * 60) else {
            await flushOutbox()
            return
        }
        await sync()
    }

    // MARK: Starting and ending

    func start() {
        guard let plan, session == nil else { return }
        let s = WorkoutSession(plan: plan, at: Date())
        session = s
        UIApplication.shared.isIdleTimerDisabled = true
        Task {
            _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        }
        live.start(workout: plan.title, state: liveState(s))
        changed()
        startTicking()
    }

    /// The End button: on to the summary, or, with nothing done, back to Today.
    func end() {
        mutate { $0.end(at: Date()) }
        if let s = session, s.isFinished, !s.hasWork { close() }
    }

    /// A workout just ended (last set, End, or the last exercise skipped): it goes to Hevy and Health.
    private func finished(_ s: WorkoutSession) {
        live.end()
        guard s.hasWork else { return }
        outbox.append(OutboxItem(session: s, wantsHevy: saveToHevy && hasKey, wantsHealth: saveToHealth))
        Files.write(outbox, "outbox.json")
        rebuild()
        Task { await flushOutbox() }
    }

    /// Leaves the summary (or a workout with nothing done) for Today.
    func close() {
        session = nil
        Files.write(Optional<WorkoutSession>.none, "session.json")
        UIApplication.shared.isIdleTimerDisabled = false
        live.end()
        cancelReminder()
        options = DayOptions()
        routineId = nextRoutine?.id
        replan()
    }

    // MARK: During the workout

    func startSets() { mutate { $0.startSets() } }
    func log() { mutate { $0.logCurrent(at: Date()) } }
    func undo() { mutate { $0.undoLast() } }
    func changeWeight(_ steps: Int) { mutate { $0.changeWeight(by: steps) } }
    func changeReps(_ n: Int) { mutate { $0.changeReps(by: n) } }
    func setWeight(_ kg: Double) { mutate { $0.setWeight(kg) } }
    func addRest(_ seconds: Int) { mutate { $0.addRest(seconds) } }
    func endRest() { mutate { $0.endRest() } }
    func skip(exercise: Int) {
        mutate { $0.skip(exercise: exercise, at: Date()) }
        if let s = session, s.isFinished, !s.hasWork { close() }
    }

    func swap(exercise: Int, to option: Alternatives.Option) {
        mutate { $0.swap(exercise: exercise, to: option.exercise) }
    }

    func alternatives(for exercise: Int) -> [Alternatives.Option] {
        guard let s = session, s.plan.exercises.indices.contains(exercise) else { return [] }
        return Alternatives.options(for: s.plan.exercises[exercise], infos: infos, history: history)
    }

    /// The Lock Screen's and the Action Button's "Log as planned": the next set, as planned, done.
    func logAsPlanned() {
        guard let s = session else { return }
        switch s.phase {
        case .warmup: mutate { $0.startSets(); $0.logCurrent(at: Date()) }
        case .rest, .set: mutate { $0.endRest(); $0.logCurrent(at: Date()) }
        case .cooldown, .finished: break
        }
    }

    private func mutate(_ change: (inout WorkoutSession) -> Void) {
        guard var s = session else { return }
        let wasFinished = s.isFinished
        change(&s)
        session = s
        changed()
        if !wasFinished, s.isFinished { finished(s) }
    }

    /// After every change: saved, on the Lock Screen, and the reminder for the end of the rest.
    private func changed() {
        guard let s = session else { return }
        Files.write(s, "session.json")
        switch s.phase {
        case .cooldown, .finished:
            live.end()
            cancelReminder()
        default:
            live.update(workout: s.plan.title, liveState(s))
            remind(s)
        }
    }

    private func startTicking() {
        ticker?.cancel()
        guard session != nil else { return }
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 500_000_000)
                guard let self, var s = self.session else { return }
                if s.tick(now: Date()) {
                    self.session = s
                    self.changed()
                    Haptics.restOver()
                }
            }
        }
    }

    // MARK: How you feel

    /// True when Today's feel came from Apple Health, not from you.
    var feelFromHealth: Bool {
        !pickedFeelToday && options.readiness?.feel == options.feel
    }

    private var pickedFeelToday: Bool {
        feelPickedAt.map { Calendar.current.isDateInToday($0) } ?? false
    }

    /// How you feel, picked on Today.
    func pickFeel(_ feel: DayOptions.Feel) {
        feelPickedAt = Date()
        options.feel = feel
    }

    /// Reads Apple Health (iOS asks the first time) and lets it set how you feel today, unless you
    /// picked that yourself. At most every 5 minutes.
    func refreshHealth() async {
        guard readFromHealth else { return }
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "SpotterStubHealth") {
            // The simulator has no Watch: a short night with a low HRV.
            readiness = Readiness(sleepMinutes: 344, restingHeartRate: 61, usualRestingHeartRate: 55, hrv: 38, usualHRV: 51)
            applyReadiness()
            return
        }
        #endif
        guard Health.isAvailable else { return }
        if let last = healthReadAt, Date().timeIntervalSince(last) < 5 * 60 { return }
        healthReadAt = Date()
        do {
            try await Health.authorizeReading()
        } catch {
            healthReadAt = nil
            return
        }
        readiness = await Health.readiness()
        applyReadiness()
    }

    private func applyReadiness() {
        var o = options
        o.readiness = readFromHealth ? readiness.flatMap { $0.isEmpty ? nil : $0 } : nil
        if !pickedFeelToday { o.feel = o.readiness?.feel ?? .ok }
        options = o
    }

    /// When the app comes back: catch up on a rest that ended meanwhile.
    func resume() {
        if var s = session {
            s.tick(now: Date())
            session = s
            changed()
        }
        startTicking()
    }

    // MARK: Lock Screen and reminders

    func liveState(_ s: WorkoutSession) -> RestActivityAttributes.ContentState {
        let phase: RestActivityAttributes.ContentState.Phase
        var endsAt: Date?
        switch s.phase {
        case .warmup(let until):
            phase = .bike
            endsAt = until
        case .rest(let until, _):
            phase = .rest
            endsAt = until
        default:
            phase = .set
        }
        return .init(phase: phase, endsAt: endsAt, exercise: s.currentExercise?.title ?? "Done",
                     setLabel: Self.setLabel(s), target: Self.target(s), progress: s.progress)
    }

    /// "Set 3 of 3" or "Warm-up 2 of 3" for the current step.
    static func setLabel(_ s: WorkoutSession) -> String {
        guard let step = s.current else { return "" }
        return step.kind == .warmup ? "Warm-up \(step.number) of \(step.of)" : "Set \(step.number) of \(step.of)"
    }

    /// "80 kg × 8", "24 kg each × 10", "12 reps", "45 s".
    static func target(_ s: WorkoutSession) -> String {
        guard let e = s.currentExercise else { return "" }
        return target(kind: e.kind, weight: s.weight, reps: s.reps)
    }

    static func target(kind: Kind, weight: Double, reps: Int) -> String {
        switch kind {
        case .bodyweight: "\(reps) reps"
        case .duration: "\(reps) s"
        case .cardio: "\(max(1, reps / 60)) min"
        case .assisted: "\(Format.kg(weight)) kg help × \(reps)"
        default: "\(Format.kg(weight)) \(kind.unit) × \(reps)"
        }
    }

    private func remind(_ s: WorkoutSession) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["spotter.rest"])
        let until: Date
        let title: String
        switch s.phase {
        case .warmup(let u):
            until = u
            title = "Warm-up done"
        case .rest(let u, _):
            until = u
            title = "Rest's over"
        default:
            return
        }
        guard until.timeIntervalSinceNow > 1 else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = "\(s.currentExercise?.title ?? ""), \(Self.setLabel(s).lowercased()) · \(Self.target(s))"
        content.sound = .default
        content.interruptionLevel = .timeSensitive
        center.add(UNNotificationRequest(identifier: "spotter.rest", content: content,
                                         trigger: UNTimeIntervalNotificationTrigger(timeInterval: until.timeIntervalSinceNow, repeats: false)))
    }

    private func cancelReminder() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["spotter.rest"])
    }

    // MARK: Hevy and Apple Health

    func outboxItem(for id: UUID) -> OutboxItem? { outbox.first { $0.id == id } }

    /// Sends what's waiting; keeps going without signal and tries again later.
    func flushOutbox() async {
        for i in outbox.indices where !outbox[i].isDone {
            if outbox[i].wantsHevy, outbox[i].hevyId == nil, let client = client() {
                do {
                    let saved = try await client.create(outbox[i].session.hevyWorkout(isPrivate: true))
                    outbox[i].hevyId = saved.id
                    outbox[i].hevyError = nil
                    if let routine = outbox[i].session.plan.routineId { cache.routineOf[saved.id] = routine }
                    cache.workouts.removeAll { $0.id == saved.id }
                    cache.workouts.insert(saved, at: 0)
                    Files.write(cache, "hevy.json")
                } catch {
                    outbox[i].hevyError = error.localizedDescription
                }
            }
            if outbox[i].wantsHealth, !outbox[i].healthSaved, Health.isAvailable {
                do {
                    try await Health.save(outbox[i].session)
                    outbox[i].healthSaved = true
                    outbox[i].healthError = nil
                } catch {
                    outbox[i].healthError = error.localizedDescription
                }
            }
            Files.write(outbox, "outbox.json")
        }
        // Keep the latest finished one for its summary; drop the rest once they're done.
        let latest = outbox.last?.id
        outbox.removeAll { $0.isDone && $0.id != latest && $0.id != session?.id }
        Files.write(outbox, "outbox.json")
        rebuild()
    }
}

enum Haptics {
    @MainActor static func restOver() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    @MainActor static func tap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
}

/// Starts, updates and ends the workout's Live Activity (see `RestActivityAttributes`).
@MainActor
final class RestLive {
    private var current: Activity<RestActivityAttributes>?

    func start(workout: String, state: RestActivityAttributes.ContentState) {
        end()
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        current = try? Activity.request(attributes: RestActivityAttributes(workout: workout), content: content(state))
    }

    /// Updates the Live Activity, or starts one when there's none (the workout came back after the
    /// app was closed and iOS had ended it). Starting only works while the app is in front.
    func update(workout: String, _ state: RestActivityAttributes.ContentState) {
        let activity = current ?? Activity<RestActivityAttributes>.activities.first { $0.activityState == .active }
        guard let activity else {
            // iOS refuses (quietly, here) when the app isn't in front.
            start(workout: workout, state: state)
            return
        }
        current = activity
        Task { await activity.update(content(state)) }
    }

    func end() {
        current = nil
        for activity in Activity<RestActivityAttributes>.activities {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
    }

    private func content(_ state: RestActivityAttributes.ContentState) -> ActivityContent<RestActivityAttributes.ContentState> {
        ActivityContent(state: state, staleDate: state.endsAt, relevanceScore: 100)
    }
}
