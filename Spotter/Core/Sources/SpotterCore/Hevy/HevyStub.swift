import Foundation

/// A pretend Hevy API serving `SampleData`, for tests and the simulator (launch argument
/// -SpotterStubHevy YES), so nothing ever reaches a real account. Pages like the real API, and
/// keeps what's posted (`posted`) so tests can check it.
public final class HevyStub: @unchecked Sendable {
    public private(set) var data: SampleData
    /// Bodies of POST /v1/workouts, as sent.
    public private(set) var posted: [Data] = []
    private let lock = NSLock()

    public init(now: Date = Date()) {
        data = SampleData(now: now)
    }

    /// The status and JSON body Hevy would answer.
    public func respond(method: String, url: URL, apiKey: String?, body: Data?) -> (Int, Data) {
        lock.lock()
        defer { lock.unlock() }
        guard let apiKey, !apiKey.isEmpty, apiKey != "bad-key" else { return (401, Data(#"{"error":"Unauthorized"}"#.utf8)) }
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func q(_ name: String) -> String? { items.first { $0.name == name }?.value }
        let page = Int(q("page") ?? "1") ?? 1
        let enc = HevyClient.encoder

        func paged<T: Encodable>(_ all: [T], size: Int, key: String) -> (Int, Data) {
            let pageSize = Int(q("pageSize") ?? "\(size)") ?? size
            guard pageSize >= 1, pageSize <= size else { return (400, Data(#"{"error":"Invalid page size"}"#.utf8)) }
            let pageCount = max(1, Int((Double(all.count) / Double(pageSize)).rounded(.up)))
            let slice = Array(all.dropFirst((page - 1) * pageSize).prefix(pageSize))
            let items = (try? enc.encode(slice)).flatMap { String(data: $0, encoding: .utf8) } ?? "[]"
            return (200, Data(#"{"page":\#(page),"page_count":\#(pageCount),"\#(key)":\#(items)}"#.utf8))
        }

        switch (method, url.path) {
        case ("GET", "/v1/user/info"):
            return (200, Data(#"{"data":\#(String(decoding: (try? enc.encode(data.user)) ?? Data(), as: UTF8.self))}"#.utf8))
        case ("GET", "/v1/workouts/count"):
            return (200, Data(#"{"workout_count":\#(data.workouts.count)}"#.utf8))
        case ("GET", "/v1/workouts"):
            return paged(data.workouts, size: 10, key: "workouts")
        case ("GET", "/v1/workouts/events"):
            let since = q("since").flatMap(HevyDate.parse) ?? .distantPast
            let changed = data.workouts.filter { ($0.updatedAt.flatMap(HevyDate.parse) ?? $0.start) > since }.map { HevyWorkoutEvent.updated($0) }
            return paged(changed, size: 10, key: "events")
        case ("GET", "/v1/routines"):
            return paged(data.routines, size: 10, key: "routines")
        case ("GET", "/v1/routine_folders"):
            return paged(data.folders, size: 10, key: "routine_folders")
        case ("GET", "/v1/exercise_templates"):
            return paged(data.templates, size: 100, key: "exercise_templates")
        case ("POST", "/v1/workouts"):
            guard let body, let new = try? HevyClient.decoder.decode(HevyNewWorkout.self, from: body) else {
                return (400, Data(#"{"error":"Invalid workout"}"#.utf8))
            }
            posted.append(body)
            let w = new.workout
            let stored = HevyWorkout(
                id: "posted-\(posted.count)", title: w.title, routineId: nil, description: w.description, startTime: w.startTime, endTime: w.endTime,
                updatedAt: HevyDate.string(Date()), createdAt: HevyDate.string(Date()),
                exercises: w.exercises.enumerated().map { i, x in
                    let title = data.templates.first { $0.id == x.exerciseTemplateId }?.title ?? x.exerciseTemplateId
                    return HevyExercise(index: i, title: title, exerciseTemplateId: x.exerciseTemplateId, supersetId: x.supersetId,
                                        sets: x.sets.enumerated().map { n, s in
                                            HevySet(index: n, type: s.type, weightKg: s.weightKg, reps: s.reps, durationSeconds: s.durationSeconds.map(Double.init))
                                        })
                })
            data.workouts.insert(stored, at: 0)
            let json = String(decoding: (try? enc.encode([stored])) ?? Data(), as: UTF8.self)
            return (201, Data(#"{"workout":\#(json)}"#.utf8))
        default:
            return (404, Data(#"{"error":"Not found"}"#.utf8))
        }
    }
}
