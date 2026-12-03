import SpotterCore
import SwiftUI
import UserNotifications

/// Spotter: a personal trainer for the gym. It plans today's session from your Hevy routines and
/// history, takes you through it set by set with a 3D demo of each movement, keeps the rest
/// timer on the Lock Screen, and saves the workout to Hevy and Apple Health.
@main
struct SpotterApp: App {
    @State private var trainer = Trainer.shared
    @Environment(\.scenePhase) private var scenePhase
    private let notifications = ForegroundNotifications()

    init() {
        UNUserNotificationCenter.current().delegate = notifications
        // Hevy's exercise pictures, kept between launches.
        URLCache.shared = URLCache(memoryCapacity: 16 << 20, diskCapacity: 120 << 20)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(trainer)
                .task {
                    trainer.resume()
                    await trainer.syncIfStale()
                    await InstallExpiry.scheduleReminders()
                }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            trainer.resume()
            Task {
                await trainer.refreshHealth()
                await trainer.syncIfStale()
            }
        }
    }
}

/// The app shows its own rest timer and buzz when it's in front, so the reminder banner isn't needed then.
final class ForegroundNotifications: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        notification.request.identifier == "spotter.rest" ? [] : [.banner, .sound]
    }
}

struct RootView: View {
    @Environment(Trainer.self) private var trainer
    @State private var tab = "today"

    var body: some View {
        // Read here, in the body, so SwiftUI notices when a workout starts or ends.
        let working = trainer.session != nil
        TabView(selection: $tab) {
            Tab("Today", systemImage: "dumbbell", value: "today") { TodayView(openSettings: { tab = "settings" }) }
            Tab("Week", systemImage: "chart.bar", value: "week") { WeekView() }
            Tab("Library", systemImage: "square.grid.2x2", value: "library") { LibraryView() }
            Tab("Settings", systemImage: "gearshape", value: "settings") { SettingsView() }
        }
        .modifier(ExpiryAccessory())
        .fullScreenCover(isPresented: Binding(get: { working }, set: { _ in })) {
            WorkoutView().environment(trainer)
        }
    }
}

/// The renewal notice over the tab bar in the install's last days.
struct ExpiryAccessory: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.1, *) {
            content.tabViewBottomAccessory(isEnabled: InstallExpiry.endsSoon) {
                if let date = InstallExpiry.date { ExpiryBanner(date: date) }
            }
        } else {
            content
        }
    }
}
