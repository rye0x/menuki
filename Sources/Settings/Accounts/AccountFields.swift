import SwiftUI

let MENU_LABEL_MAX_LENGTH = 3
let FIELD_LABEL_WIDTH: CGFloat = 96
let SIGN_IN_POPOVER_WIDTH: CGFloat = 320

struct AccountFields: View {
    @Binding var account: AccountConfig
    @Binding var folders: [LoginFolder]

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
            field("Name") { TextField("Name", text: $account.name).labelsHidden() }
            field("Menu bar label") {
                TextField("Label", text: $account.menuLabel).labelsHidden().frame(width: 60)
                    .onChange(of: account.menuLabel) { _, label in
                        if label.count > MENU_LABEL_MAX_LENGTH { account.menuLabel = String(label.prefix(MENU_LABEL_MAX_LENGTH)) }
                    }
            }
            field("Color") { ColorSwatches(selection: $account.accent) }
            field("Service") {
                Picker("Service", selection: $account.provider) {
                    ForEach(Provider.allCases) { Text($0.displayName).tag($0) }
                }
                .labelsHidden().fixedSize()
                .onChange(of: account.provider) { _, _ in account.configDir = "" }
            }
            field("Login") { loginPicker }
        }
    }

    private func field<Control: View>(_ title: String, @ViewBuilder control: () -> Control) -> some View {
        GridRow {
            Text(title).font(.system(size: 12)).foregroundStyle(.secondary)
                .frame(width: FIELD_LABEL_WIDTH, alignment: .trailing)
            control()
        }
    }

    private var loginPicker: some View {
        HStack {
            Picker("Login", selection: $account.configDir) {
                ForEach(folderChoices) { folder in
                    Text("\(folder.displayPath) — \(folder.email ?? "not signed in")").tag(folder.configDir)
                }
            }
            .labelsHidden()
            if account.provider.supportsSeveralLogins {
                Button("Other…", action: chooseFolder).help("Use another config folder")
            }
            if !isSignedIn {
                SignInButton(setup: LoginSetup(provider: account.provider, configDir: account.configDir), folders: $folders)
            }
        }
    }

    private var isSignedIn: Bool {
        folders.contains { $0.provider == account.provider && $0.configDir == account.configDir && $0.email != nil }
    }

    /// Detected folders, plus this account's folder if it was chosen by hand.
    private var folderChoices: [LoginFolder] {
        let detected = folders.filter { $0.provider == account.provider }
        guard !detected.contains(where: { $0.configDir == account.configDir }) else { return detected }
        return detected + [LoginFolder(provider: account.provider, configDir: account.configDir)]
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.showsHiddenFiles = true
        panel.directoryURL = URL(fileURLWithPath: NSHomeDirectory())
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let path = (url.path as NSString).abbreviatingWithTildeInPath
        account.configDir = path == account.provider.defaultFolder ? "" : path
        folders = detectAllLogins()
    }
}

/// Shows how to sign in to a login that isn't signed in yet: the command to copy and an Open Terminal button.
/// Rereads the logins while open, so the account updates once the user has signed in.
private struct SignInButton: View {
    let setup: LoginSetup
    @Binding var folders: [LoginFolder]
    @State private var isShowingHelp = false
    @State private var shortcut = ShortcutState.missing

    var body: some View {
        Button("Sign In…") {
            shortcut = setup.shortcutState(in: ShellProfile.current)
            isShowingHelp = true
        }
            .help("How to sign in to \(setup.provider.toolName) with \(setup.displayPath)")
            .popover(isPresented: $isShowingHelp, arrowEdge: .bottom) {
                VStack(alignment: .leading, spacing: 10) {
                    Label { Text("Sign in to \(setup.provider.toolName)").font(.system(size: 13, weight: .semibold)) } icon: {
                        BrandLogoView(logo: setup.provider.logo)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        if case .opensOtherFolder(let folder) = shortcut {
                            Text("Your `\(setup.shortcutName ?? "")` opens \(folder). If you signed in with it, pick \(folder) under Login. Otherwise:")
                        }
                        SignInInstructions(setup: setup, shortcut: shortcut)
                    }
                    .font(.system(size: 12)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    Button(action: openTerminal) { Label("Open Terminal", systemImage: "terminal") }
                }
                .padding(PAGE_PADDING / 2)
                .frame(width: SIGN_IN_POPOVER_WIDTH)
                .task { await rereadLogins() }
            }
    }

    private func rereadLogins() async {
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(LOGIN_POLL_SECONDS))
            folders = detectAllLogins()
        }
    }
}
