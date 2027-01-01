package com.piks.android.data

import com.piks.android.data.api.AccountDeletionInfo
import com.piks.android.data.api.AccountDeletionResult
import com.piks.android.data.api.AccountSubscription
import com.piks.android.data.api.ApiException
import java.net.ConnectException
import java.net.NoRouteToHostException
import java.net.UnknownHostException
import java.time.Instant
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.time.format.FormatStyle
import java.util.Locale

/** Shown on the sign-in screen after an account was deleted, or may have been. */
data class PiksSignInNotice(
    val title: String,
    val lines: List<String>,
    val success: Boolean,
    val manageSubscriptionUrl: String? = null,
)

/** Rules and wording for deleting an account. Keep in step with PiksCore (iOS). */
object PiksAccountDeletion {
    const val SUPPORT_URL = "${PiksLinks.SUPPORT}#delete-account"

    /** The server accepts a Google sign-in for 10 minutes; this leaves room for slow connections and clocks. */
    const val SIGN_IN_VALID_MS = 8 * 60_000L

    enum class IdentityCheck { GOOGLE, PASSWORD }

    enum class Blocked { ADMIN_ACCOUNT, LAST_ADMIN, NO_IDENTITY_CHECK }

    /** Keeps the server's order, without what this phone can't do. There is no Apple sign-in on Android. */
    fun identityChecks(serverMethods: List<String>, googleAvailable: Boolean): List<IdentityCheck> =
        serverMethods.mapNotNull { method ->
            when (method) {
                "google" -> IdentityCheck.GOOGLE.takeIf { googleAvailable }
                "password" -> IdentityCheck.PASSWORD
                else -> null
            }
        }.distinct()

    fun blocked(info: AccountDeletionInfo, checks: List<IdentityCheck>): Blocked? = when {
        info.blockedReason == "ADMIN_ACCOUNT" -> Blocked.ADMIN_ACCOUNT
        info.blockedReason == "LAST_ADMIN" -> Blocked.LAST_ADMIN
        checks.isEmpty() -> Blocked.NO_IDENTITY_CHECK
        else -> null
    }

    fun isConfirmed(input: String, word: String): Boolean =
        word.isNotBlank() && input.trim().equals(word, ignoreCase = true)

    fun whatIsDeleted(info: AccountDeletionInfo): List<String> = buildList {
        if (info.mediaCount > 0) {
            add("${count(info.mediaCount, "photo or video", "photos and videos")}, including everything in Trash")
        }
        if (info.albumCount > 0) add(count(info.albumCount, "album", "albums"))
        if (info.sharedAlbumCount > 0) {
            add(
                if (info.sharedAlbumCount == 1) {
                    "1 of your albums is shared. It disappears for everyone you share it with."
                } else {
                    "${number(info.sharedAlbumCount)} of your albums are shared. They disappear for everyone you share them with."
                },
            )
        }
        add("Your Vault, people, comments, profile and settings")
    }

    fun subscriptionWarning(subscription: AccountSubscription, zone: ZoneId = ZoneId.systemDefault()): String {
        val date = subscription.expiresAt?.let { formatDate(it, zone) }
        return when {
            subscription.provider != "apple" ->
                "Deleting your account does NOT cancel your subscription. Cancel it where you bought it."
            !subscription.autoRenew && date != null ->
                "Deleting your account does NOT cancel your App Store subscription. It's set to end on $date. " +
                    "If that changes, Apple keeps charging you."
            else ->
                "Deleting your account does NOT cancel your App Store subscription. " +
                    "Apple keeps charging you until you cancel it yourself."
        }
    }

    private fun formatDate(iso: String, zone: ZoneId): String? = runCatching {
        DateTimeFormatter.ofLocalizedDate(FormatStyle.LONG).withLocale(Locale.US).format(Instant.parse(iso).atZone(zone))
    }.getOrNull()

    private fun number(n: Int): String = String.format(Locale.US, "%,d", n)

    private fun count(n: Int, one: String, many: String): String = "${number(n)} ${if (n == 1) one else many}"

    // --- What went wrong ---

    sealed interface Failure {
        /** The server said no, or the request never left the phone: nothing was deleted. */
        data class Refused(val message: String, val signInAgain: Boolean = false) : Failure
        data class NotPossible(val reason: Blocked) : Failure
        data object SignedOut : Failure

