import SwiftUI

/// The panel's corner radius, close to the macOS menus'.
let PANEL_CORNER_RADIUS: CGFloat = 12
/// Space between the glass's edge and the rows' highlights, as in macOS menus.
let PANEL_PADDING: CGFloat = 5
/// Rows' highlights stay concentric with the panel's corners.
let PANEL_ROW_RADIUS: CGFloat = PANEL_CORNER_RADIUS - PANEL_PADDING
/// Text inside a row starts this far from the row's highlight.
let PANEL_ROW_INSET: CGFloat = 9
let PANEL_ROW_HEIGHT: CGFloat = 24

/// Text on the glass: white, with brighter grays than the system's so quiet text stays readable
/// whatever is behind the panel.
let PANEL_TEXT = (primary: Color.white, secondary: Color.white.opacity(0.76), tertiary: Color.white.opacity(0.55))

/// Smoky gray frosted glass behind the menu bar panel: the desktop shows through, strongly blurred.
/// The gray layer pulls light and dark backgrounds alike toward one mid-dark gray, so the white text
/// keeps its contrast. With Reduce Transparency on, macOS draws the blur solid on its own.
struct PanelGlass: View {
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PANEL_CORNER_RADIUS)
        ZStack {
            FrostView()
            shape.fill(GLASS_TINT)
        }
        .clipShape(shape)
        .overlay(PanelGlassEdge())
    }
}

let GLASS_TINT = Color(white: 0.22).opacity(0.5)

/// Light catching the glass's edge: brighter along the top, fading toward the bottom.
struct PanelGlassEdge: View {
    var body: some View {
        RoundedRectangle(cornerRadius: PANEL_CORNER_RADIUS)
            .strokeBorder(LinearGradient(colors: [.white.opacity(0.28), .white.opacity(0.08)],
                                         startPoint: .top, endPoint: .bottom), lineWidth: 1)
            .allowsHitTesting(false)
    }
}

/// The same frost for a popover from the panel, such as the 7-day details. The popover keeps
/// its own shape and arrow; this replaces only its fill.
struct PopoverGlass: View {
    var body: some View {
        ZStack {
            VibrancyBackground(material: .hudWindow)
            GLASS_TINT
        }
        .ignoresSafeArea()
    }
}

extension View {
    /// The macOS menu highlight behind a row: a soft white fill that appears the moment the pointer arrives.
    func menuRowHighlight(_ isOn: Bool) -> some View {
        background(.white.opacity(isOn ? 0.14 : 0), in: RoundedRectangle(cornerRadius: PANEL_ROW_RADIUS, style: .continuous))
    }
}

/// Hover feedback for the panel's small icon buttons, as in the macOS menu bar: a soft rounded
/// highlight that appears the moment the pointer arrives, and a dimmer one while pressed.
struct GlassIconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        GlassIconButton(configuration: configuration)
    }

    private struct GlassIconButton: View {
        let configuration: ButtonStyleConfiguration
        @State private var isHovered = false

        var body: some View {
            configuration.label
                .foregroundStyle(isHovered ? .primary : .secondary)
                .frame(width: 22, height: 22)
                .background(.white.opacity(configuration.isPressed ? 0.2 : isHovered ? 0.14 : 0),
                            in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .contentShape(Rectangle())
                .onHover { isHovered = $0 }
        }
    }
}

/// The blur itself. It also sets up the panel's window: clear and dark. The window's own shadow is turned off
/// because macOS draws it, with a dark rim, around its smaller system corners instead of the glass's.
/// The glass must fill the window exactly: SwiftUI draws a dark backing across the whole window,
/// so any margin left for a custom shadow shows it.
private struct FrostView: NSViewRepresentable {
    func makeNSView(context: Context) -> FrostNSView {
        let view = FrostNSView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        view.maskImage = roundedMask(radius: PANEL_CORNER_RADIUS)
        return view
    }

    func updateNSView(_ nsView: FrostNSView, context: Context) {}

    final class FrostNSView: NSVisualEffectView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window else { return }
            window.isOpaque = false
            window.backgroundColor = .clear
            window.appearance = NSAppearance(named: .darkAqua)
            window.hasShadow = false
        }
    }

    /// A stretchable rounded rectangle: the corners keep their size at any panel height.
    private func roundedMask(radius: CGFloat) -> NSImage {
        let edge = radius * 2 + 1
        let image = NSImage(size: NSSize(width: edge, height: edge), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        image.resizingMode = .stretch
        return image
    }
}
