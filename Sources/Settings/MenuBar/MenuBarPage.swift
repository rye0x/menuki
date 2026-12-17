import SwiftUI

let STYLE_COLUMNS = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

struct MenuBarPage: View {
    @ObservedObject var usage: UsageStore
    @AppStorage(MENU_BAR_STYLE_KEY) private var style = MenuBarStyle.compactStacked
    @AppStorage(MENU_BAR_METRIC_KEY) private var metric = MenuBarMetric.weekly

    private var entries: [MenuBarEntry] { MenuBarEntry.all(from: usage) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SettingsPageHeader(title: "Menu Bar", subtitle: "Choose how Tokki looks in the menu bar.")
            MenuBarPreview(entries: entries, style: style, metric: metric)
            SectionLabel(text: "Style")
            LazyVGrid(columns: STYLE_COLUMNS, spacing: 12) {
                ForEach(MenuBarStyle.allCases) { option in
                    StyleTile(style: option, entries: entries, metric: metric, isSelected: option == style) { style = option }
                }
            }
            if style.usesMetric { metricCard }
        }
    }

    private var metricCard: some View {
        SettingsCard {
            SettingsRow(title: "Shows", detail: "The limit this style shows for each account.") {
                Picker("Shows", selection: $metric) {
                    ForEach(MenuBarMetric.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented).labelsHidden().fixedSize()
            }
        }
    }
}
