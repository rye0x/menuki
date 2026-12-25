import SwiftUI

let SETTINGS_PAGE_KEY = "settingsPage"
let SETTINGS_WIDTH: CGFloat = 700
let SETTINGS_HEIGHT: CGFloat = 520
let SIDEBAR_WIDTH: CGFloat = 188
let PAGE_PADDING: CGFloat = 24

enum SettingsPage: String, CaseIterable, Identifiable {
    case accounts, general, notifications, appearance, menuBar, softwareUpdate, about, privacy, terms

    var id: String { rawValue }

    var title: String {
        switch self {
        case .accounts: return "Accounts"
        case .general: return "General"
        case .notifications: return "Notifications"
        case .appearance: return "Appearance"
        case .menuBar: return "Menu Bar"
        case .softwareUpdate: return "Software Update"
        case .about: return "About"
        case .privacy: return "Privacy"
        case .terms: return "Terms of Use"
        }
    }
}

/// A heading in the sidebar and the pages listed under it.
enum SettingsSection: String, CaseIterable, Identifiable {
    case services, preferences, menuki

    var id: String { rawValue }

    var title: String {
        switch self {
        case .services: return "Services"
        case .preferences: return "Preferences"
        case .menuki: return "Menuki"
        }
    }

    var pages: [SettingsPage] {
        switch self {
        case .services: return [.accounts]
        case .preferences: return [.general, .notifications, .appearance, .menuBar]
        case .menuki: return [.softwareUpdate, .about, .privacy, .terms]
        }
    }
}

struct SettingsView: View {
    @ObservedObject var accounts: AccountsStore
    @ObservedObject var usage: UsageStore
    let stats: StatsStore
    @AppStorage(SETTINGS_PAGE_KEY) private var page = SettingsPage.accounts
    /// Account colors come from the theme, so the pages are rebuilt when it changes.
    @AppStorage(THEME_KEY) private var theme = Theme.menuki
    @ObservedObject private var updates = UpdateChecker.shared
    @ObservedObject private var gift = HolidayGift.shared
    @AppStorage(DISMISSED_UPDATE_KEY) private var dismissedUpdate = ""
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    private var toastVersion: String? {
        let version = updates.newerRelease?.version
        return showsUpdateToast(for: version, dismissed: dismissedUpdate, on: page) ? version : nil
    }

    var body: some View {
        HStack(spacing: 0) {
            SettingsSidebar(selection: $page, hasUpdate: updates.newerRelease != nil,
                            onOpenGift: gift.holiday() != nil ? { gift.isShown = true } : nil)
            ScrollView {
                content.padding(PAGE_PADDING).frame(maxWidth: .infinity, alignment: .leading)
            }
            .id(theme)
            .background(PAGE_BACKGROUND.ignoresSafeArea())
            .overlay(alignment: .bottom) { updateToast }
        }
        .disabled(gift.isShown)
        .accessibilityHidden(gift.isShown)
        .overlay { greeting }
        .frame(width: SETTINGS_WIDTH, height: SETTINGS_HEIGHT)
        .background(AdaptiveGlass(dark: .menu).ignoresSafeArea())
        .background(GlassWindow())
    }

    private var greeting: some View {
        ZStack {
            if gift.isShown, let holiday = gift.holiday() {
                HolidayGreeting(holiday: holiday) { gift.isShown = false }
                    .onAppear { gift.markSeen() }
                    .ignoresSafeArea()
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.2), value: gift.isShown)
    }

    private var updateToast: some View {
        ZStack {
            if let toastVersion {
                UpdateToast(version: toastVersion) {
                    // That page shows the progress, and what to do if it can't finish.
                    page = .softwareUpdate
                    Task { await updates.update() }
                } onClose: {
                    dismissedUpdate = toastVersion
                }
                .padding(.bottom, 16)
                .transition(reducesMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.2), value: toastVersion)
    }

    @ViewBuilder private var content: some View {
        switch page {
        case .accounts: AccountsPage(accounts: accounts, usage: usage, stats: stats)
        case .menuBar: MenuBarPage(usage: usage)
        case .general: GeneralPage()
        case .notifications: NotificationsPage(accounts: accounts)
        case .appearance: AppearancePage()
        case .softwareUpdate: SoftwareUpdatePage()
        case .about: AboutPage()
        case .privacy: PrivacyPage()
        case .terms: TermsPage()
        }
    }
}

extension OpenSettingsAction {
    /// Brings Settings to the front at `page`. A holiday gift not seen yet comes up over it by itself.
    @MainActor
    func callAsFunction(at page: SettingsPage, showingGift: Bool = false) {
        HolidayGift.shared.isShown = showingGift || HolidayGift.shared.unseen() != nil
        UserDefaults.standard.set(page.rawValue, forKey: SETTINGS_PAGE_KEY)
        self()
        NSApp.activate(ignoringOtherApps: true)
    }
}
