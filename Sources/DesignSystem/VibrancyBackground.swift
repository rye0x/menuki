import SwiftUI

/// Native translucent material behind a view.
struct VibrancyBackground: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .popover

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.blendingMode = .behindWindow
        view.state = .active
        view.material = material
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
    }
}

/// Frosted glass that matches what macOS uses in each mode: a neutral gray frost in light mode,
/// as in System Settings and Finder, and a richer glass in dark mode.
struct AdaptiveGlass: View {
    let dark: NSVisualEffectView.Material
    var light: NSVisualEffectView.Material = .sidebar
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VibrancyBackground(material: colorScheme == .dark ? dark : light)
    }
}
