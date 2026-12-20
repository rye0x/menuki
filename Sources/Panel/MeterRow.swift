import SwiftUI

struct MeterRow: View {
    let window: UsageWindow
    let tint: Color

    private var color: Color { meterColor(window.percent, tint: tint) }

    var body: some View {
        VStack(spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(panelLimitTitle(window.title))
                Spacer(minLength: 4)
                if let reset = shortResetText(window.resetsAt) {
                    Text(reset).font(.system(size: 11)).foregroundStyle(.secondary)
                }
                Text("\(Int(window.percent.rounded()))%")
                    .fontWeight(.semibold)
                    .foregroundStyle(window.percent >= 75 ? color : .primary)
                    .frame(minWidth: 32, alignment: .trailing)
            }
            .font(.system(size: 12))
            .monospacedDigit()
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.14))
                    Capsule().fill(color)
                        .frame(width: max(6, geo.size.width * min(max(window.percent, 0), 100) / 100))
                }
            }
            .frame(height: 4)
        }
        .help(window.resetsAt.map { "Resets \($0.formatted(date: .abbreviated, time: .shortened))" } ?? "")
        .accessibilityElement(children: .combine)
    }
}
