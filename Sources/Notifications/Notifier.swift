import Combine
import UserNotifications

/// Posts usage alerts and news about Menuki as macOS notifications. The banner is silent and Menuki plays the sound itself,
/// so any system sound can be chosen per account without bundling copies of them.
@MainActor
final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    static let shared = Notifier()
    /// Sends the kind of a notice when it's clicked.
    let clickedNotice = PassthroughSubject<AppNotice.Kind, Never>()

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

    /// Posts a notice unless its edition was posted before, or notifications are off.
    func post(_ notice: AppNotice) async {
        guard NotificationPreferences.load().isEnabled, !notice.isPosted(), await requestPermission() else { return }
        let content = UNMutableNotificationContent()
        content.title = notice.title
        content.body = notice.body
        // The kind as identifier: a newer edition takes the older one's place, and a click knows what it's about.
        try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: notice.kind.rawValue, content: content, trigger: nil))
        notice.markPosted()
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard let kind = AppNotice.Kind(rawValue: response.notification.request.identifier) else { return }
        await MainActor.run { clickedNotice.send(kind) }
    }

    /// Menuki lives in the menu bar and is often the active app, so banners show even then.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list])
    }
}
