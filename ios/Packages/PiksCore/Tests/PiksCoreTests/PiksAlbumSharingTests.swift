import XCTest
@testable import PiksCore

final class PiksAlbumSharingTests: XCTestCase {
    func testCleanUsernameAndPublicLinkUrl() {
        XCTAssertEqual(PiksAlbumSharing.cleanUsername("  @Maria.S "), "maria.s")
        XCTAssertTrue(PiksAlbumSharing.isValidUsernameFormat("maria.s"))
        XCTAssertFalse(PiksAlbumSharing.isValidUsernameFormat("ab"))
        XCTAssertFalse(PiksAlbumSharing.isValidUsernameFormat(".leadingdot"))
        XCTAssertEqual(
            PiksAlbumSharing.publicLinkUrl(baseUrl: "https://piks.example.com/", token: "tok123", keyB64Url: "abcKey"),
            "https://piks.example.com/s/tok123#k=abcKey"
        )
        XCTAssertEqual(
            PiksAlbumSharing.publicLinkUrl(baseUrl: "https://piks.example.com", token: "tok123", keyB64Url: nil),
            "https://piks.example.com/s/tok123"
        )
    }

    func testLinkNeedsKeyForEncryptedLinksEvenWhenAlbumIsEmpty() {
        let link = AlbumPublicLink(
            id: "l1",
            albumId: "a1",
            token: "tok",
            label: "",
            hasPassword: false,
            expiresAt: nil,
            allowDownload: true,
            includeEncrypted: true,
            isActive: true,
            createdAt: "",
            updatedAt: ""
        )
        XCTAssertTrue(PiksAlbumSharing.linkNeedsKey(link, encryptedItemCount: 0, hasVault: true))
        XCTAssertTrue(PiksAlbumSharing.linkNeedsKey(link, encryptedItemCount: 2, hasVault: false))
    }

    func testIncludesPendingInvitationsInKeyTargets() {
        let details = AlbumShareDetails(
            albumId: "a1",
            askVersion: 1,
            encryptedItemCount: 2,
            wrappedItemCount: 2,
            recipients: [],
            pendingInvitations: [
                PendingAlbumInvitation(
                    id: "inv1",
                    userId: "u2",
                    username: "bob",
                    sharePublicKeyB64: "pub2",
                    includeEncrypted: true,
                    hasWrappedKey: false
                ),
            ]
        )
        XCTAssertEqual(PiksAlbumSharing.keyTargets(details, rotate: false).map(\.userId), ["u2"])
        XCTAssertTrue(PiksAlbumSharing.keysMissing(details))
    }

    func testEncryptedAlbumChatMessageRoundTripAndAadBinding() throws {
        let ask = PiksCryptoEngine.generateAlbumShareKey()
        let (ct, iv) = try PiksCryptoEngine.encryptAlbumChatMessage(
            albumShareKey: ask,
            albumId: "album-42",
            plaintext: "Hello encrypted album! 📸"
        )
        let decrypted = try PiksCryptoEngine.decryptAlbumChatMessage(
            albumShareKey: ask,
            albumId: "album-42",
            encryptedBodyB64: ct,
            bodyIvB64: iv
        )
        XCTAssertEqual(decrypted, "Hello encrypted album! 📸")
        XCTAssertThrowsError(
            try PiksCryptoEngine.decryptAlbumChatMessage(
                albumShareKey: ask,
                albumId: "wrong-album",
                encryptedBodyB64: ct,
                bodyIvB64: iv
            )
        )
    }

    func testInvitationNotificationWording() {
        let withDisplay = AlbumInvitation(
            id: "inv-1",
            albumName: "Siargao",
            inviter: AlbumInviter(userId: "u1", username: "maria.s", displayName: "Maria Santos")
        )
        XCTAssertEqual(
            PiksAlbumSharing.invitationTitle(withDisplay),
            "Maria Santos invited you to \"Siargao\""
        )
        let usernameOnly = AlbumInvitation(
            id: "inv-2",
            albumName: "Japan",
            inviter: AlbumInviter(userId: "u2", username: "kenji", displayName: "  ")
        )
        XCTAssertEqual(
            PiksAlbumSharing.invitationTitle(usernameOnly),
            "@kenji invited you to \"Japan\""
        )
        XCTAssertEqual(PiksAlbumSharing.joined("Maria", albumName: "Siargao"), "Maria joined \"Siargao\"")
        XCTAssertEqual(PiksAlbumSharing.joined("", albumName: "Siargao"), "Someone joined \"Siargao\"")
    }

    func testAlbumPhotoDeletePermissionsForOwnersContributorsAndViewers() {
        // Owner can delete own and contributor photos
        XCTAssertTrue(PiksAlbumSharing.canDeleteMediaOwnerInAlbum(itemUserId: "alice", currentUserId: "alice", albumIsSharedWithMe: false, albumCanUpload: true))
        XCTAssertTrue(PiksAlbumSharing.canDeleteMediaOwnerInAlbum(itemUserId: "bob", currentUserId: "alice", albumIsSharedWithMe: false, albumCanUpload: true))

        // Contributor (canUpload = true) can delete only their own photos
        XCTAssertTrue(PiksAlbumSharing.canDeleteMediaOwnerInAlbum(itemUserId: "bob", currentUserId: "bob", albumIsSharedWithMe: true, albumCanUpload: true))
        XCTAssertFalse(PiksAlbumSharing.canDeleteMediaOwnerInAlbum(itemUserId: "alice", currentUserId: "bob", albumIsSharedWithMe: true, albumCanUpload: true))
        XCTAssertFalse(PiksAlbumSharing.canDeleteMediaOwnerInAlbum(itemUserId: "carol", currentUserId: "bob", albumIsSharedWithMe: true, albumCanUpload: true))

        // View-only member (canUpload = false) cannot delete anything
        XCTAssertFalse(PiksAlbumSharing.canDeleteMediaOwnerInAlbum(itemUserId: "bob", currentUserId: "bob", albumIsSharedWithMe: true, albumCanUpload: false))
        XCTAssertFalse(PiksAlbumSharing.canDeleteMediaOwnerInAlbum(itemUserId: "alice", currentUserId: "bob", albumIsSharedWithMe: true, albumCanUpload: false))

        // Outside an album: only own photos
        XCTAssertTrue(PiksAlbumSharing.canDeleteMediaOwnerInAlbum(itemUserId: "alice", currentUserId: "alice", albumIsSharedWithMe: nil, albumCanUpload: nil))
        XCTAssertFalse(PiksAlbumSharing.canDeleteMediaOwnerInAlbum(itemUserId: "bob", currentUserId: "alice", albumIsSharedWithMe: nil, albumCanUpload: nil))
    }
}
