import SwiftUI

struct SettingsSidebar: View {
    @Binding var selection: SettingsPage

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Settings")
                .font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                .padding(.horizontal, 10).padding(.top, 6).padding(.bottom, 8)
            ForEach(SettingsPage.allCases) { page in
                SidebarItem(page: page, isSelected: page == selection) { selection = page }
            }
            Spacer()
            Text("Version \(appVersion)").font(.system(size: 10)).foregroundStyle(.tertiary).padding(.horizontal, 10)
        }
        .padding(12)
        .frame(width: SIDEBAR_WIDTH)
        .frame(maxHeight: .infinity)
        .background(VibrancyBackground(material: .sidebar).ignoresSafeArea())
    }
}

struct SidebarItem: View {
    let page: SettingsPage
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(page.title)
                .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 10).padding(.vertical, 6)
            .background(.primary.opacity(isSelected ? 0.08 : 0), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
