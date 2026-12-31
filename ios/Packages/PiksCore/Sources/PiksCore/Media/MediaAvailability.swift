import Foundation

// MARK: - Media Availability (Trash & permanent deletion)

/// Remembers which media IDs are in Trash and which are gone for good, so People and Search can
/// hide them right away without forgetting who was in them.
///
/// - `trashed` is reversible: a restored photo counts toward its person again, name included.
/// - `purged` is final: those IDs are dropped, and stay dropped even if an older synced copy lists them.
public struct MediaAvailabilityLedger: Codable, Equatable, Sendable {
    public private(set) var trashed: Set<String>
    public private(set) var purged: Set<String>

    public init(trashed: Set<String> = [], purged: Set<String> = []) {
        self.trashed = trashed
        self.purged = purged
    }

    public var unavailable: Set<String> { trashed.union(purged) }

    public func isLive(_ id: String) -> Bool {
        !trashed.contains(id) && !purged.contains(id)
    }

    /// IDs that are neither in Trash nor deleted, in their original order.
    public func live(_ ids: [String]) -> [String] {
        ids.filter { isLive($0) }
    }

    public func withoutPurged(_ ids: [String]) -> [String] {
        ids.filter { !purged.contains($0) }
    }

    /// Returns true when anything changed.
    @discardableResult
    public mutating func markTrashed(_ ids: [String]) -> Bool {
        var changed = false
        for id in ids where !purged.contains(id) {
            if trashed.insert(id).inserted { changed = true }
        }
        return changed
    }

    /// Returns true when anything changed.
    @discardableResult
    public mutating func markRestored(_ ids: [String]) -> Bool {
        var changed = false
        for id in ids where trashed.remove(id) != nil { changed = true }
        return changed
    }

    /// Returns true when anything changed.
    @discardableResult
    public mutating func markPurged(_ ids: [String]) -> Bool {
        var changed = false
        for id in ids {
            trashed.remove(id)
            if purged.insert(id).inserted { changed = true }
        }
        return changed
    }
}

// MARK: - Person Cover Policy

public enum PersonCoverPolicy {
    /// Automatic face crops are named `face_<first 12 characters of the media ID>_…` (or `fix_…`),
    /// which tells us the source photo of covers saved before it was recorded explicitly.
    public static func originMediaId(cropFilename: String, mediaIds: [String]) -> String? {
        for marker in ["face_", "fix_"] where cropFilename.hasPrefix(marker) {
            let rest = cropFilename.dropFirst(marker.count)
            return mediaIds.first { !$0.isEmpty && rest.hasPrefix("\($0.prefix(12))_") }
        }
        return nil
    }

    /// Whether a person's main cover may be shown. A cover whose source photo is unknown is kept when
    /// the user picked it by hand; otherwise it is only trusted while none of the photos are missing.
    public static func canShowMainCover(
        originMediaId: String?,
        customCover: Bool,
        mediaIds: [String],
        ledger: MediaAvailabilityLedger
    ) -> Bool {
        if let originMediaId { return ledger.isLive(originMediaId) }
        if customCover { return true }
        return mediaIds.allSatisfy { ledger.isLive($0) }
    }
}
