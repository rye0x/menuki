import AppKit
import SwiftUI

/// Space between the menu bar panel and a side panel.
let SIDE_PANEL_GAP: CGFloat = 10
/// A quick fade in; opening on hover happens often, so no movement.
let SIDE_PANEL_FADE_SECONDS: Double = 0.12

/// Shows `content` beside the menu bar panel: no arrow, lined up with the view it's the background of,
/// on the side with room, and closed with the panel.
struct SidePanel<Content: View>: NSViewRepresentable {
    @Binding var isPresented: Bool
    /// How far the side panel's top sits above the anchor's top, so a title inside it can line up with one in the anchor.
    let raisedBy: CGFloat
    /// Called as the pointer enters and leaves the side panel, so the row can keep it open.
    let onHover: (Bool) -> Void
    @ViewBuilder let content: () -> Content

    func makeNSView(context: Context) -> NSView { NSView() }

    func updateNSView(_ anchor: NSView, context: Context) {
        let controller = context.coordinator
        controller.onHover = onHover
        controller.onClose = { isPresented = false }
        if isPresented {
            controller.show(AnyView(content()), beside: anchor, raisedBy: raisedBy)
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

    func show(_ content: AnyView, beside anchor: NSView, raisedBy: CGFloat) {
        guard let parent = anchor.window else { return }
        let window = self.window ?? makeWindow()
        host?.rootView = content
        host?.onHover = { [weak self] in self?.onHover($0) }
        window.setFrame(frame(for: host?.fittingSize ?? .zero, beside: anchor, in: parent, raisedBy: raisedBy), display: true)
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

    /// Right of the panel, or left when the screen ends there. Its top sits `raisedBy` above the anchor's
    /// top and it grows downward, moving only as far as it must to stay on screen.
    private func frame(for size: CGSize, beside anchor: NSView, in parent: NSWindow, raisedBy: CGFloat) -> NSRect {
        let anchorFrame = parent.convertToScreen(anchor.convert(anchor.bounds, to: nil))
        let screen = parent.screen?.visibleFrame ?? .infinite
        let right = parent.frame.maxX + SIDE_PANEL_GAP
        let x = right + size.width <= screen.maxX ? right : parent.frame.minX - SIDE_PANEL_GAP - size.width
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
