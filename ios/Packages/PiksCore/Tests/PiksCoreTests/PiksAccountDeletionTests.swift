import XCTest
@testable import PiksCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

final class PiksAccountDeletionTests: XCTestCase {
    private typealias Rules = PiksAccountDeletion

    private var info = AccountDeletionInfo(
        reauthMethods: ["password"],
        mediaCount: 1234,
        albumCount: 1,
        sharedAlbumCount: 2
    )

    private func subscription(autoRenew: Bool = true, provider: String = "apple") -> AccountSubscription {
        AccountSubscription(
            provider: provider,
            productId: "piks.100gb.monthly",
            expiresAt: "2027-02-03T10:00:00.000Z",
            autoRenew: autoRenew,
            manageUrl: "https://apps.apple.com/account/subscriptions"
        )
    }

    private func failure(_ status: Int, _ code: String? = nil, _ message: String = "No") -> Rules.Failure {
        Rules.failure(ApiException(status: status, message: message, code: code))
    }

    func testIdentityChecksKeepTheServersOrderAndSkipWhatIsntAvailable() {
        let all = ["apple", "google", "passkey", "password", "apple"]
        XCTAssertEqual(
            Rules.identityChecks(serverMethods: all, googleAvailable: true),
            [.apple, .google, .password]
        )
        XCTAssertEqual(Rules.identityChecks(serverMethods: all, googleAvailable: false), [.apple, .password])
        XCTAssertEqual(Rules.identityChecks(serverMethods: ["google"], googleAvailable: false), [])
    }

    func testTheLastAdminAndAccountsWithoutACheckAreBlocked() {
        var lastAdmin = info
        lastAdmin.canDelete = false
        lastAdmin.blockedReason = "LAST_ADMIN"
        XCTAssertEqual(Rules.blocked(info: lastAdmin, checks: [.password]), .lastAdmin)
        XCTAssertEqual(Rules.blocked(info: info, checks: []), .noIdentityCheck)
        XCTAssertNil(Rules.blocked(info: info, checks: [.password]))
    }

    func testTheTypedWordMayUseAnyCaseButMustBeTheWholeWord() {
        for input in ["DELETE", "delete", " Delete "] { XCTAssertTrue(Rules.isConfirmed(input, word: "DELETE"), input) }
        for input in ["", "DELET", "DELETE ME"] { XCTAssertFalse(Rules.isConfirmed(input, word: "DELETE"), input) }
        XCTAssertFalse(Rules.isConfirmed("", word: ""))
    }

    func testTheListShowsTheRealCounts() {
        XCTAssertEqual(Rules.whatIsDeleted(info), [
            "1,234 photos and videos, including everything in Trash",
            "1 album",
            "2 of your albums are shared. They disappear for everyone you share them with.",
            "Your Vault, people, comments, profile and settings",
        ])
        XCTAssertEqual(Rules.whatIsDeleted(AccountDeletionInfo()), ["Your Vault, people, comments, profile and settings"])
        XCTAssertEqual(
            Rules.whatIsDeleted(AccountDeletionInfo(mediaCount: 1, sharedAlbumCount: 1)).prefix(2),
            [
                "1 photo or video, including everything in Trash",
                "1 of your albums is shared. It disappears for everyone you share it with.",
            ]
        )
        XCTAssertTrue(Rules.whatIsDeleted(AccountDeletionInfo(mediaCount: 1_002_003))[0].hasPrefix("1,002,003 "))
    }

    func testTheSubscriptionWarningAlwaysSaysItIsNotCancelled() {
        let utc = TimeZone(identifier: "UTC")!
        let renewing = Rules.subscriptionWarning(subscription(), timeZone: utc)
        let ending = Rules.subscriptionWarning(subscription(autoRenew: false), timeZone: utc)
        let other = Rules.subscriptionWarning(subscription(provider: "stripe"), timeZone: utc)
        for text in [renewing, ending, other] { XCTAssertTrue(text.contains("does NOT cancel"), text) }
        XCTAssertTrue(renewing.contains("Apple keeps charging you until you cancel it yourself"))
        XCTAssertTrue(ending.contains("February 3, 2027"), ending)
        XCTAssertFalse(other.contains("Apple"))
    }

