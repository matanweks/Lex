import Foundation

public enum HevyError: LocalizedError, Equatable {
    case unauthorized
    case http(Int, String)
    case badResponse(String)

    public var errorDescription: String? {
        switch self {
        case .unauthorized: "Hevy didn't accept the API key. Copy it again from developers.hevy.com/api-key (it needs Hevy Pro)."
        case .http(let status, let body): "Hevy answered \(status)\(body.isEmpty ? "" : ": \(body.prefix(160))")"
        case .badResponse(let what): "Hevy sent something unexpected (\(what))."
        }
    }
}

/// Hevy's public API (Pro accounts): https://api.hevyapp.com with the key in the `api-key` header.
/// Lists come in pages: 10 workouts, routines or folders a page, 100 exercises.
public struct HevyClient: Sendable {
    public static let base = URL(string: "https://api.hevyapp.com")!

    public let apiKey: String
    public let session: URLSession

    public init(apiKey: String, session: URLSession = .shared) {
        self.apiKey = apiKey
        self.session = session
    }

    public static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return d
    }()

    public static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.keyEncodingStrategy = .convertToSnakeCase
        e.outputFormatting = [.sortedKeys]
        return e
    }()

    // MARK: Reading

    public func user() async throws -> HevyUser {
        try await get(HevyUserResponse.self, "/v1/user/info").data
    }

    public func workoutCount() async throws -> Int {
        try await get(HevyCountResponse.self, "/v1/workouts/count").workoutCount
    }

    public func templates() async throws -> [HevyTemplate] {
        try await all(pageSize: 100) { page in
            let p = try await get(HevyTemplatesPage.self, "/v1/exercise_templates", query: page)
            return (p.exerciseTemplates, p.pageCount)
        }
    }

    public func routines() async throws -> [HevyRoutine] {
        try await all(pageSize: 10) { page in
            let p = try await get(HevyRoutinesPage.self, "/v1/routines", query: page)
            return (p.routines, p.pageCount)
        }
    }

    public func folders() async throws -> [HevyFolder] {
        try await all(pageSize: 10) { page in
            let p = try await get(HevyFoldersPage.self, "/v1/routine_folders", query: page)
            return (p.routineFolders, p.pageCount)
        }
    }

    /// Every workout on the account, newest first. `progress` gets (pages done, page count).
    public func workouts(progress: @Sendable (Int, Int) -> Void = { _, _ in }) async throws -> [HevyWorkout] {
        try await all(pageSize: 10) { page in
            let p = try await get(HevyWorkoutsPage.self, "/v1/workouts", query: page)
            progress(p.page, p.pageCount)
            return (p.workouts, p.pageCount)
        }
    }

    /// Workouts updated or deleted since `since`, newest first.
    public func events(since: Date) async throws -> [HevyWorkoutEvent] {
        let sinceItem = URLQueryItem(name: "since", value: HevyDate.string(since))
        return try await all(pageSize: 10) { page in
            let p = try await get(HevyEventsPage.self, "/v1/workouts/events", query: page + [sinceItem])
            return (p.events, p.pageCount)
        }
    }

    // MARK: Writing

    /// Saves a finished workout. Returns it as Hevy stored it (with its id).
    public func create(_ workout: HevyNewWorkout) async throws -> HevyWorkout {
        let data = try await send("POST", "/v1/workouts", body: try Self.encoder.encode(workout))
        // The spec returns {"workout": [Workout]}; accept a single object too.
        struct Many: Decodable { var workout: [HevyWorkout] }
        struct One: Decodable { var workout: HevyWorkout }
        if let many = try? Self.decoder.decode(Many.self, from: data), let first = many.workout.first { return first }
        if let one = try? Self.decoder.decode(One.self, from: data) { return one.workout }
        if let bare = try? Self.decoder.decode(HevyWorkout.self, from: data) { return bare }
        throw HevyError.badResponse("no workout in the answer to POST /v1/workouts")
    }

    /// Makes a routine folder (Hevy puts it first in the list).
    public func createFolder(_ title: String) async throws -> HevyFolder {
        let data = try await send("POST", "/v1/routine_folders", body: try Self.encoder.encode(HevyNewFolder(title: title)))
        struct Wrapped: Decodable { var routineFolder: HevyFolder }
        if let w = try? Self.decoder.decode(Wrapped.self, from: data) { return w.routineFolder }
        if let bare = try? Self.decoder.decode(HevyFolder.self, from: data) { return bare }
        throw HevyError.badResponse("no folder in the answer to POST /v1/routine_folders")
    }

    /// Makes a routine. Returns it as Hevy stored it.
    public func createRoutine(_ routine: HevyNewRoutine) async throws -> HevyRoutine {
        let data = try await send("POST", "/v1/routines", body: try Self.encoder.encode(routine))
        // The spec returns {"routine": Routine}; accept a one-element array or a bare routine too.
        struct One: Decodable { var routine: HevyRoutine }
        struct Many: Decodable { var routine: [HevyRoutine] }
        if let one = try? Self.decoder.decode(One.self, from: data) { return one.routine }
        if let many = try? Self.decoder.decode(Many.self, from: data), let first = many.routine.first { return first }
        if let bare = try? Self.decoder.decode(HevyRoutine.self, from: data) { return bare }
        throw HevyError.badResponse("no routine in the answer to POST /v1/routines")
    }

    // MARK: Plumbing

    private func all<Item>(pageSize: Int, _ fetch: ([URLQueryItem]) async throws -> ([Item], Int)) async throws -> [Item] {
        var items: [Item] = []
        var page = 1
        while true {
            let (batch, pageCount) = try await fetch([URLQueryItem(name: "page", value: String(page)), URLQueryItem(name: "pageSize", value: String(pageSize))])
            items += batch
            if page >= pageCount || batch.isEmpty { return items }
            page += 1
        }
    }

    private func get<T: Decodable>(_ type: T.Type, _ path: String, query: [URLQueryItem] = []) async throws -> T {
        let data = try await send("GET", path, query: query)
        do {
            return try Self.decoder.decode(T.self, from: data)
        } catch {
            throw HevyError.badResponse("\(path): \(error)")
        }
    }

    private func send(_ method: String, _ path: String, query: [URLQueryItem] = [], body: Data? = nil) async throws -> Data {
        var components = URLComponents(url: Self.base.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        if !query.isEmpty { components.queryItems = query }
        var request = URLRequest(url: components.url!, timeoutInterval: 30)
        request.httpMethod = method
        request.setValue(apiKey, forHTTPHeaderField: "api-key")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        // A few tries when Hevy asks to slow down.
        for attempt in 0..<4 {
            let (data, response) = try await session.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            switch status {
            case 200..<300: return data
            case 401, 403: throw HevyError.unauthorized
            case 429 where attempt < 3: try await Task.sleep(nanoseconds: UInt64(1 + attempt) * 2_000_000_000)
            default: throw HevyError.http(status, String(decoding: data, as: UTF8.self))
            }
        }
        throw HevyError.http(429, "")
    }
}
