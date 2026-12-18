import SwiftUI

let INFO_POINT_SYMBOL_SIZE: CGFloat = 26

/// One point on a Privacy or Terms page: a symbol, a short heading and a plain-language explanation.
struct InfoPoint<Detail: View>: View {
    let symbol: String
    let title: String
    @ViewBuilder var detail: Detail

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: INFO_POINT_SYMBOL_SIZE, height: INFO_POINT_SYMBOL_SIZE)
                .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 12.5, weight: .semibold))
                detail
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

extension InfoPoint where Detail == Text {
    init(symbol: String, title: String, detail: String) {
        self.init(symbol: symbol, title: title) { Text(detail) }
    }
}
