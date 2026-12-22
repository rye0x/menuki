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

/// The same display and panel, with a card that can be 212 to 236 pt wide.
@Suite("Details beside the panel")
struct SidePanelFitTests {
    private let screen = NSRect(x: 0, y: 0, width: 1512, height: 944)

    private func fit(panelAt x: CGFloat, on screen: NSRect) -> SidePanelFit {
        fitSidePanel(beside: NSRect(x: x, y: 600, width: 248, height: 280), widths: 212...236, screen: screen)
    }

    @Test("With room to spare it opens on the right at full width")
    func fullWidth() {
        #expect(fit(panelAt: 600, on: screen) == SidePanelFit(x: 858, width: 236))
        #expect(fit(panelAt: 1009, on: screen) == SidePanelFit(x: 1267, width: 236), "the spot from the bug report")
    }

    @Test("Closer to the edge it narrows to fit, ending at the edge")
    func narrows() {
        #expect(fit(panelAt: 1030, on: screen) == SidePanelFit(x: 1288, width: 224))
        #expect(fit(panelAt: 1042, on: screen) == SidePanelFit(x: 1300, width: 212))
    }

    @Test("Without room for the narrowest it opens on the left at full width")
    func opensLeft() {
        #expect(fit(panelAt: 1043, on: screen) == SidePanelFit(x: 797, width: 236))
    }

    @Test("A panel that moved to make room always has it")
    func afterMoving() {
        for opened in stride(from: CGFloat(900), through: 1217, by: 1) {
            let x = panelX(openedAt: opened, panelWidth: 248, itemWidth: 73, detailsWidth: 212, screen: screen)
            #expect(fit(panelAt: x, on: screen).x > x)
        }
    }

    @Test("A display to the side of the main one works the same")
    func otherDisplay() {
        #expect(fit(panelAt: 1220, on: NSRect(x: -217, y: 982, width: 1920, height: 1080)) == SidePanelFit(x: 1478, width: 225))
    }
}
