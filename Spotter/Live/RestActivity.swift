import ActivityKit
import AppIntents
import Foundation

/// The workout on the Lock Screen and in the Dynamic Island: the rest countdown, the set that's
/// next, and buttons to add 30 seconds or log the set as planned without unlocking. Built into
/// the app (which starts and updates it) and the widget extension (which draws it).
struct RestActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        enum Phase: String, Codable, Hashable {
            /// The bike ride at the start.
            case bike
            case rest
            /// Rest is over: doing the set.
            case set
        }

        var phase: Phase
        /// When the bike ride or the rest ends.
        var endsAt: Date?
        /// The set that's next (or under way): "Bench Press (Barbell)".
        var exercise: String
        /// "Set 3 of 3" or "Warm-up 2 of 3".
        var setLabel: String
        /// "80 kg × 8".
        var target: String
        /// Done sets out of all, 0…1.
        var progress: Double
    }

    /// "Upper A".
    var workout: String
}

/// What the Live Activity's buttons do. The app sets these when it starts; iOS runs the
/// buttons' intents in the app, starting it in the background if it isn't running.
@MainActor
enum RestActions {
    static var logSet: (@MainActor () async -> Void)?
    static var addRest: (@MainActor (Int) async -> Void)?
}

struct LogSetIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Log the Set as Planned"
    static let isDiscoverable = false

    @MainActor
    func perform() async throws -> some IntentResult {
        await RestActions.logSet?()
        return .result()
    }
}

struct AddRestIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Add 30 Seconds of Rest"
    static let isDiscoverable = false

    @MainActor
    func perform() async throws -> some IntentResult {
        await RestActions.addRest?(30)
        return .result()
    }
}
