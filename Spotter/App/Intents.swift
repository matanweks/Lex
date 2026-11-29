import AppIntents
import Foundation

/// For the Action Button (Settings › Action Button › Shortcut › Spotter › Log Set): logs the next
/// set as planned without unlocking or opening the app.
struct LogNextSetIntent: AppIntent {
    static let title: LocalizedStringResource = "Log Set"
    static let description = IntentDescription("Logs the next set of your Spotter workout as planned and starts the rest.")
    static let openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let trainer = Trainer.shared
        guard let s = trainer.session, s.current != nil else {
            return .result(dialog: "No workout is running in Spotter.")
        }
        let what = "\(s.currentExercise?.title ?? "Set"), \(Trainer.setLabel(s).lowercased()) · \(Trainer.target(s))"
        trainer.logAsPlanned()
        return .result(dialog: "Logged \(what).")
    }
}

struct SpotterShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: LogNextSetIntent(), phrases: ["Log a set in \(.applicationName)", "Log my set in \(.applicationName)"],
                    shortTitle: "Log Set", systemImageName: "checkmark.circle")
    }
}
