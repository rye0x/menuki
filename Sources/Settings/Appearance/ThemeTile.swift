import SwiftUI

let THEME_SWATCH_SIZE: CGFloat = 12
let THEME_PREVIEW_BAR_HEIGHT: CGFloat = 5

/// One theme to pick: a tiny account card in its colors, its eight swatches, and its name.
struct ThemeTile: View {
    let theme: Theme
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                preview
                swatches
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 6) {
                        Text(theme.title).font(.system(size: 12, weight: .semibold))
                        if theme == .menuki { DefaultTag() }
                    }
                    Text(theme.detail).font(.system(size: 10.5)).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            .padding(10)
            .background(GLASS_CARD_FILL, in: RoundedRectangle(cornerRadius: CARD_RADIUS, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: CARD_RADIUS, style: .continuous)
                .strokeBorder(isSelected ? theme.color(for: theme.accent) : GLASS_CARD_STROKE, lineWidth: isSelected ? 2 : 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(theme.title) theme")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// A badge and two usage bars, as an account would look in the panel.
    private var preview: some View {
        HStack(spacing: 8) {
            Text("P")
                .font(.system(size: 9, weight: .heavy, design: .rounded))
                .foregroundStyle(INK)
                .frame(width: 18, height: 18)
                .background(theme.color(for: .sky), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
            VStack(spacing: 4) {
                bar(fill: 0.35, slot: .sky)
                bar(fill: 0.7, slot: theme.accent)
            }
        }
        .padding(8)
        .background(.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
    }

    private func bar(fill: CGFloat, slot: AccentColor) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(.primary.opacity(0.08))
                Capsule().fill(theme.color(for: slot)).frame(width: geo.size.width * fill)
            }
        }
        .frame(height: THEME_PREVIEW_BAR_HEIGHT)
    }

    private var swatches: some View {
        HStack(spacing: 4) {
            ForEach(AccentColor.allCases) { slot in
                Circle().fill(theme.color(for: slot)).frame(width: THEME_SWATCH_SIZE, height: THEME_SWATCH_SIZE)
            }
        }
        .accessibilityHidden(true)
    }
}

struct DefaultTag: View {
    var body: some View {
        Text("Default")
            .font(.system(size: 9, weight: .semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 5).padding(.vertical, 1)
            .background(.primary.opacity(0.08), in: Capsule())
    }
}
