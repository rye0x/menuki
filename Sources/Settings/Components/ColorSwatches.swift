import SwiftUI

struct ColorSwatches: View {
    @Binding var selection: AccentColor

    var body: some View {
        HStack(spacing: 7) {
            ForEach(AccentColor.allCases) { accent in
                Button { selection = accent } label: {
                    Circle().fill(accent.color)
                        .frame(width: 16, height: 16)
                        .overlay(Circle().strokeBorder(.primary.opacity(selection == accent ? 0.8 : 0), lineWidth: 2).padding(-3))
                }
                .buttonStyle(.plain)
                .help(accent.rawValue.capitalized)
                .accessibilityLabel(accent.rawValue.capitalized)
                .accessibilityAddTraits(selection == accent ? .isSelected : [])
            }
        }
    }
}
