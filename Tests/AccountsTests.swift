import Foundation
import Testing

/// Saved exactly as v0.1.0, then named Tokki, wrote it to UserDefaults.
private let V0_1_0_ACCOUNTS = """
[{"id":"6F1C2D3E-0000-4000-8000-000000000001","name":"Work","menuLabel":"W","provider":"claudeCode","configDir":"","accent":"sage","showsInMenuBar":false},\
{"id":"6F1C2D3E-0000-4000-8000-000000000002","name":"Personal","menuLabel":"P","provider":"claudeCode","configDir":"~/.claude-personal","accent":"teal","showsInMenuBar":true}]
"""

@Suite("Saved accounts")
struct SavedAccountsTests {
    @Test("Accounts saved by v0.1.0 load with every setting, including legacy colors")
    func loadsVersion010() throws {
        let saved = try #require(SavedAccounts.decode(V0_1_0_ACCOUNTS))
        #expect(saved.unreadable.isEmpty)
        #expect(saved.accounts.map(\.name) == ["Work", "Personal"])
        #expect(saved.accounts.map(\.isShown) == [false, true])
        #expect(saved.accounts.map(\.configDir) == ["", "~/.claude-personal"])
        #expect(saved.accounts.map(\.accent) == [.sage, .mint])
        #expect(saved.accounts[0].id == UUID(uuidString: "6F1C2D3E-0000-4000-8000-000000000001"))
    }

    @Test("Visibility is still saved under its original key")
    func keepsOriginalKey() throws {
        let saved = try #require(SavedAccounts.decode(V0_1_0_ACCOUNTS))
        let text = try #require(saved.encoded())
        #expect(text.contains(#""showsInMenuBar":false"#))
        #expect(!text.contains("isShown"))
    }

    @Test("An entry this version can't read is kept and written back, and the rest still load")
    func keepsUnreadableEntries() throws {
        let text = """
        [{"id":"6F1C2D3E-0000-4000-8000-000000000003","name":"Gemini","menuLabel":"M","provider":"geminiCli","configDir":"","accent":"rose","showsInMenuBar":true},
         {"id":"6F1C2D3E-0000-4000-8000-000000000004","name":"Codex","menuLabel":"G","provider":"codex","configDir":"","accent":"sky","showsInMenuBar":true},
         "garbage"]
        """
        let saved = try #require(SavedAccounts.decode(text))
        #expect(saved.accounts.map(\.name) == ["Codex"])
        #expect(saved.unreadable.count == 2)
        let rewritten = try #require(saved.encoded())
        let reloaded = try #require(SavedAccounts.decode(rewritten))
        #expect(reloaded.accounts.map(\.name) == ["Codex"])
        #expect(reloaded.unreadable.count == 2)
        #expect(rewritten.contains(#""provider":"geminiCli""#))
        #expect(rewritten.contains(#""garbage""#))
    }

    @Test("Text that isn't a JSON array isn't treated as an empty list", arguments: ["", "{}", "not json", "\"text\""])
    func rejectsNonArrays(text: String) {
        #expect(SavedAccounts.decode(text) == nil)
    }

    @Test("Accounts saved before notification sounds use the default sound")
    func noSoundSaved() throws {
        let saved = try #require(SavedAccounts.decode(V0_1_0_ACCOUNTS))
        #expect(saved.accounts.map(\.notificationSound) == [nil, nil])
        #expect(try #require(saved.encoded()).contains("notificationSound") == false)
    }

    @Test("Accounts saved before per-account refills follow the default")
    func noRefillSaved() throws {
        let saved = try #require(SavedAccounts.decode(V0_1_0_ACCOUNTS))
        #expect(saved.accounts.map(\.refillAlert) == [nil, nil])
        #expect(try #require(saved.encoded()).contains("refillAlert") == false)
    }

    @Test("An account's own refill choice is saved and loaded")
    func refillRoundTrip() throws {
        let account = AccountConfig(name: "Work", menuLabel: "W", accent: .sage, refillAlert: .always)
        let text = try #require(SavedAccounts(accounts: [account]).encoded())
        #expect(text.contains(#""refillAlert":"always""#))
        #expect(try #require(SavedAccounts.decode(text)).accounts == [account])
    }

    @Test("An account's own notification sound is saved and loaded")
    func soundRoundTrip() throws {
        let account = AccountConfig(name: "Work", menuLabel: "W", accent: .sage, notificationSound: "Submarine")
        let text = try #require(SavedAccounts(accounts: [account]).encoded())
        #expect(text.contains(#""notificationSound":"Submarine""#))
        #expect(try #require(SavedAccounts.decode(text)).accounts == [account])
    }

    @Test("An empty list stays empty")
    func emptyList() throws {
        let saved = try #require(SavedAccounts.decode("[]"))
        #expect(saved.accounts.isEmpty && saved.unreadable.isEmpty)
        #expect(saved.encoded() == "[]")
    }
}

