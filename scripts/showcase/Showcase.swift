import ImageIO
import ScreenCaptureKit
import SwiftUI

/// Builds README demo frames from Menuki's real views in demo mode (menu bar, panel, stats popover), over a waves wallpaper,
/// and saves each step as a PNG with screencapture, then the Settings stills.
/// Usage: Showcase <frames-dir> <stills-dir> --demo
let STAGE = NSRect(x: 100, y: 100, width: 1200, height: 760)   // bottom-left screen coordinates
let BAR_HEIGHT: CGFloat = 30

/// The stage sits above every other app, on whichever Space is showing (a full-screen app's included),
/// so its glass is drawn over the wallpaper below and not over whatever else is open.
let BACKDROP_LEVEL = NSWindow.Level(rawValue: NSWindow.Level.screenSaver.rawValue - 2)
let STAGE_LEVEL = NSWindow.Level(rawValue: NSWindow.Level.screenSaver.rawValue - 1)

@MainActor func stageWindow(_ window: NSWindow, level: NSWindow.Level = STAGE_LEVEL) {
    window.level = level
    window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
}

@MainActor func window(_ frame: NSRect, _ view: some View, opaque: Bool = false) -> NSWindow {
    let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.isOpaque = opaque
    window.backgroundColor = .clear
    window.hasShadow = !opaque
    stageWindow(window)
    window.contentView = NSHostingView(rootView: view)
    return window
}

/// Waits while the stage is off its place, which happens while macOS slides between Spaces,
/// so a frame is never taken mid-slide. Gives up after a few seconds.
@MainActor func stageInPlace() async throws -> SCShareableContent {
    for _ in 0..<STAGE_WAIT_ATTEMPTS {
        let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
        let backdrop = content.windows.first { $0.owningApplication?.processID == getpid() && $0.frame.size == STAGE.size }
        if let display = content.displays.first(where: { $0.displayID == CGMainDisplayID() }),
           backdrop?.frame.origin == CGPoint(x: STAGE.minX, y: CGFloat(display.height) - STAGE.maxY) { return content }
        try await Task.sleep(for: .milliseconds(300))
    }
    fatalError("The stage never settled in place: was the Mac switching Spaces? Run it again and leave the Mac alone.")
}

let STAGE_WAIT_ATTEMPTS = 20

/// Saves `rect` (bottom-left screen coordinates, the whole stage by default) at the display's full resolution.
/// Only this process's windows are captured, so nothing else on the screen can end up in a frame.
@MainActor func capture(_ name: String, out: String, rect: NSRect = STAGE) async {
    do {
        let content = try await stageInPlace()
        guard let display = content.displays.first(where: { $0.displayID == CGMainDisplayID() }),
              let me = content.applications.first(where: { $0.processID == getpid() }) else { fatalError("Showcase isn't on screen") }
        let filter = SCContentFilter(display: display, including: [me], exceptingWindows: [])
        // The whole display, cropped here: ScreenCaptureKit's own sourceRect sometimes returns a shifted frame.
        let scale = CGFloat(filter.pointPixelScale)
        let config = SCStreamConfiguration()
        config.width = Int(CGFloat(display.width) * scale)
        config.height = Int(CGFloat(display.height) * scale)
        config.showsCursor = false
        let screen = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
        let crop = CGRect(x: rect.minX, y: CGFloat(display.height) - rect.maxY, width: rect.width, height: rect.height)
        let image = screen.cropping(to: crop.applying(CGAffineTransform(scaleX: scale, y: scale)).integral)!
        let file = URL(fileURLWithPath: "\(out)/\(name).png")
        let destination = CGImageDestinationCreateWithURL(file as CFURL, "public.png" as CFString, 1, nil)!
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { fatalError("Couldn't write \(file.path)") }
    } catch {
        fatalError("Capture failed (does your terminal have Screen Recording permission?): \(error)")
    }
}

/// Space kept around the Settings window in each still, so its shadow and the wallpaper show.
let STILL_MARGIN: CGFloat = 28
let STILLS: [(page: SettingsPage, file: String)] = [
    (.accounts, "settings-accounts"), (.notifications, "settings-notifications"),
    (.appearance, "settings-appearance"), (.menuBar, "settings-menubar"),
]

/// Screen point (bottom-left origin) for a point inside the stage given from its top-left.
func stagePoint(_ x: CGFloat, _ yFromTop: CGFloat) -> NSPoint { NSPoint(x: STAGE.minX + x, y: STAGE.maxY - yFromTop) }

struct MenuBarStrip: View {
    let usage: UsageStore

    var body: some View {
        HStack(spacing: 18) {
            Image(systemName: "apple.logo").font(.system(size: 14, weight: .semibold))
            Text("Finder").font(.system(size: 13, weight: .bold))
            Text("File").font(.system(size: 13))
            Text("Edit").font(.system(size: 13))
            Spacer()
            MenuBarContent(entries: MenuBarEntry.all(from: usage), style: .compactStacked, metric: .weekly)
            Spacer().frame(width: 150)
            Image(systemName: "wifi")
            Image(systemName: "battery.75percent")
            Text("Fri 11:30 AM").font(.system(size: 13, weight: .medium))
        }
        .font(.system(size: 13))
        .padding(.horizontal, 16)
        .frame(height: BAR_HEIGHT)
        .background(.black.opacity(0.28))
        .background(VibrancyBackground(material: .headerView))
        .environment(\.colorScheme, .dark)
    }
}

