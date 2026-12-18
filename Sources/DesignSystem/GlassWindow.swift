import SwiftUI

/// Makes the window it sits in see-through end to end: a clear title bar with the content running under it,
/// and no opaque window background, so the frosted material behind the content is all you see.
struct GlassWindow: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { WindowConfigurator() }
    func updateNSView(_ nsView: NSView, context: Context) {}

    private final class WindowConfigurator: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window else { return }
            window.titlebarAppearsTransparent = true
            window.styleMask.insert(.fullSizeContentView)
            window.isOpaque = false
            window.backgroundColor = .clear
        }
    }
}