@Suite("Account identity")
struct AccountIdentityTests {
    private func account(_ provider: Provider = .claudeCode, folder: String = "") -> AccountConfig {
        AccountConfig(name: "A", menuLabel: "A", provider: provider, configDir: folder, accent: .butter)
    }

    @Test("Claude Code's Keychain item: the default, and a hash of a custom folder's path")
    func claudeKeychainService() {
        #expect(account().claudeKeychainService == "Claude Code-credentials")
        // Expected suffix from `printf '%s' /tmp/menuki-test/claude-work | shasum -a 256 | cut -c1-8`.
        #expect(account(folder: "/tmp/menuki-test/claude-work").claudeKeychainService == "Claude Code-credentials-f80be093")
        #expect(account(folder: "/tmp/menuki-test/claude-work//").claudeKeychainService == "Claude Code-credentials-f80be093")
    }

    @Test("Default folders and login IDs per service")
    func foldersAndLoginIDs() {
        #expect(account().folderDisplayName == "~/.claude")
        #expect(account(.codex).folderDisplayName == "~/.codex")
        #expect(account(.codex, folder: "/tmp/codex-work").loginID == "codex:/tmp/codex-work")
        #expect(account(folder: "/tmp/menuki-test/claude-work").loginID == "Claude Code-credentials-f80be093")
        #expect(account(.codex, folder: "/tmp/a").loginID != account(.codex, folder: "/tmp/b").loginID)
    }

    @Test("Extra login folders are found by their sibling prefix")
    func folderPrefixes() {
        #expect(Provider.claudeCode.extraFolderPrefix == ".claude-")
        #expect(Provider.codex.extraFolderPrefix == ".codex-")
    }

    @Test("First-run account names come from the folder", arguments: [
        (Provider.claudeCode, "", "Claude"), (.claudeCode, "~/.claude-work", "Work"),
        (.codex, "", "ChatGPT"), (.codex, "~/.codex-team-two", "Team-Two"),
    ])
    func defaultNames(provider: Provider, folder: String, name: String) {
        #expect(defaultAccountName(for: LoginFolder(provider: provider, configDir: folder, email: nil)) == name)
    }

    @Test("The signed-in email is read from each tool's own file")
    func signedInEmail() throws {
        let claude = try TempFolder()
        try claude.write(json(["oauthAccount": ["emailAddress": "me@work.example"]]), to: ".claude.json")
        #expect(LoginFolder.signedInEmail(provider: .claudeCode, configDir: claude.url.path) == "me@work.example")

        let codex = try TempFolder()
        try codex.write(json(["tokens": ["access_token": "t", "id_token": makeJWT(["email": "me@example.com"])]]), to: "auth.json")
        #expect(LoginFolder.signedInEmail(provider: .codex, configDir: codex.url.path) == "me@example.com")

        let empty = try TempFolder()
        #expect(LoginFolder.signedInEmail(provider: .claudeCode, configDir: empty.url.path) == nil)
        #expect(LoginFolder.signedInEmail(provider: .codex, configDir: empty.url.path) == nil)
    }
}

@Suite("Reordering accounts")
struct ReorderTests {
    private let names = ["A", "B", "C", "D"]
    private var accounts: [AccountConfig] { names.map { AccountConfig(name: $0, menuLabel: $0, accent: .butter) } }

    private func move(_ from: String, onto target: String, in list: [AccountConfig]) -> [String] {
        let id = list.first { $0.name == from }?.id ?? UUID()
        let targetID = list.first { $0.name == target }?.id ?? UUID()
        return reordered(list, moving: id, to: targetID).map(\.name)
    }

    @Test("Dropping on a later card puts it after that card", arguments: [("A", "B", ["B", "A", "C", "D"]),
                                                                          ("A", "D", ["B", "C", "D", "A"]),
                                                                          ("B", "C", ["A", "C", "B", "D"])])
    func dragDown(from: String, onto: String, expected: [String]) {
        #expect(move(from, onto: onto, in: accounts) == expected)
    }

    @Test("Dropping on an earlier card puts it before that card", arguments: [("D", "A", ["D", "A", "B", "C"]),
                                                                              ("C", "B", ["A", "C", "B", "D"]),
                                                                              ("B", "A", ["B", "A", "C", "D"])])
    func dragUp(from: String, onto: String, expected: [String]) {
        #expect(move(from, onto: onto, in: accounts) == expected)
    }

    @Test("Dropping on itself or with an unknown account changes nothing")
    func noChange() {
        let list = accounts
        #expect(move("B", onto: "B", in: list) == names)
        #expect(move("Z", onto: "B", in: list) == names)
        #expect(move("B", onto: "Z", in: list) == names)
        #expect(reordered([], moving: UUID(), to: UUID()).isEmpty)
    }

    @Test("Reordering keeps every account and its settings")
    func keepsAccounts() {
        let list = accounts
        let result = reordered(list, moving: list[0].id, to: list[3].id)
        #expect(Set(result.map(\.id)) == Set(list.map(\.id)))
        #expect(result.count == list.count)
    }
}
