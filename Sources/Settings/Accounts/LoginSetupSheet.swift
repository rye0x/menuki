import SwiftUI

let LOGIN_SETUP_WIDTH: CGFloat = 500
let LOGIN_SETUP_SPACING: CGFloat = 20
let SERVICE_TILE_MIN_WIDTH: CGFloat = 200
let SERVICE_TILE_HEIGHT: CGFloat = 44
let SERVICE_LOGO_SIZE: CGFloat = 18
let ACCOUNT_NAME_FIELD_WIDTH: CGFloat = 180
/// How often to look for a new login while the user signs in in Terminal.
let LOGIN_POLL_SECONDS: Double = 1.5

/// "Add Account" as a guide: pick a service and an account, then run the commands it shows in Terminal.
/// Menuki never runs them; it only reads afterwards, to tick off each step.
struct LoginSetupSheet: View {
    @ObservedObject var store: AccountsStore
    /// Called with the new account, or nil when cancelled.
    let onFinish: (AccountConfig.ID?) -> Void

    @State private var provider = Provider.claudeCode
    @State private var usesMainLogin = true
    @State private var name = "Work"
    @State private var email: String?

    private var setup: LoginSetup? {
        usesMainLogin ? LoginSetup(provider: provider, configDir: "") : LoginSetup(provider: provider, accountName: name)
    }

    private var accountName: String {
        usesMainLogin ? provider.tag : name.trimmingCharacters(in: .whitespaces)
    }

    private var isAlreadyAdded: Bool { setup.map(store.hasAccount) ?? false }

    private var canAdd: Bool { setup != nil && email != nil && !isAlreadyAdded && !accountName.isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: LOGIN_SETUP_SPACING) {
            header
            serviceSection
            accountSection
            if let setup { SetupSteps(setup: setup, email: email) }
            if provider.isBeta { BetaNote(provider: provider) }
            footer
        }
        .padding(PAGE_PADDING)
        .frame(width: LOGIN_SETUP_WIDTH)
        .animation(.snappy(duration: 0.2), value: email)
        .animation(.snappy(duration: 0.2), value: usesMainLogin)
        .onAppear { usesMainLogin = !store.hasAccount(for: LoginSetup(provider: provider, configDir: "")) }
        .task(id: setup) { await watchLogin() }
    }

    private func select(_ option: Provider) {
        provider = option
        if !option.supportsSeveralLogins { usesMainLogin = true }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Add an account").font(.system(size: 18, weight: .bold, design: .rounded))
            Text("You run each step in Terminal. Menuki never sees your password.")
                .font(.system(size: 12)).foregroundStyle(.secondary)
        }
    }

    private var serviceSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "Service")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: SERVICE_TILE_MIN_WIDTH), spacing: 8)], spacing: 8) {
                ForEach(Provider.allCases) { option in
                    ServiceTile(provider: option, isSelected: option == provider) { select(option) }
                }
            }
        }
    }

    private var accountSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "Account")
            HStack(spacing: 12) {
                if provider.supportsSeveralLogins {
                    Picker("Account", selection: $usesMainLogin) {
                        Text("Main login").tag(true)
                        Text("Another account").tag(false)
                    }
                    .pickerStyle(.segmented).labelsHidden().fixedSize()
                } else {
                    Text("\(provider.toolName) supports one account at a time.")
                        .font(.system(size: 12)).foregroundStyle(.secondary)
                }
                if !usesMainLogin {
                    TextField("Name", text: $name, prompt: Text("Work"))
                        .textFieldStyle(.roundedBorder)
                        .frame(width: ACCOUNT_NAME_FIELD_WIDTH)
                        .transition(.opacity)
                }
            }
            if isAlreadyAdded, let setup {
                Label("\(setup.displayPath) is already in Menuki", systemImage: "info.circle")
                    .font(.system(size: 11.5)).foregroundStyle(.secondary)
            }
        }
    }

    private var footer: some View {
        HStack {
            Button(action: openTerminal) { Label("Open Terminal", systemImage: "terminal") }
            Spacer()
            Button("Cancel", role: .cancel) { onFinish(nil) }.keyboardShortcut(.cancelAction)
            Button("Add Account", action: add)
                .keyboardShortcut(.defaultAction)
                .disabled(!canAdd)
        }
        .padding(.top, 4)
    }

    /// Rereads the login while the sheet is open, so it shows as soon as the user signs in.
    private func watchLogin() async {
        email = nil
        guard let setup else { return }
        while !Task.isCancelled {
            let found = await Task.detached {
                LoginFolder.signedInEmail(provider: setup.provider, configDir: setup.configDir)
            }.value
            if Task.isCancelled { return }
            email = found
            try? await Task.sleep(for: .seconds(LOGIN_POLL_SECONDS))
        }
    }

    private func add() {
        guard let setup else { return }
        onFinish(store.addAccount(name: accountName, provider: setup.provider, configDir: setup.configDir))
    }
}

/// One service to pick: its logo and name. The grid wraps, so more services fit without changes.
private struct ServiceTile: View {
    let provider: Provider
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 10) {
                BrandLogoView(logo: provider.logo, size: SERVICE_LOGO_SIZE)
                Text(provider.displayName).font(.system(size: 12.5, weight: .medium)).lineLimit(1)
                if provider.isBeta { BetaTag() }
                Spacer(minLength: 0)
                if isSelected {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(themeAccent)
                }
            }
            .padding(.horizontal, 12)
            .frame(height: SERVICE_TILE_HEIGHT)
            .background(GLASS_CARD_FILL, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(isSelected ? themeAccent : GLASS_CARD_STROKE, lineWidth: isSelected ? 1.5 : 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Marks a service that hasn't been checked with a real account yet.
private struct BetaTag: View {
    var body: some View {
        Text("Beta")
            .font(.system(size: 10, weight: .medium)).foregroundStyle(.secondary)
            .padding(.horizontal, 6).padding(.vertical, 1.5)
            .background(.primary.opacity(0.1), in: Capsule())
    }
}

/// Asks for a report when a beta service's numbers look wrong.
struct BetaNote: View {
    let provider: Provider

    var body: some View {
        HStack(spacing: 4) {
            Text("\(provider.tag) is in beta. Do its numbers look wrong?")
            Link("Report a problem", destination: ISSUES_URL)
        }
        .font(.system(size: 11.5)).foregroundStyle(.secondary)
    }
}

/// Scales down a little while pressed, so a tap feels heard.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
