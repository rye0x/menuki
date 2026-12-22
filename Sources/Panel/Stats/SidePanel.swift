import AppKit
import SwiftUI

/// Space between the menu bar panel and a side panel.
let SIDE_PANEL_GAP: CGFloat = 10
/// A quick fade in; opening on hover happens often, so no movement.
let SIDE_PANEL_FADE_SECONDS: Double = 0.12

/// Where a side panel goes, and how wide it is.
struct SidePanelFit: Equatable {
    let x: CGFloat
    let width: CGFloat
}

/// Right of the panel, as wide as the room there allows within `widths`. Left of it, at full width, only when
/// even the narrowest wouldn't fit on the right.
func fitSidePanel(beside panel: NSRect, widths: ClosedRange<CGFloat>, screen: NSRect) -> SidePanelFit {
    let right = panel.maxX + SIDE_PANEL_GAP
    let room = screen.maxX - right
    guard room >= widths.lowerBound else {
        return SidePanelFit(x: panel.minX - SIDE_PANEL_GAP - widths.upperBound, width: widths.upperBound)
    }
    return SidePanelFit(x: right, width: min(room, widths.upperBound))
}

/// Shows `content` beside the menu bar panel: no arrow, lined up with the view it's the background of,
/// sized to the room there, and closed with the panel.
struct SidePanel<Content: View>: NSViewRepresentable {
    @Binding var isPresented: Bool
    let widths: ClosedRange<CGFloat>
    /// How far the side panel's top sits above the anchor's top, so a title inside it can line up with one in the anchor.
    let raisedBy: CGFloat
    /// Called as the pointer enters and leaves the side panel, so the row can keep it open.
    let onHover: (Bool) -> Void
    /// Builds the content at the width that fits.
    @ViewBuilder let content: (CGFloat) -> Content

    func makeNSView(context: Context) -> NSView { NSView() }

    func updateNSView(_ anchor: NSView, context: Context) {
        let controller = context.coordinator
        controller.onHover = onHover
        controller.onClose = { isPresented = false }
        if isPresented {
            controller.show({ AnyView(content($0)) }, beside: anchor, widths: widths, raisedBy: raisedBy)
        } else {
            controller.close()
        }
    }

    static func dismantleNSView(_ anchor: NSView, coordinator: SidePanelController) { coordinator.close() }

    func makeCoordinator() -> SidePanelController { SidePanelController() }
}

@MainActor
final class SidePanelController {
    var onHover: (Bool) -> Void = { _ in }
    var onClose: () -> Void = {}
    private var window: NSPanel?
    private var host: HoverHostingView?
    private var parentObserver: NSObjectProtocol?

    func show(_ content: (CGFloat) -> AnyView, beside anchor: NSView, widths: ClosedRange<CGFloat>, raisedBy: CGFloat) {
        guard let parent = anchor.window else { return }
        let screen = parent.screen?.visibleFrame ?? .infinite
        let fit = fitSidePanel(beside: parent.frame, widths: widths, screen: screen)
        let window = self.window ?? makeWindow()
        host?.rootView = content(fit.width)
        host?.onHover = { [weak self] in self?.onHover($0) }
        let size = CGSize(width: fit.width, height: host?.fittingSize.height ?? 0)
        window.setFrame(frame(for: size, x: fit.x, beside: anchor, in: parent, screen: screen, raisedBy: raisedBy), display: true)
        guard window.parent == nil else { return }
        parent.addChildWindow(window, ordered: .above)
        fadeIn(window)
        observeClosing(of: parent)
    }

    func close() {
        guard let window else { return }
        window.parent?.removeChildWindow(window)
        window.orderOut(nil)
        if let parentObserver { NotificationCenter.default.removeObserver(parentObserver) }
        parentObserver = nil
    }

    private func makeWindow() -> NSPanel {
        let window = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.level = .popUpMenu
        let host = HoverHostingView(rootView: AnyView(EmptyView()))
        window.contentView = host
        self.window = window
        self.host = host
        return window
    }

    /// Its top sits `raisedBy` above the anchor's
    /// top and it grows downward, moving only as far as it must to stay on screen.
    private func frame(for size: CGSize, x: CGFloat, beside anchor: NSView, in parent: NSWindow, screen: NSRect, raisedBy: CGFloat) -> NSRect {
        let anchorFrame = parent.convertToScreen(anchor.convert(anchor.bounds, to: nil))
        let top = min(anchorFrame.maxY + raisedBy, screen.maxY)
        let y = max(top - size.height, screen.minY)
        return NSRect(origin: CGPoint(x: x, y: y), size: size)
    }

    private func fadeIn(_ window: NSWindow) {
        window.alphaValue = 0
        NSAnimationContext.runAnimationGroup { context in
            context.duration = SIDE_PANEL_FADE_SECONDS
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            window.animator().alphaValue = 1
        }
    }

    /// The menu bar panel hides when it loses focus; the side panel goes with it.
    private func observeClosing(of parent: NSWindow) {
        parentObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification, object: parent, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.close()
                self?.onClose()
            }
        }
    }
}

/// Reports the pointer entering and leaving even though the side panel never becomes the key window,
/// which SwiftUI's onHover needs.
final class HoverHostingView: NSHostingView<AnyView> {
    var onHover: (Bool) -> Void = { _ in }
    private var hoverArea: NSTrackingArea?

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverArea { removeTrackingArea(hoverArea) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self)
        addTrackingArea(area)
        hoverArea = area
    }

    override func mouseEntered(with event: NSEvent) { onHover(true) }
    override func mouseExited(with event: NSEvent) { onHover(false) }
}
