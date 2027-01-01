package com.piks.android.data

import com.piks.android.data.PiksAccountDeletion.Blocked
import com.piks.android.data.PiksAccountDeletion.Failure
import com.piks.android.data.PiksAccountDeletion.IdentityCheck
import com.piks.android.data.api.AccountDeletionInfo
import com.piks.android.data.api.AccountDeletionResult
import com.piks.android.data.api.AccountSubscription
import com.piks.android.data.api.ApiException
import com.piks.android.data.api.PiksApiClient
import kotlinx.coroutines.runBlocking
import okhttp3.OkHttpClient
import okhttp3.mockwebserver.MockResponse
import okhttp3.mockwebserver.MockWebServer
import okhttp3.mockwebserver.SocketPolicy
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import java.io.IOException
import java.net.ConnectException
import java.net.SocketTimeoutException
import java.net.UnknownHostException
import java.time.ZoneId

class PiksAccountDeletionTest {
    private lateinit var server: MockWebServer
    private lateinit var api: PiksApiClient

    @Before
    fun setUp() {
        server = MockWebServer()
        server.start()
        val baseUrl = server.url("/").toString().trimEnd('/')
        api = PiksApiClient(OkHttpClient()) { baseUrl }
    }

    @After
    fun tearDown() {
        server.shutdown()
    }

    private val info = AccountDeletionInfo(
        canDelete = true,
        confirmationText = "DELETE",
        reauthMethods = listOf("password"),
        mediaCount = 1234,
        albumCount = 1,
        sharedAlbumCount = 2,
    )

    private fun subscription(autoRenew: Boolean = true, provider: String = "apple") = AccountSubscription(
        provider = provider,
        productId = "piks.100gb.monthly",
        status = "active",
        expiresAt = "2027-02-03T10:00:00.000Z",
        autoRenew = autoRenew,
        manageUrl = "https://apps.apple.com/account/subscriptions",
    )

    @Test
    fun identityChecksKeepTheServersOrderAndSkipWhatThisPhoneCantDo() {
        val all = listOf("apple", "google", "password")
        assertEquals(
            listOf(IdentityCheck.GOOGLE, IdentityCheck.PASSWORD),
            PiksAccountDeletion.identityChecks(all, googleAvailable = true),
        )
        assertEquals(listOf(IdentityCheck.PASSWORD), PiksAccountDeletion.identityChecks(all, googleAvailable = false))
        assertEquals(emptyList<IdentityCheck>(), PiksAccountDeletion.identityChecks(listOf("apple"), true))
    }

    @Test
    fun theLastAdminAndAccountsWithoutACheckAreBlocked() {
        val password = listOf(IdentityCheck.PASSWORD)
        assertEquals(
            Blocked.LAST_ADMIN,
            PiksAccountDeletion.blocked(info.copy(canDelete = false, blockedReason = "LAST_ADMIN"), password),
        )
        assertEquals(
            Blocked.NO_IDENTITY_CHECK,
            PiksAccountDeletion.blocked(info.copy(canDelete = false, blockedReason = "REAUTH_UNAVAILABLE"), emptyList()),
        )
        assertEquals(Blocked.NO_IDENTITY_CHECK, PiksAccountDeletion.blocked(info, emptyList()))
        assertNull(PiksAccountDeletion.blocked(info, password))
    }

    @Test
    fun theTypedWordMayUseAnyCaseButMustBeTheWholeWord() {
        listOf("DELETE", "delete", " Delete ").forEach { assertTrue(it, PiksAccountDeletion.isConfirmed(it, "DELETE")) }
        listOf("", "DELET", "DELETE ME").forEach { assertFalse(it, PiksAccountDeletion.isConfirmed(it, "DELETE")) }
        assertFalse(PiksAccountDeletion.isConfirmed("", ""))
    }

