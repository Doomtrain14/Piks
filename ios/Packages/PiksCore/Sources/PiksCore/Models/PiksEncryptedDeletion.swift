import Foundation

/// What has to happen before encrypted items can go to Trash or be deleted. Keep in step with Android.
public enum PiksEncryptedDeletion: Equatable, Sendable {
    case allowed
    case askPassword
    /// Apple and Google accounts have no password to ask for, so the open Vault is their proof.
    case unlockVault

    public static func check(
        hasEncryptedItems: Bool,
        vaultUnlocked: Bool,
        hasPassword: Bool
    ) -> PiksEncryptedDeletion {
        if !hasEncryptedItems || vaultUnlocked { return .allowed }
        return hasPassword ? .askPassword : .unlockVault
    }
}

/// Turns a typed password into the value the server knows for this account, the way sign-in does.
public enum PiksAccountPassword {
    public struct UnknownFormatError: LocalizedError, Equatable {
        public init() {}

        public var errorDescription: String? {
            "Couldn't check your password. Sign out, sign in again and try once more."
        }
    }

    /// Newer accounts (`authKeyVersion` 1) send a key derived from the password, older ones the password itself.
    /// A password is never sent as typed for an account that is known to use a derived key.
    public static func secret(
        password: String,
        user: UserProfile,
        loginParams: @Sendable () async throws -> LoginParamsResponse
    ) async throws -> String {
        var params: LoginParamsResponse?
        do {
            params = try await loginParams()
        } catch {
            let serverIsOlderThanDerivedKeys = (error as? ApiException)?.status == 404
            if user.authKeyVersion == 0 && !serverIsOlderThanDerivedKeys { throw error }
        }

        guard let saltB64 = salt(params?.authKdfSaltB64, version: params?.authKeyVersion)
            ?? salt(user.authKdfSaltB64, version: user.authKeyVersion) else {
            if user.authKeyVersion == 0 && (params?.authKeyVersion ?? 0) == 0 { return password }
            throw UnknownFormatError()
        }
        let saltData = try PiksCryptoEngine.fromBase64(saltB64)
        let kdf = params?.kdfParams ?? PiksCryptoEngine.defaultKdfParams
        return try await Task.detached(priority: .userInitiated) {
            var derived = try PiksCryptoEngine.deriveSplitKeys(password: password, salt: saltData, params: kdf)
            defer { derived.wipe() }
            return derived.authKeyB64
        }.value
    }

    private static func salt(_ value: String?, version: Int?) -> String? {
        guard version == 1, let value, !value.isEmpty else { return nil }
        return value
    }
}
