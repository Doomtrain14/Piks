import XCTest
@testable import PiksCore

final class PiksEncryptedDeletionTests: XCTestCase {
    private let fastKdf = VaultKdfParams(algorithm: "argon2id", timeCost: 1, memoryKiB: 1024, parallelism: 1)
    private let saltB64 = Data((0..<16).map { UInt8($0) }).base64EncodedString()
    private let otherSaltB64 = Data((40..<56).map { UInt8($0) }).base64EncodedString()

    private func profile(version: Int, salt: String? = nil) -> UserProfile {
        UserProfile(
            id: "u1", username: "alex", displayName: "Alex", role: "user",
            authKeyVersion: version, authKdfSaltB64: salt
        )
    }

    private func derived(_ salt: String, kdf: VaultKdfParams) throws -> String {
        try PiksCryptoEngine.deriveSplitKeys(
            password: "correct horse",
            salt: PiksCryptoEngine.fromBase64(salt),
            params: kdf
        ).authKeyB64
    }

    private func assertFails<E: Error & Equatable>(_ expected: E, _ work: () async throws -> String) async {
        do {
            let value = try await work()
            XCTFail("Expected an error, got \(value)")
        } catch {
            XCTAssertEqual(error as? E, expected)
        }
    }

    func testAsksForThePasswordOnlyForEncryptedItemsWhileTheVaultIsLocked() {
        for hasPassword in [true, false] {
            for (encrypted, unlocked) in [(false, false), (false, true), (true, true)] {
                XCTAssertEqual(
                    PiksEncryptedDeletion.check(
                        hasEncryptedItems: encrypted, vaultUnlocked: unlocked, hasPassword: hasPassword
                    ),
                    .allowed
                )
            }
        }
        XCTAssertEqual(
            PiksEncryptedDeletion.check(hasEncryptedItems: true, vaultUnlocked: false, hasPassword: true),
            .askPassword
        )
        XCTAssertEqual(
            PiksEncryptedDeletion.check(hasEncryptedItems: true, vaultUnlocked: false, hasPassword: false),
            .unlockVault
        )
    }

    func testOlderAccountsSendThePasswordAsTyped() async throws {
        let secret = try await PiksAccountPassword.secret(password: "correct horse", user: profile(version: 0)) {
            LoginParamsResponse()
        }
        XCTAssertEqual(secret, "correct horse")
    }

    func testNewerAccountsSendTheSameDerivedKeyAsSignIn() async throws {
        let params = LoginParamsResponse(authKeyVersion: 1, authKdfSaltB64: saltB64, kdfParams: fastKdf)
        let secret = try await PiksAccountPassword.secret(
            password: "correct horse", user: profile(version: 1, salt: saltB64)
        ) { params }
        XCTAssertEqual(secret, try derived(saltB64, kdf: fastKdf))
    }

    func testUsesTheSaltOfAPasswordThatWasChangedOnAnotherDevice() async throws {
        let params = LoginParamsResponse(authKeyVersion: 1, authKdfSaltB64: otherSaltB64, kdfParams: fastKdf)
        for user in [profile(version: 0), profile(version: 1, salt: saltB64)] {
            let secret = try await PiksAccountPassword.secret(password: "correct horse", user: user) { params }
            XCTAssertEqual(secret, try derived(otherSaltB64, kdf: fastKdf))
        }
    }

    func testNeverSendsTheTypedPasswordForANewerAccount() async throws {
        let newer = profile(version: 1, salt: saltB64)
        let expected = try derived(saltB64, kdf: PiksCryptoEngine.defaultKdfParams)
        let answeredAsOlder = try await PiksAccountPassword.secret(password: "correct horse", user: newer) {
            LoginParamsResponse()
        }
        XCTAssertEqual(answeredAsOlder, expected)
        let offline = try await PiksAccountPassword.secret(password: "correct horse", user: newer) {
            throw ApiException(status: 503, message: "offline")
        }
        XCTAssertEqual(offline, expected)

        await assertFails(PiksAccountPassword.UnknownFormatError()) {
            try await PiksAccountPassword.secret(password: "correct horse", user: self.profile(version: 1)) {
                LoginParamsResponse()
            }
        }
        await assertFails(PiksAccountPassword.UnknownFormatError()) {
            try await PiksAccountPassword.secret(password: "correct horse", user: self.profile(version: 0)) {
                LoginParamsResponse(authKeyVersion: 1)
            }
        }
    }

    func testAnOlderAccountDoesNotGuessWhenTheServerCannotBeReached() async throws {
        let offline = ApiException(status: 503, message: "offline")
        await assertFails(offline) {
            try await PiksAccountPassword.secret(password: "correct horse", user: self.profile(version: 0)) {
                throw offline
            }
        }
        let onOlderServer = try await PiksAccountPassword.secret(
            password: "correct horse", user: profile(version: 0)
        ) { throw ApiException(status: 404, message: "Not found") }
        XCTAssertEqual(onOlderServer, "correct horse")
    }
}
