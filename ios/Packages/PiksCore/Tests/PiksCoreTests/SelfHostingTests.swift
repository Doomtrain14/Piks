import XCTest
@testable import PiksCore

final class SelfHostingTests: XCTestCase {
    private let cloud = PiksCoreInfo.defaultCloudURL
    private let own = "https://photos.example.com"

    func testNewSignInsAlwaysGoToPiksCloud() {
        XCTAssertFalse(SelfHosting.isOffered)
        for requested in [cloud, own, "http://10.0.0.5:8080", ""] {
            for saved in ["", cloud] {
                XCTAssertEqual(SelfHosting.signInServer(requested, saved: saved), cloud)
            }
        }
    }

    func testPeopleWithTheirOwnServerCanSignInToItAgain() {
        let lan = "http://10.0.0.5:8080"
        XCTAssertEqual(SelfHosting.signInServer("\(own)/", saved: own), own)
        XCTAssertEqual(SelfHosting.signInServer(lan, saved: lan), lan)
        XCTAssertEqual(SelfHosting.signInServer("https://other.example.com", saved: own), cloud)
        XCTAssertEqual(SelfHosting.signInServer(cloud, saved: own), cloud)
    }

    func testTheSwitchBringsTheChoiceBack() {
        XCTAssertEqual(SelfHosting.signInServer(own, saved: "", offered: true), own)
        XCTAssertEqual(SelfHosting.signInServer("", saved: own, offered: true), "")
    }
}
