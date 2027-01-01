import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// MARK: - What the server says

public struct AccountSubscription: Codable, Equatable, Sendable {
    public let provider: String
    public let productId: String
    public let status: String
    public let expiresAt: String?
    public let autoRenew: Bool
    public let manageUrl: String?

    enum CodingKeys: String, CodingKey {
        case provider, productId, status, expiresAt, autoRenew, manageUrl
    }

    public init(
        provider: String,
        productId: String = "",
        status: String = "active",
        expiresAt: String? = nil,
        autoRenew: Bool = true,
        manageUrl: String? = nil
    ) {
        self.provider = provider
        self.productId = productId
        self.status = status
        self.expiresAt = expiresAt
        self.autoRenew = autoRenew
        self.manageUrl = manageUrl
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        provider = try c.decode(String.self, forKey: .provider)
        productId = try c.decodeIfPresent(String.self, forKey: .productId) ?? ""
        status = try c.decodeIfPresent(String.self, forKey: .status) ?? ""
        expiresAt = try c.decodeIfPresent(String.self, forKey: .expiresAt)
        autoRenew = try c.decodeIfPresent(Bool.self, forKey: .autoRenew) ?? true
        manageUrl = try c.decodeIfPresent(String.self, forKey: .manageUrl)
    }
}

/// `GET /api/auth/delete-account`
public struct AccountDeletionInfo: Codable, Equatable, Sendable {
    public var canDelete: Bool
    public var blockedReason: String?
    public var confirmationText: String
    public var reauthMethods: [String]
    public var mediaCount: Int
    public var albumCount: Int
    public var sharedAlbumCount: Int
    public var activeSubscription: AccountSubscription?

    enum CodingKeys: String, CodingKey {
        case canDelete, blockedReason, confirmationText, reauthMethods
        case mediaCount, albumCount, sharedAlbumCount, activeSubscription
    }

    public init(
        canDelete: Bool = true,
        blockedReason: String? = nil,
        confirmationText: String = "DELETE",
        reauthMethods: [String] = [],
        mediaCount: Int = 0,
        albumCount: Int = 0,
        sharedAlbumCount: Int = 0,
        activeSubscription: AccountSubscription? = nil
    ) {
        self.canDelete = canDelete
        self.blockedReason = blockedReason
        self.confirmationText = confirmationText
        self.reauthMethods = reauthMethods
        self.mediaCount = mediaCount
        self.albumCount = albumCount
        self.sharedAlbumCount = sharedAlbumCount
        self.activeSubscription = activeSubscription
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        canDelete = try c.decode(Bool.self, forKey: .canDelete)
        blockedReason = try c.decodeIfPresent(String.self, forKey: .blockedReason)
        confirmationText = try c.decodeIfPresent(String.self, forKey: .confirmationText) ?? "DELETE"
        reauthMethods = try c.decodeIfPresent([String].self, forKey: .reauthMethods) ?? []
        mediaCount = try c.decodeIfPresent(Int.self, forKey: .mediaCount) ?? 0
        albumCount = try c.decodeIfPresent(Int.self, forKey: .albumCount) ?? 0
        sharedAlbumCount = try c.decodeIfPresent(Int.self, forKey: .sharedAlbumCount) ?? 0
        activeSubscription = try c.decodeIfPresent(AccountSubscription.self, forKey: .activeSubscription)
    }
}

/// The answer to `POST /api/auth/delete-account`
public struct AccountDeletionResult: Codable, Equatable, Sendable {
    public let ok: Bool
    public let deletedMedia: Int?
    public let pendingFiles: Int?
    public let appleRevocation: String?

    public init(ok: Bool, deletedMedia: Int? = nil, pendingFiles: Int? = nil, appleRevocation: String? = nil) {
        self.ok = ok
        self.deletedMedia = deletedMedia
        self.pendingFiles = pendingFiles
        self.appleRevocation = appleRevocation
    }
}

/// How someone shows the account is theirs. Exactly one goes along with the request.
public enum AccountDeletionProof: Equatable, Sendable {
    /// The value sign-in sends, not always the typed one.
    case password(String)
    /// The code lets the server withdraw Piks's access to the Apple Account.
    case apple(idToken: String, nonce: String?, authorizationCode: String?)
    case google(idToken: String)

    var fields: [String: String] {
        switch self {
        case .password(let secret):
            return ["password": secret]
        case .apple(let idToken, let nonce, let code):
            var out = ["appleIdToken": idToken]
            if let nonce, !nonce.isEmpty { out["appleNonce"] = nonce }
            if let code, !code.isEmpty { out["appleAuthorizationCode"] = code }
            return out
        case .google(let idToken):
            return ["googleIdToken": idToken]
        }
    }
}

