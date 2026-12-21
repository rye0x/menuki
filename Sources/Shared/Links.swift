import Foundation

let SETUP_GUIDE_URL = URL(string: "https://github.com/rye0x/menuki#setup")!
let REPO_URL = URL(string: "https://github.com/rye0x/menuki")!
let LICENSE_URL = URL(string: "https://github.com/rye0x/menuki/blob/main/LICENSE")!
let ISSUES_URL = URL(string: "https://github.com/rye0x/menuki/issues")!
let RELEASES_URL = URL(string: "https://github.com/rye0x/menuki/releases")!
let LATEST_RELEASE_API_URL = URL(string: "https://api.github.com/repos/rye0x/menuki/releases/latest")!
let LOGO_CREDITS_URL = URL(string: "https://github.com/rye0x/menuki/tree/main/Resources/Logos")!
let PRIVACY_URL = URL(string: "https://github.com/rye0x/menuki/blob/main/docs/PRIVACY.md")!
/// Where Menuki keeps its preferences, for the "remove everything" instructions.
let PREFERENCES_DOMAIN = "io.github.rye0x.menuki"
/// Where the app kept its preferences while it was called Tokki, before v0.3.0.
let TOKKI_PREFERENCES_DOMAIN = "io.github.rye0x.tokki"

var appVersion: String {
    Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "–"
}

var appBuild: String {
    Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "–"
}
