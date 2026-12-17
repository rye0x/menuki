import SwiftUI

struct LogoCredit: View {
    let logo: BrandLogo

    var body: some View {
        HStack(spacing: 10) {
            BrandLogoView(logo: logo, size: 20)
            VStack(alignment: .leading, spacing: 1) {
                Text(logo.name).font(.system(size: 12.5, weight: .medium))
                Text("Trademark of \(logo.owner)").font(.system(size: 11)).foregroundStyle(.secondary)
            }
            Spacer()
            Link("Logo: \(logo.sourceName)", destination: logo.sourceURL).font(.system(size: 11))
        }
    }
}
