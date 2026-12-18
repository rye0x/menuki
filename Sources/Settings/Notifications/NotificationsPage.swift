import SwiftUI

let NOTIFICATION_SETTINGS_URL = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")!

struct NotificationsPage: View {
    @ObservedObject var accounts: AccountsStore
    @AppStorage(NOTIFICATIONS_ENABLED_KEY) private var isEnabled = true
    @AppStorage(NOTIFY_WARN_AT_KEY) private var warnAtPercent = DEFAULT_WARN_AT_PERCENT
    @AppStorage(NOTIFY_RESETS_KEY) private var notifiesResets = true
    @AppStorage(NOTIFICATION_SOUND_KEY) private var defaultSound = DEFAULT_NOTIFICATION_SOUND
    @State private var isBlockedByMacOS = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SettingsPageHeader(title: "Notifications", subtitle: "A heads-up before you run out, and when a limit resets.")
            SettingsCard {
                SettingsRow(title: "Notify me", detail: isBlockedByMacOS ? "Notifications are off for Tokki in System Settings." : nil) {
                    if isBlockedByMacOS { Link("Open System Settings", destination: NOTIFICATION_SETTINGS_URL).font(.system(size: 11)) }
                    Toggle("Notify me", isOn: $isEnabled).toggleStyle(.switch).labelsHidden()
                }
                Divider()
                alertRows.disabled(!isEnabled)
            }
            SectionLabel(text: "Sound per account")
            SettingsCard { accountSounds }.disabled(!isEnabled)
        }
        .task(id: isEnabled) { await checkPermission() }
    }

    @ViewBuilder private var alertRows: some View {
        SettingsRow(title: "Warn at", detail: "Once per limit, when it crosses this line and again at 100%.") {
            Picker("Warn at", selection: $warnAtPercent) {
                ForEach(WARN_AT_CHOICES, id: \.self) { Text("\($0)%").tag($0) }
            }
            .pickerStyle(.segmented).labelsHidden().fixedSize()
        }
        Divider()
        SettingsRow(title: "When a limit resets", detail: "Only after you came close to it.") {
            Toggle("When a limit resets", isOn: $notifiesResets).toggleStyle(.switch).labelsHidden()
        }
        Divider()
        SettingsRow(title: "Sound", detail: "Every account uses this unless you pick its own below.") {
            SoundPicker(title: "Sound", selection: $defaultSound)
        }
    }

    @ViewBuilder private var accountSounds: some View {
        if accounts.accounts.isEmpty {
            Text("No accounts yet.").font(.system(size: 12)).foregroundStyle(.secondary)
        }
        ForEach(accounts.accounts) { account in
            if account.id != accounts.accounts.first?.id { Divider() }
            HStack(spacing: 10) {
                AccountBadge(account: account, size: 22)
                Text(account.name).font(.system(size: 12.5, weight: .medium)).lineLimit(1)
                Spacer(minLength: 8)
                AccountSoundPicker(selection: soundBinding(for: account.id), defaultSound: defaultSound)
            }
        }
    }

    private func soundBinding(for id: AccountConfig.ID) -> Binding<String?> {
        Binding(
            get: { accounts.accounts.first { $0.id == id }?.notificationSound },
            set: { sound in
                guard let index = accounts.accounts.firstIndex(where: { $0.id == id }) else { return }
                accounts.accounts[index].notificationSound = sound
            })
    }

    /// Turning notifications on asks macOS; a refusal is shown with a way to fix it.
    private func checkPermission() async {
        guard isEnabled, !Demo.isEnabled else { isBlockedByMacOS = false; return }
        isBlockedByMacOS = await !Notifier.shared.requestPermission()
    }
}

/// A sound menu with a button to hear the choice. Choosing a sound also plays it.
struct SoundPicker: View {
    let title: String
    @Binding var selection: String

    var body: some View {
        HStack(spacing: 6) {
            Picker(title, selection: $selection) {
                ForEach(SOUND_CHOICES, id: \.self) { Text($0).tag($0) }
            }
            .labelsHidden().fixedSize()
            PreviewSoundButton(sound: selection)
        }
        .onChange(of: selection) { _, sound in playSound(named: sound) }
    }
}

/// Like SoundPicker, with "Default" first: nil follows the default sound.
struct AccountSoundPicker: View {
    @Binding var selection: String?
    let defaultSound: String

    var body: some View {
        HStack(spacing: 6) {
            Picker("Sound", selection: $selection) {
                Text("Default (\(defaultSound))").tag(String?.none)
                Divider()
                ForEach(SOUND_CHOICES, id: \.self) { Text($0).tag(String?.some($0)) }
            }
            .labelsHidden().fixedSize()
            PreviewSoundButton(sound: selection ?? defaultSound)
        }
        .onChange(of: selection) { _, sound in playSound(named: sound ?? defaultSound) }
    }
}

struct PreviewSoundButton: View {
    let sound: String

    var body: some View {
        Button { playSound(named: sound) } label: { Image(systemName: "speaker.wave.2") }
            .buttonStyle(.borderless)
            .disabled(sound == SILENT_SOUND)
            .help("Play \(sound)")
            .accessibilityLabel("Play \(sound)")
    }
}
