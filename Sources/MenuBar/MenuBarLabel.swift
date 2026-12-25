import SwiftUI

/// The menu bar shows only plain text or an image, so the content is drawn into an image
/// in the menu bar's colors, once for light and once for dark. That keeps each logo in its original colors.
struct MenuBarLabel: View {
    @ObservedObject var store: UsageStore
    let style: MenuBarStyle
    let metric: MenuBarMetric
    /// Account colors come from the theme, so a new theme must redraw the image.
    let theme: Theme
    @Environment(\.displayScale) private var displayScale
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        // The label is the one view that is always there, so clicked notices are handled here.
        label.onReceive(Notifier.shared.clickedNotice) { kind in
            switch kind {
            case .update: openSettings(at: .softwareUpdate)
            case .gift: openSettings(at: .accounts, showingGift: true)
            }
        }
    }

    @ViewBuilder private var label: some View {
        if let light = renderImage(.light), let dark = renderImage(.dark) {
            Image(nsImage: menuBarImage(light: light, dark: dark)).accessibilityLabel(store.menuTitle(showing: metric))
        } else {
            Text("Menuki")
        }
    }

    private func renderImage(_ colorScheme: ColorScheme) -> NSImage? {
        let content = MenuBarContent(entries: MenuBarEntry.all(from: store), style: style, metric: metric)
            .environment(\.colorScheme, colorScheme)
        let renderer = ImageRenderer(content: content)
        renderer.scale = max(displayScale, 2)
        return renderer.nsImage
    }
}
