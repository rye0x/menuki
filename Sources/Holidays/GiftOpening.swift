import Foundation

/// The frames of a bunny sheet, in order. A bow plays the last four forward, holds, and plays them back.
enum BunnyPose: Int, CaseIterable {
    case jump, stand, nod, bow, deepBow
}

/// Where everything is, some seconds after the gift is opened. Offsets are in points; up is negative.
/// The lid pops, the bunny jumps out as the box fades away, lands facing you, and bows.
struct GiftOpening {
    static let DURATION = BOW_START + 2 * BEND_TIME + BOW_HOLD
    static let LANDING = JUMP_START + JUMP_TIME
    private static let LID_TIME = 0.5, BOX_TIME = 0.6, JUMP_START = 0.14, JUMP_TIME = 0.7, JUMP_HEIGHT = 120.0
    /// Unhurried, as a polite bow is.
    private static let BOW_START = LANDING + 0.35, BEND_TIME = 0.4, BOW_HOLD = 0.7

    let lidX, lidY, lidAngle, lidOpacity, boxOpacity: Double
    let bunnyOffset, bunnyScale: Double
    let pose: BunnyPose
    let isBunnyOut: Bool

    init(at time: Double) {
        let lid = Self.progress(time, lasting: Self.LID_TIME)
        let lidEased = 1 - pow(1 - lid, 3)
        lidX = -90 * lidEased
        lidY = -80 * lidEased
        lidAngle = -24 * lidEased
        lidOpacity = min(1, 2 * (1 - lid))
        boxOpacity = min(1, 2 * (1 - Self.progress(time, lasting: Self.BOX_TIME)))

        let jump = Self.progress(time - Self.JUMP_START, lasting: Self.JUMP_TIME)
        isBunnyOut = time >= Self.JUMP_START
        bunnyOffset = -4 * Self.JUMP_HEIGHT * jump * (1 - jump)
        // Starts small enough to hide in the box, and is full size once it clears the rim.
        bunnyScale = 0.5 + 0.5 * min(1, jump / 0.3)
        pose = jump < 1 ? .jump : Self.bowPose(at: time - Self.BOW_START)
    }

    private static func bowPose(at time: Double) -> BunnyPose {
        let down = progress(time, lasting: BEND_TIME)
        let up = progress(time - BEND_TIME - BOW_HOLD, lasting: BEND_TIME)
        return switch down - up {
        case ..<0.25: .stand
        case ..<0.5: .nod
        case ..<0.75: .bow
        default: .deepBow
        }
    }

    private static func progress(_ time: Double, lasting length: Double) -> Double {
        min(1, max(0, time / length))
    }
}
