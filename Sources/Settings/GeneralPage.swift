import ServiceManagement
import SwiftUI

let REFRESH_CHOICES = [(minutes: 15, title: "15 min"), (minutes: 30, title: "30 min"), (minutes: 60, title: "1 hour")]

struct GeneralPage: View {
    @AppStorage("refreshMinutes") private var refreshMinutes = DEFAULT_REFRESH_MINUTES
    @AppStorage(CHECKS_FOR_UPDATES_KEY) private var checksForUpdates = true
    @State private var launchesAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SettingsPageHeader(title: "General", subtitle: "How often Menuki checks in, when it starts, and updates.")
            SettingsCard {
                SettingsRow(title: "Refresh") {
                    Picker("Refresh", selection: $refreshMinutes) {
                        ForEach(REFRESH_CHOICES, id: \.minutes) { Text($0.title).tag($0.minutes) }
                    }
                    .pickerStyle(.segmented).labelsHidden().fixedSize()
                }
                Divider()
                SettingsRow(title: "Launch at login", detail: loginError) {
                    Toggle("Launch at login", isOn: $launchesAtLogin).toggleStyle(.switch).labelsHidden()
                }
                Divider()
                SettingsRow(title: "Check for updates", detail: "Once a day, Menuki asks GitHub for its latest version and tells you when there's a new one.") {
                    Toggle("Check for updates", isOn: $checksForUpdates).toggleStyle(.switch).labelsHidden()
                }
            }
        }
        .onChange(of: launchesAtLogin) { _, enabled in setLaunchAtLogin(enabled) }
        .onChange(of: checksForUpdates) { _, _ in Task { await UpdateChecker.shared.checkIfDue() } }
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginError = nil
        } catch {
            loginError = "Couldn't change the login item: \(error.localizedDescription)"
        }
    }
}