/// Layered waves from deep blue to warm orange, in the spirit of the macOS wallpapers.
struct WavesWallpaper: View {
    private static let BANDS: [(Color, CGFloat)] = [
        (Color(red: 0.20, green: 0.24, blue: 0.66), 0.10), (Color(red: 0.36, green: 0.25, blue: 0.74), 0.30),
        (Color(red: 0.62, green: 0.30, blue: 0.70), 0.48), (Color(red: 0.86, green: 0.40, blue: 0.48), 0.64),
        (Color(red: 0.95, green: 0.58, blue: 0.42), 0.78), (Color(red: 0.97, green: 0.70, blue: 0.45), 0.92),
    ]

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color(red: 0.03, green: 0.04, blue: 0.12)
                ForEach(Self.BANDS.indices, id: \.self) { index in
                    wave(top: Self.BANDS[index].1, in: geo.size).fill(Self.BANDS[index].0)
                        .shadow(color: .black.opacity(0.25), radius: 18, y: -6)
                }
            }
        }
    }

    /// A band whose upper edge rises from left to right in one long S-curve, filled down to the bottom.
    private func wave(top: CGFloat, in size: CGSize) -> Path {
        Path { path in
            let start = size.height * (0.35 + top * 0.75), end = size.height * (top * 0.55 - 0.05)
            path.move(to: CGPoint(x: 0, y: start))
            path.addCurve(to: CGPoint(x: size.width, y: end),
                          control1: CGPoint(x: size.width * 0.45, y: start + size.height * 0.12),
                          control2: CGPoint(x: size.width * 0.55, y: end - size.height * 0.12))
            path.addLine(to: CGPoint(x: size.width, y: size.height))
            path.addLine(to: CGPoint(x: 0, y: size.height))
            path.closeSubpath()
        }
    }
}

struct Pointer: View {
    var body: some View { Image(nsImage: NSCursor.arrow.image).shadow(radius: 1) }
}

@main struct Showcase {
    @MainActor static func main() async {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        AppearanceMode.dark.apply()
        app.applicationIconImage = Bundle.main.image(forResource: "AppIcon")
        let out = CommandLine.arguments[1], stillsOut = CommandLine.arguments[2]
        let accounts = AccountsStore(); let usage = UsageStore(accounts: accounts); let stats = StatsStore()
        usage.states = Demo.states(for: accounts.accounts)
        await stats.load(accounts.accounts)

        let backdrop = window(STAGE, WavesWallpaper(), opaque: true)
        stageWindow(backdrop, level: BACKDROP_LEVEL)
        backdrop.orderFrontRegardless()
        let bar = window(NSRect(x: STAGE.minX, y: STAGE.maxY - BAR_HEIGHT, width: STAGE.width, height: BAR_HEIGHT), MenuBarStrip(usage: usage), opaque: true)
        bar.orderFrontRegardless()
        let pointer = window(NSRect(x: 0, y: 0, width: 32, height: 32), Pointer())
        pointer.hasShadow = false
        stageWindow(pointer, level: .screenSaver)
        func movePointer(_ x: CGFloat, _ y: CGFloat) { pointer.setFrameTopLeftPoint(stagePoint(x, y)); pointer.orderFrontRegardless() }
        func pause(_ seconds: Double) async { try? await Task.sleep(for: .seconds(seconds)) }

        // The Menuki item sits left of the clock area; find it from the strip's layout.
        let itemX: CGFloat = 800
        movePointer(itemX - 160, 220); await pause(2.5); await capture("01-bar", out: out)
        movePointer(itemX + 4, 12); await pause(0.4); await capture("02-point", out: out)

        let panelView = UsagePanel(store: usage, accounts: accounts, stats: stats)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        let size = NSHostingView(rootView: panelView).fittingSize
        let panelX = itemX - PANEL_WIDTH / 2
        let panel = window(NSRect(x: STAGE.minX + panelX, y: STAGE.maxY - BAR_HEIGHT - 6 - size.height, width: PANEL_WIDTH, height: size.height), panelView)
        panel.orderFrontRegardless()
        await pause(1.2); await capture("03-panel", out: out)

        // Over the first account's "7 days" row, which sits about 173 points below the panel's top.
        movePointer(panelX + 160, BAR_HEIGHT + 6 + 173); await pause(0.4); await capture("04-hover", out: out)
        NotificationCenter.default.post(name: Demo.SHOW_STATS, object: true)
        await pause(1.2); await capture("05-stats", out: out)
        print("frames saved")

        NotificationCenter.default.post(name: Demo.SHOW_STATS, object: false)
        panel.orderOut(nil); pointer.orderOut(nil)
        let settings = NSWindow(contentRect: NSRect(x: STAGE.midX - SETTINGS_WIDTH / 2, y: STAGE.minY + 70, width: SETTINGS_WIDTH, height: SETTINGS_HEIGHT),
                                styleMask: [.titled, .closable], backing: .buffered, defer: false)
        settings.title = "Settings"
        stageWindow(settings)
        settings.contentView = NSHostingView(rootView: SettingsView(accounts: accounts, usage: usage, stats: stats))
        settings.orderFrontRegardless()
        for still in STILLS {
            UserDefaults.standard.set(still.page.rawValue, forKey: SETTINGS_PAGE_KEY)
            await pause(1.0); await capture(still.file, out: stillsOut, rect: settings.frame.insetBy(dx: -STILL_MARGIN, dy: -STILL_MARGIN))
        }
        print("stills saved")
    }
}
