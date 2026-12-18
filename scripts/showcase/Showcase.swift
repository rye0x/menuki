import SwiftUI

/// Builds README showcase frames from Tokki's real views in demo mode, over a clean wallpaper,
/// and saves each step as a PNG with screencapture. Run with --demo.
let STAGE = NSRect(x: 100, y: 100, width: 1200, height: 760)   // bottom-left screen coordinates
let BAR_HEIGHT: CGFloat = 30
let SCREEN_HEIGHT = NSScreen.main!.frame.height

@MainActor func window(_ frame: NSRect, _ view: some View, opaque: Bool = false) -> NSWindow {
    let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.isOpaque = opaque
    window.backgroundColor = .clear
    window.hasShadow = !opaque
    window.level = .floating
    window.contentView = NSHostingView(rootView: view)
    return window
}

@MainActor func capture(_ name: String, out: String) {
    let top = SCREEN_HEIGHT - STAGE.maxY
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
    process.arguments = ["-x", "-R", "\(Int(STAGE.minX)),\(Int(top)),\(Int(STAGE.width)),\(Int(STAGE.height))", "\(out)/\(name).png"]
    try? process.run(); process.waitUntilExit()
}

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
        let out = CommandLine.arguments[1]
        let accounts = AccountsStore(); let usage = UsageStore(accounts: accounts); let stats = StatsStore()
        usage.states = Demo.states(for: accounts.accounts)
        await stats.load(accounts.accounts)

        let backdrop = window(STAGE, WavesWallpaper(), opaque: true)
        backdrop.level = .floating
        backdrop.orderFrontRegardless()
        let bar = window(NSRect(x: STAGE.minX, y: STAGE.maxY - BAR_HEIGHT, width: STAGE.width, height: BAR_HEIGHT), MenuBarStrip(usage: usage), opaque: true)
        bar.orderFrontRegardless()
        let pointer = window(NSRect(x: 0, y: 0, width: 32, height: 32), Pointer())
        pointer.hasShadow = false
        pointer.level = .screenSaver
        func movePointer(_ x: CGFloat, _ y: CGFloat) { pointer.setFrameTopLeftPoint(stagePoint(x, y)); pointer.orderFrontRegardless() }
        func pause(_ seconds: Double) async { try? await Task.sleep(for: .seconds(seconds)) }

        // The Tokki item sits left of the clock area; find it from the strip's layout.
        let itemX: CGFloat = 800
        movePointer(itemX - 160, 220); await pause(2.5); capture("01-bar", out: out)
        movePointer(itemX + 4, 12); await pause(0.4); capture("02-point", out: out)

        let panelView = UsagePanel(store: usage, accounts: accounts, stats: stats)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        let size = NSHostingView(rootView: panelView).fittingSize
        let panel = window(NSRect(x: STAGE.minX + itemX - 132, y: STAGE.maxY - BAR_HEIGHT - 6 - size.height, width: 264, height: size.height), panelView)
        panel.orderFrontRegardless()
        await pause(1.2); capture("03-panel", out: out)

        movePointer(itemX - 132 + 170, 216); await pause(0.4); capture("04-hover", out: out)
        NotificationCenter.default.post(name: Demo.SHOW_STATS, object: true)
        await pause(1.2); capture("05-stats", out: out)
        NotificationCenter.default.post(name: Demo.SHOW_STATS, object: false)
        await pause(0.5)
        panel.orderOut(nil)

        UserDefaults.standard.set(SettingsPage.appearance.rawValue, forKey: SETTINGS_PAGE_KEY)
        let settings = NSWindow(contentRect: NSRect(x: STAGE.midX - SETTINGS_WIDTH / 2, y: STAGE.minY + 70, width: SETTINGS_WIDTH, height: SETTINGS_HEIGHT),
                                styleMask: [.titled, .closable], backing: .buffered, defer: false)
        settings.title = "Settings"
        settings.level = .floating
        settings.contentView = NSHostingView(rootView: SettingsView(accounts: accounts, usage: usage))
        settings.orderFrontRegardless()
        let sidebarX = STAGE.width / 2 - SETTINGS_WIDTH / 2 + 80
        let settingsTop = STAGE.height - 70 - SETTINGS_HEIGHT - 28
        movePointer(sidebarX + 120, settingsTop + 28 + 158); await pause(1.2); capture("06-appearance", out: out)
        UserDefaults.standard.set(SettingsPage.menuBar.rawValue, forKey: SETTINGS_PAGE_KEY)
        movePointer(sidebarX + 110, settingsTop + 28 + 188); await pause(1.0); capture("07-menubar", out: out)
        UserDefaults.standard.set(SettingsPage.accounts.rawValue, forKey: SETTINGS_PAGE_KEY)
        movePointer(sidebarX + 110, settingsTop + 28 + 66); await pause(1.0); capture("08-accounts", out: out)
        print("frames saved")
    }
}
