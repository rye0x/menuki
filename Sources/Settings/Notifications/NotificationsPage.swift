import SwiftUI
import UniformTypeIdentifiers

let NOTIFICATION_SETTINGS_URL = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")!

struct NotificationsPage: View {
    @ObservedObject var accounts: AccountsStore
    @AppStorage(NOTIFICATIONS_ENABLED_KEY) private var isEnabled = true
    @AppStorage(NOTIFY_WARN_AT_KEY) private var warnAtPercent = DEFAULT_WARN_AT_PERCENT
    /// Starts from the saved choice, which may still be the pre-0.2.4 on/off switch.
    @AppStorage(NOTIFY_REFILL_KEY) private var refill = NotificationPreferences.load().refill
    @AppStorage(NOTIFICATION_SOUND_KEY) private var defaultSound = DEFAULT_NOTIFICATION_SOUND
    @State private var isBlockedByMacOS = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SettingsPageHeader(title: "Notifications", subtitle: "A heads-up before you run out, and when your usage refills.")
            SettingsCard {
                SettingsRow(title: "Notify me", detail: isBlockedByMacOS ? "Notifications are off for Menuki in System Settings." : nil) {
                    if isBlockedByMacOS { Link("Open System Settings", destination: NOTIFICATION_SETTINGS_URL).font(.system(size: 11)) }
                    Toggle("Notify me", isOn: $isEnabled).toggleStyle(.switch).labelsHidden()
                }
                Divider()
                alertRows.disabled(!isEnabled)
            }
            SectionLabel(text: "Per account")
            SettingsCard { accountRows }.disabled(!isEnabled)
        }
        .task(id: isEnabled) { await checkPermission() }
    }

    @ViewBuilder private var alertRows: some View {
        SettingsRow(title: "Warn at", detail: "Once per limit, when it crosses this line and again at 100%.") {
            Picker("Warn at", selection: $warnAtPercent) {
                ForEach(WARN_AT_CHOICES, id: \.self) { Text("\($0)%").tag($0) }
            }
            .pickerStyle(.segmented).labelsHidden().frame(width: SETTINGS_CONTROL_WIDTH)
        }
        Divider()
        SettingsRow(title: "When usage refills", detail: "A limit resets and its tokens are back. A close call means it had passed the warning line.") {
            Picker("When usage refills", selection: $refill) {
                ForEach(RefillAlert.allCases) { Text($0.title).tag($0) }
            }
            .labelsHidden().frame(width: SETTINGS_CONTROL_WIDTH)
        }
        Divider()
        SettingsRow(title: "Sound", detail: "Every account uses this unless you pick its own below.") {
            SoundMenu(selection: Binding(get: { defaultSound }, set: { if let sound = $0 { defaultSound = sound } }),
                      defaultSound: nil)
        }
    }

    /// Each account can pick its own refill alert and sound; "Default" follows the choices above.
    @ViewBuilder private var accountRows: some View {
        if accounts.accounts.isEmpty {
            Text("No accounts yet.").font(.system(size: 12)).foregroundStyle(.secondary)
        }
        ForEach(accounts.accounts) { account in
            if account.id != accounts.accounts.first?.id { Divider() }
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    AccountBadge(account: account, size: 22)
                    Text(account.name).font(.system(size: 12.5, weight: .medium)).lineLimit(1)
                }
                accountField("Refills") {
                    AccountRefillPicker(selection: binding(\.refillAlert, for: account.id), defaultRefill: refill)
                }
                accountField("Sound") {
                    SoundMenu(selection: binding(\.notificationSound, for: account.id), defaultSound: defaultSound)
                }
            }
        }
    }

    private func accountField<Control: View>(_ title: String, @ViewBuilder control: () -> Control) -> some View {
        HStack {
            Text(title).font(.system(size: 12)).foregroundStyle(.secondary)
            Spacer(minLength: 8)
            control()
        }
        .padding(.leading, ACCOUNT_FIELD_INDENT)
    }

    /// Reads and writes one setting of one account, by id, so reordering accounts can't mix them up.
    private func binding<Value>(_ setting: WritableKeyPath<AccountConfig, Value?>, for id: AccountConfig.ID) -> Binding<Value?> {
        Binding(
            get: { accounts.accounts.first { $0.id == id }?[keyPath: setting] },
            set: { value in
                guard let index = accounts.accounts.firstIndex(where: { $0.id == id }) else { return }
                accounts.accounts[index][keyPath: setting] = value
            })
    }

    /// Turning notifications on asks macOS; a refusal is shown with a way to fix it.
    private func checkPermission() async {
        guard isEnabled, !Demo.isEnabled else { isBlockedByMacOS = false; return }
        isBlockedByMacOS = await !Notifier.shared.requestPermission()
    }
}

