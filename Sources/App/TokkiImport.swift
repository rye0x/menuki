import Foundation

let IMPORTED_TOKKI_SETTINGS_KEY = "importedTokkiSettings"

/// Menuki was called Tokki before v0.3.0 and kept its settings under another app ID. On the first launch,
/// this copies them (accounts, theme, notifications, menu bar style) so nobody sets up again.
/// It runs once, and never overwrites a setting Menuki already has. Returns how many settings it copied.
@discardableResult
func importTokkiSettings(_ tokkiSettings: [String: Any]?, into defaults: UserDefaults) -> Int {
    guard !defaults.bool(forKey: IMPORTED_TOKKI_SETTINGS_KEY) else { return 0 }
    defaults.set(true, forKey: IMPORTED_TOKKI_SETTINGS_KEY)
    let missing = (tokkiSettings ?? [:]).filter { defaults.object(forKey: $0.key) == nil }
    for (key, value) in missing { defaults.set(value, forKey: key) }
    return missing.count
}
