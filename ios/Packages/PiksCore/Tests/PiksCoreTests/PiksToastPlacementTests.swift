import XCTest
@testable import PiksCore

final class PiksToastPlacementTests: XCTestCase {
    private let free = CGRect(x: 0, y: 30, width: 400, height: 750)

    private func distance(
        atTop: Bool = false,
        bars: [CGRect] = [],
        buttons: [CGRect] = [],
        free: CGRect? = nil
    ) -> CGFloat {
        PiksToastPlacement.distance(free: free ?? self.free, bars: bars, buttons: buttons, height: 60, atTop: atTop)
    }

    private func row(_ top: CGFloat, _ bottom: CGFloat, x: CGFloat = 0) -> CGRect {
        CGRect(x: x, y: top, width: 400, height: bottom - top)
    }

    func testStaysClearOfBars() {
        XCTAssertEqual(distance(), 0)
        XCTAssertEqual(distance(atTop: true), 0)
        // Selection bar on top of the bottom bar, and a header that matters only at the top
        let bars = [row(700, 800), row(0, 90), row(600, 690)]
        XCTAssertEqual(distance(bars: bars), 180)
        XCTAssertEqual(distance(atTop: true, bars: bars), 60)
        XCTAssertEqual(distance(bars: [row(700, 800, x: 400)]), 0, "On the next photo, which is out of sight")
    }

    func testTakesTheNearestSpotThatCoversNoButton() {
        XCTAssertEqual(distance(buttons: [row(690, 740)]), 90)
        XCTAssertEqual(distance(buttons: [row(600, 715)]), 0, "Fits below this button")
        XCTAssertEqual(distance(buttons: [row(620, 670), row(690, 740)]), 160, "No room between these two")
        XCTAssertEqual(distance(atTop: true, bars: [row(0, 90)], buttons: [row(100, 150)]), 120)
    }

    func testStaysNearTheEdgeOfAPageFullOfButtons() {
        let buttons = (0..<12).map { row(100 + CGFloat($0) * 55, 150 + CGFloat($0) * 55) }
        XCTAssertEqual(distance(bars: [row(700, 800)], buttons: buttons), 80)
    }
}
