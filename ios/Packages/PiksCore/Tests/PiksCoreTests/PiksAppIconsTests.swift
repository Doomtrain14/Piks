import XCTest
@testable import PiksCore

final class PiksAppIconsTests: XCTestCase {
    private let blue = PiksAppIcons.standard
    private let coral = PiksAppIcons.icon(forAlternateName: "AppIconCoral")

    private func locked(_ tier: String, current: PiksAppIcon = PiksAppIcons.standard, isAdmin: Bool = false) -> [String] {
        PiksAppIcons.all
            .filter { PiksAppIcons.isLocked($0, current: current, tier: tier, isAdmin: isAdmin) }
            .map(\.id)
    }

    func testListsTheEightColorsWithBlueAsTheDefault() {
        XCTAssertEqual(
            PiksAppIcons.all.map(\.name),
            ["Piks blue", "Blush", "Coral", "Crimson", "Violet", "Green", "Amber", "Ink"]
        )
        XCTAssertEqual(blue.id, "blue")
        XCTAssertEqual(PiksAppIcons.all.filter { $0.alternateIconName == nil }, [blue])
    }

    func testFindsTheIconTheSystemReports() {
        for icon in PiksAppIcons.all {
            XCTAssertEqual(PiksAppIcons.icon(forAlternateName: icon.alternateIconName), icon)
        }
        XCTAssertEqual(PiksAppIcons.icon(forAlternateName: "AppIconGone"), blue)
    }

    func testAnyPaidPlanUnlocksEveryColor() {
        for plan in PiksCloudPlans.paid {
            XCTAssertEqual(locked(plan.id), [], plan.id)
        }
        XCTAssertEqual(locked("PRO"), [])
    }

    func testAdminsGetEveryColor() {
        XCTAssertEqual(locked("free", isAdmin: true), [])
    }

    func testFreeAndUnknownTiersOnlyGetTheDefault() {
        let others = PiksAppIcons.all.map(\.id).filter { $0 != "blue" }
        XCTAssertEqual(locked("free"), others)
        XCTAssertEqual(locked("enterprise"), others)
    }

    func testAnEndedPlanKeepsTheCurrentColorAndCanGoBackToTheDefault() {
        let ids = locked("free", current: coral)
        XCTAssertFalse(ids.contains("coral"))
        XCTAssertFalse(ids.contains("blue"))
        XCTAssertEqual(ids.count, 6)
    }

    func testThePickerIsHiddenOnSelfHostedServersExceptForAdmins() {
        XCTAssertEqual(PiksAppIcons.listed(current: blue, isCloudServer: true, isAdmin: false), PiksAppIcons.all)
        XCTAssertEqual(PiksAppIcons.listed(current: blue, isCloudServer: false, isAdmin: true), PiksAppIcons.all)
        XCTAssertEqual(PiksAppIcons.listed(current: blue, isCloudServer: false, isAdmin: false), [])
    }

    func testALeftoverColorOnASelfHostedServerCanStillBeReset() {
        let listed = PiksAppIcons.listed(current: coral, isCloudServer: false, isAdmin: false)
        XCTAssertEqual(listed, [blue, coral])
        XCTAssertFalse(listed.contains { PiksAppIcons.isLocked($0, current: coral, tier: "free", isAdmin: false) })
    }
}
