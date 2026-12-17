import SwiftUI

struct MeterRow: View {
    let window: UsageWindow
    let tint: Color

    private var color: Color { meterColor(window.percent, tint: tint) }

    var body: some View {
        VStack(spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(window.title).foregroundStyle(.secondary)
                Spacer(minLength: 4)
                if let reset = shortResetText(window.resetsAt) {
                    Text(reset).font(.system(size: 10)).foregroundStyle(.tertiary)
                }
                Text("\(Int(window.percent.rounded()))%")
                    .fontWeight(.semibold)
                    .foregroundStyle(window.percent >= 75 ? color : .primary)
                    .frame(minWidth: 30, alignment: .trailing)
            }
            .font(.system(size: 11.5))
            .monospacedDigit()
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(.primary.opacity(0.08))
                    Capsule().fill(color)
                        .frame(width: max(6, geo.size.width * min(max(window.percent, 0), 100) / 100))
                }
            }
            .frame(height: 6)
        }
        .help(window.resetsAt.map { "Resets \($0.formatted(date: .abbreviated, time: .shortened))" } ?? "")
        .accessibilityElement(children: .combine)
    }
}
