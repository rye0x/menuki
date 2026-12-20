import AppKit

let NOTIFICATIONS_ENABLED_KEY = "notificationsEnabled"
let NOTIFY_WARN_AT_KEY = "notifyWarnAtPercent"
/// Before v0.2.4 refills were an on/off switch; `true` meant "after a close call".
let LEGACY_NOTIFY_RESETS_KEY = "notifyOnReset"
let NOTIFY_REFILL_KEY = "notifyOnRefill"
let NOTIFICATION_SOUND_KEY = "notificationSound"

let WARN_AT_CHOICES = [50, 75, 90]
let DEFAULT_WARN_AT_PERCENT = 90
/// A little voice saying "Menuki!". New installs start with it, so an alert sounds like Menuki itself.
let DEFAULT_NOTIFICATION_SOUND = "Menuki"
/// The sound name that plays nothing.
let SILENT_SOUND = "None"
/// Menuki's own sounds, in Resources/Sounds: the voice comes from scripts/sounds/make-voice.py,
/// the others from scripts/sounds/make-sounds.py.
let MENUKI_SOUNDS = ["Menuki", "Thock", "Crisp", "Woodblock"]
/// The sounds that ship with every Mac, in /System/Library/Sounds.
let SYSTEM_SOUNDS = ["Basso", "Blow", "Bottle", "Frog", "Funk", "Glass", "Hero", "Morse",
                     "Ping", "Pop", "Purr", "Sosumi", "Submarine", "Tink"]
/// Every sound Menuki offers on any Mac. Sounds the user adds come on top: see SoundLibrary.
let SOUND_CHOICES = [SILENT_SOUND] + MENUKI_SOUNDS + SYSTEM_SOUNDS

/// When to say a limit has refilled, that is, reset so its tokens are back.
enum RefillAlert: String, CaseIterable, Identifiable, Codable {
    case off
    /// Only when usage had passed the warning line before the reset.
    case afterCloseCall
    case always

    var id: String { rawValue }

    var title: String {
        switch self {
        case .off: return "Off"
        case .afterCloseCall: return "After a close call"
        case .always: return "Every time"
        }
    }
}

/// The rules one account's alerts follow, once its own choices are applied over the defaults.
struct AlertRules: Equatable {
    var warnAtPercent = DEFAULT_WARN_AT_PERCENT
    var refill = RefillAlert.afterCloseCall
}

/// What the Notifications page saves. Every account uses `refill` and `sound` unless it picks its own.
struct NotificationPreferences: Equatable {
    var isEnabled = true
    var warnAtPercent = DEFAULT_WARN_AT_PERCENT
    var refill = RefillAlert.afterCloseCall
    var sound = DEFAULT_NOTIFICATION_SOUND

    static func load(from defaults: UserDefaults = .standard,
                     knows isKnown: (String) -> Bool = SoundLibrary.shared.contains) -> NotificationPreferences {
        var preferences = NotificationPreferences()
        if let isEnabled = defaults.object(forKey: NOTIFICATIONS_ENABLED_KEY) as? Bool { preferences.isEnabled = isEnabled }
        if let warnAt = defaults.object(forKey: NOTIFY_WARN_AT_KEY) as? Int, WARN_AT_CHOICES.contains(warnAt) {
            preferences.warnAtPercent = warnAt
        }
        if let refill = defaults.string(forKey: NOTIFY_REFILL_KEY).flatMap(RefillAlert.init(rawValue:)) {
            preferences.refill = refill
        } else if let notifiedResets = defaults.object(forKey: LEGACY_NOTIFY_RESETS_KEY) as? Bool {
            preferences.refill = notifiedResets ? .afterCloseCall : .off
        }
        if let sound = defaults.string(forKey: NOTIFICATION_SOUND_KEY), isKnown(sound) { preferences.sound = sound }
        return preferences
    }

    func rules(for account: AccountConfig) -> AlertRules {
        AlertRules(warnAtPercent: warnAtPercent, refill: account.refillAlert ?? refill)
    }

    /// The account's own sound when it has one this Mac knows, otherwise the default.
    func sound(for account: AccountConfig, knows isKnown: (String) -> Bool = SoundLibrary.shared.contains) -> String {
        guard let own = account.notificationSound, isKnown(own) else { return sound }
        return own
    }
}

@MainActor func playSound(named name: String) {
    SoundLibrary.shared.play(name)
}
