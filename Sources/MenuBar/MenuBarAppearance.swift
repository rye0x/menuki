import AppKit

/// Joins a light and a dark drawing into one image that picks its version each time it is drawn.
/// Every display has its own menu bar, light or dark to match its wallpaper, and macOS shows the same
/// image in all of them, so one fixed color would be unreadable on some.
func menuBarImage(light: NSImage, dark: NSImage) -> NSImage {
    let image = NSImage(size: light.size, flipped: false) { bounds in
        let isDark = NSAppearance.currentDrawing().bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        (isDark ? dark : light).draw(in: bounds)
        return true
    }
    // A cached drawing would carry the first display's version over to the others.
    image.cacheMode = .never
    image.isTemplate = false
    return image
}
