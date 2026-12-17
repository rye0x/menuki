import ServiceManagement
import SwiftUI

let REFRESH_CHOICES = [(minutes: 15, title: "15 min"), (minutes: 30, title: "30 min"), (minutes: 60, title: "1 hour")]

struct GeneralPage: View {
    @AppStorage("refreshMinutes") private var refreshMinutes = DEFAULT_REFRESH_MINUTES
    @State private var launchesAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SettingsPageHeader(title: "General", subtitle: "How often Tokki checks in, and when it starts.")
            SettingsCard {
                SettingsRow(title: "Refresh", detail: "Opening the panel also refreshes. Tokki backs off when rate limited.") {
                    Picker("Refresh", selection: $refreshMinutes) {
                        ForEach(REFRESH_CHOICES, id: \.minutes) { Text($0.title).tag($0.minutes) }
                    }
                    .pickerStyle(.segmented).labelsHidden().fixedSize()
                }
                Divider()
                SettingsRow(title: "Launch at login", detail: loginError) {
                    Toggle("Launch at login", isOn: $launchesAtLogin).toggleStyle(.switch).labelsHidden()
                }
            }
        }
        .onChange(of: launchesAtLogin) { _, enabled in setLaunchAtLogin(enabled) }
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
