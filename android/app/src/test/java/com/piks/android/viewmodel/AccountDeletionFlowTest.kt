package com.piks.android.viewmodel

import com.piks.android.data.PiksAccountDeletion
import com.piks.android.data.PiksAccountDeletion.Blocked
import com.piks.android.data.PiksAccountDeletion.IdentityCheck
import com.piks.android.data.PiksSignInNotice
import com.piks.android.data.api.PiksApiClient
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import okhttp3.OkHttpClient
import okhttp3.mockwebserver.Dispatcher
import okhttp3.mockwebserver.MockResponse
import okhttp3.mockwebserver.MockWebServer
import okhttp3.mockwebserver.RecordedRequest
import okhttp3.mockwebserver.SocketPolicy
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import java.util.Collections
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

class AccountDeletionFlowTest {
    private class FakeHost : AccountDeletionFlow.Host {
        var clientId: String? = "client-id"
        val pending: MutableList<Boolean> = Collections.synchronizedList(mutableListOf())
        val signedOut = CompletableDeferred<Pair<PiksSignInNotice, Boolean>>()

        override fun googleClientId() = clientId
        override suspend fun accountSecret(typedPassword: String) = "derived:$typedPassword"
        override suspend fun setDeletionPending(pending: Boolean) {
            this.pending += pending
        }

        override suspend fun signOutLocally(notice: PiksSignInNotice, forgetAccount: Boolean) {
            signedOut.complete(notice to forgetAccount)
        }
    }

