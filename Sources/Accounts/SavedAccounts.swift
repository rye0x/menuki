import Foundation

/// The accounts list as stored in UserDefaults. Entries this version can't read (for example a provider
/// added by a newer Menuki) are kept as they are and written back, so loading never loses an account.
struct SavedAccounts {
    var accounts: [AccountConfig]
    var unreadable: [Any] = []

    /// Nil when the text isn't a JSON array at all.
    static func decode(_ text: String) -> SavedAccounts? {
        guard let entries = try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [Any] else { return nil }
        var saved = SavedAccounts(accounts: [])
        for entry in entries {
            if let account = decodeAccount(entry) { saved.accounts.append(account) } else { saved.unreadable.append(entry) }
        }
        return saved
    }

    func encoded() -> String? {
        let encoder = JSONEncoder()
        guard let data = try? encoder.encode(accounts),
              let readable = try? JSONSerialization.jsonObject(with: data) as? [Any],
              let all = try? JSONSerialization.data(withJSONObject: readable + unreadable, options: [.withoutEscapingSlashes])
        else { return nil }
        return String(decoding: all, as: UTF8.self)
    }

    /// Only objects can be accounts. The check matters: serializing a bare string or number raises an
    /// Objective-C exception that `try?` can't catch, which would crash the app on launch.
    private static func decodeAccount(_ entry: Any) -> AccountConfig? {
        guard let object = entry as? [String: Any], JSONSerialization.isValidJSONObject(object),
              let data = try? JSONSerialization.data(withJSONObject: object) else { return nil }
        return try? JSONDecoder().decode(AccountConfig.self, from: data)
    }
}