// MARK: - Rules and wording

/// Shown on the sign-in screen after an account was deleted, or may have been.
public struct PiksSignInNotice: Equatable, Sendable {
    public let title: String
    public let lines: [String]
    public let success: Bool
    public var manageSubscriptionUrl: String? = nil
}

/// Rules and wording for deleting an account. Keep in step with `PiksAccountDeletion` on Android.
public enum PiksAccountDeletion {
    public static let supportURL = URL(string: "\(PiksLinks.support.absoluteString)#delete-account")!

    public enum IdentityCheck: String, Hashable, Sendable {
        case apple, google, password
    }

    public enum Blocked: Equatable, Sendable {
        case adminAccount, lastAdmin, noIdentityCheck
    }

    /// The server takes sign-ins up to 10 minutes old, but Apple's one-time code only lasts 5. Both leave some room.
    public static func signInValidSeconds(_ check: IdentityCheck) -> TimeInterval {
        check == .apple ? 4 * 60 + 30 : 8 * 60
    }

    /// Keeps the server's order, without what this device can't do.
    public static func identityChecks(serverMethods: [String], googleAvailable: Bool) -> [IdentityCheck] {
        var out: [IdentityCheck] = []
        for check in serverMethods.compactMap(IdentityCheck.init(rawValue:)) {
            if check == .google && !googleAvailable { continue }
            if !out.contains(check) { out.append(check) }
        }
        return out
    }

    public static func blocked(info: AccountDeletionInfo, checks: [IdentityCheck]) -> Blocked? {
        if info.blockedReason == "ADMIN_ACCOUNT" { return .adminAccount }
        if info.blockedReason == "LAST_ADMIN" { return .lastAdmin }
        return checks.isEmpty ? .noIdentityCheck : nil
    }

    public static func isConfirmed(_ input: String, word: String) -> Bool {
        !word.isEmpty && input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == word.lowercased()
    }

    public static func whatIsDeleted(_ info: AccountDeletionInfo) -> [String] {
        var lines: [String] = []
        if info.mediaCount > 0 {
            lines.append("\(count(info.mediaCount, "photo or video", "photos and videos")), including everything in Trash")
        }
        if info.albumCount > 0 { lines.append(count(info.albumCount, "album", "albums")) }
        if info.sharedAlbumCount == 1 {
            lines.append("1 of your albums is shared. It disappears for everyone you share it with.")
        } else if info.sharedAlbumCount > 1 {
            lines.append(
                "\(number(info.sharedAlbumCount)) of your albums are shared. They disappear for everyone you share them with."
            )
        }
        lines.append("Your Vault, people, comments, profile and settings")
        return lines
    }

    public static func subscriptionWarning(
        _ subscription: AccountSubscription,
        timeZone: TimeZone = .current
    ) -> String {
        guard subscription.provider == "apple" else {
            return "Deleting your account does NOT cancel your subscription. Cancel it where you bought it."
        }
        if !subscription.autoRenew, let date = subscription.expiresAt.flatMap({ longDate($0, timeZone: timeZone) }) {
            return "Deleting your account does NOT cancel your App Store subscription. It's set to end on \(date). "
                + "If that changes, Apple keeps charging you."
        }
        return "Deleting your account does NOT cancel your App Store subscription. "
            + "Apple keeps charging you until you cancel it yourself."
    }

    private static func longDate(_ iso: String, timeZone: TimeZone) -> String? {
        let parser = ISO8601DateFormatter()
        parser.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        var date = parser.date(from: iso)
        if date == nil {
            parser.formatOptions = [.withInternetDateTime]
            date = parser.date(from: iso)
        }
        guard let date else { return nil }
        let out = DateFormatter()
        out.locale = Locale(identifier: "en_US_POSIX")
        out.timeZone = timeZone
        out.dateFormat = "MMMM d, yyyy"
        return out.string(from: date)
    }

    private static func number(_ n: Int) -> String {
        var digits = String(n)
        var groups: [String] = []
        while digits.count > 3 {
            groups.insert(String(digits.suffix(3)), at: 0)
            digits = String(digits.dropLast(3))
        }
        return ([digits] + groups).joined(separator: ",")
    }

    private static func count(_ n: Int, _ one: String, _ many: String) -> String {
        "\(number(n)) \(n == 1 ? one : many)"
    }

    // MARK: What went wrong

