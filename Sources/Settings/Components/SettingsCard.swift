import SwiftUI

let CARD_RADIUS: CGFloat = 12

struct SettingsCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(GLASS_CARD_FILL, in: RoundedRectangle(cornerRadius: CARD_RADIUS, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: CARD_RADIUS, style: .continuous).strokeBorder(GLASS_CARD_STROKE))
    }
}
