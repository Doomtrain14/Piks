package com.piks.android.data

import com.piks.android.crypto.PiksCryptoEngine
import com.piks.android.data.api.ApiException
import com.piks.android.data.api.LoginParamsResponse
import com.piks.android.data.api.PiksApiClient
import com.piks.android.data.api.UserProfile
import com.piks.android.data.api.VaultKdfParams
import kotlinx.coroutines.runBlocking
import okhttp3.OkHttpClient
import okhttp3.mockwebserver.MockResponse
import okhttp3.mockwebserver.MockWebServer
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.IOException

class PiksEncryptedDeletionTest {
    private val fastKdf = VaultKdfParams(timeCost = 1, memoryKiB = 1024, parallelism = 1)
    private val saltB64 = PiksCryptoEngine.toBase64(ByteArray(16) { it.toByte() })
    private val otherSaltB64 = PiksCryptoEngine.toBase64(ByteArray(16) { (it + 40).toByte() })
    private val older = UserProfile(id = "u1", username = "alex", displayName = "Alex", role = "user")
    private val newer = older.copy(authKeyVersion = 1, authKdfSaltB64 = saltB64)

    private fun derived(salt: String, kdf: VaultKdfParams = fastKdf) =
        PiksCryptoEngine.deriveSplitKeys("correct horse", PiksCryptoEngine.fromBase64(salt), kdf).authKeyB64

    @Test
    fun `asks for the password only for encrypted items while the Vault is locked`() {
        for (hasPassword in listOf(true, false)) {
            assertEquals(PiksEncryptedDeletion.ALLOWED, PiksEncryptedDeletion.check(false, false, hasPassword))
            assertEquals(PiksEncryptedDeletion.ALLOWED, PiksEncryptedDeletion.check(false, true, hasPassword))
            assertEquals(PiksEncryptedDeletion.ALLOWED, PiksEncryptedDeletion.check(true, true, hasPassword))
        }
        assertEquals(PiksEncryptedDeletion.ASK_PASSWORD, PiksEncryptedDeletion.check(true, false, true))
        assertEquals(PiksEncryptedDeletion.UNLOCK_VAULT, PiksEncryptedDeletion.check(true, false, false))
    }

    @Test
    fun `older accounts send the password as typed`() = runBlocking {
        val secret = PiksAccountPassword.secret("correct horse", older) { LoginParamsResponse() }
        assertEquals("correct horse", secret)
    }

    @Test
    fun `newer accounts send the same derived key as sign-in`() = runBlocking {
        val secret = PiksAccountPassword.secret("correct horse", newer) {
            LoginParamsResponse(authKeyVersion = 1, authKdfSaltB64 = saltB64, kdfParams = fastKdf)
        }
        assertEquals(derived(saltB64), secret)
    }

    @Test
    fun `uses the salt of a password that was changed on another device`() = runBlocking {
        for (profile in listOf(older, newer)) {
            val secret = PiksAccountPassword.secret("correct horse", profile) {
                LoginParamsResponse(authKeyVersion = 1, authKdfSaltB64 = otherSaltB64, kdfParams = fastKdf)
            }
            assertEquals(derived(otherSaltB64), secret)
        }
    }

    @Test
    fun `never sends the typed password for a newer account`() = runBlocking {
        val kdf = PiksCryptoEngine.DEFAULT_KDF_PARAMS
        val answeredAsOlder = PiksAccountPassword.secret("correct horse", newer) { LoginParamsResponse() }
        assertEquals(derived(saltB64, kdf), answeredAsOlder)
        val offline = PiksAccountPassword.secret("correct horse", newer) { throw IOException("offline") }
        assertEquals(derived(saltB64, kdf), offline)
        assertThrows(IllegalStateException::class.java) {
            runBlocking {
                PiksAccountPassword.secret("correct horse", newer.copy(authKdfSaltB64 = null)) { LoginParamsResponse() }
            }
        }
        assertThrows(IllegalStateException::class.java) {
            runBlocking { PiksAccountPassword.secret("correct horse", older) { LoginParamsResponse(authKeyVersion = 1) } }
        }
        Unit
    }

    @Test
    fun `an older account doesn't guess when the server can't be reached`() {
        assertThrows(IOException::class.java) {
            runBlocking { PiksAccountPassword.secret("correct horse", older) { throw IOException("offline") } }
        }
        val onOlderServer = runBlocking {
            PiksAccountPassword.secret("correct horse", older) { throw ApiException(404, "Not found") }
        }
        assertEquals("correct horse", onOlderServer)
    }

    @Test
    fun `delete requests carry the derived key and not the password`() = runBlocking {
        val server = MockWebServer().apply { start() }
        try {
            val api = PiksApiClient(OkHttpClient()) { server.url("/").toString().trimEnd('/') }
            server.enqueue(
                MockResponse().setBody(
                    """{"authKeyVersion":1,"authKdfSaltB64":"$saltB64","kdfParams":{"algorithm":"argon2id","timeCost":1,"memoryKiB":1024,"parallelism":1}}""",
                ),
            )
            server.enqueue(MockResponse().setBody("""{"ok":true,"permanent":true}"""))
            val secret = PiksAccountPassword.secret("correct horse", newer) { api.getLoginParams(newer.username) }
            api.deleteMedia("m1", permanent = true, password = secret)

            assertEquals("/api/auth/login-params?username=alex", server.takeRequest().path)
            val body = server.takeRequest().body.readUtf8()
            assertTrue(body.contains("\"password\":\"${derived(saltB64)}\""))
            assertFalse(body.contains("correct horse"))
        } finally {
            server.shutdown()
        }
    }
}