    @Test
    fun theListShowsTheRealCounts() {
        assertEquals(
            listOf(
                "1,234 photos and videos, including everything in Trash",
                "1 album",
                "2 of your albums are shared. They disappear for everyone you share them with.",
                "Your Vault, people, comments, profile and settings",
            ),
            PiksAccountDeletion.whatIsDeleted(info),
        )
        assertEquals(
            listOf("Your Vault, people, comments, profile and settings"),
            PiksAccountDeletion.whatIsDeleted(info.copy(mediaCount = 0, albumCount = 0, sharedAlbumCount = 0)),
        )
    }

    @Test
    fun theSubscriptionWarningSaysItIsNotCancelled() {
        val renewing = PiksAccountDeletion.subscriptionWarning(subscription(), ZoneId.of("UTC"))
        assertTrue(renewing, renewing.contains("does NOT cancel") && renewing.contains("Apple keeps charging you"))
        val ending = PiksAccountDeletion.subscriptionWarning(subscription(autoRenew = false), ZoneId.of("UTC"))
        assertTrue(ending, ending.contains("February 3, 2027"))
        val other = PiksAccountDeletion.subscriptionWarning(subscription(provider = "stripe"), ZoneId.of("UTC"))
        assertFalse(other, other.contains("Apple"))
    }

    @Test
    fun everyErrorCodeHasItsOwnAnswer() {
        fun of(status: Int, code: String?, message: String = "Server text") =
            PiksAccountDeletion.failure(ApiException(status = status, code = code, message = message))

        fun refused(failure: Failure) = failure as Failure.Refused

        assertTrue(refused(of(400, "CONFIRMATION_REQUIRED")).message.contains("word"))
        assertTrue(refused(of(400, "REAUTH_REQUIRED")).signInAgain)
        assertTrue(refused(of(403, "INVALID_PASSWORD")).message.contains("password"))
        assertFalse(refused(of(403, "INVALID_PASSWORD")).signInAgain)
        assertTrue(refused(of(403, "INVALID_IDENTITY_TOKEN")).signInAgain)
        assertEquals(PiksAccountDeletion.SIGN_IN_EXPIRED, refused(of(403, "REAUTH_EXPIRED")).message)
        assertEquals(Failure.NotPossible(Blocked.LAST_ADMIN), of(409, "LAST_ADMIN"))
        assertEquals(Failure.NotPossible(Blocked.NO_IDENTITY_CHECK), of(409, "REAUTH_UNAVAILABLE"))
        assertEquals(
            "Too many attempts. Try again in 15 minutes. Nothing was deleted.",
            refused(of(429, "RATE_LIMITED", "Too many attempts. Try again in 15 minutes.")).message,
        )
        assertEquals(Failure.SignedOut, of(401, null))
        assertEquals(Failure.Unclear, of(408, null))
        assertEquals(Failure.Unclear, of(500, null))
        assertEquals(Failure.Unclear, of(502, null))
    }

    @Test
    fun onlyErrorsBeforeSendingCountAsNothingDeleted() {
        assertTrue(PiksAccountDeletion.failure(UnknownHostException()) is Failure.Refused)
        assertTrue(PiksAccountDeletion.failure(ConnectException()) is Failure.Refused)
        assertEquals(Failure.Unclear, PiksAccountDeletion.failure(SocketTimeoutException()))
        assertEquals(Failure.Unclear, PiksAccountDeletion.failure(IOException("unexpected end of stream")))
        assertEquals(Failure.Unclear, PiksAccountDeletion.failure(IllegalStateException("unreadable answer")))
    }

    @Test
    fun theNoticeAfterwardsMentionsTheGalleryAndTheSubscription() {
        val plain = PiksAccountDeletion.deletedNotice(AccountDeletionResult(ok = true), info)
        assertEquals(listOf("Photos in your phone's gallery weren't touched."), plain.lines)
        assertNull(plain.manageSubscriptionUrl)

        val full = PiksAccountDeletion.deletedNotice(
            AccountDeletionResult(ok = true, pendingFiles = 3, appleRevocation = "failed"),
            info.copy(activeSubscription = subscription()),
        )
        assertEquals(4, full.lines.size)
        assertEquals("https://apps.apple.com/account/subscriptions", full.manageSubscriptionUrl)
    }

