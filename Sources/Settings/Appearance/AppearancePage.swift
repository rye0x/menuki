import SwiftUI

let THEME_COLUMNS = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

struct AppearancePage: View {
    @AppStorage(APPEARANCE_KEY) private var mode = DEFAULT_APPEARANCE
    @AppStorage(THEME_KEY) private var theme = Theme.menuki

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SettingsPageHeader(title: "Appearance", subtitle: "Light or dark, and the colors Menuki uses.")
            SettingsCard {
                SettingsRow(title: "Mode") {
                    Picker("Mode", selection: $mode) {
                        ForEach(AppearanceMode.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented).labelsHidden().fixedSize()
                }
            }
            .onChange(of: mode) { _, newMode in newMode.apply() }
            SectionLabel(text: "Theme")
            LazyVGrid(columns: THEME_COLUMNS, spacing: 12) {
                ForEach(Theme.allCases) { option in
                    ThemeTile(theme: option, isSelected: option == theme) { theme = option }
                }
            }
        }
    }
}
