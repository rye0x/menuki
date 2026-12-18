import SwiftUI

let MENU_BAR_BAR_WIDTH: CGFloat = 30
let MENU_BAR_BAR_HEIGHT: CGFloat = 4
let RING_OUTER_SIZE: CGFloat = 17
let RING_INNER_SIZE: CGFloat = 9
let RING_LINE_WIDTH: CGFloat = 2.6
let BATTERY_SIZE = CGSize(width: 22, height: 11)
let BATTERY_INSET: CGFloat = 1.5
let STATUS_DOT_SIZE: CGFloat = 8
let TRACK_OPACITY = 0.22

/// 0...1 share of a limit that is used, or nil when there is no data yet.
func usedFraction(_ window: UsageWindow?) -> Double? {
    window.map { min(max($0.percent, 0), 100) / 100 }
}

/// Session or week usage as a short horizontal bar.
struct MenuBarMeter: View {
    let window: UsageWindow?
    let tint: Color

    var body: some View {
        let fill = usedFraction(window).map { max(3, MENU_BAR_BAR_WIDTH * $0) } ?? 0
        ZStack(alignment: .leading) {
            Capsule().fill(.primary.opacity(TRACK_OPACITY))
            Capsule().fill(meterColor(window?.percent ?? 0, tint: tint)).frame(width: fill)
        }
        .frame(width: MENU_BAR_BAR_WIDTH, height: MENU_BAR_BAR_HEIGHT)
    }
}

/// Two concentric rings: the outer one for one limit, the inner one for another.
struct MenuBarRings: View {
    let outer: UsageWindow?
    let inner: UsageWindow?
    let tint: Color

    var body: some View {
        ZStack {
            ring(outer, size: RING_OUTER_SIZE)
            ring(inner, size: RING_INNER_SIZE)
        }
        .frame(width: RING_OUTER_SIZE, height: RING_OUTER_SIZE)
    }

    private func ring(_ window: UsageWindow?, size: CGFloat) -> some View {
        ZStack {
            Circle().stroke(.primary.opacity(TRACK_OPACITY), lineWidth: RING_LINE_WIDTH)
            Circle()
                .trim(from: 0, to: usedFraction(window) ?? 0)
                .stroke(meterColor(window?.percent ?? 0, tint: tint),
                        style: StrokeStyle(lineWidth: RING_LINE_WIDTH, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .frame(width: size - RING_LINE_WIDTH, height: size - RING_LINE_WIDTH)
    }
}

/// A battery that drains as the limit is used, turning amber, then red, when it runs low.
struct MenuBarBattery: View {
    let window: UsageWindow?

    private var remaining: Double { 1 - (usedFraction(window) ?? 0) }

    var body: some View {
        HStack(spacing: 1) {
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 3, style: .continuous).stroke(.primary.opacity(0.5), lineWidth: 1)
                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .fill(warningColor(window?.percent) ?? .primary)
                    .frame(width: (BATTERY_SIZE.width - BATTERY_INSET * 2) * remaining)
                    .padding(BATTERY_INSET)
            }
            .frame(width: BATTERY_SIZE.width, height: BATTERY_SIZE.height)
            RoundedRectangle(cornerRadius: 1).fill(.primary.opacity(0.5)).frame(width: 1.5, height: 4)
        }
    }
}

/// A single dot: calm while there is room, amber, then red, near a limit.
struct MenuBarStatusDot: View {
    let percent: Double?

    var body: some View {
        Circle()
            .fill(percent.map { meterColor($0, tint: calmColor) } ?? .primary.opacity(TRACK_OPACITY))
            .frame(width: STATUS_DOT_SIZE, height: STATUS_DOT_SIZE)
    }
}
