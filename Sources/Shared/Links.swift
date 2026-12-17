import Foundation

let SETUP_GUIDE_URL = URL(string: "https://github.com/rye0x/tokki#setup")!
let REPO_URL = URL(string: "https://github.com/rye0x/tokki")!

var appVersion: String {
    Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "–"
}
