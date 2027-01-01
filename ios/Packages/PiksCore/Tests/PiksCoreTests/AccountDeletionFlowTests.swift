import XCTest
@testable import PiksCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

@MainActor
final class AccountDeletionFlowTests: XCTestCase {
    private final class FakeAPI: AccountDeletionAPI {
        var info = AccountDeletionInfo(reauthMethods: ["apple", "google", "password"], mediaCount: 3)
        var onInfo: () throws -> Void = {}
        var onDelete: () async throws -> AccountDeletionResult = { AccountDeletionResult(ok: true, deletedMedia: 3) }
        var onMe: () throws -> Void = { throw ApiException(status: 401, message: "no") }
        var sent: [AccountDeletionProof] = []
        var words: [String] = []

        func getAccountDeletionInfo() async throws -> AccountDeletionInfo {
            try onInfo()
            return info
        }

        func deleteAccount(confirmation: String, proof: AccountDeletionProof) async throws -> AccountDeletionResult {
            words.append(confirmation)
            sent.append(proof)
            return try await onDelete()
        }

        func me() async throws -> UserProfile {
            try onMe()
            return UserProfile(id: "u1", username: "alex", displayName: "Alex", role: "user")
        }
    }

    private final class FakeHost: AccountDeletionHost {
        var canUseGoogle = true
        var secretError: Error?
        var pending: [Bool] = []
        var signedOut: [(notice: PiksSignInNotice, forgetAccount: Bool)] = []

        func accountSecret(typedPassword: String) async throws -> String {
            if let secretError { throw secretError }
            return "derived:\(typedPassword)"
        }

        func setDeletionPending(_ pending: Bool) { self.pending.append(pending) }

        func signOutLocally(notice: PiksSignInNotice, forgetAccount: Bool) async {
            signedOut.append((notice, forgetAccount))
        }
    }

    private let api = FakeAPI()
    private let host = FakeHost()
    private var clock = Date(timeIntervalSince1970: 1_000_000)
    private var pauses: [TimeInterval] = []
    private lazy var flow = AccountDeletionFlow(
        api: api,
        host: host,
        now: { [unowned self] in clock },
        pause: { [unowned self] in pauses.append($0) }
    )

    private func openWithPassword() async {
        flow.open()
        await flow.load()
        flow.choose(.password)
    }

    private func state() throws -> AccountDeletionState { try XCTUnwrap(flow.state) }

    func testTheButtonNeedsTheIdentityCheckAndTheWord() async throws {
        await openWithPassword()
        XCTAssertFalse(try state().canSubmit(password: "", typedWord: "DELETE"))
        XCTAssertFalse(try state().canSubmit(password: "secret", typedWord: "DELET"))
        XCTAssertTrue(try state().canSubmit(password: "secret", typedWord: "delete"))

        await flow.submit(password: "secret", typedWord: "nope")
        XCTAssertEqual(api.sent, [])
    }

    func testSuccessSignsOutAndForgetsTheAccount() async throws {
        await openWithPassword()
        await flow.submit(password: "secret", typedWord: "delete")
        XCTAssertEqual(api.words, ["DELETE"])
        XCTAssertEqual(api.sent, [.password("derived:secret")])
        XCTAssertEqual(host.signedOut.count, 1)
        XCTAssertTrue(host.signedOut[0].notice.success)
        XCTAssertTrue(host.signedOut[0].forgetAccount)
        XCTAssertEqual(host.pending, [true])
        XCTAssertNil(flow.state)
    }

    func testASecondTapSendsNothingAndThePageStaysOpen() async throws {
        await openWithPassword()
        api.onDelete = { [flow] in
            XCTAssertEqual(flow.state?.busy, true)
            await flow.submit(password: "secret", typedWord: "DELETE")
            await flow.load()
            flow.close()
            XCTAssertEqual(flow.state?.busy, true)
            return AccountDeletionResult(ok: true)
        }
        await flow.submit(password: "secret", typedWord: "DELETE")
        XCTAssertEqual(api.sent.count, 1)
        XCTAssertEqual(host.signedOut.count, 1)
    }

