import SwiftUI
import UserNotifications

/// When this install of Spotter stops opening. An app installed with a free Apple developer
/// account is signed for 7 days, and the date is in the provisioning profile inside the app. The
/// Mac renews it (scripts/install-spotter.sh --auto-renew on) only while Xcode is signed in and
/// the phone is within reach, so Spotter warns ahead of time: notifications 2 days, 1 day and 3
/// hours before, and a notice in its last 3 days. (The same as Lex's.)
enum InstallExpiry {
    /// Nil in the Simulator and for builds without a profile.
    static let date: Date? = {
        #if DEBUG
        // Test support: -SpotterFakeExpiryHours 30 pretends the install ends in 30 hours.
        let hours = UserDefaults.standard.double(forKey: "SpotterFakeExpiryHours")
        if hours != 0 { return Date().addingTimeInterval(hours * 3600) }
        #endif
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url),
              let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex),
              let plist = try? PropertyListSerialization.propertyList(from: data[start.lowerBound..<end.upperBound], format: nil) as? [String: Any]
        else { return nil }
        return plist["ExpirationDate"] as? Date
    }()

    static var endsSoon: Bool {
        guard let date else { return false }
        return date.timeIntervalSinceNow < 3 * 86400
    }

    /// "today at 10:46", "tomorrow at 10:46", "on Saturday at 10:46".
    static func when(_ date: Date, relative: Bool = true) -> String {
        let time = date.formatted(date: .omitted, time: .shortened)
        if relative, Calendar.current.isDateInToday(date) { return "today at \(time)" }
        if relative, Calendar.current.isDateInTomorrow(date) { return "tomorrow at \(time)" }
        return "on \(date.formatted(.dateTime.weekday(.wide))) at \(time)"
    }

    static func scheduleReminders() async {
        guard let date else { return }
        let center = UNUserNotificationCenter.current()
        let reminders: [(id: String, before: TimeInterval)] = [("spotter.expiry.2d", 2 * 86400), ("spotter.expiry.1d", 86400), ("spotter.expiry.3h", 3 * 3600)]
        center.removePendingNotificationRequests(withIdentifiers: reminders.map(\.id))
        guard date.timeIntervalSinceNow > 0, (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return }
        for reminder in reminders {
            let fire = date.addingTimeInterval(-reminder.before).timeIntervalSinceNow
            guard fire > 0 else { continue }
            let content = UNMutableNotificationContent()
            content.title = "Spotter needs renewing"
            content.body = "Spotter stops opening \(when(date, relative: false)). Connect your iPhone to your Mac, with Xcode signed in, so it can renew Spotter."
            content.sound = .default
            try? await center.add(UNNotificationRequest(identifier: reminder.id, content: content,
                                                        trigger: UNTimeIntervalNotificationTrigger(timeInterval: fire, repeats: false)))
        }
    }
}

struct ExpiryBanner: View {
    let date: Date

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "clock.badge.exclamationmark").foregroundStyle(.orange)
            Text("Spotter stops opening \(InstallExpiry.when(date)). Connect your iPhone to your Mac to renew it.")
                .lineLimit(2)
                .minimumScaleFactor(0.85)
        }
        .font(.footnote.weight(.semibold))
        .padding(.horizontal, 14)
    }
}
