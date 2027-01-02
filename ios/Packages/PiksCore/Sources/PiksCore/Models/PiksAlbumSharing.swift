import Foundation

/// Rules and wording for sharing albums: invitations, album keys, public links, and usernames.
/// Kept in step with Android's `PiksAlbumSharing.kt`.
public enum PiksAlbumSharing {
    public static let itemKeysPerRequest = 2000

    public static let ownName = "That's your own username."

    public struct KeyTarget: Equatable, Sendable {
        public let userId: String
        public let sharePublicKeyB64: String

        public init(userId: String, sharePublicKeyB64: String) {
            self.userId = userId
            self.sharePublicKeyB64 = sharePublicKeyB64
        }
    }

    /// People type "@Clara", "clara " or "CLARA" and mean the same account.
    public static func cleanUsername(_ typed: String) -> String {
        var s = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        while s.hasPrefix("@") { s.removeFirst() }
        return s.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    public static func cleanUsernamePreservingCase(_ typed: String) -> String {
        var s = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        while s.hasPrefix("@") { s.removeFirst() }
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public static func isValidUsernameFormat(_ raw: String) -> Bool {
        let s = cleanUsernamePreservingCase(raw)
        guard s.count >= 3 && s.count <= 32, let first = s.unicodeScalars.first else { return false }
        let alnum = CharacterSet.alphanumerics
        guard alnum.contains(first) else { return false }
        let allowed = alnum.union(CharacterSet(charactersIn: "._-"))
        return s.unicodeScalars.allSatisfy { allowed.contains($0) }
    }

    public static func exactMatch(_ found: [ShareableUser], username: String) -> ShareableUser? {
        let target = cleanUsername(username)
        return found.first { $0.username.lowercased() == target }
    }

    public static func unknownName(_ username: String) -> String {
        "There is no user named @\(cleanUsername(username)). Check the spelling."
    }

    public static func alreadyMember(_ username: String) -> String {
        "@\(cleanUsername(username)) is already in this album."
    }

    public static func invited(_ username: String) -> String {
        "Invitation sent to @\(username)."
    }

    public static func added(_ username: String) -> String {
        "@\(username) can see this album now."
    }

    public static func alreadyInvited(_ username: String) -> String {
        "@\(username) already has an invitation and hasn't answered yet. It now has the permissions you chose."
    }

    public static func inviteProblem(_ error: Error, username: String, now: Date = Date()) -> String {
        guard let apiErr = error as? ApiException else { return problem(error) }
        switch apiErr.code {
        case "INVALID_USERNAME":
            return "Usernames have 3 to 32 letters, numbers, dots, hyphens or underscores."
        case "CANNOT_INVITE_SELF":
            return ownName
        case "USER_NOT_FOUND":
            return unknownName(username)
        case "ALREADY_MEMBER":
            return alreadyMember(username)
        case "INVITATION_DECLINED":
            if let retryAt = apiErr.retryAt, let dateLabel = dayLabel(retryAt, now: now) {
                return "@\(cleanUsername(username)) declined. You can invite them again from \(dateLabel)."
            }
            return "@\(cleanUsername(username)) declined. You can invite them again later."
        default:
            return problem(error)
        }
    }

    public static func problem(_ error: Error) -> String {
        if let apiErr = error as? ApiException {
            if apiErr.status == 0 {
                return "You're offline or the server can't be reached. Check your connection and try again."
            }
            if apiErr.status == 429 {
                return "Too many attempts. Try again \(waitingTime(apiErr.retryAfterSeconds))."
            }
            if apiErr.code == "INVITATION_NOT_FOUND" {
                return "This invitation was already answered or cancelled."
            }
            if apiErr.status == 404 && apiErr.message == "Album not found" {
                return "This album no longer exists."
            }
            if apiErr.status >= 500 {
                return "The server has a problem. Try again in a few minutes."
            }
            return apiErr.message
        }
        if (error as NSError).domain == NSURLErrorDomain {
            return "You're offline or the server can't be reached. Check your connection and try again."
        }
        return "Something went wrong. Try again."
    }

    public static func waitingTime(_ seconds: Int64?) -> String {
        guard let s = seconds, s > 0 else { return "later" }
        let minutes = (s + 59) / 60
        let hours = (minutes + 59) / 60
        if minutes <= 1 { return "in a minute" }
        if minutes < 60 { return "in \(minutes) minutes" }
        if hours == 1 { return "in an hour" }
        if hours < 24 { return "in \(hours) hours" }
        return "tomorrow"
    }

    public static func offer(canUpload: Bool, allowDownload: Bool) -> String {
        if canUpload && allowDownload { return "You can view and save the photos, and add your own." }
        if canUpload { return "You can view the photos and add your own, but not save them." }
        if allowDownload { return "You can view and save the photos." }
        return "You can view the photos, but not save them."
    }

    public static func invitedOn(_ iso: String, now: Date = Date()) -> String {
        guard let label = dayLabel(iso, now: now) else { return "Invited" }
        return "Invited \(label)"
    }

    private static func dayLabel(_ iso: String, now: Date) -> String? {
        let f1 = ISO8601DateFormatter()
        f1.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let f2 = ISO8601DateFormatter()
        f2.formatOptions = [.withInternetDateTime]
        guard let date = f1.date(from: iso) ?? f2.date(from: iso) else { return nil }
        let cal = Calendar.current
        if cal.isDate(date, inSameDayAs: now) { return "today" }
        if let yesterday = cal.date(byAdding: .day, value: -1, to: now),
           cal.isDate(date, inSameDayAs: yesterday) { return "yesterday" }
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.dateFormat = cal.component(.year, from: date) == cal.component(.year, from: now) ? "MMMM d" : "MMMM d, yyyy"
        return df.string(from: date)
    }

    public static func withInvitation(_ list: [AlbumInvitation], _ invitation: AlbumInvitation) -> [AlbumInvitation] {
        if list.contains(where: { $0.id == invitation.id }) {
            return list.map { $0.id == invitation.id ? invitation : $0 }
        }
        return ([invitation] + list).sorted { $0.createdAt > $1.createdAt }
    }

    public static func invitationTitle(_ invitation: AlbumInvitation) -> String {
        let trimmed = invitation.inviter.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        let who = !trimmed.isEmpty ? trimmed : (invitation.inviter.username.isEmpty ? "Someone" : "@\(invitation.inviter.username)")
        return "\(who) invited you to \"\(invitation.albumName)\""
    }

    public static func joined(_ displayName: String, albumName: String) -> String {
        let trimmed = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        let who = trimmed.isEmpty ? "Someone" : trimmed
        return "\(who) joined \"\(albumName)\""
    }

    public static func stillLocked(_ album: AlbumSummary) -> String {
        let owner: String
        if let dn = album.ownerDisplayName, !dn.trimmingCharacters(in: .whitespaces).isEmpty {
            owner = dn
        } else if let un = album.ownerUsername, !un.isEmpty {
            owner = "@\(un)"
        } else {
            owner = "the owner"
        }
        return "Encrypted photos are still locked. They open after \(owner) has used Piks again."
    }

    public static func keyTargets(_ details: AlbumShareDetails, rotate: Bool) -> [KeyTarget] {
        var seen = Set<String>()
        var out: [KeyTarget] = []
        for r in details.recipients where r.includeEncrypted && (rotate || !r.hasWrappedAsk) {
            if let pub = r.sharePublicKeyB64, !pub.isEmpty, seen.insert(r.userId).inserted {
                out.append(KeyTarget(userId: r.userId, sharePublicKeyB64: pub))
            }
        }
        for inv in details.pendingInvitations ?? [] where inv.includeEncrypted && (rotate || !inv.hasWrappedKey) {
            if let pub = inv.sharePublicKeyB64, !pub.isEmpty, seen.insert(inv.userId).inserted {
                out.append(KeyTarget(userId: inv.userId, sharePublicKeyB64: pub))
            }
        }
        return out
    }

    public static func keysMissing(_ details: AlbumShareDetails) -> Bool {
        let sharesEncrypted = details.recipients.contains(where: \.includeEncrypted) ||
            (details.pendingInvitations ?? []).contains(where: \.includeEncrypted) ||
            details.publicLinks.contains(where: \.includeEncrypted)
        return !keyTargets(details, rotate: false).isEmpty ||
            (sharesEncrypted && details.encryptedItemCount > details.wrappedItemCount)
    }

    public static func linkNeedsKey(_ link: AlbumPublicLink, encryptedItemCount: Int, hasVault: Bool) -> Bool {
        link.includeEncrypted && (hasVault || encryptedItemCount > 0)
    }

    public static func publicLinkUrl(baseUrl: String, token: String, keyB64Url: String?) -> String {
        var base = baseUrl
        while base.hasSuffix("/") { base.removeLast() }
        if let k = keyB64Url, !k.isEmpty {
            return "\(base)/s/\(token)#k=\(k)"
        }
        return "\(base)/s/\(token)"
    }

    // MARK: - Photo deletion permissions inside albums

    /// Whether `currentUserId` may delete/remove `item` in `album`:
    /// - Outside an album: only their own items.
    /// - Album owner: any item in their album (own or contributor's).
    /// - Contributor (`canUpload`): only items they uploaded.
    /// - View-only member (`!canUpload`): none.
    public static func canDeleteMediaInAlbum(
        item: MediaItem,
        currentUserId: String,
        album: AlbumSummary?
    ) -> Bool {
        canDeleteMediaOwnerInAlbum(
            itemUserId: item.userId,
            currentUserId: currentUserId,
            albumIsSharedWithMe: album?.isSharedWithMe,
            albumCanUpload: album?.canUpload
        )
    }

    public static func canDeleteMediaOwnerInAlbum(
        itemUserId: String,
        currentUserId: String,
        albumIsSharedWithMe: Bool?,
        albumCanUpload: Bool?
    ) -> Bool {
        guard let isSharedWithMe = albumIsSharedWithMe else {
            return itemUserId == currentUserId
        }
        if !isSharedWithMe { return true }
        guard albumCanUpload == true else { return false }
        return itemUserId == currentUserId
    }

    public static func canDeleteSelectionInAlbum(
        selectedItems: [MediaItem],
        currentUserId: String,
        album: AlbumSummary?
    ) -> Bool {
        !selectedItems.isEmpty && selectedItems.allSatisfy {
            canDeleteMediaInAlbum(item: $0, currentUserId: currentUserId, album: album)
        }
    }
}
