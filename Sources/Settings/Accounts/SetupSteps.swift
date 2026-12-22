import SwiftUI

let SETUP_STEP_BADGE_SIZE: CGFloat = 22
/// How long "Copied" shows on a Copy button.
let COPIED_FEEDBACK_SECONDS: Double = 1.5

/// The numbered steps for one login: a shortcut for another account, then signing in. A finished step
/// folds down to one line with a check.
struct SetupSteps: View {
    let setup: LoginSetup
    let email: String?
    @State private var shortcut = ShortcutState.missing
    private let profile = ShellProfile.current

    var body: some View {
        VStack(spacing: 10) {
            if setup.aliasLine != nil {
                StepCard(number: 1, title: "Add a shortcut", done: shortcut == .ready ? "`\(setup.shortcutName ?? "")` is ready" : nil) {
                    shortcutInstructions
                }
            }
            StepCard(number: setup.aliasLine == nil ? 1 : 2, title: "Sign in",
                     done: email.map { setup.provider == .gemini ? "Antigravity is set up" : "Signed in as \($0)" }) {
                SignInInstructions(setup: setup, shortcut: shortcut, isGuided: true)
            }
        }
        .animation(.snappy(duration: 0.2), value: shortcut)
        .task(id: setup) { await watchProfile() }
    }

    @ViewBuilder private var shortcutInstructions: some View {
        let name = setup.shortcutName ?? ""
        if case .opensOtherFolder(let folder) = shortcut {
            Text("Your `\(name)` already opens \(folder), so Menuki leaves it alone. Sign in with the command below, or give this account another name.")
        } else if let profile, let commands = setup.addShortcutCommands(to: profile) {
            Text("Saves `\(name)` in \(profile.displayPath), so this account keeps its own login.")
            CommandBox(command: commands)
        } else {
            Text("Add this to your shell's startup file:")
            CommandBox(command: setup.aliasLine ?? "")
        }
    }

    /// The user adds the line in Terminal, so keep checking until it's there.
    private func watchProfile() async {
        shortcut = .missing
        while !Task.isCancelled && shortcut != .ready {
            shortcut = setup.shortcutState(in: profile)
            try? await Task.sleep(for: .seconds(LOGIN_POLL_SECONDS))
        }
    }
}

/// The command that signs a login in, and one line on what happens next. The shortcut is used only when it
/// opens this login's folder, or, in the guide, when the step before adds it; otherwise the full command.
struct SignInInstructions: View {
    let setup: LoginSetup
    let shortcut: ShortcutState
    /// In the guide, a missing shortcut is added by the step before.
    var isGuided = false

    private var usesShortcut: Bool {
        switch shortcut {
        case .ready: return true
        case .missing: return isGuided
        case .opensOtherFolder: return false
        }
    }

    var body: some View {
        CommandBox(command: setup.signInCommand(usesShortcut: usesShortcut))
        Text(LocalizedStringKey(setup.provider.signInHint))
    }
}

/// A numbered step in a card. With `done` set it shows only its title and that line, with a check.
private struct StepCard<Content: View>: View {
    let number: Int
    let title: String
    let done: String?
    @ViewBuilder var content: Content

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            badge
            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(.system(size: 13, weight: .semibold))
                if let done {
                    Text(LocalizedStringKey(done)).foregroundStyle(.secondary)
                } else {
                    content.foregroundStyle(.secondary)
                }
            }
            .font(.system(size: 12))
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .background(GLASS_CARD_FILL, in: RoundedRectangle(cornerRadius: CARD_RADIUS, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: CARD_RADIUS, style: .continuous).strokeBorder(GLASS_CARD_STROKE))
    }

    private var badge: some View {
        ZStack {
            if done == nil {
                Circle().fill(.primary.opacity(0.12))
                Text("\(number)").font(.system(size: 11.5, weight: .bold)).foregroundStyle(.primary)
            } else {
                Circle().fill(Color.green)
                Image(systemName: "checkmark").font(.system(size: 10, weight: .heavy)).foregroundStyle(.white)
            }
        }
        .frame(width: SETUP_STEP_BADGE_SIZE, height: SETUP_STEP_BADGE_SIZE)
        .contentTransition(.symbolEffect(.replace))
        .accessibilityLabel(done == nil ? "Step \(number)" : "Done")
    }
}

/// A command to copy, in monospace, with a Copy button that confirms with a check.
struct CommandBox: View {
    let command: String
    @State private var isCopied = false

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            Text(command)
                .font(.system(size: 11.5, design: .monospaced)).foregroundStyle(.primary)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: copy) {
                Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 16)
            }
            .buttonStyle(.borderless)
            .help(isCopied ? "Copied" : "Copy")
            .accessibilityLabel(isCopied ? "Copied" : "Copy command")
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
    }

    private func copy() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(command, forType: .string)
        isCopied = true
        Task {
            try? await Task.sleep(for: .seconds(COPIED_FEEDBACK_SECONDS))
            isCopied = false
        }
    }
}
