import Testing

@Suite("Settings sidebar")
struct SettingsSidebarTests {
    @Test("Every page sits under exactly one heading, in the sidebar's order")
    func everyPageListedOnce() {
        let listed = SettingsSection.allCases.flatMap(\.pages)
        #expect(listed.count == Set(listed).count)
        #expect(Set(listed) == Set(SettingsPage.allCases))
        #expect(listed == [.accounts, .general, .notifications, .appearance, .menuBar, .softwareUpdate, .about, .privacy, .terms])
    }

    @Test("Headings and page titles are set and unique")
    func titles() {
        #expect(SettingsSection.allCases.map(\.title) == ["Services", "Preferences", "Menuki"])
        // A heading never repeats the name of a page under it.
        #expect(SettingsSection.allCases.allSatisfy { section in !section.pages.map(\.title).contains(section.title) })
        #expect(Set(SettingsPage.allCases.map(\.title)).count == SettingsPage.allCases.count)
    }
}
