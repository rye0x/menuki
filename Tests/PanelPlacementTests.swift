import AppKit
import Testing

/// A 1512 pt wide display, a 248 pt panel and a 73 pt menu bar item: the numbers from the reported bug.
@Suite("Panel placement")
struct PanelPlacementTests {
    private let screen = NSRect(x: 0, y: 0, width: 1512, height: 944)

    private func x(openedAt x: CGFloat, on screen: NSRect) -> CGFloat {
        panelX(openedAt: x, panelWidth: 248, itemWidth: 73, detailsWidth: 248, screen: screen)
    }

    @Test("With room on the right already, the panel stays where it opened")
    func hasRoom() {
        #expect(x(openedAt: 600, on: screen) == 600)
        #expect(x(openedAt: 1006, on: screen) == 1006)
    }

    @Test("A few points short, it moves left just enough for the details and the gap")
    func movesLeft() {
        let moved = x(openedAt: 1009, on: screen)
        #expect(moved == 1006)
        #expect(moved + 248 + 10 + 248 == 1512)
        #expect(x(openedAt: moved, on: screen) == moved)
    }

    @Test("It never moves out from under its menu bar item")
    func staysUnderItem() {
        #expect(x(openedAt: 1181, on: screen) == 1006)
        #expect(x(openedAt: 1182, on: screen) == 1182)
    }

    @Test("A display to the left of the main one works the same")
    func otherDisplay() {
        #expect(x(openedAt: 1200, on: NSRect(x: -217, y: 982, width: 1920, height: 1080)) == 1197)
    }
}
