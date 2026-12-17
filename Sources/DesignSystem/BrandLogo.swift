import SwiftUI

let TRADEMARK_NOTICE = "All product names, logos, and trademarks belong to their respective owners. Their appearance in this application is for identification purposes only. This application is not affiliated with or endorsed by these providers."
let LOGO_SIZE: CGFloat = 14

/// A provider logo bundled in Resources/Logos. Resources/Logos/README.md lists the sources.
enum BrandLogo: String, CaseIterable, Identifiable {
    case claude, openai

    var id: String { rawValue }

    var name: String {
        switch self {
        case .claude: return "Claude"
        case .openai: return "ChatGPT"
        }
    }

    var owner: String {
        switch self {
        case .claude: return "Anthropic, PBC"
        case .openai: return "OpenAI"
        }
    }

    var sourceName: String {
        switch self {
        case .claude: return "Simple Icons"
        case .openai: return "LobeHub Icons"
        }
    }

    var sourceURL: URL {
        switch self {
        case .claude: return URL(string: "https://simpleicons.org/?q=claude")!
        case .openai: return URL(string: "https://github.com/lobehub/lobe-icons")!
        }
    }

    /// The OpenAI mark is monochrome: black on light backgrounds, white on dark.
    var isMonochrome: Bool { self == .openai }

    var image: NSImage? { Self.IMAGES[self] ?? nil }

    private static let IMAGES: [BrandLogo: NSImage?] = Dictionary(uniqueKeysWithValues: allCases.map { logo in
        let url = Bundle.main.url(forResource: logo.rawValue, withExtension: "svg", subdirectory: "Logos")
        return (logo, url.flatMap(NSImage.init(contentsOf:)))
    })
}

struct BrandLogoView: View {
    let logo: BrandLogo
    var size: CGFloat = LOGO_SIZE

    var body: some View {
        Group {
            if let image = logo.image {
                Image(nsImage: image)
                    .renderingMode(logo.isMonochrome ? .template : .original)
                    .resizable()
                    .interpolation(.high)
                    .foregroundStyle(.primary)
            } else {
                Text(logo.name.prefix(1)).font(.system(size: size * 0.8, weight: .bold))
            }
        }
        .frame(width: size, height: size)
        .accessibilityLabel(logo.name)
    }
}
