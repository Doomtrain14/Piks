package com.piks.android.data

import com.piks.android.crypto.PiksCryptoEngine
import com.piks.android.data.api.ApiException
import com.piks.android.data.api.LoginParamsResponse
import com.piks.android.data.api.UserProfile
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/** What has to happen before encrypted items can go to Trash or be deleted. Keep in step with PiksCore (iOS). */
enum class PiksEncryptedDeletion {
    ALLOWED,
    ASK_PASSWORD,

    /** Apple and Google accounts have no password to ask for, so the open Vault is their proof. */
    UNLOCK_VAULT,
    ;

    companion object {
        fun check(hasEncryptedItems: Boolean, vaultUnlocked: Boolean, hasPassword: Boolean): PiksEncryptedDeletion =
            when {
                !hasEncryptedItems || vaultUnlocked -> ALLOWED
                hasPassword -> ASK_PASSWORD
                else -> UNLOCK_VAULT
            }
    }
}

/** Turns a typed password into the value the server knows for this account, the way sign-in does. */
object PiksAccountPassword {
    /**
     * Newer accounts (`authKeyVersion` 1) send a key derived from the password, older ones the password itself.
     * A password is never sent as typed for an account that is known to use a derived key.
     */
    suspend fun secret(
        password: String,
        user: UserProfile,
        loginParams: suspend () -> LoginParamsResponse,
    ): String {
        val params = try {
            loginParams()
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            val serverIsOlderThanDerivedKeys = e is ApiException && e.status == 404
            if (user.authKeyVersion == 0 && !serverIsOlderThanDerivedKeys) throw e
            null
        }
        val saltB64 = params?.authKdfSaltB64?.takeIf { params.authKeyVersion == 1 && it.isNotBlank() }
            ?: user.authKdfSaltB64?.takeIf { user.authKeyVersion == 1 && it.isNotBlank() }
        if (saltB64 == null) {
            if (user.authKeyVersion == 0 && (params == null || params.authKeyVersion == 0)) return password
            throw IllegalStateException("Couldn't check your password. Sign out, sign in again and try once more.")
        }
        return withContext(Dispatchers.Default) {
            val derived = PiksCryptoEngine.deriveSplitKeys(
                password = password,
                salt = PiksCryptoEngine.fromBase64(saltB64),
                params = params?.kdfParams ?: PiksCryptoEngine.DEFAULT_KDF_PARAMS,
            )
            try {
                derived.authKeyB64
            } finally {
                derived.wipe()
            }
        }
    }
}