    private lateinit var server: MockWebServer
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)
    private val host = FakeHost()
    private lateinit var flow: AccountDeletionFlow

    private var methods = """["google","password"]"""
    private var blockedReason = "null"

    @Volatile private var onDelete: () -> MockResponse = { MockResponse().setBody("""{"ok":true,"deletedMedia":3}""") }

    @Volatile private var onMe: () -> MockResponse = { MockResponse().setResponseCode(401).setBody("""{"error":"no"}""") }

    @Volatile private var clock = 0L
    private val deletions: MutableList<String> = Collections.synchronizedList(mutableListOf())
    private val pauses: MutableList<Long> = Collections.synchronizedList(mutableListOf())

    @Before
    fun setUp() {
        server = MockWebServer()
        server.dispatcher = object : Dispatcher() {
            override fun dispatch(request: RecordedRequest): MockResponse = when {
                request.path == "/api/auth/me" -> onMe()
                request.method == "GET" -> MockResponse().setBody(
                    """
                    {"canDelete":true,"blockedReason":$blockedReason,"confirmationText":"DELETE","reauthMethods":$methods,
                     "mediaCount":3,"albumCount":1,"sharedAlbumCount":0,"activeSubscription":null}
                    """.trimIndent(),
                )
                else -> {
                    deletions += request.body.readUtf8()
                    onDelete()
                }
            }
        }
        server.start()
        val baseUrl = server.url("/").toString().trimEnd('/')
        val client = OkHttpClient.Builder().readTimeout(5, TimeUnit.SECONDS).build()
        flow = AccountDeletionFlow(scope, PiksApiClient(client) { baseUrl }, host, now = { clock }, pause = { pauses += it })
    }

    @After
    fun tearDown() {
        scope.cancel()
        server.shutdown()
    }

    private suspend fun until(condition: (AccountDeletionState) -> Boolean): AccountDeletionState =
        withTimeout(10_000) { flow.state.first { it != null && condition(it) }!! }

    private suspend fun signOut() = withTimeout(10_000) { host.signedOut.await() }

    private suspend fun openWithPassword(): AccountDeletionState {
        flow.open()
        until { it.info != null }
        flow.chooseCheck(IdentityCheck.PASSWORD)
        return until { it.check == IdentityCheck.PASSWORD }
    }

    private fun stillSignedIn() = MockResponse().setBody("""{"user":{"id":"u1","username":"alex","displayName":"Alex","role":"user"}}""")

    @Test
    fun theButtonNeedsTheIdentityCheckAndTheWord() = runBlocking {
        val state = openWithPassword()
        assertFalse(state.canSubmit("", "DELETE"))
        assertFalse(state.canSubmit("secret", "DELET"))
        assertTrue(state.canSubmit("secret", "delete"))

        flow.submit("secret", "nope")
        assertEquals(0, deletions.size)
    }

    @Test
    fun successSignsOutAndForgetsTheAccount() = runBlocking {
        openWithPassword()
        flow.submit("secret", "delete")
        val (notice, forget) = signOut()
        assertTrue(notice.success)
        assertTrue(forget)
        assertEquals(listOf("""{"confirmation":"DELETE","password":"derived:secret"}"""), deletions.toList())
        assertEquals(listOf(true), host.pending.toList())
        withTimeout(10_000) { flow.state.first { it == null } }
        Unit
    }

    @Test
    fun aSecondTapSendsNothing() = runBlocking {
        val release = CountDownLatch(1)
        onDelete = {
            release.await(5, TimeUnit.SECONDS)
            MockResponse().setBody("""{"ok":true}""")
        }
        openWithPassword()
        flow.submit("secret", "DELETE")
        flow.submit("secret", "DELETE")
        assertTrue(flow.state.value!!.busy)
        flow.close()
        assertTrue("stays open while deleting", flow.state.value != null)
        release.countDown()
        signOut()
        assertEquals(1, deletions.size)
    }

    @Test
    fun aWrongPasswordKeepsTheAccountAndThePage() = runBlocking {
        onDelete = { MockResponse().setResponseCode(403).setBody("""{"error":"Wrong","code":"INVALID_PASSWORD"}""") }
        openWithPassword()
        flow.submit("wrong", "DELETE")
        val state = until { it.message != null }
        assertFalse(state.busy)
        assertTrue(state.message!!.contains("password"))
        assertEquals(listOf(true, false), host.pending.toList())
        assertFalse(host.signedOut.isCompleted)
    }

    @Test
    fun theLastAdminSeesWhyBeforeAndAfterTrying() = runBlocking {
        onDelete = { MockResponse().setResponseCode(409).setBody("""{"error":"Last","code":"LAST_ADMIN"}""") }
        openWithPassword()
        flow.submit("secret", "DELETE")
        assertFalse(until { it.blocked == Blocked.LAST_ADMIN }.busy)
        flow.close()

        blockedReason = "\"LAST_ADMIN\""
        flow.open()
        assertEquals(Blocked.LAST_ADMIN, until { !it.loading }.blocked)
    }

    @Test
    fun anAppleOnlyAccountHasNoCheckHere() = runBlocking {
        methods = """["apple"]"""
        flow.open()
        assertEquals(Blocked.NO_IDENTITY_CHECK, until { !it.loading }.blocked)
    }

    @Test
    fun aDroppedConnectionWithAnEndedSessionClaimsNothing() = runBlocking {
        onDelete = { MockResponse().setSocketPolicy(SocketPolicy.DISCONNECT_AFTER_REQUEST) }
        openWithPassword()
        flow.submit("secret", "DELETE")
        val (notice, forget) = signOut()
        assertEquals(PiksAccountDeletion.unconfirmedNotice, notice)
        assertFalse(notice.success)
        assertTrue(forget)
        assertEquals(1, deletions.size)
    }

    @Test
    fun aDroppedConnectionWithALiveSessionIsCheckedTwice() = runBlocking {
        onDelete = { MockResponse().setSocketPolicy(SocketPolicy.DISCONNECT_AFTER_REQUEST) }
        onMe = ::stillSignedIn
        openWithPassword()
        flow.submit("secret", "DELETE")
        val state = until { it.message != null && !it.busy }
        assertEquals(PiksAccountDeletion.STILL_EXISTS, state.message)
        assertFalse(state.outcomeUnknown)
        assertEquals(listOf(3_000L), pauses.toList())
        assertEquals(listOf(true, false), host.pending.toList())
    }

    @Test
    fun anUnreachableServerLeavesTheOutcomeOpen() = runBlocking {
        onDelete = { MockResponse().setResponseCode(502).setBody("bad gateway") }
        onMe = { MockResponse().setResponseCode(502).setBody("bad gateway") }
        openWithPassword()
        flow.submit("secret", "DELETE")
        val state = until { it.outcomeUnknown && !it.busy }
        assertEquals(PiksAccountDeletion.OUTCOME_UNKNOWN, state.message)
        assertFalse(state.canSubmit("secret", "DELETE"))
        assertEquals("the marker stays for the next start", listOf(true), host.pending.toList())

        onMe = { MockResponse().setResponseCode(401).setBody("""{"error":"no"}""") }
        flow.checkOutcomeAgain()
        assertEquals(PiksAccountDeletion.unconfirmedNotice, signOut().first)
    }

    @Test
    fun aFreshGoogleSignInIsSentAndAnOldOneIsNot() = runBlocking {
        flow.open()
        assertEquals(IdentityCheck.GOOGLE, until { it.info != null }.check)
        assertFalse(flow.state.value!!.canSubmit("", "DELETE"))

        flow.confirmWithGoogle { GoogleSignInResult.Success("old-token") }
        until { it.googleConfirmed }
        clock += PiksAccountDeletion.SIGN_IN_VALID_MS
        flow.submit("", "DELETE")
        val expired = until { it.message != null }
        assertEquals(PiksAccountDeletion.SIGN_IN_EXPIRED, expired.message)
        assertFalse(expired.googleConfirmed)
        assertEquals(0, deletions.size)

        flow.confirmWithGoogle { clientId -> GoogleSignInResult.Success("token-for-$clientId") }
        until { it.googleConfirmed }
        flow.submit("", "DELETE")
        signOut()
        assertEquals(listOf("""{"confirmation":"DELETE","googleIdToken":"token-for-client-id"}"""), deletions.toList())
    }

    @Test
    fun aRejectedGoogleSignInHasToBeRepeated() = runBlocking {
        onDelete = { MockResponse().setResponseCode(403).setBody("""{"error":"Bad","code":"INVALID_IDENTITY_TOKEN"}""") }
        flow.open()
        until { it.info != null }
        flow.confirmWithGoogle { GoogleSignInResult.Success("someone-else") }
        until { it.googleConfirmed }
        flow.submit("", "DELETE")
        assertFalse(until { it.message != null }.googleConfirmed)
    }

    @Test
    fun cancellingGoogleSaysNothingAndAFailureExplains() = runBlocking {
        flow.open()
        until { it.info != null }
        flow.confirmWithGoogle { GoogleSignInResult.Cancelled }
        assertNull(until { !it.googleBusy }.message)
        flow.confirmWithGoogle { GoogleSignInResult.Failed("No Google account") }
        assertEquals("No Google account", until { it.message != null }.message)
        assertFalse(flow.state.value!!.googleConfirmed)
    }
}