    func testEveryServerErrorGetsItsOwnAnswer() {
        XCTAssertEqual(failure(401), .signedOut)
        XCTAssertEqual(failure(409, "LAST_ADMIN"), .notPossible(.lastAdmin))
        XCTAssertEqual(failure(409, "REAUTH_UNAVAILABLE"), .notPossible(.noIdentityCheck))

        for (status, code, again) in [
            (400, "CONFIRMATION_REQUIRED", false), (400, "REAUTH_REQUIRED", true),
            (403, "INVALID_PASSWORD", false), (403, "INVALID_IDENTITY_TOKEN", true), (403, "REAUTH_EXPIRED", true),
            (429, "RATE_LIMITED", false), (404, "NOT_FOUND", false), (422, "SOMETHING_NEW", false),
        ] {
            guard case .refused(let message, let signInAgain) = failure(status, code) else {
                XCTFail("\(code) should be a clear no")
                continue
            }
            XCTAssertEqual(signInAgain, again, code)
            XCTAssertFalse(message.isEmpty)
        }
        XCTAssertEqual(
            failure(429, "RATE_LIMITED", "Too many attempts. Try again in 15 minutes."),
            .refused(
                message: "Too many attempts. Try again in 15 minutes. Nothing was deleted.",
                signInAgain: false
            )
        )
    }

    func testOnlyRequestsThatNeverLeftCountAsNotSent() {
        for code in [URLError.Code.notConnectedToInternet, .cannotFindHost, .cannotConnectToHost] {
            XCTAssertEqual(
                Rules.failure(URLError(code)),
                .refused(message: Rules.notSent, signInAgain: false)
            )
        }
        for code in [URLError.Code.timedOut, .networkConnectionLost, .badServerResponse, .cancelled] {
            XCTAssertEqual(Rules.failure(URLError(code)), .unclear)
        }
        XCTAssertEqual(failure(500), .unclear)
        XCTAssertEqual(failure(502), .unclear)
        XCTAssertEqual(failure(408), .unclear)
        XCTAssertEqual(Rules.failure(CocoaError(.coderReadCorrupt)), .unclear)
    }

    func testTheNoticeAfterwardsSaysWhatIsLeft() {
        let plain = Rules.deletedNotice(result: AccountDeletionResult(ok: true, appleRevocation: "revoked"), info: info)
        XCTAssertTrue(plain.success)
        XCTAssertEqual(plain.lines, ["Photos in this device's Photos app weren't touched."])
        XCTAssertNil(plain.manageSubscriptionUrl)

        var subscribed = info
        subscribed.activeSubscription = subscription()
        let full = Rules.deletedNotice(
            result: AccountDeletionResult(ok: true, pendingFiles: 3, appleRevocation: "failed"),
            info: subscribed
        )
        XCTAssertEqual(full.lines.count, 4)
        XCTAssertEqual(full.manageSubscriptionUrl, "https://apps.apple.com/account/subscriptions")
    }

    // MARK: - Settings

    func testForgettingTheAccountKeepsWhatBelongsToTheDevice() {
        let suiteName = "com.piks.tests.forget.\(UUID().uuidString)"
        defer { UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName) }
        let store = SettingsStore(suiteName: suiteName)
        let gone = "https://piks.example.test|u1"
        let other = "https://piks.example.test|u2"
        store.setLastAccountKey(gone)
        store.markOnboardingCompleted(accountKey: gone)
        store.markOnboardingCompleted(accountKey: other)
        store.setThemeMode(.dark)
        store.recordRecentSearch("beach")
        store.recordRecentTags(["family"])
        store.updateBackupSettings {
            $0.autoBackupEnabled = true
            $0.wifiOnly = true
            $0.targetAlbumId = "a1"
        }
        store.setPendingAccountDeletion(gone)
        XCTAssertEqual(SettingsStore(suiteName: suiteName).getPendingAccountDeletion(), gone)

        store.forgetLastAccount()

        for read in [store, SettingsStore(suiteName: suiteName)] {
            XCTAssertEqual(read.getLastAccountKey(), "")
            XCTAssertEqual(read.getPendingAccountDeletion(), "")
            XCTAssertFalse(read.hasCompletedOnboarding(accountKey: gone))
            XCTAssertTrue(read.hasCompletedOnboarding(accountKey: other))
            XCTAssertEqual(read.recentSearches, [])
            XCTAssertEqual(read.recentTags, [])
            XCTAssertFalse(read.backupSettings.autoBackupEnabled)
            XCTAssertEqual(read.backupSettings.targetAlbumId, "")
            XCTAssertEqual(read.themeMode, .dark)
        }
    }
}
