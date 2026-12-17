import SwiftUI

let SETTINGS_PAGE_KEY = "settingsPage"
let SETTINGS_WIDTH: CGFloat = 700
let SETTINGS_HEIGHT: CGFloat = 520
let SIDEBAR_WIDTH: CGFloat = 188
let PAGE_PADDING: CGFloat = 24

enum SettingsPage: String, CaseIterable, Identifiable {
    case accounts, menuBar, general, about

    var id: String { rawValue }

    var title: String {
        switch self {
        case .accounts: return "Accounts"
        case .menuBar: return "Menu Bar"
        case .general: return "General"
        case .about: return "About"
        }
    }


}

struct SettingsView: View {
    @ObservedObject var accounts: AccountsStore
    @ObservedObject var usage: UsageStore
    @AppStorage(SETTINGS_PAGE_KEY) private var page = SettingsPage.accounts

    var body: some View {
        HStack(spacing: 0) {
            SettingsSidebar(selection: $page)
            Divider()
            ScrollView {
                content.padding(PAGE_PADDING).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(width: SETTINGS_WIDTH, height: SETTINGS_HEIGHT)
    }

    @ViewBuilder private var content: some View {
        switch page {
        case .accounts: AccountsPage(accounts: accounts)
        case .menuBar: MenuBarPage(usage: usage)
        case .general: GeneralPage()
        case .about: AboutPage()
        }
    }
}
