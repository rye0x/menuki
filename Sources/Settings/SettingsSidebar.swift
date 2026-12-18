import SwiftUI

struct SettingsSidebar: View {
    @Binding var selection: SettingsPage

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(SettingsSection.allCases) { section in
                Text(section.title)
                    .font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                    .padding(.horizontal, 10).padding(.top, section == SettingsSection.allCases.first ? 4 : 14).padding(.bottom, 4)
                    .accessibilityAddTraits(.isHeader)
                ForEach(section.pages) { page in
                    SidebarItem(page: page, isSelected: page == selection) { selection = page }
                }
            }
            Spacer()
            Text("Version \(appVersion)").font(.system(size: 10)).foregroundStyle(.tertiary).padding(.horizontal, 10)
        }
        .padding(12)
        .frame(width: SIDEBAR_WIDTH)
        .frame(maxHeight: .infinity)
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
                .foregroundStyle(isSelected ? .white : .primary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 10).padding(.vertical, 6)
            .background(isSelected ? Color.accentColor : .clear, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
