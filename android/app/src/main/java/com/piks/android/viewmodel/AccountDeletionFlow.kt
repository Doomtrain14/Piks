package com.piks.android.viewmodel

import com.piks.android.data.PiksAccountDeletion
import com.piks.android.data.PiksAccountDeletion.Blocked
import com.piks.android.data.PiksAccountDeletion.Failure
import com.piks.android.data.PiksAccountDeletion.IdentityCheck
import com.piks.android.data.PiksSignInNotice
import com.piks.android.data.api.AccountDeletionInfo
import com.piks.android.data.api.ApiException
import com.piks.android.data.api.PiksApiClient
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

data class AccountDeletionState(
    val loading: Boolean = true,
    val loadError: String? = null,
    val info: AccountDeletionInfo? = null,
    val checks: List<IdentityCheck> = emptyList(),
    val check: IdentityCheck? = null,
    val blocked: Blocked? = null,
    val googleConfirmed: Boolean = false,
    val googleBusy: Boolean = false,
    val deleting: Boolean = false,
    val checkingOutcome: Boolean = false,
    /** The request was sent, but nobody could say yet what came of it. */
    val outcomeUnknown: Boolean = false,
    val message: String? = null,
) {
    val busy: Boolean get() = deleting || checkingOutcome

    fun canSubmit(password: String, typedWord: String): Boolean {
        val word = info?.confirmationText ?: return false
        val identified = when (check) {
            IdentityCheck.PASSWORD -> password.isNotEmpty()
            IdentityCheck.GOOGLE -> googleConfirmed
            null -> false
        }
        return !loading && !busy && !outcomeUnknown && blocked == null && identified &&
            PiksAccountDeletion.isConfirmed(typedWord, word)
    }
}

sealed interface GoogleSignInResult {
    data class Success(val idToken: String, val displayName: String? = null) : GoogleSignInResult
    data object Cancelled : GoogleSignInResult
    data class Failed(val message: String) : GoogleSignInResult
}

