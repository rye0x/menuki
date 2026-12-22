import SwiftUI

let DISMISSED_UPDATE_KEY = "dismissedUpdate"

/// Whether Settings should mention a newer version: once per version, and not on the page that already shows it.
func showsUpdateToast(for version: String?, dismissed: String, on page: SettingsPage) -> Bool {
    guard let version else { return false }
    return version != dismissed && page != .softwareUpdate
}

/// A newer Menuki, mentioned at the bottom of Settings. Closing it keeps it away until the next version;
/// the badge beside Software Update stays.
struct UpdateToast: View {
    let version: String
    let onUpdate: () -> Void
    let onClose: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "arrow.down.circle.fill").font(.system(size: 15)).foregroundStyle(themeAccent)
                .accessibilityHidden(true)
            Text("Menuki \(version) is available").font(.system(size: 12.5, weight: .medium))
            Button("Update", action: onUpdate).controlSize(.small)
            Button(action: onClose) {
                Image(systemName: "xmark").font(.system(size: 9, weight: .bold)).foregroundStyle(.secondary)
                    .frame(width: 20, height: 20).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Close").accessibilityLabel("Close")
        }
        .padding(.leading, 12).padding(.trailing, 8)
        .frame(height: 40)
        .background(.regularMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(GLASS_CARD_STROKE))
        .shadow(color: .black.opacity(0.22), radius: 12, y: 4)
    }
}
