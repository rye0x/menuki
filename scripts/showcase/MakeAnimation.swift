import AppKit
import ImageIO
import UniformTypeIdentifiers

/// Usage: MakeAnimation <frames-dir> <out.png or .gif> <width>. A .png output is an animated PNG.
/// Plays a shot list over the captured frames, zooming the camera into the menu bar and the panel,
/// and shows each shot inside a MacBook-style display (black bezel, notch) on a light backdrop.

/// A camera crop in the captured frame's pixels (2x), top-left origin. Every crop keeps the screen's aspect ratio.
struct Camera {
    let x: Double, y: Double, width: Double

    static let SCREEN = CGSize(width: 2400, height: 1520)
    static let FULL = Camera(x: 0, y: 0, width: SCREEN.width)
    /// Close on the Tokki item in the menu bar.
    static let MENU_BAR = Camera(x: 1150, y: 0, width: 900)
    /// The panel and its stats popover.
    static let PANEL = Camera(x: 680, y: 0, width: 1720)

    var rect: CGRect { CGRect(x: x, y: y, width: width, height: width * Camera.SCREEN.height / Camera.SCREEN.width) }

    func interpolated(to other: Camera, _ t: Double) -> Camera {
        Camera(x: x + (other.x - x) * t, y: y + (other.y - y) * t, width: width + (other.width - width) * t)
    }
}

/// One step of the film: a captured frame, where the camera ends up, how long it holds,
/// and how many in-between frames zoom there from the previous shot's camera.
struct Shot {
    let frame: String
    let camera: Camera
    let hold: Double
    var zoomSteps = 0
}

let ZOOM_STEP_SECONDS = 0.07
let SHOTS: [Shot] = [
    Shot(frame: "01-bar", camera: .FULL, hold: 1.2),
    Shot(frame: "02-point", camera: .MENU_BAR, hold: 1.0, zoomSteps: 5),
    Shot(frame: "03-panel", camera: .PANEL, hold: 1.8, zoomSteps: 5),
    Shot(frame: "04-hover", camera: .PANEL, hold: 0.6),
    Shot(frame: "05-stats", camera: .PANEL, hold: 3.2),
    Shot(frame: "05-stats", camera: .FULL, hold: 0.8, zoomSteps: 5),
]

func easeInOut(_ t: Double) -> Double { t < 0.5 ? 2 * t * t : 1 - pow(-2 * t + 2, 2) / 2 }

func load(_ url: URL) -> CGImage {
    let source = CGImageSourceCreateWithURL(url as CFURL, nil)!
    return CGImageSourceCreateImageAtIndex(source, 0, nil)!
}

/// Proportions of the device art, relative to the output width.
let BACKDROP = CGColor(srgbRed: 0.94, green: 0.937, blue: 0.925, alpha: 1)
let BEZEL_COLOR = CGColor(srgbRed: 0.05, green: 0.05, blue: 0.06, alpha: 1)
let RIM_COLOR = CGColor(srgbRed: 0.42, green: 0.42, blue: 0.44, alpha: 1)
let MARGIN_RATIO = 0.05, BEZEL_RATIO = 0.013, CORNER_RATIO = 0.032
let NOTCH_WIDTH_RATIO = 0.12
/// The menu bar is 30 of the 760 points in each captured frame; the notch fills most of its height.
let NOTCH_HEIGHT_OF_SCREEN = 30.0 / 760.0 * 0.82

/// The screen inside a MacBook-like display on a light backdrop. The notch is drawn only when the camera
/// shows the whole screen, since a zoomed shot is no longer the physical display.
func framedInDevice(_ screen: CGImage, width: Int, showsNotch: Bool) -> CGImage {
    let w = Double(width)
    let margin = w * MARGIN_RATIO, bezel = w * BEZEL_RATIO, corner = w * CORNER_RATIO
    let screenW = w - 2 * (margin + bezel)
    let screenH = screenW * Double(screen.height) / Double(screen.width)
    let height = Int(screenH + 2 * (margin + bezel))
    let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.interpolationQuality = .high
    context.setFillColor(BACKDROP)
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))

    let device = CGRect(x: margin, y: margin, width: w - 2 * margin, height: screenH + 2 * bezel)
    let devicePath = CGPath(roundedRect: device, cornerWidth: corner, cornerHeight: corner, transform: nil)
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -w * 0.012), blur: w * 0.03,
                      color: CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.28))
    context.addPath(devicePath); context.setFillColor(BEZEL_COLOR); context.fillPath()
    context.restoreGState()
    context.addPath(devicePath); context.setStrokeColor(RIM_COLOR); context.setLineWidth(max(1, w * 0.0015)); context.strokePath()

    let screenRect = device.insetBy(dx: bezel, dy: bezel)
    let screenCorner = corner - bezel * 0.7
    context.saveGState()
    context.addPath(CGPath(roundedRect: screenRect, cornerWidth: screenCorner, cornerHeight: screenCorner, transform: nil))
    context.clip()
    context.draw(screen, in: screenRect)
    context.restoreGState()

    if showsNotch { drawNotch(in: context, screen: screenRect) }
    return context.makeImage()!
}

