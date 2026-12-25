import SwiftUI

/// A square of light, to match the pixel art.
struct Spark {
    let frame: CGRect
    let color: Color
}

/// What moves behind the card: snow at Christmas, fireworks at New Year. With Reduce Motion on, it hangs still.
struct HolidayBackdrop: View {
    let holiday: Holiday
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var start = Date.now

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reducesMotion)) { timeline in
            Canvas { context, area in
                let time = timeline.date.timeIntervalSince(start)
                for spark in holiday == .christmas ? snow(at: time, in: area) : fireworks(at: time, in: area) {
                    context.fill(Path(spark.frame), with: .color(spark.color))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// Point `index` of the R2 sequence, from 0 to 1: evenly spread without looking like a grid.
private func scattered(_ index: Int) -> (x: Double, y: Double) {
    ((Double(index) * 0.754_877_666).truncatingRemainder(dividingBy: 1), (Double(index) * 0.569_840_291).truncatingRemainder(dividingBy: 1))
}

/// Everything here depends only on the time, so nothing is stored or stepped.
/// Bigger flakes are nearer: they fall faster and look brighter. Each leaves at the bottom and comes back in at the top.
func snow(at time: Double, in area: CGSize) -> [Spark] {
    (0..<120).map { index in
        let place = scattered(index), size = Double(2 + index % 3)
        let distance = area.height + size
        let fallen = (place.y * distance + 11 * size * time).truncatingRemainder(dividingBy: distance)
        return Spark(frame: CGRect(x: place.x * area.width + 8 * sin(0.7 * time + Double(index)), y: fallen - size, width: size, height: size),
                     color: .white.opacity(0.2 * size))
    }
}

/// Slow bursts in red and gold, one after another in new places. No flashes.
func fireworks(at time: Double, in area: CGSize) -> [Spark] {
    let burstCount = 6, period = 3.6
    return (0..<burstCount).flatMap { index in
        let turns = time / period + Double(index) / Double(burstCount)
        let place = scattered(index + burstCount * Int(turns) + 1)
        let center = CGPoint(x: place.x * area.width, y: 0.8 * place.y * area.height)
        return burst(at: center, color: index.isMultiple(of: 2) ? BUTTER : RED, age: turns.truncatingRemainder(dividingBy: 1))
    }
}

/// Two rings of sparks that open quickly, sink and fade as `age` goes from 0 to 1.
private func burst(at center: CGPoint, color: Color, age: Double) -> [Spark] {
    let sparkCount = 32, opened = 1 - pow(1 - age, 3), sunk = 40 * age * age
    return (0..<sparkCount).map { index in
        let angle = 2 * .pi * Double(index) / Double(sparkCount)
        let reach = opened * (index.isMultiple(of: 2) ? 80 : 50)
        return Spark(frame: CGRect(x: center.x + reach * cos(angle), y: center.y + reach * sin(angle) + sunk, width: 3, height: 3),
                     color: color.opacity(1 - age))
    }
}

/// The dragon costume's colors.
private let RED = Color(light: 0xE5484D, dark: 0xE5484D)
private let BUTTER = Color(light: 0xF7C948, dark: 0xF7C948)
