import XCTest
@testable import PiksCore

final class PiksAppIconsTests: XCTestCase {
    private let crimson = PiksAppIcons.standard
    private let blue = PiksAppIcons.choice(forAlternateName: "AppIconBlue").icon
    private let coral = PiksAppIcons.choice(forAlternateName: "AppIconCoral").icon

    private func locked(_ tier: String, current: PiksAppIcon = PiksAppIcons.standard, isAdmin: Bool = false) -> [String] {
        PiksAppIcons.all
            .filter { PiksAppIcons.isLocked($0, current: current, tier: tier, isAdmin: isAdmin) }
            .map(\.id)
    }

    func testListsTheEightColorsWithCrimsonDarkAsTheDefault() {
        XCTAssertEqual(
            PiksAppIcons.all.map(\.name),
            ["Crimson", "Piks blue", "Blush", "Coral", "Violet", "Green", "Amber", "Ink"]
        )
        XCTAssertEqual(crimson.id, "crimson")
        XCTAssertEqual(PiksAppIcons.standardChoice, PiksAppIconChoice(icon: crimson, theme: .dark))
    }

    func testEveryChoiceHasItsOwnIconSetAndDefaultUsesAppIcon() {
        func names(_ icon: PiksAppIcon) -> [String?] {
            PiksAppIconTheme.allCases.map { PiksAppIconChoice(icon: icon, theme: $0).alternateIconName }
        }
        XCTAssertEqual(names(crimson), ["AppIconCrimson", "AppIconCrimsonLight", nil])
        XCTAssertEqual(names(blue), ["AppIconBlue", "AppIconBlueLight", "AppIconBlueDark"])
        XCTAssertEqual(names(coral), ["AppIconCoral", "AppIconCoralLight", "AppIconCoralDark"])
        XCTAssertEqual(Set(PiksAppIcons.choices.map(\.alternateIconName)).count, 24)
    }

    func testFindsTheChoiceTheSystemReports() {
        for choice in PiksAppIcons.choices {
            XCTAssertEqual(PiksAppIcons.choice(forAlternateName: choice.alternateIconName), choice)
        }
        XCTAssertEqual(PiksAppIcons.choice(forAlternateName: "AppIconGone"), PiksAppIcons.standardChoice)
    }

    func testEveryIconSetExistsAndIsRegistered() throws {
        let ios = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let names = PiksAppIcons.choices.compactMap(\.alternateIconName)
        let setting = "ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES: "
        let project = try String(contentsOf: ios.appendingPathComponent("project.yml"), encoding: .utf8)
        let line = try XCTUnwrap(project.components(separatedBy: .newlines).first { $0.contains(setting) })
        let registered = line.components(separatedBy: setting)[1].split(separator: " ").map(String.init)
        XCTAssertEqual(registered.sorted(), names.sorted())
        for name in names {
            let contents = ios.appendingPathComponent("Piks/Resources/Assets.xcassets/\(name).appiconset/Contents.json")
            XCTAssertTrue(FileManager.default.fileExists(atPath: contents.path), name)
        }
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
        let others = PiksAppIcons.all.map(\.id).filter { $0 != "crimson" }
        XCTAssertEqual(locked("free"), others)
        XCTAssertEqual(locked("enterprise"), others)
    }

    func testAnEndedPlanKeepsTheCurrentColorAndCanGoBackToTheDefault() {
        let ids = locked("free", current: coral)
        XCTAssertFalse(ids.contains("coral"))
        XCTAssertFalse(ids.contains("crimson"))
        XCTAssertEqual(ids.count, 6)
    }

    func testColorsAreHiddenOnSelfHostedServersExceptForAdmins() {
        XCTAssertEqual(PiksAppIcons.listed(current: crimson, isCloudServer: true, isAdmin: false), PiksAppIcons.all)
        XCTAssertEqual(PiksAppIcons.listed(current: crimson, isCloudServer: false, isAdmin: true), PiksAppIcons.all)
        XCTAssertEqual(PiksAppIcons.listed(current: crimson, isCloudServer: false, isAdmin: false), [])
    }

    func testALeftoverColorOnASelfHostedServerCanStillBeReset() {
        let listed = PiksAppIcons.listed(current: coral, isCloudServer: false, isAdmin: false)
        XCTAssertEqual(listed, [crimson, coral])
        XCTAssertFalse(listed.contains { PiksAppIcons.isLocked($0, current: coral, tier: "free", isAdmin: false) })
    }
}
