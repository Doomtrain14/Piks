package com.piks.android.data

import com.piks.android.data.api.AlbumInvitation
import com.piks.android.data.api.AlbumPublicLink
import com.piks.android.data.api.AlbumShareDetails
import com.piks.android.data.api.AlbumSummary
import com.piks.android.data.api.ApiException
import com.piks.android.data.api.MediaItem
import com.piks.android.data.api.ShareableUser
import java.io.IOException
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.util.Locale

/** Rules and wording for sharing albums: invitations, album keys and public links. Keep in step with PiksCore (iOS). */
object PiksAlbumSharing {

    // --- Inviting ---

    /** People type "@Clara", "clara " or "CLARA" and mean the same account. */
    fun cleanUsername(typed: String): String = typed.trim().removePrefix("@").trim().lowercase(Locale.ROOT)

    /** Older servers only have a search, which also returns similar names. Only the exact one counts. */
    fun exactMatch(found: List<ShareableUser>, username: String): ShareableUser? =
        found.firstOrNull { it.username.lowercase(Locale.ROOT) == cleanUsername(username) }

    fun unknownName(username: String): String =
        "There is no user named @${cleanUsername(username)}. Check the spelling."

    const val OWN_NAME = "That's your own username."

    fun alreadyMember(username: String): String = "@${cleanUsername(username)} is already in this album."

    fun invited(username: String): String = "Invitation sent to @$username."

    /** On servers without invitations. */
    fun added(username: String): String = "@$username can see this album now."

    fun alreadyInvited(username: String): String =
        "@$username already has an invitation and hasn't answered yet. It now has the permissions you chose."

    /** Shown under the username field. */
    fun inviteProblem(
        error: Throwable,
        username: String,
        now: Instant = Instant.now(),
        zone: ZoneId = ZoneId.systemDefault(),
    ): String {
        if (error !is ApiException) return problem(error)
        return when (error.code) {
            "INVALID_USERNAME" -> "Usernames have 3 to 32 letters, numbers, dots, hyphens or underscores."
            "CANNOT_INVITE_SELF" -> OWN_NAME
            "USER_NOT_FOUND" -> unknownName(username)
            "ALREADY_MEMBER" -> alreadyMember(username)
            "INVITATION_DECLINED" -> {
                val date = error.retryAt?.let { day(it, now, zone) }
                "@${cleanUsername(username)} declined. You can invite them again " +
                    if (date == null) "later." else "from $date."
            }
            else -> problem(error)
        }
    }

    /** For everything else that can go wrong while sharing. */
    fun problem(error: Throwable): String = when {
        error !is IOException -> "Something went wrong. Try again."
        error !is ApiException || error.status == 0 ->
            "You're offline or the server can't be reached. Check your connection and try again."
        error.status == 429 -> "Too many attempts. Try again ${waitingTime(error.retryAfterSeconds)}."
        error.code == "INVITATION_NOT_FOUND" -> "This invitation was already answered or cancelled."
        error.status == 404 && error.message == "Album not found" -> "This album no longer exists."
        error.status >= 500 -> "The server has a problem. Try again in a few minutes."
        else -> error.message
    }

    fun waitingTime(seconds: Long?): String {
        if (seconds == null || seconds <= 0) return "later"
        val minutes = (seconds + 59) / 60
        val hours = (minutes + 59) / 60
        return when {
            minutes <= 1 -> "in a minute"
            minutes < 60 -> "in $minutes minutes"
            hours == 1L -> "in an hour"
            hours < 24 -> "in $hours hours"
            else -> "tomorrow"
        }
    }

    // --- Invitations ---

    /** What the person may do, in the words of someone who never saw the settings. */
    fun offer(canUpload: Boolean, allowDownload: Boolean): String = when {
        canUpload && allowDownload -> "You can view and save the photos, and add your own."
        canUpload -> "You can view the photos and add your own, but not save them."
        allowDownload -> "You can view and save the photos."
        else -> "You can view the photos, but not save them."
    }

    fun invitedOn(iso: String, now: Instant = Instant.now(), zone: ZoneId = ZoneId.systemDefault()): String {
        val date = day(iso, now, zone) ?: return "Invited"
        return "Invited $date"
    }

    private val dayOfYear = DateTimeFormatter.ofPattern("MMMM d", Locale.US)
    private val dayWithYear = DateTimeFormatter.ofPattern("MMMM d, yyyy", Locale.US)

    private fun day(iso: String, now: Instant, zone: ZoneId): String? {
        val date: LocalDate = runCatching { Instant.parse(iso).atZone(zone).toLocalDate() }.getOrNull() ?: return null
        val today = now.atZone(zone).toLocalDate()
        return when {
            date == today -> "today"
            date == today.minusDays(1) -> "yesterday"
            date.year == today.year -> date.format(dayOfYear)
            else -> date.format(dayWithYear)
        }
    }

    fun withInvitation(list: List<AlbumInvitation>, invitation: AlbumInvitation): List<AlbumInvitation> =
        if (list.any { it.id == invitation.id }) {
            list.map { if (it.id == invitation.id) invitation else it }
        } else {
            (listOf(invitation) + list).sortedByDescending { it.createdAt }
        }

    fun invitationTitle(invitation: AlbumInvitation): String =
        "${invitation.inviter.name} invited you to \"${invitation.albumName}\""

