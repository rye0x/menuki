import AppKit
import SwiftUI

/// Where the panel's left edge goes so the details card, at its narrowest, fits on its right. The panel moves left only as far
/// as the card needs, and only while it still sits under its menu bar item, as menus near the screen's edge do.
/// With less room than that it stays put, and the card opens on the left.
func panelX(openedAt x: CGFloat, panelWidth: CGFloat, itemWidth: CGFloat, detailsWidth: CGFloat, screen: NSRect) -> CGFloat {
    let lastXWithRoom = screen.maxX - detailsWidth - SIDE_PANEL_GAP - panelWidth
    let firstXUnderItem = x + itemWidth - panelWidth
    return lastXWithRoom >= firstXUnderItem ? min(x, lastXWithRoom) : x
}

/// Placed behind the panel's content; moves the panel's window as macOS places it, before anything is hovered.
struct PanelPlacement: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { PanelPlacementView() }
    func updateNSView(_ view: NSView, context: Context) {}
}

private final class PanelPlacementView: NSView {
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        let center = NotificationCenter.default
        center.removeObserver(self)
        guard let window else { return }
        // macOS places the panel under its item after showing it, on every opening, so an earlier move would be undone.
        center.addObserver(self, selector: #selector(makeRoomForDetails), name: NSWindow.didMoveNotification, object: window)
    }

    @objc private func makeRoomForDetails() {
        guard let window, let screen = window.screen, let menuBarItemWidth else { return }
        let x = panelX(openedAt: window.frame.minX, panelWidth: window.frame.width, itemWidth: menuBarItemWidth,
                       detailsWidth: STATS_DETAILS_WIDTHS.lowerBound, screen: screen.visibleFrame)
        guard x != window.frame.minX else { return }
        window.setFrameOrigin(CGPoint(x: x, y: window.frame.minY))
    }

    /// The item is as wide on every display.
    private var menuBarItemWidth: CGFloat? {
        NSApp.windows.first { String(describing: type(of: $0)).contains("StatusBarWindow") }?.frame.width
    }
}