    public enum Failure: Equatable, Sendable {
        /// The server said no, or the request never left the device: nothing was deleted.
        case refused(message: String, signInAgain: Bool)
        case notPossible(Blocked)
        case signedOut
        /// The request may have arrived. Only asking the server again can tell.
        case unclear
    }

    public static func failure(_ error: Error) -> Failure {
        if let api = error as? ApiException {
            if (400..<500).contains(api.status) && api.status != 408 { return refusal(api) }
            if api.status == 0 { return .refused(message: notSent, signInAgain: false) }
            return .unclear
        }
        if let url = error as? URLError, neverSent.contains(url.code) {
            return .refused(message: notSent, signInAgain: false)
        }
        return .unclear
    }

    private static func refusal(_ error: ApiException) -> Failure {
        if error.status == 401 { return .signedOut }
        switch error.code {
        case "ADMIN_ACCOUNT":
            return .notPossible(.adminAccount)
        case "LAST_ADMIN":
            return .notPossible(.lastAdmin)
        case "REAUTH_UNAVAILABLE":
            return .notPossible(.noIdentityCheck)
        case "CONFIRMATION_REQUIRED":
            return .refused(
                message: "The confirmation word didn't match. Type it exactly as shown. Nothing was deleted.",
                signInAgain: false
            )
        case "REAUTH_REQUIRED":
            return .refused(message: "Confirm it's you first. Nothing was deleted.", signInAgain: true)
        case "INVALID_PASSWORD":
            return .refused(message: "That password isn't right. Nothing was deleted.", signInAgain: false)
        case "INVALID_IDENTITY_TOKEN":
            return .refused(
                message: "That sign-in couldn't be confirmed. Use the account you sign in to Piks with. Nothing was deleted.",
                signInAgain: true
            )
        case "REAUTH_EXPIRED":
            return .refused(message: signInExpired, signInAgain: true)
        default:
            if error.status == 404 { return .refused(message: notSupported, signInAgain: false) }
            return .refused(message: "\(withoutPeriod(error.message)). Nothing was deleted.", signInAgain: false)
        }
    }

    private static func withoutPeriod(_ text: String) -> String {
        text.hasSuffix(".") ? String(text.dropLast()) : text
    }

    private static let neverSent: Set<URLError.Code> = [
        .notConnectedToInternet, .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed,
        .dataNotAllowed, .internationalRoamingOff,
    ]

    public static func loadFailure(_ error: Error) -> String {
        if let api = error as? ApiException {
            if api.status == 404 { return notSupported }
            if (400..<500).contains(api.status) { return api.message }
        }
        return "You're offline or the server can't be reached. Check your connection and try again."
    }

    public static let signInExpired = "That sign-in is too old by now. Please sign in again. Nothing was deleted."
    public static let stillExists =
        "The connection dropped, so we checked: your account still exists. You can try again."
    public static let outcomeUnknown =
        "The connection dropped after your request was sent, and the server can't be reached. "
        + "We don't know yet whether your account was deleted."
    static let notSent = "You're offline or the server can't be reached. Nothing was deleted."
    private static let notSupported =
        "This server can't delete accounts from the app. Ask its administrator for help."

    // MARK: Afterwards

    private static let photosUntouched = "Photos in this device's Photos app weren't touched."

    public static func deletedNotice(result: AccountDeletionResult, info: AccountDeletionInfo) -> PiksSignInNotice {
        var lines = [photosUntouched]
        if (result.pendingFiles ?? 0) > 0 { lines.append("The server is still removing the last files.") }
        if let apple = result.appleRevocation, ["not_configured", "no_code", "failed"].contains(apple) {
            lines.append(
                "Piks may still be listed under Sign in with Apple in your Apple Account. You can remove it there."
            )
        }
        if info.activeSubscription != nil { lines.append("Your subscription keeps running until you cancel it.") }
        return PiksSignInNotice(
            title: "Your account was deleted",
            lines: lines,
            success: true,
            manageSubscriptionUrl: info.activeSubscription?.manageUrl
        )
    }

    /// The session is gone after the request was sent, but the answer never arrived.
    public static let unconfirmedNotice = PiksSignInNotice(
        title: "You've been signed out",
        lines: [
            "The connection dropped while your account was being deleted, and your session has ended. "
                + "To see whether the account is gone, try to sign in.",
            photosUntouched,
        ],
        success: false
    )

    public static let sessionEndedNotice = PiksSignInNotice(
        title: "You've been signed out",
        lines: ["Your session had ended, so we can't say whether your account still exists. Sign in to check."],
        success: false
    )
}
