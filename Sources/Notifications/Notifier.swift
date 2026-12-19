import UserNotifications

/// Posts usage alerts as macOS notifications. The banner is silent and Menuki plays the sound itself,
/// so any system sound can be chosen per account without bundling copies of them.
@MainActor
final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    static let shared = Notifier()

    /// Notifications need an app bundle; demo mode and the test runner never post.
    private var canPost: Bool { !Demo.isEnabled && Bundle.main.bundleIdentifier != nil }

    /// At launch: shows banners while Menuki is active, and asks for permission if alerts are on.
    func start() {
        guard canPost else { return }
        UNUserNotificationCenter.current().delegate = self
        guard NotificationPreferences.load().isEnabled else { return }
        Task { _ = await requestPermission() }
    }

    /// Asks macOS once; later calls return the user's answer. False when notifications are off for Menuki.
    func requestPermission() async -> Bool {
        guard canPost else { return false }
        return (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert])) ?? false
    }

    func post(_ alerts: [UsageAlert], for account: AccountConfig) {
        let preferences = NotificationPreferences.load()
        guard canPost, preferences.isEnabled, !alerts.isEmpty else { return }
        for alert in alerts {
            let text = alertText(alert, accountName: account.name)
            let content = UNMutableNotificationContent()
            content.title = text.title
            content.body = text.body
            content.threadIdentifier = account.id.uuidString
            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
        }
        playSound(named: preferences.sound(for: account))
    }

    /// Menuki lives in the menu bar and is often the active app, so banners show even then.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list])
    }
}