    // --- Requests ---

    @Test
    fun setupStatusSaysWhetherAccountsCanBeDeleted() = runBlocking {
        server.enqueue(MockResponse().setBody("""{"needsSetup":false,"allowRegistration":false,"supportsAccountDeletion":true}"""))
        server.enqueue(MockResponse().setBody("""{"needsSetup":false,"allowRegistration":false}"""))
        assertTrue(api.getSetupStatus().supportsAccountDeletion)
        assertFalse(api.getSetupStatus().supportsAccountDeletion)
    }

    @Test
    fun infoIsReadWithItsSubscription() = runBlocking {
        server.enqueue(
            MockResponse().setBody(
                """
                {"canDelete":true,"blockedReason":null,"confirmationText":"DELETE","reauthMethods":["google","password"],
                 "mediaCount":3,"albumCount":2,"sharedAlbumCount":1,
                 "activeSubscription":{"provider":"apple","productId":"p","tier":"plus","status":"active",
                   "expiresAt":null,"autoRenew":true,"manageUrl":"https://apps.apple.com/account/subscriptions"}}
                """.trimIndent(),
            ),
        )
        val read = api.getAccountDeletionInfo()
        assertEquals("/api/auth/delete-account", server.takeRequest().path)
        assertEquals(listOf("google", "password"), read.reauthMethods)
        assertEquals(3, read.mediaCount)
        assertEquals("apple", read.activeSubscription?.provider)
    }

    @Test
    fun theRequestCarriesTheWordAndExactlyOneProof() = runBlocking {
        val answer = """{"ok":true,"deletedMedia":3,"pendingFiles":0,"appleRevocation":"not_applicable"}"""
        server.enqueue(MockResponse().setBody(answer))
        server.enqueue(MockResponse().setBody(answer))

        assertEquals(3, api.deleteAccount("DELETE", password = "derived-key").deletedMedia)
        val withPassword = server.takeRequest()
        assertEquals("POST", withPassword.method)
        assertEquals("/api/auth/delete-account", withPassword.path)
        assertEquals("""{"confirmation":"DELETE","password":"derived-key"}""", withPassword.body.readUtf8())

        api.deleteAccount("DELETE", googleIdToken = "token")
        assertEquals("""{"confirmation":"DELETE","googleIdToken":"token"}""", server.takeRequest().body.readUtf8())
    }

    @Test
    fun theRateLimitShowsTheServersMessage() = runBlocking {
        server.enqueue(
            MockResponse().setResponseCode(429).setBody(
                """{"statusCode":429,"code":"RATE_LIMITED","error":"Too Many Requests","message":"Too many attempts. Try again in 15 minutes."}""",
            ),
        )
        val error = runCatching { api.deleteAccount("DELETE", password = "x") }.exceptionOrNull() as ApiException
        assertEquals("RATE_LIMITED", error.code)
        assertEquals("Too many attempts. Try again in 15 minutes.", error.message)
    }

    @Test
    fun aDroppedConnectionIsNotRetriedQuietly() = runBlocking {
        server.enqueue(MockResponse().setBody("""{"needsSetup":false,"allowRegistration":false}"""))
        api.getSetupStatus()
        server.enqueue(MockResponse().setSocketPolicy(SocketPolicy.DISCONNECT_AFTER_REQUEST))
        server.enqueue(MockResponse().setBody("""{"ok":true}"""))

        val error = runCatching { api.deleteAccount("DELETE", password = "x") }.exceptionOrNull()
        assertTrue("$error", error != null && PiksAccountDeletion.failure(error) == Failure.Unclear)
        assertEquals(2, server.requestCount)
    }
}
