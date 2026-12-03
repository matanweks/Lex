import Foundation
import Security
import SpotterCore

/// What Spotter keeps from Hevy, so it works offline in a basement gym.
struct HevyCache: Codable {
    var user: HevyUser?
    var templates: [HevyTemplate] = []
    var folders: [HevyFolder] = []
    var routines: [HevyRoutine] = []
    /// Newest first.
    var workouts: [HevyWorkout] = []
    /// When the last full or incremental sync started (the next one asks for changes since then).
    var syncedFrom: Date?
    var syncedAt: Date?
    /// The routine of each workout Spotter saved: Hevy's API takes no routine when creating one.
    var routineOf: [String: String] = [:]

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        user = try c.decodeIfPresent(HevyUser.self, forKey: .user)
        templates = try c.decodeIfPresent([HevyTemplate].self, forKey: .templates) ?? []
        folders = try c.decodeIfPresent([HevyFolder].self, forKey: .folders) ?? []
        routines = try c.decodeIfPresent([HevyRoutine].self, forKey: .routines) ?? []
        workouts = try c.decodeIfPresent([HevyWorkout].self, forKey: .workouts) ?? []
        syncedFrom = try c.decodeIfPresent(Date.self, forKey: .syncedFrom)
        syncedAt = try c.decodeIfPresent(Date.self, forKey: .syncedAt)
        routineOf = try c.decodeIfPresent([String: String].self, forKey: .routineOf) ?? [:]
    }

    /// Workouts with their routine filled in where Hevy left it out: from what Spotter saved, or
    /// a routine with the same title ("Upper A", "Upper A · no weights").
    var workoutsWithRoutines: [HevyWorkout] {
        workouts.map { w in
            guard w.routineId == nil else { return w }
            var w = w
            let title = w.title.components(separatedBy: " · ").first ?? w.title
            w.routineId = routineOf[w.id] ?? routines.first { $0.title == title }?.id
            return w
        }
    }
}

/// A finished workout on its way to Hevy and Apple Health. Kept until both are done, so nothing
/// is lost without signal and nothing is sent twice.
struct OutboxItem: Codable, Identifiable {
    var id: UUID { session.id }
    var session: WorkoutSession
    var wantsHevy: Bool
    var wantsHealth: Bool
    var hevyId: String?
    var hevyError: String?
    var healthSaved = false
    var healthError: String?

    var isDone: Bool { (!wantsHevy || hevyId != nil) && (!wantsHealth || healthSaved) }
}

/// JSON files in Application Support/Spotter.
enum Files {
    static let folder: URL = {
        let url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Spotter", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }()

    static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }()

    static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    static func read<T: Decodable>(_ type: T.Type, _ name: String) -> T? {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent(name)) else { return nil }
        return try? decoder.decode(T.self, from: data)
    }

    static func write<T: Encodable>(_ value: T?, _ name: String) {
        let url = folder.appendingPathComponent(name)
        guard let value else {
            try? FileManager.default.removeItem(at: url)
            return
        }
        guard let data = try? encoder.encode(value) else { return }
        try? data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}

/// The Hevy API key, in the Keychain.
enum Keychain {
    private static let service = "dev.lex.spotter"
    private static let account = "hevy-api-key"

    static var apiKey: String? {
        get {
            var item: CFTypeRef?
            let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                                        kSecAttrAccount as String: account, kSecReturnData as String: true]
            guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess, let data = item as? Data else { return nil }
            return String(data: data, encoding: .utf8)
        }
        set {
            let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: account]
            SecItemDelete(query as CFDictionary)
            guard let newValue, !newValue.isEmpty else { return }
            var add = query
            add[kSecValueData as String] = Data(newValue.utf8)
            add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            SecItemAdd(add as CFDictionary, nil)
        }
    }
}
