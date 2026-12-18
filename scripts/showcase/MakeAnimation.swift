import AppKit
import ImageIO
import UniformTypeIdentifiers

/// Usage: MakeAnimation <frames-dir> <out.png or .gif> <width> <stills-dir>. A .png output is an animated PNG.
/// Each frame is shown inside a MacBook-style display (black bezel, notch) on a light backdrop.
/// Frames are PNGs named in playback order; each has a hold time below.
let HOLD_SECONDS: [String: Double] = [
    "01-bar": 1.0, "02-point": 0.7, "03-panel": 1.8, "04-hover": 0.6, "05-stats": 3.2,
    "06-appearance": 2.4, "07-menubar": 2.4, "08-accounts": 2.6,
]
/// The Settings window inside a frame, in 2x pixels, for the README stills.
let SETTINGS_CROP = CGRect(x: 470, y: 310, width: 1460, height: 1160)

func load(_ url: URL) -> CGImage {
    let source = CGImageSourceCreateWithURL(url as CFURL, nil)!
    return CGImageSourceCreateImageAtIndex(source, 0, nil)!
}

func resized(_ image: CGImage, width: Int) -> CGImage {
    let height = Int(Double(image.height) * Double(width) / Double(image.width))
    let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.interpolationQuality = .high
    context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    return context.makeImage()!
}

/// Proportions of the device art, relative to the output width.
let BACKDROP = CGColor(srgbRed: 0.94, green: 0.937, blue: 0.925, alpha: 1)
let BEZEL_COLOR = CGColor(srgbRed: 0.05, green: 0.05, blue: 0.06, alpha: 1)
let RIM_COLOR = CGColor(srgbRed: 0.42, green: 0.42, blue: 0.44, alpha: 1)
let MARGIN_RATIO = 0.05, BEZEL_RATIO = 0.013, CORNER_RATIO = 0.032
let NOTCH_WIDTH_RATIO = 0.12
/// The menu bar is 30 of the 760 points in each captured frame; the notch fills most of its height.
let NOTCH_HEIGHT_OF_SCREEN = 30.0 / 760.0 * 0.82

/// The screen frame inside a MacBook-like display with a notch, on a light backdrop with a soft shadow.
func framedInDevice(_ screen: CGImage, width: Int) -> CGImage {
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

    let notchW = screenW * NOTCH_WIDTH_RATIO, notchH = screenH * NOTCH_HEIGHT_OF_SCREEN
    let notch = CGRect(x: screenRect.midX - notchW / 2, y: screenRect.maxY - notchH, width: notchW, height: notchH + 2)
    let radius = notchH * 0.45
    let notchPath = CGMutablePath()
    notchPath.move(to: CGPoint(x: notch.minX, y: notch.maxY))
    notchPath.addLine(to: CGPoint(x: notch.minX, y: notch.minY + radius))
    notchPath.addQuadCurve(to: CGPoint(x: notch.minX + radius, y: notch.minY), control: CGPoint(x: notch.minX, y: notch.minY))
    notchPath.addLine(to: CGPoint(x: notch.maxX - radius, y: notch.minY))
    notchPath.addQuadCurve(to: CGPoint(x: notch.maxX, y: notch.minY + radius), control: CGPoint(x: notch.maxX, y: notch.minY))
    notchPath.addLine(to: CGPoint(x: notch.maxX, y: notch.maxY))
    notchPath.closeSubpath()
    context.addPath(notchPath); context.setFillColor(BEZEL_COLOR); context.fillPath()
    return context.makeImage()!
}

func savePNG(_ image: CGImage, to url: URL) {
    let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, image, nil)
    CGImageDestinationFinalize(destination)
}

let args = CommandLine.arguments
let framesDir = URL(fileURLWithPath: args[1]), gifURL = URL(fileURLWithPath: args[2])
let width = Int(args[3])!, stillsDir = URL(fileURLWithPath: args[4])
let frames = try! FileManager.default.contentsOfDirectory(at: framesDir, includingPropertiesForKeys: nil)
    .filter { $0.pathExtension == "png" }.sorted { $0.lastPathComponent < $1.lastPathComponent }

let isPNG = gifURL.pathExtension == "png"
let gif = CGImageDestinationCreateWithURL(gifURL as CFURL, (isPNG ? UTType.png : UTType.gif).identifier as CFString, frames.count, nil)!
CGImageDestinationSetProperties(gif, (isPNG ? [kCGImagePropertyPNGDictionary: [kCGImagePropertyAPNGLoopCount: 0]]
                                            : [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]]) as CFDictionary)
for frame in frames {
    let name = frame.deletingPathExtension().lastPathComponent
    let hold = HOLD_SECONDS[name] ?? 1.5
    CGImageDestinationAddImage(gif, framedInDevice(load(frame), width: width),
                               (isPNG ? [kCGImagePropertyPNGDictionary: [kCGImagePropertyAPNGDelayTime: hold,
                                                                         kCGImagePropertyAPNGUnclampedDelayTime: hold]]
                                      : [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: hold,
                                                                         kCGImagePropertyGIFUnclampedDelayTime: hold]]) as CFDictionary)
}
CGImageDestinationFinalize(gif)

for (name, still) in [("06-appearance", "settings-appearance"), ("07-menubar", "settings-menubar"), ("08-accounts", "settings-accounts")] {
    let image = load(framesDir.appendingPathComponent("\(name).png")).cropping(to: SETTINGS_CROP)!
    savePNG(resized(image, width: 1000), to: stillsDir.appendingPathComponent("\(still).png"))
}
print("gif: \(frames.count) frames")