/** The steps of Settings > Delete Account. Null state means the page is closed. */
class AccountDeletionFlow(
    private val scope: CoroutineScope,
    private val api: PiksApiClient,
    private val host: Host,
    private val now: () -> Long = System::currentTimeMillis,
    private val pause: suspend (Long) -> Unit = { delay(it) },
) {
    interface Host {
        fun googleClientId(): String?

        /** The value sign-in would send for this typed password. */
        suspend fun accountSecret(typedPassword: String): String

        /** Kept across restarts, so an answer that was missed still cleans up this phone later. */
        suspend fun setDeletionPending(pending: Boolean)

        /** [forgetAccount] also removes what a normal sign-out keeps for the next sign-in. */
        suspend fun signOutLocally(notice: PiksSignInNotice, forgetAccount: Boolean)
    }

    private val _state = MutableStateFlow<AccountDeletionState?>(null)
    val state: StateFlow<AccountDeletionState?> = _state.asStateFlow()

    private var googleToken: String? = null
    private var googleTokenAtMs = 0L

    fun open() {
        if (_state.value != null) return
        googleToken = null
        load()
    }

    fun close() {
        if (_state.value?.busy == true) return
        googleToken = null
        _state.value = null
    }

    fun load() {
        _state.value = AccountDeletionState()
        scope.launch {
            try {
                val info = api.getAccountDeletionInfo()
                val checks = PiksAccountDeletion.identityChecks(info.reauthMethods, !host.googleClientId().isNullOrBlank())
                change {
                    AccountDeletionState(
                        loading = false,
                        info = info,
                        checks = checks,
                        check = checks.firstOrNull(),
                        blocked = PiksAccountDeletion.blocked(info, checks),
                    )
                }
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                if (e is ApiException && e.status == 401) {
                    finish(PiksAccountDeletion.sessionEndedNotice, forgetAccount = false)
                } else {
                    change { AccountDeletionState(loading = false, loadError = PiksAccountDeletion.loadFailure(e)) }
                }
            }
        }
    }

    fun chooseCheck(check: IdentityCheck) {
        if (_state.value?.busy == true) return
        change { it.copy(check = check, message = null) }
    }

    fun confirmWithGoogle(signIn: suspend (clientId: String) -> GoogleSignInResult) {
        val current = _state.value ?: return
        val clientId = host.googleClientId()
        if (current.busy || current.googleBusy || clientId.isNullOrBlank()) return
        change { it.copy(googleBusy = true, message = null) }
        scope.launch {
            val result = signIn(clientId)
            if (result is GoogleSignInResult.Success) {
                googleToken = result.idToken
                googleTokenAtMs = now()
            }
            change {
                it.copy(
                    googleBusy = false,
                    googleConfirmed = googleToken != null,
                    message = (result as? GoogleSignInResult.Failed)?.message,
                )
            }
        }
    }

    fun submit(password: String, typedWord: String) {
        val current = _state.value ?: return
        val info = current.info ?: return
        if (!current.canSubmit(password, typedWord)) return
        // Set before anything else runs, so a second tap finds the page busy
        change { it.copy(deleting = true, message = null) }
        scope.launch {
            var sent = false
            try {
                var secret: String? = null
                var token: String? = null
                if (current.check == IdentityCheck.GOOGLE) {
                    token = googleToken?.takeIf { now() - googleTokenAtMs < PiksAccountDeletion.SIGN_IN_VALID_MS }
                    if (token == null) {
                        refuse(PiksAccountDeletion.SIGN_IN_EXPIRED, signInAgain = true)
                        return@launch
                    }
                } else {
                    secret = host.accountSecret(password)
                }
                host.setDeletionPending(true)
                sent = true
                val result = api.deleteAccount(info.confirmationText, password = secret, googleIdToken = token)
                if (!result.ok) throw IllegalStateException("Unexpected answer")
                finish(PiksAccountDeletion.deletedNotice(result, info), forgetAccount = true)
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                if (sent) onFailed(PiksAccountDeletion.failure(e)) else onNotSent(e)
            }
        }
    }

    private suspend fun onNotSent(error: Exception) {
        when (val failure = PiksAccountDeletion.failure(error)) {
            is Failure.Refused -> refuse(failure.message, failure.signInAgain)
            else -> refuse(error.message?.takeIf { it.isNotBlank() && error !is java.io.IOException } ?: NOT_SENT)
        }
    }

    private suspend fun onFailed(failure: Failure) {
        when (failure) {
            Failure.Unclear -> settleOutcome()
            Failure.SignedOut -> finish(PiksAccountDeletion.sessionEndedNotice, forgetAccount = false)
            is Failure.NotPossible -> {
                host.setDeletionPending(false)
                change { it.copy(deleting = false, blocked = failure.reason) }
            }
            is Failure.Refused -> {
                host.setDeletionPending(false)
                refuse(failure.message, failure.signInAgain)
            }
        }
    }

    private fun refuse(message: String, signInAgain: Boolean = false) {
        if (signInAgain) googleToken = null
        change {
            it.copy(
                deleting = false,
                checkingOutcome = false,
                googleConfirmed = googleToken != null,
                message = message,
            )
        }
    }

    fun checkOutcomeAgain() {
        if (_state.value?.let { it.outcomeUnknown && !it.busy } != true) return
        change { it.copy(checkingOutcome = true) }
        scope.launch { settleOutcome() }
    }

    private enum class Session { ACTIVE, ENDED, UNKNOWN }

    private suspend fun settleOutcome() {
        change { it.copy(deleting = false, checkingOutcome = true, message = null) }
        var session = session()
        if (session == Session.ACTIVE) {
            // The server may still be working on the request
            pause(RECHECK_AFTER_MS)
            session = session()
        }
        when (session) {
            Session.ACTIVE -> {
                host.setDeletionPending(false)
                change { it.copy(outcomeUnknown = false) }
                refuse(PiksAccountDeletion.STILL_EXISTS)
            }
            Session.ENDED -> finish(PiksAccountDeletion.unconfirmedNotice, forgetAccount = true)
            Session.UNKNOWN -> change {
                it.copy(checkingOutcome = false, outcomeUnknown = true, message = PiksAccountDeletion.OUTCOME_UNKNOWN)
            }
        }
    }

    private suspend fun session(): Session = try {
        api.me()
        Session.ACTIVE
    } catch (e: CancellationException) {
        throw e
    } catch (e: Exception) {
        if (e is ApiException && e.status == 401) Session.ENDED else Session.UNKNOWN
    }

    private suspend fun finish(notice: PiksSignInNotice, forgetAccount: Boolean) {
        host.signOutLocally(notice, forgetAccount)
        googleToken = null
        _state.value = null
    }

    /** Does nothing once the page is closed. */
    private fun change(transform: (AccountDeletionState) -> AccountDeletionState) {
        _state.update { it?.let(transform) }
    }

    private companion object {
        const val RECHECK_AFTER_MS = 3_000L
        const val NOT_SENT = "You're offline or the server can't be reached. Nothing was deleted."
    }
}
