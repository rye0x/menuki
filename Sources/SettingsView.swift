import ServiceManagement
import SwiftUI

enum SettingsTab: String {
    case accounts, general
}

let SETTINGS_TAB_KEY = "settingsTab"
let SETUP_GUIDE_URL = URL(string: "https://github.com/rye0x/tokki#setup")!

struct SettingsView: View {
    @ObservedObject var accounts: AccountsStore
    @AppStorage(SETTINGS_TAB_KEY) private var tab = SettingsTab.accounts

    var body: some View {
        TabView(selection: $tab) {
            AccountsSettings(accounts: accounts)
                .tabItem { Label("Accounts", systemImage: "person.2") }
                .tag(SettingsTab.accounts)
            GeneralSettings()
                .tabItem { Label("General", systemImage: "gearshape") }
                .tag(SettingsTab.general)
        }
        .frame(width: 580, height: 420)
    }
}

struct AccountsSettings: View {
    @ObservedObject var accounts: AccountsStore
    @State private var selection: AccountConfig.ID?
    @State private var folders: [ClaudeFolder] = []

    var body: some View {
        HStack(spacing: 0) {
            sidebar.frame(width: 190)
            Divider()
            detail.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onAppear {
            selection = selection ?? accounts.accounts.first?.id
            folders = ClaudeFolder.detectAll()
        }
    }

    private var sidebar: some View {
        VStack(spacing: 0) {
            List(selection: $selection) {
                ForEach(accounts.accounts) { account in
                    HStack(spacing: 8) {
                        AccountBadge(account: account, size: 20)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(account.name).lineLimit(1)
                            Text("\(account.provider.tag) · \(account.folderDisplayName)")
                                .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                    .tag(account.id)
                }
                .onMove { accounts.accounts.move(fromOffsets: $0, toOffset: $1) }
            }
            Divider()
            HStack(spacing: 2) {
                Button { selection = accounts.addAccount() } label: { Image(systemName: "plus").frame(width: 20, height: 18) }
                    .help("Add account")
                Button {
                    guard let selection else { return }
                    accounts.removeAccount(selection)
                    self.selection = accounts.accounts.first?.id
                } label: { Image(systemName: "minus").frame(width: 20, height: 18) }
                    .disabled(selection == nil)
                    .help("Remove account")
                Spacer()
                Text("Drag to reorder").font(.caption2).foregroundStyle(.tertiary)
            }
            .buttonStyle(.borderless)
            .padding(6)
        }
    }

    @ViewBuilder private var detail: some View {
        if let binding = binding(for: selection) {
            AccountForm(account: binding, folders: $folders)
        } else {
            Text("Select or add an account").foregroundStyle(.secondary)
        }
    }

    private func binding(for id: AccountConfig.ID?) -> Binding<AccountConfig>? {
        guard let id, let current = accounts.accounts.first(where: { $0.id == id }) else { return nil }
        return Binding(
            get: { accounts.accounts.first { $0.id == id } ?? current },
            set: { updated in
                guard let index = accounts.accounts.firstIndex(where: { $0.id == id }) else { return }
                accounts.accounts[index] = updated
            })
    }
}

struct AccountForm: View {
    @Binding var account: AccountConfig
    @Binding var folders: [ClaudeFolder]
    var body: some View {
        Form {
            Section {
                TextField("Name", text: $account.name)
                TextField("Menu bar label", text: $account.menuLabel)
                    .onChange(of: account.menuLabel) { _, label in
                        if label.count > 3 { account.menuLabel = String(label.prefix(3)) }
                    }
                Toggle("Show in menu bar", isOn: $account.showsInMenuBar)
                LabeledContent("Color") { colorPicker }
            }
            Section {
                Picker("Service", selection: $account.provider) {
                    ForEach(Provider.allCases) { Text($0.displayName).tag($0) }
                }
                Picker("Login", selection: $account.configDir) {
                    ForEach(folderChoices) { folder in
                        Text("\(folder.displayPath)  —  \(folder.email ?? "not signed in")").tag(folder.configDir)
                    }
                }
                Button("Use Another Folder…", action: chooseFolder)
            } footer: {
                HStack(spacing: 4) {
                    Text("Each Claude Code login lives in its own config folder.")
                    Link("How to add another account", destination: SETUP_GUIDE_URL)
                }
                .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    /// Detected folders, plus this account's folder if it was chosen by hand.
    private var folderChoices: [ClaudeFolder] {
        guard !folders.contains(where: { $0.configDir == account.configDir }) else { return folders }
        return folders + [ClaudeFolder(configDir: account.configDir,
                                       email: ClaudeFolder.signedInEmail(configDir: account.configDir))]
    }

    private var colorPicker: some View {
        HStack(spacing: 6) {
            ForEach(AccentColor.allCases) { accent in
                Button { account.accent = accent } label: {
                    Circle().fill(accent.color)
                        .frame(width: 16, height: 16)
                        .overlay(Circle().strokeBorder(.primary.opacity(account.accent == accent ? 0.8 : 0), lineWidth: 2).padding(-3))
                }
                .buttonStyle(.plain)
                .help(accent.rawValue.capitalized)
                .accessibilityLabel(accent.rawValue.capitalized)
            }
        }
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.showsHiddenFiles = true
        panel.directoryURL = URL(fileURLWithPath: NSHomeDirectory())
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let path = (url.path as NSString).abbreviatingWithTildeInPath
        account.configDir = path == "~/.claude" ? "" : path
        folders = ClaudeFolder.detectAll()
    }
}

struct GeneralSettings: View {
    @AppStorage("refreshMinutes") private var refreshMinutes = DEFAULT_REFRESH_MINUTES
    @AppStorage(MENU_BAR_METRIC_KEY) private var menuBarMetric = MenuBarMetric.weekly
    @State private var launchesAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?

    var body: some View {
        Form {
            Picker("Menu bar shows", selection: $menuBarMetric) {
                ForEach(MenuBarMetric.allCases) { Text($0.title).tag($0) }
            }
            Picker("Refresh automatically", selection: $refreshMinutes) {
                Text("Every 15 minutes").tag(15)
                Text("Every 30 minutes").tag(30)
                Text("Every hour").tag(60)
            }
            Toggle("Launch at login", isOn: $launchesAtLogin)
                .onChange(of: launchesAtLogin) { _, enabled in setLaunchAtLogin(enabled) }
            if let loginError {
                Text(loginError).font(.caption).foregroundStyle(.red)
            }
        }
        .formStyle(.grouped)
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