    func testAWrongPasswordKeepsTheAccountAndThePage() async throws {
        api.onDelete = { throw ApiException(status: 403, message: "Wrong", code: "INVALID_PASSWORD") }
        await openWithPassword()
        await flow.submit(password: "wrong", typedWord: "DELETE")
        XCTAssertFalse(try state().busy)
        XCTAssertEqual(try state().message, "That password isn't right. Nothing was deleted.")
        XCTAssertEqual(host.pending, [true, false])
        XCTAssertTrue(host.signedOut.isEmpty)
    }

    func testNothingIsSentWhenThePasswordCantBePrepared() async throws {
        await openWithPassword()
        host.secretError = URLError(.timedOut)
        await flow.submit(password: "secret", typedWord: "DELETE")
        XCTAssertEqual(try state().message, PiksAccountDeletion.notSent)

        host.secretError = PiksAccountPassword.UnknownFormatError()
        await flow.submit(password: "secret", typedWord: "DELETE")
        XCTAssertEqual(try state().message, PiksAccountPassword.UnknownFormatError().localizedDescription)
        XCTAssertEqual(api.sent, [])
        XCTAssertEqual(host.pending, [])
    }

    func testTheLastAdminSeesWhyBeforeAndAfterTrying() async throws {
        api.onDelete = { throw ApiException(status: 409, message: "Last", code: "LAST_ADMIN") }
        await openWithPassword()
        await flow.submit(password: "secret", typedWord: "DELETE")
        XCTAssertEqual(try state().blocked, .lastAdmin)
        XCTAssertFalse(try state().busy)
        flow.close()

        api.info.canDelete = false
        api.info.blockedReason = "LAST_ADMIN"
        flow.open()
        await flow.load()
        XCTAssertEqual(try state().blocked, .lastAdmin)
    }

    func testAGoogleOnlyAccountWithoutGoogleHereIsBlocked() async throws {
        api.info.reauthMethods = ["google"]
        host.canUseGoogle = false
        flow.open()
        await flow.load()
        XCTAssertEqual(try state().blocked, .noIdentityCheck)
    }

    func testLoadingErrorsCanBeRetriedAndAnEndedSessionSignsOut() async throws {
        api.onInfo = { throw URLError(.notConnectedToInternet) }
        flow.open()
        await flow.load()
        XCTAssertNotNil(try state().loadError)

        api.onInfo = {}
        await flow.load()
        XCTAssertNil(try state().loadError)
        XCTAssertEqual(try state().info?.mediaCount, 3)

        api.onInfo = { throw ApiException(status: 401, message: "no") }
        await flow.load()
        XCTAssertNil(flow.state)
        XCTAssertEqual(host.signedOut.first?.notice, PiksAccountDeletion.sessionEndedNotice)
        XCTAssertEqual(host.signedOut.first?.forgetAccount, false)
    }

    // MARK: - Dropped connections

    func testADroppedConnectionWithAnEndedSessionClaimsNothing() async throws {
        api.onDelete = { throw URLError(.networkConnectionLost) }
        await openWithPassword()
        await flow.submit(password: "secret", typedWord: "DELETE")
        XCTAssertEqual(host.signedOut.first?.notice, PiksAccountDeletion.unconfirmedNotice)
        XCTAssertEqual(host.signedOut.first?.notice.success, false)
        XCTAssertEqual(host.signedOut.first?.forgetAccount, true)
        XCTAssertEqual(api.sent.count, 1)
    }

    func testADroppedConnectionWithALiveSessionIsCheckedTwice() async throws {
        var checks = 0
        api.onDelete = { throw URLError(.timedOut) }
        api.onMe = { checks += 1 }
        await openWithPassword()
        await flow.submit(password: "secret", typedWord: "DELETE")
        XCTAssertEqual(checks, 2)
        XCTAssertEqual(pauses, [3])
        XCTAssertEqual(try state().message, PiksAccountDeletion.stillExists)
        XCTAssertFalse(try state().outcomeUnknown)
        XCTAssertEqual(host.pending, [true, false])
        XCTAssertTrue(try state().canSubmit(password: "secret", typedWord: "DELETE"))
    }