    fun joined(displayName: String, albumName: String): String = "$displayName joined \"$albumName\""

    fun stillLocked(album: AlbumSummary): String {
        val owner = album.ownerDisplayName?.takeIf { it.isNotBlank() }
            ?: album.ownerUsername?.takeIf { it.isNotBlank() }?.let { "@$it" }
            ?: "the owner"
        return "Encrypted photos are still locked. They open after $owner has used Piks again."
    }

    // --- Album keys ---

    /** The server ignores everything after this many photo keys in one request. */
    const val ITEM_KEYS_PER_REQUEST = 2000

    data class KeyTarget(val userId: String, val sharePublicKeyB64: String)

    /**
     * Who needs the album key from this device. For invited people the server keeps it until they accept.
     * After a rotation that is everyone, otherwise only who doesn't have it yet.
     */
    fun keyTargets(details: AlbumShareDetails, rotate: Boolean): List<KeyTarget> {
        val members = details.recipients
            .filter { it.includeEncrypted && (rotate || !it.hasWrappedAsk) }
            .map { it.userId to it.sharePublicKeyB64 }
        val invited = details.pendingInvitations.orEmpty()
            .filter { it.includeEncrypted && (rotate || !it.hasWrappedKey) }
            .map { it.userId to it.sharePublicKeyB64 }
        return (members + invited)
            .mapNotNull { (id, key) -> key?.takeIf { it.isNotBlank() }?.let { KeyTarget(id, it) } }
            .distinctBy { it.userId }
    }

    fun photoKeysMissing(details: AlbumShareDetails): Boolean = details.encryptedItemCount > details.wrappedItemCount

    /** True when someone with access to encrypted photos can't open all of them until this device helps. */
    fun keysMissing(details: AlbumShareDetails): Boolean {
        val sharesEncrypted = details.recipients.any { it.includeEncrypted } ||
            details.pendingInvitations.orEmpty().any { it.includeEncrypted } ||
            details.publicLinks.any { it.includeEncrypted }
        return keyTargets(details, rotate = false).isNotEmpty() || (sharesEncrypted && photoKeysMissing(details))
    }

    // --- Public links ---

    /**
     * A link without its key opens the page but none of the encrypted photos. Photos added later count too,
     * so only accounts that can't have encrypted photos get a link without one.
     */
    fun linkNeedsKey(link: AlbumPublicLink, encryptedItemCount: Int, hasVault: Boolean): Boolean =
        link.includeEncrypted && (hasVault || encryptedItemCount > 0)

    fun publicLinkUrl(baseUrl: String, token: String, keyB64Url: String?): String =
        "${baseUrl.trimEnd('/')}/s/$token" + if (keyB64Url == null) "" else "#k=$keyB64Url"

    // --- Photo deletion permissions inside albums ---

    /**
     * Whether [currentUserId] may delete/remove [item] in [album]:
     * - Outside an album: only their own items.
     * - Album owner: any item in their album (own or contributor's).
     * - Contributor (`canUpload`): only items they uploaded.
     * - View-only member (`!canUpload`): none.
     */
    fun canDeleteMediaInAlbum(
        item: MediaItem,
        currentUserId: String,
        album: AlbumSummary?,
    ): Boolean = canDeleteMediaOwnerInAlbum(
        itemUserId = item.userId,
        currentUserId = currentUserId,
        albumIsSharedWithMe = album?.isSharedWithMe,
        albumCanUpload = album?.canUpload,
    )

    fun canDeleteMediaOwnerInAlbum(
        itemUserId: String,
        currentUserId: String,
        albumIsSharedWithMe: Boolean?,
        albumCanUpload: Boolean?,
    ): Boolean {
        if (albumIsSharedWithMe == null) return itemUserId == currentUserId
        if (!albumIsSharedWithMe) return true
        if (albumCanUpload != true) return false
        return itemUserId == currentUserId
    }

    fun canDeleteSelectionInAlbum(
        selectedItems: List<MediaItem>,
        currentUserId: String,
        album: AlbumSummary?,
    ): Boolean = selectedItems.isNotEmpty() && selectedItems.all { canDeleteMediaInAlbum(it, currentUserId, album) }
}

/**
 * Keeps the automatic hand-over of album keys from running in circles. The server asks for keys until nothing is
 * missing, but a photo whose key can't be read stays missing forever.
 */
class AlbumKeySyncGate(private val nowMs: () -> Long = System::currentTimeMillis) {
    private data class Attempt(val state: String, val retryAtMs: Long)

    private val attempts = java.util.concurrent.ConcurrentHashMap<String, Attempt>()

    private fun state(album: AlbumSummary) = "${album.itemCount}/${album.shareCount}/${album.askVersion}"

    fun mayTry(album: AlbumSummary): Boolean {
        val last = attempts[album.id] ?: return true
        return last.state != state(album) || nowMs() >= last.retryAtMs
    }

    fun finished(album: AlbumSummary, nothingMissing: Boolean) {
        attempts[album.id] = Attempt(state(album), nowMs() + if (nothingMissing) SHORT_PAUSE_MS else LONG_PAUSE_MS)
    }

    fun clear() = attempts.clear()

    private companion object {
        const val SHORT_PAUSE_MS = 30_000L
        const val LONG_PAUSE_MS = 10 * 60_000L
    }
}
