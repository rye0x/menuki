import SwiftUI

struct SettingsSidebar: View {
    @Binding var selection: SettingsPage
    /// Marks Software Update when there's a newer version.
    let hasUpdate: Bool
    /// Nil when it isn't a holiday.
    let onOpenGift: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(SettingsSection.allCases) { section in
                Text(section.title)
                    .font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                    .padding(.horizontal, 10).padding(.top, section == SettingsSection.allCases.first ? 4 : 14).padding(.bottom, 4)
                    .accessibilityAddTraits(.isHeader)
                ForEach(section.pages) { page in
                    SidebarItem(page: page, isSelected: page == selection, hasBadge: hasUpdate && page == .softwareUpdate) { selection = page }
                }
            }
            Spacer()
            if let onOpenGift {
                Button("Open your gift", action: onOpenGift)
                    .buttonStyle(.link).font(.system(size: 11)).padding(.horizontal, 10).padding(.bottom, 4)
            }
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
    let hasBadge: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(page.title)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? .white : .primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if hasBadge {
                    Text("1").font(.system(size: 10, weight: .bold)).foregroundStyle(.white)
                        .frame(width: 16, height: 16).background(.red, in: Circle())
                        .accessibilityLabel("Update available")
                }
            }
                .padding(.horizontal, 10).padding(.vertical, 6)
            .background(isSelected ? Color.accentColor : .clear, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
