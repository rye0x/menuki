import SwiftUI

let PREVIEW_BAR_HEIGHT: CGFloat = 34

/// The chosen style on a light bar and a dark bar, since a menu bar can be either.
struct MenuBarPreview: View {
    let entries: [MenuBarEntry]
    let style: MenuBarStyle
    let metric: MenuBarMetric

    var body: some View {
        HStack(spacing: 12) {
            bar(.light)
            bar(.dark)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Preview of the \(style.title) style")
    }

    private func bar(_ scheme: ColorScheme) -> some View {
        MenuBarContent(entries: entries, style: style, metric: metric)
            .frame(maxWidth: .infinity, minHeight: PREVIEW_BAR_HEIGHT)
            .background(scheme == .dark ? Color(white: 0.16) : Color(white: 0.94))
            .clipShape(RoundedRectangle(cornerRadius: CARD_RADIUS, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: CARD_RADIUS, style: .continuous).strokeBorder(.primary.opacity(0.08)))
            .environment(\.colorScheme, scheme)
    }
}
