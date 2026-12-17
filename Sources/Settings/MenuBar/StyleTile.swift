import SwiftUI

struct StyleTile: View {
    let style: MenuBarStyle
    let entries: [MenuBarEntry]
    let metric: MenuBarMetric
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                MenuBarContent(entries: entries, style: style, metric: metric)
                    .frame(maxWidth: .infinity, minHeight: 34)
                    .background(.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                VStack(alignment: .leading, spacing: 1) {
                    Text(style.title).font(.system(size: 12, weight: .semibold))
                    Text(style.detail).font(.system(size: 10.5)).foregroundStyle(.secondary)
                }
            }
            .padding(10)
            .background(.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: CARD_RADIUS, style: .continuous))
            .overlay(selectionBorder)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(style.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var selectionBorder: some View {
        RoundedRectangle(cornerRadius: CARD_RADIUS, style: .continuous)
            .strokeBorder(isSelected ? AccentColor.butter.color : .primary.opacity(0.08), lineWidth: isSelected ? 2 : 1)
    }
}