/// Lines the per-account controls up under the account's name, past its badge.
let ACCOUNT_FIELD_INDENT: CGFloat = 32

/// The refill choices with "Default" first: nil follows the choice for every account.
struct AccountRefillPicker: View {
    @Binding var selection: RefillAlert?
    let defaultRefill: RefillAlert

    var body: some View {
        Picker("Refills", selection: $selection) {
            Text("Default (\(defaultRefill.title))").tag(RefillAlert?.none)
            Divider()
            ForEach(RefillAlert.allCases) { Text($0.title).tag(RefillAlert?.some($0)) }
        }
        .labelsHidden().frame(width: SETTINGS_CONTROL_WIDTH)
    }
}

/// Every menu on the page has this width, so they line up in one column.
let SETTINGS_CONTROL_WIDTH: CGFloat = 220
private let DEFAULT_SOUND_TAG = "\u{0}default"
private let ADD_SOUND_TAG = "\u{0}add"

/// The sound menu: Menuki's sounds, the Mac's, the user's own, and "Add Sound…" to pick a file.
/// With `defaultSound`, "Default" comes first and stands for nil. Choosing a sound plays it,
/// and the speaker button plays it again.
struct SoundMenu: View {
    @Binding var selection: String?
    let defaultSound: String?
    @ObservedObject private var library = SoundLibrary.shared
    @State private var importError: String?

    private var sound: String { selection ?? defaultSound ?? DEFAULT_NOTIFICATION_SOUND }

    var body: some View {
        HStack(spacing: 6) {
            PreviewSoundButton(sound: sound)
            Picker("Sound", selection: menuSelection) {
                if let defaultSound {
                    Text("Default (\(defaultSound))").tag(DEFAULT_SOUND_TAG)
                    Divider()
                }
                Text(SILENT_SOUND).tag(SILENT_SOUND)
                Section("Menuki") { ForEach(MENUKI_SOUNDS, id: \.self) { Text($0).tag($0) } }
                Section("Mac") { ForEach(SYSTEM_SOUNDS, id: \.self) { Text($0).tag($0) } }
                if !library.customSounds.isEmpty {
                    Section("Yours") { ForEach(library.customSounds, id: \.self) { Text($0).tag($0) } }
                }
                Divider()
                Text("Add Sound…").tag(ADD_SOUND_TAG)
            }
            .labelsHidden().frame(width: SETTINGS_CONTROL_WIDTH)
        }
        .alert("Couldn't add that sound", isPresented: Binding(get: { importError != nil }, set: { if !$0 { importError = nil } })) {
            Button("OK") {}
        } message: {
            Text(importError ?? "")
        }
    }

    private var menuSelection: Binding<String> {
        Binding(
            get: { selection ?? (defaultSound == nil ? DEFAULT_NOTIFICATION_SOUND : DEFAULT_SOUND_TAG) },
            set: { choice in
                switch choice {
                case ADD_SOUND_TAG: DispatchQueue.main.async { addSound() }
                case DEFAULT_SOUND_TAG: selection = nil; playSound(named: sound)
                default: selection = choice; playSound(named: choice)
                }
            })
    }

    /// Asks for a sound file, copies it into Menuki's folder and selects it.
    private func addSound() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.audio]
        panel.message = "Choose a short sound for Menuki's notifications."
        panel.prompt = "Add Sound"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let name = try library.add(from: url)
            selection = name
            playSound(named: name)
        } catch {
            importError = error.localizedDescription
        }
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
