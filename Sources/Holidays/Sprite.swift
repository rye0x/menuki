import SwiftUI

/// The pixel art, in Resources/Holidays.
enum Sprite {
    static let box = load("gift-box")
    static let lid = load("gift-lid")

    static func bunny(_ pose: BunnyPose, for holiday: Holiday) -> CGImage? {
        guard let sheet = BUNNY_SHEETS[holiday] else { return nil }
        let width = sheet.width / BunnyPose.allCases.count
        return sheet.cropping(to: CGRect(x: pose.rawValue * width, y: 0, width: width, height: sheet.height))
    }

    /// All poses side by side, dressed for each holiday.
    private static let BUNNY_SHEETS = Dictionary(uniqueKeysWithValues: Holiday.allCases.compactMap { holiday in
        load("bunny-\(holiday.rawValue)").map { (holiday, $0) }
    })

    private static func load(_ name: String) -> CGImage? {
        Bundle.main.url(forResource: name, withExtension: "png", subdirectory: "Holidays")
            .flatMap(NSImage.init(contentsOf:))?
            .cgImage(forProposedRect: nil, context: nil, hints: nil)
    }
}

/// A sprite scaled up with hard edges.
struct SpriteView: View {
    let sprite: CGImage?
    /// Points per art pixel.
    let scale: CGFloat

    var body: some View {
        if let sprite {
            Image(decorative: sprite, scale: 1)
                .interpolation(.none).resizable()
                .frame(width: CGFloat(sprite.width) * scale, height: CGFloat(sprite.height) * scale)
        }
    }
}
