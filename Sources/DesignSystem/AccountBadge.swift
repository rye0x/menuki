import SwiftUI

struct AccountBadge: View {
    let account: AccountConfig
    var size: CGFloat = 18

    var body: some View {
        Text(account.menuLabel.prefix(2))
            .font(.system(size: size * 0.52, weight: .heavy, design: .rounded))
            .foregroundStyle(INK)
            .frame(width: size, height: size)
            .background(account.tint, in: RoundedRectangle(cornerRadius: size * 0.3, style: .continuous))
    }
}
