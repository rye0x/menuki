import SwiftUI

struct AboutPage: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            hero
            SectionLabel(text: "Provider logos")
            SettingsCard {
                ForEach(BrandLogo.allCases) { logo in
                    LogoCredit(logo: logo)
                    if logo != BrandLogo.allCases.last { Divider() }
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(TRADEMARK_NOTICE)
                Text("Tokki's bunny icon is its own and is not based on any provider's logo.")
            }
            .font(.system(size: 11)).foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var hero: some View {
        HStack(spacing: 16) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 72, height: 72)
            VStack(alignment: .leading, spacing: 3) {
                Text("Tokki").font(.system(size: 26, weight: .bold, design: .rounded))
                Text("Your AI plan limits, next to the clock.").font(.system(size: 12.5)).foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    Text("Version \(appVersion)").foregroundStyle(.tertiary)
                    Link("GitHub", destination: REPO_URL)
                }
                .font(.system(size: 11))
            }
        }
    }
}
