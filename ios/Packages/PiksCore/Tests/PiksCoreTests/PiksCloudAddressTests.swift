import XCTest
@testable import PiksCore

/// People who used Piks before its address changed, and then update the app.
final class PiksCloudAddressTests: XCTestCase {
    private let old = "https://piks.doomtrain.org"
    private let today = "https://piks.doomlabs.cc"

    func testTheOldAddressIsPiksCloudAndOtherServersAreLeftAlone() {
        for saved in [old, "\(old)/", "http://piks.doomtrain.org", "Piks.Doomtrain.org"] {
            XCTAssertEqual(SettingsStore.normalizeServerUrl(saved), today)
            XCTAssertTrue(PiksCoreInfo.isCloudServerURL(saved))
        }
        for own in ["https://photos.example.com", "https://my.piks.doomtrain.org", "http://10.0.0.5:8080"] {
            XCTAssertEqual(SettingsStore.normalizeServerUrl(own), own)
        }
    }

    func testWhatTheIPhoneSavedStillBelongsToTheSameAccount() throws {
        let suiteName = "com.piks.tests.address.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        defaults.set(old, forKey: "server_url")
        defaults.set("\(old)|u1", forKey: "onboarded_accounts")
        defaults.set(old, forKey: "cached_user_profile_server")
        defaults.set(
            Data(#"{"id":"u1","username":"ana","displayName":"Ana","role":"user"}"#.utf8),
            forKey: "cached_user_profile_json"
        )

        let store = SettingsStore(suiteName: suiteName)
        XCTAssertEqual(store.serverUrl, today)
        XCTAssertEqual(store.loadCachedUserProfile(forServerUrl: today)?.username, "ana")
        XCTAssertTrue(store.hasCompletedOnboarding(accountKey: "\(today)|u1"))
        XCTAssertEqual(SettingsStore.normalizeAccountKey("\(old)|u1"), "\(today)|u1")

        XCTAssertTrue(store.moveToCurrentCloudAddress())
        XCTAssertFalse(store.moveToCurrentCloudAddress(), "Only the first start moves")
        XCTAssertFalse(SettingsStore(suiteName: suiteName).moveToCurrentCloudAddress())
        XCTAssertEqual(store.serverUrl, today)
    }

    func testTheSignInCarriesOverUnlessThereIsANewerOne() {
        func cookie(_ domain: String, _ value: String) -> String {
            """
            {"name":"piks_session","value":"\(value)","expiresAtMs":99999999999999,"domain":"\(domain)","path":"/",\
            "secure":true,"httpOnly":true,"hostOnly":true}
            """
        }
        func sentCookie(_ stored: [String], to url: String) -> String? {
            let keychain = KeychainHelper(service: "com.piks.tests.\(UUID().uuidString)", allowMemoryFallback: true)
            keychain.putData(Data("[\(stored.joined(separator: ","))]".utf8), forKey: "piks_session_cookies_v1")
            return SessionCookieStore(keychain: keychain).cookieHeader(for: URL(string: "\(url)/api/auth/me")!)
        }

        let before = cookie("piks.doomtrain.org", "before")
        let after = cookie("piks.doomlabs.cc", "after")
        XCTAssertEqual(sentCookie([before], to: today), "piks_session=before")
        XCTAssertEqual(sentCookie([before, after], to: today), "piks_session=after")
        XCTAssertEqual(sentCookie([after, before], to: today), "piks_session=after")
        XCTAssertNil(sentCookie([before], to: "https://photos.example.com"))
    }
}
