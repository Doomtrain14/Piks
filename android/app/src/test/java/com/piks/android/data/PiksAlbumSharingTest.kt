package com.piks.android.data

import com.piks.android.data.api.AlbumPublicLink
import com.piks.android.data.api.AlbumShareDetails
import com.piks.android.data.api.AlbumShareRecipient
import com.piks.android.data.api.ApiException
import com.piks.android.data.api.PendingAlbumInvitation
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class PiksAlbumSharingTest {
    @Test
    fun cleansUsernamesAndBuildsPublicLinkUrlsWithKey() {
        assertEquals("maria.s", PiksAlbumSharing.cleanUsername("  @Maria.S "))
        assertEquals(
            "https://piks.example.com/s/tok123#k=abcKey",
            PiksAlbumSharing.publicLinkUrl("https://piks.example.com/", "tok123", "abcKey"),
        )
        assertEquals(
            "https://piks.example.com/s/tok123",
            PiksAlbumSharing.publicLinkUrl("https://piks.example.com", "tok123", null),
        )
    }

    @Test
    fun requiresKeyForEncryptedPublicLinksEvenBeforePhotosAreAdded() {
        val encLink = AlbumPublicLink(
            id = "l1",
            albumId = "a1",
            token = "tok",
            allowDownload = true,
            includeEncrypted = true,
            isActive = true,
        )
        assertTrue(PiksAlbumSharing.linkNeedsKey(encLink, encryptedItemCount = 0, hasVault = true))
        assertTrue(PiksAlbumSharing.linkNeedsKey(encLink, encryptedItemCount = 3, hasVault = false))
        assertFalse(PiksAlbumSharing.linkNeedsKey(encLink.copy(includeEncrypted = false), encryptedItemCount = 3, hasVault = true))
    }

    @Test
    fun includesPendingInvitationsInKeyTargets() {
        val details = AlbumShareDetails(
            albumId = "a1",
            askVersion = 1,
            encryptedItemCount = 2,
            wrappedItemCount = 2,
            recipients = listOf(
                AlbumShareRecipient(
                    id = "s1",
                    albumId = "a1",
                    userId = "u1",
                    username = "alice",
                    displayName = "Alice",
                    includeEncrypted = true,
                    hasWrappedAsk = true,
                    sharePublicKeyB64 = "pub1",
                ),
            ),
            pendingInvitations = listOf(
                PendingAlbumInvitation(
                    id = "inv1",
                    userId = "u2",
                    username = "bob",
                    sharePublicKeyB64 = "pub2",
                    includeEncrypted = true,
                    hasWrappedKey = false,
                ),
            ),
        )
        val targets = PiksAlbumSharing.keyTargets(details, rotate = false)
        assertEquals(listOf("u2"), targets.map { it.userId })
        assertTrue(PiksAlbumSharing.keysMissing(details))

        val rotatedTargets = PiksAlbumSharing.keyTargets(details, rotate = true)
        assertEquals(listOf("u1", "u2"), rotatedTargets.map { it.userId })
    }

    @Test
    fun mapsInviteErrorsToClearMessages() {
        val unknown = ApiException(404, "User not found", code = "USER_NOT_FOUND")
        assertTrue(PiksAlbumSharing.inviteProblem(unknown, "@Ghost").contains("@ghost"))

        val self = ApiException(400, "self", code = "CANNOT_INVITE_SELF")
        assertEquals(PiksAlbumSharing.OWN_NAME, PiksAlbumSharing.inviteProblem(self, "me"))
    }
}
