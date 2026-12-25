import Foundation
import Testing

@Suite("Holiday gifts")
struct HolidayTests {
    @Test("Christmas runs from December 20 to 27 and New Year is January 1 only, every year, in the Mac's time zone", arguments: [
        ("2026-12-19T23:59:59-05:00", nil), ("2026-12-20T00:00:00-05:00", .christmas), ("2026-12-27T23:59:59-05:00", .christmas),
        ("2026-12-28T00:00:00-05:00", nil), ("2026-12-31T23:59:59-05:00", nil), ("2027-01-01T00:00:00-05:00", .newYear),
        ("2027-01-01T23:59:59-05:00", .newYear), ("2027-01-02T00:00:00-05:00", nil), ("2027-12-25T12:00:00-05:00", .christmas),
    ] as [(String, Holiday?)])
    func dates(date: String, holiday: Holiday?) throws {
        #expect(Holiday.on(instant(date), in: try #require(TimeZone(identifier: "America/New_York"))) == holiday)
    }

    @Test("An opened gift stays opened, and the next holiday brings a new one")
    @MainActor func opensOnce() throws {
        let name = "menuki-gift-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let gift = HolidayGift(defaults: defaults, arguments: [])
        let christmas = instant("2026-12-25T12:00:00-05:00")
        #expect(gift.unopened(on: christmas) == .christmas)
        gift.markOpened(on: christmas)
        for gift in [gift, HolidayGift(defaults: defaults, arguments: [])] {
            #expect(gift.unopened(on: christmas) == nil)
            #expect(gift.holiday(on: christmas) == .christmas)
            #expect(gift.unopened(on: instant("2027-01-01T12:00:00-05:00")) == .newYear)
            #expect(gift.unopened(on: instant("2027-12-25T12:00:00-05:00")) == .christmas)
        }
    }

    @Test("--holiday shows a gift on any day and saves nothing", arguments: Holiday.allCases)
    @MainActor func preview(holiday: Holiday) throws {
        let name = "menuki-gift-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let gift = HolidayGift(defaults: defaults, arguments: ["Menuki", "--holiday", holiday.rawValue])
        let ordinaryDay = instant("2026-06-10T12:00:00-04:00")
        #expect(gift.unopened(on: ordinaryDay) == holiday)
        gift.markOpened(on: ordinaryDay)
        #expect(gift.unopened(on: ordinaryDay) == nil)
        #expect(defaults.string(forKey: OPENED_GIFT_KEY) == nil)
    }

    @Test("Every holiday has its own costume", arguments: Holiday.allCases)
    func costume(holiday: Holiday) {
        #expect(FileManager.default.fileExists(atPath: "Resources/Holidays/bunny-\(holiday.rawValue).png"))
    }

    @Test("The bunny jumps out of the box, bows once, and ends standing alone")
    func opening() {
        let start = GiftOpening(at: 0), end = GiftOpening(at: GiftOpening.DURATION)
        #expect(!start.isBunnyOut)
        #expect(start.lidOpacity == 1 && start.boxOpacity == 1)
        #expect(end.isBunnyOut && end.pose == .stand)
        #expect(end.bunnyOffset == 0 && end.bunnyScale == 1)
        #expect(end.lidOpacity == 0 && end.boxOpacity == 0)

        let poses = stride(from: 0, through: GiftOpening.DURATION, by: 0.01).reduce(into: [BunnyPose]()) { poses, time in
            let pose = GiftOpening(at: time).pose
            if poses.last != pose { poses.append(pose) }
        }
        #expect(poses == [.jump, .stand, .nod, .bow, .deepBow, .bow, .nod, .stand])
    }

    @Test("The box is gone before the bunny lands where it stood")
    func boxLeavesFirst() {
        #expect(GiftOpening(at: GiftOpening.LANDING - 0.1).boxOpacity == 0)
    }

    @Test("Snow stays in the window however long it falls", arguments: [0.0, 7.3, 3600])
    func snowStaysInside(time: Double) {
        let area = CGSize(width: 700, height: 520)
        #expect(snow(at: time, in: area).allSatisfy { $0.frame.maxY >= 0 && $0.frame.minY <= area.height })
    }
}