func drawNotch(in context: CGContext, screen: CGRect) {
    let notchW = screen.width * NOTCH_WIDTH_RATIO, notchH = screen.height * NOTCH_HEIGHT_OF_SCREEN
    let notch = CGRect(x: screen.midX - notchW / 2, y: screen.maxY - notchH, width: notchW, height: notchH + 2)
    let radius = notchH * 0.45
    let path = CGMutablePath()
    path.move(to: CGPoint(x: notch.minX, y: notch.maxY))
    path.addLine(to: CGPoint(x: notch.minX, y: notch.minY + radius))
    path.addQuadCurve(to: CGPoint(x: notch.minX + radius, y: notch.minY), control: CGPoint(x: notch.minX, y: notch.minY))
    path.addLine(to: CGPoint(x: notch.maxX - radius, y: notch.minY))
    path.addQuadCurve(to: CGPoint(x: notch.maxX, y: notch.minY + radius), control: CGPoint(x: notch.maxX, y: notch.minY))
    path.addLine(to: CGPoint(x: notch.maxX, y: notch.maxY))
    path.closeSubpath()
    context.addPath(path); context.setFillColor(BEZEL_COLOR); context.fillPath()
}

/// The camera's view of a frame, scaled back up to the full screen size.
func shoot(_ frame: CGImage, _ camera: Camera) -> CGImage {
    let crop = frame.cropping(to: camera.rect.integral)!
    let size = Camera.SCREEN
    let context = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.interpolationQuality = .high
    context.draw(crop, in: CGRect(origin: .zero, size: size))
    return context.makeImage()!
}

let args = CommandLine.arguments
let framesDir = URL(fileURLWithPath: args[1]), outURL = URL(fileURLWithPath: args[2]), width = Int(args[3])!
let isPNG = outURL.pathExtension == "png"
let movie = CGImageDestinationCreateWithURL(outURL as CFURL, (isPNG ? UTType.png : UTType.gif).identifier as CFString, 0, nil)!
CGImageDestinationSetProperties(movie, (isPNG ? [kCGImagePropertyPNGDictionary: [kCGImagePropertyAPNGLoopCount: 0]]
                                              : [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]]) as CFDictionary)

func add(_ frame: CGImage, _ camera: Camera, seconds: Double) {
    let properties = isPNG
        ? [kCGImagePropertyPNGDictionary: [kCGImagePropertyAPNGDelayTime: seconds, kCGImagePropertyAPNGUnclampedDelayTime: seconds]]
        : [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: seconds, kCGImagePropertyGIFUnclampedDelayTime: seconds]]
    let showsNotch = camera.width >= Camera.FULL.width
    CGImageDestinationAddImage(movie, framedInDevice(shoot(frame, camera), width: width, showsNotch: showsNotch), properties as CFDictionary)
}

var camera = SHOTS[0].camera
var frameCount = 0
for shot in SHOTS {
    let frame = load(framesDir.appendingPathComponent("\(shot.frame).png"))
    for step in stride(from: 1, through: shot.zoomSteps, by: 1) {
        add(frame, camera.interpolated(to: shot.camera, easeInOut(Double(step) / Double(shot.zoomSteps))), seconds: ZOOM_STEP_SECONDS)
        frameCount += 1
    }
    camera = shot.camera
    add(frame, camera, seconds: shot.hold)
    frameCount += 1
}
CGImageDestinationFinalize(movie)
print("animation: \(frameCount) frames")
