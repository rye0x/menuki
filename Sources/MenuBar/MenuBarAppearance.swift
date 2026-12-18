import Combine
import SwiftUI

/// Tracks whether the menu bar is light or dark. It can differ from the system appearance,
/// because macOS tints the menu bar to match the wallpaper.
@MainActor
final class MenuBarAppearance: ObservableObject {
    @Published private(set) var colorScheme: ColorScheme = .light
    private var observation: NSKeyValueObservation?
    private var windowSearch: AnyCancellable?

    init() {
        update(from: NSApp?.effectiveAppearance)
        // The status item's window appears only once the item is shown, so keep looking until found.
        windowSearch = NotificationCenter.default.publisher(for: NSWindow.didUpdateNotification)
            .sink { [weak self] _ in self?.observeStatusBarWindow() }
    }

    private func observeStatusBarWindow() {
        guard observation == nil, let window = NSApp.windows.first(where: Self.isStatusBarWindow) else { return }
        windowSearch = nil
        update(from: window.effectiveAppearance)
        observation = window.observe(\.effectiveAppearance) { [weak self] window, _ in
            Task { @MainActor in self?.update(from: window.effectiveAppearance) }
        }
    }

    private static func isStatusBarWindow(_ window: NSWindow) -> Bool {
        String(describing: type(of: window)).contains("StatusBarWindow")
    }

    private func update(from appearance: NSAppearance?) {
        let isDark = appearance?.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        colorScheme = isDark ? .dark : .light
    }
}