        /** The request may have arrived. Only asking the server again can tell. */
        data object Unclear : Failure
    }

    fun failure(error: Throwable): Failure = when {
        error is ApiException && error.status in 400..499 && error.status != 408 -> refusal(error)
        neverSent(error) -> Failure.Refused("You're offline or the server can't be reached. Nothing was deleted.")
        else -> Failure.Unclear
    }

    private fun refusal(error: ApiException): Failure = when {
        error.status == 401 -> Failure.SignedOut
        error.code == "ADMIN_ACCOUNT" -> Failure.NotPossible(Blocked.ADMIN_ACCOUNT)
        error.code == "LAST_ADMIN" -> Failure.NotPossible(Blocked.LAST_ADMIN)
        error.code == "REAUTH_UNAVAILABLE" -> Failure.NotPossible(Blocked.NO_IDENTITY_CHECK)
        error.code == "CONFIRMATION_REQUIRED" ->
            Failure.Refused("The confirmation word didn't match. Type it exactly as shown. Nothing was deleted.")
        error.code == "REAUTH_REQUIRED" ->
            Failure.Refused("Confirm it's you first. Nothing was deleted.", signInAgain = true)
        error.code == "INVALID_PASSWORD" -> Failure.Refused("That password isn't right. Nothing was deleted.")
        error.code == "INVALID_IDENTITY_TOKEN" ->
            Failure.Refused(
                "That sign-in couldn't be confirmed. Use the account you sign in to Piks with. Nothing was deleted.",
                signInAgain = true,
            )
        error.code == "REAUTH_EXPIRED" -> Failure.Refused(SIGN_IN_EXPIRED, signInAgain = true)
        error.code == "RATE_LIMITED" || error.status == 429 ->
            Failure.Refused("${error.message.trimEnd('.')}. Nothing was deleted.")
        error.status == 404 -> Failure.Refused(NOT_SUPPORTED)
        else -> Failure.Refused("${error.message.trimEnd('.')}. Nothing was deleted.")
    }

    private fun neverSent(error: Throwable): Boolean =
        error is UnknownHostException || error is ConnectException || error is NoRouteToHostException ||
            (error is ApiException && error.status == 0)

    fun loadFailure(error: Throwable): String = when {
        error is ApiException && error.status == 404 -> NOT_SUPPORTED
        error is ApiException && error.status in 400..499 -> error.message
        else -> "You're offline or the server can't be reached. Check your connection and try again."
    }

    const val SIGN_IN_EXPIRED = "That sign-in is too old by now. Please sign in again. Nothing was deleted."
    const val STILL_EXISTS =
        "The connection dropped, so we checked: your account still exists. You can try again."
    const val OUTCOME_UNKNOWN =
        "The connection dropped after your request was sent, and the server can't be reached. " +
            "We don't know yet whether your account was deleted."
    private const val NOT_SUPPORTED = "This server can't delete accounts from the app. Ask its administrator for help."

    // --- Afterwards ---

    private const val GALLERY_UNTOUCHED = "Photos in your phone's gallery weren't touched."

    fun deletedNotice(result: AccountDeletionResult, info: AccountDeletionInfo): PiksSignInNotice =
        PiksSignInNotice(
            title = "Your account was deleted",
            lines = buildList {
                add(GALLERY_UNTOUCHED)
                if (result.pendingFiles > 0) add("The server is still removing the last files.")
                if (result.appleRevocation in listOf("not_configured", "no_code", "failed")) {
                    add("Piks may still be listed under Sign in with Apple in your Apple Account. You can remove it there.")
                }
                info.activeSubscription?.let { add("Your subscription keeps running until you cancel it.") }
            },
            success = true,
            manageSubscriptionUrl = info.activeSubscription?.manageUrl,
        )

    /** The session is gone after the request was sent, but the answer never arrived. */
    val unconfirmedNotice = PiksSignInNotice(
        title = "You've been signed out",
        lines = listOf(
            "The connection dropped while your account was being deleted, and your session has ended. " +
                "To see whether the account is gone, try to sign in.",
            GALLERY_UNTOUCHED,
        ),
        success = false,
    )

    val sessionEndedNotice = PiksSignInNotice(
        title = "You've been signed out",
        lines = listOf("Your session had ended, so we can't say whether your account still exists. Sign in to check."),
        success = false,
    )
}
