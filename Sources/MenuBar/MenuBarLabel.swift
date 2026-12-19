import SwiftUI

/// The menu bar shows only plain text or an image, so the content is drawn into an image
/// in the menu bar's colors. That keeps each logo in its original colors.
struct MenuBarLabel: View {
    @ObservedObject var store: UsageStore
    @ObservedObject var appearance: MenuBarAppearance
    let style: MenuBarStyle
    let metric: MenuBarMetric
    /// Account colors come from the theme, so a new theme must redraw the image.
    let theme: Theme
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        if let image = renderImage() {
            Image(nsImage: image).accessibilityLabel(store.menuTitle(showing: metric))
        } else {
            Text("Menuki")
        }
    }

    private func renderImage() -> NSImage? {
        let content = MenuBarContent(entries: MenuBarEntry.all(from: store), style: style, metric: metric)
            .environment(\.colorScheme, appearance.colorScheme)
        let renderer = ImageRenderer(content: content)
        renderer.scale = max(displayScale, 2)
        let image = renderer.nsImage
        image?.isTemplate = false
        return image
    }
}
