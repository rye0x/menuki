import Foundation

let SETUP_GUIDE_URL = URL(string: "https://github.com/rye0x/tokki#setup")!
let REPO_URL = URL(string: "https://github.com/rye0x/tokki")!
let LICENSE_URL = URL(string: "https://github.com/rye0x/tokki/blob/main/LICENSE")!
let ISSUES_URL = URL(string: "https://github.com/rye0x/tokki/issues")!
let RELEASES_URL = URL(string: "https://github.com/rye0x/tokki/releases")!
let LATEST_RELEASE_API_URL = URL(string: "https://api.github.com/repos/rye0x/tokki/releases/latest")!
let LOGO_CREDITS_URL = URL(string: "https://github.com/rye0x/tokki/tree/main/Resources/Logos")!
let PRIVACY_URL = URL(string: "https://github.com/rye0x/tokki/blob/main/docs/PRIVACY.md")!
/// Where Tokki keeps its preferences, for the "remove everything" instructions.
let PREFERENCES_DOMAIN = "io.github.rye0x.tokki"

var appVersion: String {
    Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "–"
}