    func testAnUnreachableServerLeavesTheOutcomeOpen() async throws {
        api.onDelete = { throw ApiException(status: 502, message: "bad gateway") }
        api.onMe = { throw URLError(.cannotConnectToHost) }
        await openWithPassword()
        await flow.submit(password: "secret", typedWord: "DELETE")
        XCTAssertTrue(try state().outcomeUnknown)
        XCTAssertEqual(try state().message, PiksAccountDeletion.outcomeUnknown)
        XCTAssertFalse(try state().canSubmit(password: "secret", typedWord: "DELETE"))
        XCTAssertEqual(host.pending, [true], "the marker stays for the next start")

        api.onMe = { throw ApiException(status: 401, message: "no") }
        await flow.checkOutcomeAgain()
        XCTAssertEqual(host.signedOut.first?.notice, PiksAccountDeletion.unconfirmedNotice)
        XCTAssertNil(flow.state)
    }

    // MARK: - Apple and Google (fake sign-ins)

    func testAFreshAppleSignInIsSentWithItsNonceAndCode() async throws {
        flow.open()
        await flow.load()
        XCTAssertEqual(try state().check, .apple)
        XCTAssertFalse(try state().canSubmit(password: "", typedWord: "DELETE"))

        XCTAssertTrue(flow.beginSignIn())
        XCTAssertFalse(flow.beginSignIn(), "one sign-in at a time")
        flow.finishSignIn(.apple(idToken: "token", nonce: "nonce", authorizationCode: "code"))
        XCTAssertFalse(try state().signingIn)
        await flow.submit(password: "", typedWord: "DELETE")
        XCTAssertEqual(api.sent, [.apple(idToken: "token", nonce: "nonce", authorizationCode: "code")])
    }

    func testAnOldSignInIsNotSent() async throws {
        for (check, result, seconds) in [
            (PiksAccountDeletion.IdentityCheck.apple,
             IdentitySignInResult.apple(idToken: "a", nonce: nil, authorizationCode: nil), 270.0),
            (.google, .google(idToken: "g"), 480.0),
        ] {
            flow.open()
            await flow.load()
            flow.choose(check)
            flow.beginSignIn()
            flow.finishSignIn(result)
            clock += seconds
            await flow.submit(password: "", typedWord: "DELETE")
            XCTAssertEqual(try state().message, PiksAccountDeletion.signInExpired)
            XCTAssertNil(try state().confirmedSignIn)
            XCTAssertEqual(api.sent, [])
            flow.close()
        }
    }

    func testASignInOnlyCountsForItsOwnCheck() async throws {
        flow.open()
        await flow.load()
        flow.beginSignIn()
        flow.finishSignIn(.google(idToken: "g"))
        XCTAssertFalse(try state().canSubmit(password: "", typedWord: "DELETE"), "Apple is still chosen")
        flow.choose(.google)
        await flow.submit(password: "", typedWord: "DELETE")
        XCTAssertEqual(api.sent, [.google(idToken: "g")])
    }

    func testARefusedSignInHasToBeRepeated() async throws {
        api.onDelete = { throw ApiException(status: 403, message: "No", code: "INVALID_IDENTITY_TOKEN") }
        flow.open()
        await flow.load()
        flow.beginSignIn()
        flow.finishSignIn(.apple(idToken: "a", nonce: "n", authorizationCode: "c"))
        await flow.submit(password: "", typedWord: "DELETE")
        XCTAssertNil(try state().confirmedSignIn)
        XCTAssertFalse(try state().canSubmit(password: "", typedWord: "DELETE"))
    }

    func testCancellingSaysNothingAndAFailureExplains() async throws {
        flow.open()
        await flow.load()
        flow.beginSignIn()
        flow.finishSignIn(.cancelled)
        XCTAssertNil(try state().message)
        XCTAssertFalse(try state().signingIn)
        flow.beginSignIn()
        flow.finishSignIn(.failed("Not today"))
        XCTAssertEqual(try state().message, "Not today")
        XCTAssertNil(try state().confirmedSignIn)
    }
}
