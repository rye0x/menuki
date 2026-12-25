import SwiftUI

/// The panel's one line about the gift, until it's seen.
struct GiftRow: View {
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Text("Menuki wants to say something!")
                .font(.system(size: 12, weight: .medium))
                .frame(maxWidth: .infinity, minHeight: PANEL_ROW_HEIGHT, alignment: .leading)
                .padding(.horizontal, PANEL_ROW_INSET)
                .contentShape(Rectangle())
                .menuRowHighlight(isHovered)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}
