import Foundation
import UIKit
import Vision
import Observation
import PiksCore

public struct PersonCluster: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public var name: String
    public var cropPath: String
    public var mediaIds: [String]
    public var embedding: [Float]
    public let embeddingKind: String // "clip" (512-d) or "desc" (64-d)
    public var exemplars: [[Float]]
    public var upperEmbedding: [Float]
    public var customCover: Bool
    /// Spatial per-face identifiers ("<mediaId>@<cx20>_<cy20>") so multi-person photos/videos keep other distinct faces separate.
    public var faceKeys: [String]
    /// Media IDs explicitly removed by the user ("Not this person") so they never re-attach wrongly.
    public var rejectedMediaIds: [String]
    /// Photo the cover was cropped from (nil for covers saved before this was recorded).
    public var coverMediaId: String?
    /// Stand-in cover from another photo, shown while the main cover's photo is in Trash.
    public var altCropPath: String?
    public var altCoverMediaId: String?

    public var photoCount: Int { mediaIds.count }

    fileprivate var cropFiles: [String] { [cropPath] + [altCropPath].compactMap { $0 } }

    public init(
        id: String,
        name: String,
        cropPath: String,
        mediaIds: [String],
        embedding: [Float],
        embeddingKind: String = "clip",
        exemplars: [[Float]] = [],
        upperEmbedding: [Float] = [],
        customCover: Bool = false,
        faceKeys: [String] = [],
        rejectedMediaIds: [String] = [],
        coverMediaId: String? = nil
    ) {
        self.id = id
        self.name = name
        self.cropPath = cropPath
        self.mediaIds = mediaIds
        self.embedding = embedding
        self.embeddingKind = embeddingKind
        self.exemplars = exemplars
        self.upperEmbedding = upperEmbedding
        self.customCover = customCover
        self.faceKeys = faceKeys
        self.rejectedMediaIds = rejectedMediaIds
        self.coverMediaId = coverMediaId
    }

    enum CodingKeys: String, CodingKey {
        case id, name, cropPath, mediaIds, embedding, embeddingKind, exemplars, upperEmbedding, customCover, faceKeys, rejectedMediaIds
        case coverMediaId, altCropPath, altCoverMediaId
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        cropPath = try c.decode(String.self, forKey: .cropPath)
        mediaIds = try c.decodeIfPresent([String].self, forKey: .mediaIds) ?? []
        embedding = try c.decodeIfPresent([Float].self, forKey: .embedding) ?? []
        embeddingKind = try c.decodeIfPresent(String.self, forKey: .embeddingKind) ?? "clip"
        exemplars = try c.decodeIfPresent([[Float]].self, forKey: .exemplars) ?? []
        upperEmbedding = try c.decodeIfPresent([Float].self, forKey: .upperEmbedding) ?? []
        customCover = try c.decodeIfPresent(Bool.self, forKey: .customCover) ?? false
        faceKeys = try c.decodeIfPresent([String].self, forKey: .faceKeys) ?? []
        rejectedMediaIds = try c.decodeIfPresent([String].self, forKey: .rejectedMediaIds) ?? []
        coverMediaId = try c.decodeIfPresent(String.self, forKey: .coverMediaId)
        altCropPath = try c.decodeIfPresent(String.self, forKey: .altCropPath)
        altCoverMediaId = try c.decodeIfPresent(String.self, forKey: .altCoverMediaId)
    }
}

private struct SyncedPersonRecord: Codable {
    let id: String
    let name: String
    let mediaIds: [String]
    let faceKeys: [String]
    let rejectedMediaIds: [String]
    let embedding: [Float]
    let embeddingKind: String
    let exemplars: [[Float]]
    let upperEmbedding: [Float]
    let customCover: Bool
    let cropJpegB64: String?
    /// Optional; Android and older versions leave it out and ignore it.
    let coverMediaId: String?

    enum CodingKeys: String, CodingKey {
        case id, name, mediaIds, faceKeys, rejectedMediaIds, embedding, embeddingKind, exemplars, upperEmbedding, customCover, cropJpegB64
        case coverMediaId
    }

    init(
        id: String,
        name: String,
        mediaIds: [String],
        faceKeys: [String],
        rejectedMediaIds: [String],
        embedding: [Float],
        embeddingKind: String,
        exemplars: [[Float]],
        upperEmbedding: [Float],
        customCover: Bool,
        cropJpegB64: String?,
        coverMediaId: String?
    ) {
        self.id = id
        self.name = name
        self.mediaIds = mediaIds
        self.faceKeys = faceKeys
        self.rejectedMediaIds = rejectedMediaIds
        self.embedding = embedding
        self.embeddingKind = embeddingKind
        self.exemplars = exemplars
        self.upperEmbedding = upperEmbedding
        self.customCover = customCover
        self.cropJpegB64 = cropJpegB64
        self.coverMediaId = coverMediaId
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        mediaIds = try c.decodeIfPresent([String].self, forKey: .mediaIds) ?? []
        faceKeys = try c.decodeIfPresent([String].self, forKey: .faceKeys) ?? []
        rejectedMediaIds = try c.decodeIfPresent([String].self, forKey: .rejectedMediaIds) ?? []
        embedding = try c.decodeIfPresent([Float].self, forKey: .embedding) ?? []
        embeddingKind = try c.decodeIfPresent(String.self, forKey: .embeddingKind) ?? "clip"
        exemplars = try c.decodeIfPresent([[Float]].self, forKey: .exemplars) ?? []
        upperEmbedding = try c.decodeIfPresent([Float].self, forKey: .upperEmbedding) ?? []
        customCover = try c.decodeIfPresent(Bool.self, forKey: .customCover) ?? false
        cropJpegB64 = try c.decodeIfPresent(String.self, forKey: .cropJpegB64)
        coverMediaId = try c.decodeIfPresent(String.self, forKey: .coverMediaId)
    }
}

private struct SyncedPeoplePayload: Codable {
    let version: Int
    let updatedAtMs: Int64
    let people: [SyncedPersonRecord]
}

private struct PersistedPeopleStore: Codable {
    let version: Int
    let scannedMediaIds: [String]
    let clusters: [PersonCluster]
    let availability: MediaAvailabilityLedger?
}

public struct SuggestedPersonMatch: Equatable, Sendable {
    public let targetPersonId: String
    public let name: String
    public let cropPath: String
    public let similarityPct: Int
}

public struct DuplicateGroupUI: Identifiable, Equatable, Sendable {
    public let id: String
    public let reason: String // "exact" | "ml" | "visual"
    public let similarity: Float
    public let items: [MediaItem]
}

/// On-device Apple Vision Face Detection + MobileCLIP/FeaturePrint Clustering (Library -> People)
/// and ML Duplicate Photo Detection. 100% private: never sends biometric data to any server.
@Observable
public final class FaceClusteringEngine: @unchecked Sendable {
    public var people: [PersonCluster] = []
    public var suggestionsByUnnamedId: [String: SuggestedPersonMatch] = [:]
    public var scanning: Bool = false
    public var scannedCount: Int = 0
    public var totalToScan: Int = 0
    public var syncedWithAccount: Bool = false

    @ObservationIgnored private let api: PiksApiClient
    @ObservationIgnored private let vault: VaultManager
    @ObservationIgnored private let prefetcher: MediaPrefetcher
    @ObservationIgnored private let smartSearch: SmartSearchEngine
    @ObservationIgnored private let settings: SettingsStore
    @ObservationIgnored private let lock = NSLock()
    @ObservationIgnored private var scannedIds = Set<String>()
    @ObservationIgnored private var clusters: [PersonCluster] = []
    @ObservationIgnored private var scanTask: Task<Void, Never>? = nil
    /// Photos in Trash or deleted for good. `clusters` keeps trashed photos so a restore brings the
    /// person back with their name; `people` only ever shows what is still in the library.
    @ObservationIgnored private var ledger = MediaAvailabilityLedger()
    @ObservationIgnored private var availabilityRevision = 0
    /// Items whose thumbnail could not be loaded (locked vault, offline); retried on the next refresh or launch.
    @ObservationIgnored private var unreadableIds = Set<String>()
    @ObservationIgnored private var regroupUnnamedRequested = false
    /// People whose cover photo was deleted and has no replacement yet: shown with a placeholder.
    @ObservationIgnored private var coverMissingIds = Set<String>()
    /// Already tried since photos last changed, so a failure (offline, locked vault) is not repeated in a loop.
    @ObservationIgnored private var coverAttemptedIds = Set<String>()
    @ObservationIgnored private var coverWorkRunning = false
    @ObservationIgnored private var publishSeq = 0
    @ObservationIgnored private var publishedSeq = 0
    @ObservationIgnored private let storeQueue = DispatchQueue(label: "com.piks.ios.people.store", qos: .utility)

    @ObservationIgnored private let storeURL: URL
    @ObservationIgnored private let cropsDir: URL

    /// Most items one scan looks at; the rest wait for the next scan or refresh.
    public static let maxItemsPerScan = 400

    private struct GroupingThresholds {
        let clipFull: Float
        let descFull: Float
        let clipUpper: Float
        let descUpper: Float
        let clipMaskFloor: Float
        let descMaskFloor: Float
        let allowUpperMask: Bool
        let allowConsolidate: Bool
    }

    public init(
        api: PiksApiClient,
        vault: VaultManager,
        prefetcher: MediaPrefetcher,
        smartSearch: SmartSearchEngine,
        settings: SettingsStore
    ) {
        self.api = api
        self.vault = vault
        self.prefetcher = prefetcher
        self.smartSearch = smartSearch
        self.settings = settings
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let baseDir = appSupport.appendingPathComponent("PiksPeople", isDirectory: true)
        try? FileManager.default.createDirectory(at: baseDir, withIntermediateDirectories: true)
        self.storeURL = baseDir.appendingPathComponent("people_clusters_v1.json")
        self.cropsDir = baseDir.appendingPathComponent("crops", isDirectory: true)
        try? FileManager.default.createDirectory(at: cropsDir, withIntermediateDirectories: true)
        loadPersistedStore()
    }

    /// Resolves a persisted crop path resiliently by filename inside `cropsDir` so iOS
    /// container UUID rotations (e.g. TestFlight updates) and `/private/var` symlinks never lose covers.
    private func resolveExistingCropPath(_ rawPath: String) -> String? {
        if FileManager.default.fileExists(atPath: rawPath) {
            return rawPath
        }
        let fname = URL(fileURLWithPath: rawPath).lastPathComponent
        guard !fname.isEmpty else { return nil }
        let relocated = cropsDir.appendingPathComponent(fname).path
        if FileManager.default.fileExists(atPath: relocated) {
            return relocated
        }
        return nil
    }

    private func loadPersistedStore() {
        guard let data = try? Data(contentsOf: storeURL),
              let decoded = try? JSONDecoder().decode(PersistedPeopleStore.self, from: data) else {
            return
        }
        var valid: [PersonCluster] = []
        for var cl in decoded.clusters where !cl.mediaIds.isEmpty {
            guard let resolved = resolveExistingCropPath(cl.cropPath) else { continue }
            cl.cropPath = resolved
            cl.altCropPath = cl.altCropPath.flatMap { resolveExistingCropPath($0) }
            valid.append(cl)
        }
        var removedCrops: [String] = []
        lock.withLock {
            scannedIds = Set(decoded.scannedMediaIds)
            clusters = valid
            ledger = decoded.availability ?? MediaAvailabilityLedger()
            removedCrops = enforceNamedFaceExclusivityLocked()
            // Replacements need the network and the vault, so wait for `retryMissingCovers`
            coverMissingIds = Set(clusters.filter { needsReplacementCoverLocked($0) }.map(\.id))
            coverAttemptedIds = coverMissingIds
        }
        for path in removedCrops { safeDeleteUnusedCrop(path) }
        publishPeople()
    }

    private func safeDeleteUnusedCrop(_ path: String) {
        let fname = URL(fileURLWithPath: path).lastPathComponent
        guard !fname.isEmpty else { return }
        let stillUsed: Bool = lock.withLock {
            clusters.contains { $0.cropFiles.contains { URL(fileURLWithPath: $0).lastPathComponent == fname } }
        }
        if !stillUsed {
            try? FileManager.default.removeItem(atPath: path)
            try? FileManager.default.removeItem(at: cropsDir.appendingPathComponent(fname))
        }
    }

    private func savePersistedStore() {
        // Snapshot and write on one queue so an older snapshot can never overwrite a newer one
        storeQueue.sync {
            let snap: PersistedPeopleStore = lock.withLock {
                PersistedPeopleStore(
                    version: 1,
                    scannedMediaIds: Array(scannedIds),
                    clusters: clusters,
                    availability: ledger
                )
            }
            if let data = try? JSONEncoder().encode(snap) {
                try? data.write(to: storeURL, options: .atomic)
            }
        }
    }

    private func computeSuggestions(_ sorted: [PersonCluster]) -> [String: SuggestedPersonMatch] {
        let named = sorted.filter { !$0.name.isEmpty && !$0.embedding.isEmpty }
        guard !named.isEmpty else { return [:] }
        var result: [String: SuggestedPersonMatch] = [:]
        for u in sorted where u.name.isEmpty && !u.embedding.isEmpty {
            let exU = u.exemplars.isEmpty ? [u.embedding] : u.exemplars
            let minThresh: Float = (u.embeddingKind == "clip") ? 0.56 : 0.72
            var bestTarget: PersonCluster? = nil
            var bestSim: Float = -1
            for n in named {
                guard n.embeddingKind == u.embeddingKind, n.embedding.count == u.embedding.count else { continue }
                if !u.mediaIds.isEmpty && u.mediaIds.allSatisfy({ n.rejectedMediaIds.contains($0) }) { continue }
                let exN = n.exemplars.isEmpty ? [n.embedding] : n.exemplars
                var maxSim = cosine(u.embedding, n.embedding)
                for vu in exU {
                    for vn in exN where vu.count == vn.count {
                        maxSim = max(maxSim, cosine(vu, vn))
                    }
                }
                if !u.upperEmbedding.isEmpty && u.upperEmbedding.count == n.upperEmbedding.count {
                    maxSim = max(maxSim, cosine(u.upperEmbedding, n.upperEmbedding) * 0.94)
                }
                if maxSim >= minThresh && maxSim > bestSim {
                    bestSim = maxSim
                    bestTarget = n
                }
            }
            if let best = bestTarget {
                let pct = max(50, min(99, Int((bestSim * 100.0).rounded())))
                result[u.id] = SuggestedPersonMatch(
                    targetPersonId: best.id,
                    name: best.name,
                    cropPath: best.cropPath,
                    similarityPct: pct
                )
            }
        }
        return result
    }

    /// Dismisses a "Probably <Name>?" suggestion so it will not reappear for that unnamed cluster.
    public func dismissSuggestion(unnamedId: String, rejectedNamedId: String) {
        lock.withLock {
            guard let u = clusters.first(where: { $0.id == unnamedId }),
                  let nIdx = clusters.firstIndex(where: { $0.id == rejectedNamedId }) else { return }
            var n = clusters[nIdx]
            for mid in u.mediaIds where !n.rejectedMediaIds.contains(mid) {
                n.rejectedMediaIds.append(mid)
            }
            clusters[nIdx] = n
        }
        savePersistedStore()
        publishPeople()
        Task.detached(priority: .utility) { [weak self] in
            await self?.pushToServer()
        }
    }

    private func publishPeople() {
        let (seq, sorted): (Int, [PersonCluster]) = lock.withLock {
            publishSeq += 1
            let s = clusters.compactMap { visibleLocked($0) }.sorted { a, b in
                let aNamed = !a.name.isEmpty
                let bNamed = !b.name.isEmpty
                if aNamed != bNamed { return aNamed && !bNamed }
                if a.mediaIds.count != b.mediaIds.count { return a.mediaIds.count > b.mediaIds.count }
                return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
            }
            return (publishSeq, s)
        }
        let suggestions = computeSuggestions(sorted)
        Task { @MainActor in
            // A slower, older publish must not bring back people a newer one already removed
            guard seq > self.publishedSeq else { return }
            self.publishedSeq = seq
            self.people = sorted
            self.suggestionsByUnnamedId = suggestions
        }
        refreshCovers()
    }

    // MARK: - Deleted & Restored Photos

    /// What the UI may show of a person: only photos still in the library, and a cover from one of them.
    /// Returns nil when nothing is left to show.
    private func visibleLocked(_ cluster: PersonCluster) -> PersonCluster? {
        let live = ledger.live(cluster.mediaIds)
        guard !live.isEmpty else { return nil }
        var visible = cluster
        visible.mediaIds = live
        if !canShowMainCoverLocked(cluster) {
            if hasLiveAltCoverLocked(cluster), let alt = cluster.altCropPath {
                visible.cropPath = alt
            } else if coverMissingIds.contains(cluster.id) {
                visible.cropPath = "" // Neutral placeholder rather than a face from a deleted photo
            }
        }
        return visible
    }

    private func coverOriginLocked(_ cluster: PersonCluster) -> String? {
        cluster.coverMediaId ?? PersonCoverPolicy.originMediaId(
            cropFilename: URL(fileURLWithPath: cluster.cropPath).lastPathComponent,
            mediaIds: cluster.mediaIds
        )
    }

    private func canShowMainCoverLocked(_ cluster: PersonCluster) -> Bool {
        PersonCoverPolicy.canShowMainCover(
            originMediaId: coverOriginLocked(cluster),
            customCover: cluster.customCover,
            mediaIds: cluster.mediaIds,
            ledger: ledger
        )
    }

    private func hasLiveAltCoverLocked(_ cluster: PersonCluster) -> Bool {
        guard cluster.altCropPath != nil, let origin = cluster.altCoverMediaId else { return false }
        return ledger.isLive(origin)
    }

    private func needsReplacementCoverLocked(_ cluster: PersonCluster) -> Bool {
        !canShowMainCoverLocked(cluster)
            && !hasLiveAltCoverLocked(cluster)
            && cluster.mediaIds.contains { ledger.isLive($0) }
    }

    /// Every media ID that is in Trash or deleted, for hiding cached copies elsewhere (Search).
    public func unavailableMediaIds() -> Set<String> {
        lock.withLock { ledger.unavailable }
    }

    public func trashedMediaIds() -> Set<String> {
        lock.withLock { ledger.trashed }
    }

    public func markMediaTrashed(_ ids: [String]) {
        updateAvailability { $0.markTrashed(ids) }
    }

    public func markMediaRestored(_ ids: [String]) {
        updateAvailability { $0.markRestored(ids) }
    }

    @discardableResult
    private func updateAvailability(_ change: (inout MediaAvailabilityLedger) -> Bool) -> Bool {
        let changed: Bool = lock.withLock {
            guard change(&ledger) else { return false }
            availabilityRevision += 1
            coverAttemptedIds.removeAll()
            return true
        }
        guard changed else { return false }
        Task.detached(priority: .userInitiated) { [weak self] in
            self?.publishPeople()
            self?.savePersistedStore()
        }
        return true
    }

    /// Photos deleted for good: forgets their faces, drops people with nothing left, and updates the
    /// synced copy. The IDs stay on record so an older synced copy cannot add them back.
    public func purgeMedia(_ ids: [String]) {
        let gone = Set(ids)
        var cropsToDelete: [String] = []
        var namedPeopleChanged = false
        let changed: Bool = lock.withLock {
            guard ledger.markPurged(ids) else { return false }
            availabilityRevision += 1
            coverAttemptedIds.removeAll()
            scannedIds.subtract(gone)

            var kept: [PersonCluster] = []
            for var c in clusters {
                let remaining = c.mediaIds.filter { !gone.contains($0) }
                if remaining.count == c.mediaIds.count {
                    kept.append(c)
                    continue
                }
                if !c.name.isEmpty { namedPeopleChanged = true }
                if remaining.isEmpty {
                    cropsToDelete.append(contentsOf: c.cropFiles)
                    continue
                }
                let origin = coverOriginLocked(c)
                let mainCoverIsGone = origin.map { ledger.purged.contains($0) } ?? !c.customCover
                if mainCoverIsGone {
                    if hasLiveAltCoverLocked(c), let alt = c.altCropPath {
                        cropsToDelete.append(c.cropPath)
                        c.cropPath = alt
                        c.coverMediaId = c.altCoverMediaId
                        c.customCover = false
                        c.altCropPath = nil
                        c.altCoverMediaId = nil
                    } else {
                        // Remember that this cover's photo is gone until a replacement is ready
                        c.coverMediaId = origin ?? c.mediaIds.first { gone.contains($0) }
                    }
                }
                c.mediaIds = remaining
                c.faceKeys.removeAll { gone.contains(String($0.split(separator: "@", maxSplits: 1).first ?? "")) }
                c.rejectedMediaIds.removeAll { gone.contains($0) }
                kept.append(c)
            }
            clusters = kept
            return true
        }
        guard changed else { return }
        let files = cropsToDelete
        let shouldPush = namedPeopleChanged
        Task.detached(priority: .userInitiated) { [weak self] in
            guard let self else { return }
            self.publishPeople()
            for path in files { self.safeDeleteUnusedCrop(path) }
            self.savePersistedStore()
            if shouldPush { await self.pushToServer() }
        }
    }

    /// Everything needed to compare People with the server. Pass `revision` back to
    /// `applyServerAvailability` so a check that raced with a local delete or restore is ignored.
    public func availabilitySnapshot() -> (mediaIds: [String], trashed: Set<String>, revision: Int) {
        lock.withLock {
            var seen = Set<String>()
            let ids = clusters.flatMap(\.mediaIds).filter { seen.insert($0).inserted }
            return (ids, ledger.trashed, availabilityRevision)
        }
    }

    public func currentAvailabilityRevision() -> Int {
        lock.withLock { availabilityRevision }
    }

    /// Returns true when anything changed.
    @discardableResult
    public func applyServerAvailability(missing: [String], live: [String], revision: Int) -> Bool {
        updateAvailability { ledger in
            guard self.availabilityRevision == revision else { return false }
            let hid = ledger.markTrashed(missing)
            let restored = ledger.markRestored(live)
            return hid || restored
        }
    }

    /// Tries again to replace covers whose photo was deleted.
    public func retryMissingCovers() {
        lock.withLock { coverAttemptedIds.removeAll() }
        refreshCovers()
    }

    /// Call after a Vault unlock: covers are retried now, photos that could not be read on the next scan.
    public func retryUnreadable() {
        lock.withLock { unreadableIds.removeAll() }
        retryMissingCovers()
    }

    private func refreshCovers() {
        let start: Bool = lock.withLock {
            if coverWorkRunning { return false }
            coverWorkRunning = true
            return true
        }
        guard start else { return }
        Task.detached(priority: .utility) { [weak self] in
            while let person = self?.nextPersonNeedingCover() {
                await self?.makeReplacementCover(for: person)
            }
        }
    }

    private func nextPersonNeedingCover() -> PersonCluster? {
        lock.withLock {
            let next = clusters.first { !coverAttemptedIds.contains($0.id) && needsReplacementCoverLocked($0) }
            if next == nil { coverWorkRunning = false }
            return next
        }
    }

    private func makeReplacementCover(for person: PersonCluster) async {
        let candidates: [String] = lock.withLock { Array(ledger.live(person.mediaIds).suffix(6).reversed()) }
        for mediaId in candidates {
            guard let item = try? await api.getMedia(id: mediaId) else { continue }
            if !(item.deletedAt ?? "").isEmpty {
                markMediaTrashed([mediaId])
                continue
            }
            guard let cgImg = await prefetcher.loadThumbnail(for: item, maxPixelSize: 1024)?.cgImage,
                  let crop = matchingFaceCrop(cgImage: cgImg, person: person),
                  let jpg = UIImage(cgImage: crop).jpegData(compressionQuality: 0.88) else { continue }
            let ts = Int64(Date().timeIntervalSince1970 * 1000)
            let url = cropsDir.appendingPathComponent("alt_\(person.id)_\(ts).jpg")
            guard (try? jpg.write(to: url, options: .atomic)) != nil else { continue }

            var unusedFile: String? = url.path
            let saved: Bool = lock.withLock {
                guard ledger.isLive(mediaId), let idx = clusters.firstIndex(where: { $0.id == person.id }) else { return false }
                unusedFile = clusters[idx].altCropPath
                clusters[idx].altCropPath = url.path
                clusters[idx].altCoverMediaId = mediaId
                coverMissingIds.remove(person.id)
                return true
            }
            if let unusedFile { try? FileManager.default.removeItem(atPath: unusedFile) }
            if saved {
                savePersistedStore()
                publishPeople()
                return
            }
        }
        lock.withLock {
            coverMissingIds.insert(person.id)
            coverAttemptedIds.insert(person.id)
        }
        publishPeople()
    }

    /// Per-face exclusivity: ensures a specific face already assigned to a named person NEVER
    /// appears inside an unnamed cluster, while keeping OTHER distinct people in the same group photo or video!
    private func enforceNamedFaceExclusivityLocked() -> [String] {
        let namedClusters = clusters.filter { !$0.name.isEmpty }
        guard !namedClusters.isEmpty else { return [] }

        var namedFaceKeys = Set<String>()
        for nc in namedClusters { namedFaceKeys.formUnion(nc.faceKeys) }

        var cropsToDelete: [String] = []
        var kept: [PersonCluster] = []
        for var c in clusters {
            if !c.name.isEmpty {
                kept.append(c)
                continue
            }
            if !c.faceKeys.isEmpty {
                let remainingKeys = c.faceKeys.filter { !namedFaceKeys.contains($0) }
                if remainingKeys.count != c.faceKeys.count {
                    var seenIds = Set<String>()
                    var remainingMedia: [String] = []
                    for fk in remainingKeys {
                        let mid = String(fk.split(separator: "@", maxSplits: 1).first ?? "")
                        if !mid.isEmpty && seenIds.insert(mid).inserted {
                            remainingMedia.append(mid)
                        }
                    }
                    if remainingMedia.isEmpty {
                        cropsToDelete.append(contentsOf: c.cropFiles)
                    } else {
                        c.mediaIds = remainingMedia
                        c.faceKeys = remainingKeys
                        kept.append(c)
                    }
                } else {
                    kept.append(c)
                }
            } else {
                // Legacy unnamed cluster without spatial faceKeys: only strip a shared photo if
                // this unnamed face's embedding actually matches the named person on that photo.
                let exU = c.exemplars.isEmpty ? [c.embedding] : c.exemplars
                let remainingMedia = c.mediaIds.filter { mid in
                    !namedClusters.contains { nc in
                        guard nc.mediaIds.contains(mid),
                              nc.embeddingKind == c.embeddingKind,
                              nc.embedding.count == c.embedding.count else { return false }
                        let thresh: Float = (c.embeddingKind == "clip") ? 0.72 : 0.83
                        let exN = nc.exemplars.isEmpty ? [nc.embedding] : nc.exemplars
                        var maxSim: Float = 0
                        for vn in exN {
                            for vu in exU where vn.count == vu.count {
                                maxSim = max(maxSim, cosine(vn, vu))
                            }
                        }
                        return maxSim >= thresh
                    }
                }
                if remainingMedia.count != c.mediaIds.count {
                    if remainingMedia.isEmpty {
                        cropsToDelete.append(contentsOf: c.cropFiles)
                    } else {
                        c.mediaIds = remainingMedia
                        kept.append(c)
                    }
                } else {
                    kept.append(c)
                }
            }
        }
        clusters = kept
        return cropsToDelete
    }

    /// Uses a newly named (or merged) person's prototype exemplars to retroactively pull in
    /// matching unnamed clusters, helping naming actively guide grouping across the library.
    private func pullMatchingUnnamedIntoNamedLocked(namedId: String, thresholds: GroupingThresholds) -> [String] {
        guard let namedIdx = clusters.firstIndex(where: { $0.id == namedId }) else { return [] }
        var named = clusters[namedIdx]
        guard !named.name.isEmpty else { return [] }

        let baseFull: Float = (named.embeddingKind == "clip") ? thresholds.clipFull : thresholds.descFull
        let guidedThresh = baseFull - 0.025
        let overlapThresh = baseFull - 0.06
        let upperThresh: Float = (named.embeddingKind == "clip") ? thresholds.clipUpper : thresholds.descUpper
        let maskFloor: Float = (named.embeddingKind == "clip") ? thresholds.clipMaskFloor : thresholds.descMaskFloor

        var cropsToDelete: [String] = []
        var toRemove: [Int] = []
        let namedPhotoSet = Set(named.mediaIds)

        for i in clusters.indices {
            let u = clusters[i]
            if u.id == named.id || !u.name.isEmpty { continue }
            guard u.embeddingKind == named.embeddingKind, u.embedding.count == named.embedding.count else { continue }
            let exN = named.exemplars.isEmpty ? [named.embedding] : named.exemplars
            let exU = u.exemplars.isEmpty ? [u.embedding] : u.exemplars
            var maxSim: Float = 0
            for vn in exN {
                for vu in exU where vn.count == vu.count {
                    maxSim = max(maxSim, cosine(vn, vu))
                }
            }
            let upperSim: Float = (thresholds.allowUpperMask && !named.upperEmbedding.isEmpty && named.upperEmbedding.count == u.upperEmbedding.count)
                ? cosine(named.upperEmbedding, u.upperEmbedding)
                : 0
            let sharesPhoto = u.mediaIds.contains(where: { namedPhotoSet.contains($0) })
            let matches = maxSim >= guidedThresh ||
                (sharesPhoto && maxSim >= overlapThresh) ||
                (thresholds.allowUpperMask && upperSim >= upperThresh && maxSim >= maskFloor)
            if matches {
                for mid in u.mediaIds where !named.mediaIds.contains(mid) {
                    named.mediaIds.append(mid)
                }
                for fk in u.faceKeys where !named.faceKeys.contains(fk) {
                    named.faceKeys.append(fk)
                }
                named.embedding = averageNormalized(named.embedding, u.embedding)
                named.exemplars = combineExemplars(exN, exU, sameKind: true, maxCount: 16)
                if !named.upperEmbedding.isEmpty && named.upperEmbedding.count == u.upperEmbedding.count {
                    named.upperEmbedding = averageNormalized(named.upperEmbedding, u.upperEmbedding)
                } else if named.upperEmbedding.isEmpty {
                    named.upperEmbedding = u.upperEmbedding
                }
                cropsToDelete.append(contentsOf: u.cropFiles.filter { $0 != named.cropPath })
                toRemove.append(i)
            }
        }
        if let curIdx = clusters.firstIndex(where: { $0.id == named.id }) {
            clusters[curIdx] = named
        }
        for idx in toRemove.sorted(by: >) {
            clusters.remove(at: idx)
        }
        return cropsToDelete
    }

    /// Renames a person cluster. If another cluster already has the same name (case-insensitive),
    /// merges both into one (combining photos + up to 16 diverse face exemplars), pulls matching
    /// unnamed clusters into the named person, automatically pushes E2EE People sync, and triggers
    /// an automatic background pass on remaining unscanned library items.
    @discardableResult
    public func renamePerson(id: String, name: String, knownLibraryItems: [MediaItem] = []) -> PersonCluster? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        var result: PersonCluster? = nil
        var cropsToDelete: [String] = []
        let thresholds = resolveThresholds()

        lock.withLock {
            guard let idx = clusters.firstIndex(where: { $0.id == id }) else { return }
            let current = clusters[idx]
            let existingIdx: Int? = trimmed.isEmpty
                ? nil
                : clusters.firstIndex(where: { $0.id != id && $0.name.caseInsensitiveCompare(trimmed) == .orderedSame })

            if let targetIdx = existingIdx {
                var target = clusters[targetIdx]
                var mergedMedia = target.mediaIds
                for mid in current.mediaIds where !mergedMedia.contains(mid) { mergedMedia.append(mid) }
                var mergedKeys = target.faceKeys
                for fk in current.faceKeys where !mergedKeys.contains(fk) { mergedKeys.append(fk) }
                var mergedRejected = target.rejectedMediaIds
                for rej in current.rejectedMediaIds where !mergedRejected.contains(rej) { mergedRejected.append(rej) }
                let mediaSet = Set(mergedMedia)
                mergedRejected.removeAll { mediaSet.contains($0) }
                let sameKind = target.embeddingKind == current.embeddingKind
                let exA = target.exemplars.isEmpty ? [target.embedding] : target.exemplars
                let exB = current.exemplars.isEmpty ? [current.embedding] : current.exemplars
                target.name = trimmed
                target.mediaIds = mergedMedia
                target.faceKeys = mergedKeys
                target.rejectedMediaIds = mergedRejected
                target.exemplars = combineExemplars(exA, exB, sameKind: sameKind, maxCount: 16)
                // The target can be someone hidden because all their photos are in Trash
                let targetCoverIsGone = !canShowMainCoverLocked(target) && canShowMainCoverLocked(current)
                if (!target.customCover && current.customCover) || targetCoverIsGone {
                    cropsToDelete.append(target.cropPath)
                    target.cropPath = current.cropPath
                    target.coverMediaId = coverOriginLocked(current)
                    target.customCover = current.customCover
                } else if current.cropPath != target.cropPath {
                    cropsToDelete.append(current.cropPath)
                }
                if let alt = current.altCropPath { cropsToDelete.append(alt) }
                if sameKind && target.embedding.count == current.embedding.count {
                    target.embedding = averageNormalized(target.embedding, current.embedding)
                }
                if !target.upperEmbedding.isEmpty && target.upperEmbedding.count == current.upperEmbedding.count {
                    target.upperEmbedding = averageNormalized(target.upperEmbedding, current.upperEmbedding)
                } else if target.upperEmbedding.isEmpty {
                    target.upperEmbedding = current.upperEmbedding
                }
                clusters[targetIdx] = target
                clusters.remove(at: idx)
                result = target
            } else {
                clusters[idx].name = trimmed
                result = clusters[idx]
            }

            if !trimmed.isEmpty, let namedId = result?.id {
                cropsToDelete.append(contentsOf: pullMatchingUnnamedIntoNamedLocked(namedId: namedId, thresholds: thresholds))
                cropsToDelete.append(contentsOf: enforceNamedFaceExclusivityLocked())
                result = clusters.first(where: { $0.id == namedId }) ?? result
            }
            result = result.map { visibleLocked($0) ?? $0 }
        }
        for del in cropsToDelete {
            try? FileManager.default.removeItem(atPath: del)
        }
        savePersistedStore()
        publishPeople()
        Task.detached(priority: .utility) { [weak self] in
            guard let self else { return }
            await self.pushToServer()
            if !trimmed.isEmpty && !knownLibraryItems.isEmpty {
                self.scanLibrary(items: knownLibraryItems, forceRescan: false, preserveNamed: true)
            }
        }
        return result
    }

    /// Manually fixes a wrongly detected photo/video inside a person's gallery:
    /// - Moves it to an existing person (`targetPersonId`),
    /// - Assigns it to a brand-new named person (`newPersonName`), or
    /// - Removes it from `fromPersonId` ("Not this person") and records it in `rejectedMediaIds`
    ///   so it never re-attaches wrongly on future scans.
    @discardableResult
    public func reassignMediaFromPerson(
        fromPersonId: String,
        item: MediaItem,
        targetPersonId: String? = nil,
        newPersonName: String? = nil
    ) async -> PersonCluster? {
        let mediaId = item.id
        let cleanNewName = (newPersonName ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let hasTarget = !(targetPersonId ?? "").isEmpty || !cleanNewName.isEmpty

        var extractedCropURL: URL? = nil
        var extractedVec: [Float]? = nil
        var extractedKind = "clip"

        if hasTarget,
           let thumb = await prefetcher.loadThumbnail(for: item, maxPixelSize: 1024),
           let cgImg = thumb.cgImage {
            let boxes = detectFaceBoxes(cgImage: cgImg)
            let chosenCG: CGImage?
            if let biggest = boxes.max(by: { ($0.width * $0.height) < ($1.width * $1.height) }) {
                chosenCG = cropFace(cgImage: cgImg, normalizedBox: biggest, padRatio: 0.28) ?? cropCenterSquare(cgImage: cgImg)
            } else {
                chosenCG = cropCenterSquare(cgImage: cgImg)
            }
            if let finalCG = chosenCG {
                let clipVec = smartSearch.encodeFaceCropEmbedding(cgImage: finalCG)
                extractedKind = clipVec != nil ? "clip" : "desc"
                extractedVec = clipVec ?? computeFaceDescriptor(cgImage: finalCG)
                let ts = Int64(Date().timeIntervalSince1970 * 1000)
                let outURL = cropsDir.appendingPathComponent("fix_\(mediaId.prefix(12))_\(ts).jpg")
                if let jpg = UIImage(cgImage: finalCG).jpegData(compressionQuality: 0.88),
                   (try? jpg.write(to: outURL, options: .atomic)) != nil {
                    extractedCropURL = outURL
                }
            }
        }

        var updatedSource: PersonCluster? = nil
        var removedSourceCrop: String? = nil
        var usedCropFile = false

        lock.withLock {
            guard let srcIdx = clusters.firstIndex(where: { $0.id == fromPersonId }) else { return }
            var src = clusters[srcIdx]
            let movedKeys = src.faceKeys.filter { String($0.split(separator: "@", maxSplits: 1).first ?? "") == mediaId }
            src.mediaIds.removeAll { $0 == mediaId }
            src.faceKeys.removeAll { String($0.split(separator: "@", maxSplits: 1).first ?? "") == mediaId }
            if !src.rejectedMediaIds.contains(mediaId) { src.rejectedMediaIds.append(mediaId) }

            if src.mediaIds.isEmpty && src.name.isEmpty {
                removedSourceCrop = src.cropPath
                clusters.remove(at: srcIdx)
            } else {
                clusters[srcIdx] = src
                updatedSource = visibleLocked(src)
            }

            if hasTarget {
                let destIdx: Int?
                if let tid = targetPersonId, !tid.isEmpty {
                    destIdx = clusters.firstIndex(where: { $0.id == tid })
                } else if !cleanNewName.isEmpty {
                    destIdx = clusters.firstIndex(where: { $0.name.caseInsensitiveCompare(cleanNewName) == .orderedSame })
                } else {
                    destIdx = nil
                }
                if let dIdx = destIdx {
                    var dest = clusters[dIdx]
                    if !dest.mediaIds.contains(mediaId) { dest.mediaIds.append(mediaId) }
                    for fk in movedKeys where !dest.faceKeys.contains(fk) { dest.faceKeys.append(fk) }
                    dest.rejectedMediaIds.removeAll { $0 == mediaId }
                    if let vec = extractedVec, dest.embeddingKind == extractedKind, dest.embedding.count == vec.count {
                        let exCur = dest.exemplars.isEmpty ? [dest.embedding] : dest.exemplars
                        dest.exemplars = combineExemplars(exCur, [vec], sameKind: true, maxCount: 16)
                        dest.embedding = averageNormalized(dest.embedding, vec)
                    }
                    clusters[dIdx] = dest
                } else if !cleanNewName.isEmpty, let cropURL = extractedCropURL {
                    usedCropFile = true
                    let vec = extractedVec ?? src.embedding
                    clusters.append(
                        PersonCluster(
                            id: "person_\(UUID().uuidString.prefix(8))",
                            name: cleanNewName,
                            cropPath: cropURL.path,
                            mediaIds: [mediaId],
                            embedding: vec,
                            embeddingKind: extractedVec != nil ? extractedKind : src.embeddingKind,
                            exemplars: [vec],
                            upperEmbedding: [],
                            customCover: false,
                            faceKeys: movedKeys,
                            coverMediaId: mediaId
                        )
                    )
                }
            }
        }

        if !usedCropFile, let url = extractedCropURL {
            try? FileManager.default.removeItem(at: url)
        }
        if let del = removedSourceCrop {
            try? FileManager.default.removeItem(atPath: del)
        }
        savePersistedStore()
        publishPeople()
        await pushToServer()
        return updatedSource
    }

    /// Zero-Knowledge E2EE People Sync (Pull): downloads the user's encrypted People blob from
    /// `/api/media/people-sync`, decrypts locally with SearchKey, restores missing cover portraits,
    /// and merges synced named people cleanly with local clusters.
    public func syncFromServer() async {
        guard var mk = vault.getMasterKeyCopy() else { return }
        defer { mk.resetBytes(in: 0..<mk.count) }
        do {
            let searchKey = PiksCryptoEngine.deriveSearchSubkey(masterKey: mk)
            let resp = try await api.getPeopleSync()
            guard resp.synced,
                  let blobB64 = resp.encryptedBlobB64, !blobB64.isEmpty,
                  let ivB64 = resp.ivB64, !ivB64.isEmpty,
                  let cipher = Data(base64Encoded: blobB64),
                  let iv = Data(base64Encoded: ivB64) else {
                let hasLocalNamed: Bool = lock.withLock { clusters.contains { !$0.name.isEmpty } }
                if hasLocalNamed { await pushToServer() }
                return
            }
            let plainData = try PiksCryptoEngine.aesGcmDecrypt(keyBytes: searchKey, nonce: iv, ciphertextAndTag: cipher)
            let payload = try JSONDecoder().decode(SyncedPeoplePayload.self, from: plainData)

            var mergedAny = false
            lock.withLock {
                for rec in payload.people where !rec.name.isEmpty {
                    // Photos deleted for good on this device stay gone even if the synced copy is older
                    let recMediaIds = ledger.withoutPurged(rec.mediaIds)
                    guard !recMediaIds.isEmpty else { continue }
                    let recFaceKeys = rec.faceKeys.filter {
                        !ledger.purged.contains(String($0.split(separator: "@", maxSplits: 1).first ?? ""))
                    }
                    let recCoverIsLive = rec.coverMediaId.map { ledger.isLive($0) } ?? true

                    func restoreCropFile() -> String? {
                        guard let b64 = rec.cropJpegB64, let bytes = Data(base64Encoded: b64) else { return nil }
                        let outURL = cropsDir.appendingPathComponent("sync_\(rec.id.prefix(12))_\(bytes.count).jpg")
                        if !FileManager.default.fileExists(atPath: outURL.path) {
                            try? bytes.write(to: outURL, options: .atomic)
                        }
                        return FileManager.default.fileExists(atPath: outURL.path) ? outURL.path : nil
                    }

                    if let existingIdx = clusters.firstIndex(where: {
                        $0.id == rec.id || (!$0.name.isEmpty && $0.name.caseInsensitiveCompare(rec.name) == .orderedSame)
                    }) {
                        var local = clusters[existingIdx]
                        var mergedRej = local.rejectedMediaIds
                        for r in rec.rejectedMediaIds where !mergedRej.contains(r) { mergedRej.append(r) }
                        let rejSet = Set(mergedRej)
                        var mergedMedia = local.mediaIds
                        for mid in recMediaIds where !mergedMedia.contains(mid) { mergedMedia.append(mid) }
                        mergedMedia.removeAll { rejSet.contains($0) }
                        var mergedKeys = local.faceKeys
                        for fk in recFaceKeys where !mergedKeys.contains(fk) { mergedKeys.append(fk) }

                        if local.embeddingKind == rec.embeddingKind && local.embedding.count == rec.embedding.count && !rec.embedding.isEmpty {
                            let exA = local.exemplars.isEmpty ? [local.embedding] : local.exemplars
                            let exB = rec.exemplars.isEmpty ? [rec.embedding] : rec.exemplars
                            local.exemplars = combineExemplars(exA, exB, sameKind: true, maxCount: 16)
                        }
                        let takesCustomCover = !local.customCover && rec.customCover && recCoverIsLive
                        if takesCustomCover || !FileManager.default.fileExists(atPath: local.cropPath) {
                            if let restored = restoreCropFile() {
                                local.cropPath = restored
                                local.coverMediaId = rec.coverMediaId
                            }
                        }
                        if local.name.isEmpty { local.name = rec.name }
                        local.customCover = local.customCover || takesCustomCover
                        local.mediaIds = mergedMedia
                        local.faceKeys = mergedKeys
                        local.rejectedMediaIds = mergedRej
                        clusters[existingIdx] = local
                        mergedAny = true
                    } else if let restored = restoreCropFile() {
                        clusters.append(
                            PersonCluster(
                                id: rec.id,
                                name: rec.name,
                                cropPath: restored,
                                mediaIds: recMediaIds,
                                embedding: rec.embedding,
                                embeddingKind: rec.embeddingKind,
                                exemplars: rec.exemplars.isEmpty ? (rec.embedding.isEmpty ? [] : [rec.embedding]) : rec.exemplars,
                                upperEmbedding: rec.upperEmbedding,
                                customCover: rec.customCover,
                                faceKeys: recFaceKeys,
                                rejectedMediaIds: rec.rejectedMediaIds,
                                coverMediaId: rec.coverMediaId
                            )
                        )
                        mergedAny = true
                    }
                }
                if mergedAny {
                    _ = enforceNamedFaceExclusivityLocked()
                }
            }
            if mergedAny {
                savePersistedStore()
                publishPeople()
            }
            await MainActor.run { self.syncedWithAccount = true }
        } catch {
            // Non-fatal; stays local if offline or server predates people-sync
        }
    }

    /// Zero-Knowledge E2EE People Sync (Push): encrypts all named people + 160px cover portraits with SearchKey.
    public func pushToServer() async {
        guard var mk = vault.getMasterKeyCopy() else { return }
        defer { mk.resetBytes(in: 0..<mk.count) }
        do {
            let namedSnapshot: [PersonCluster] = lock.withLock {
                clusters.filter { !$0.name.isEmpty && !$0.mediaIds.isEmpty }.prefix(120).map { cluster in
                    // Trashed photos stay in the synced copy, so a restore on any device keeps the name
                    var p = cluster
                    p.coverMediaId = coverOriginLocked(cluster)
                    if !canShowMainCoverLocked(cluster), hasLiveAltCoverLocked(cluster), let alt = cluster.altCropPath {
                        p.cropPath = alt
                        p.coverMediaId = cluster.altCoverMediaId
                        p.customCover = false
                    }
                    return p
                }
            }
            let records: [SyncedPersonRecord] = namedSnapshot.map { p in
                var cropB64: String? = nil
                if let data = try? Data(contentsOf: URL(fileURLWithPath: p.cropPath)),
                   data.count > 0 && data.count <= 120_000 {
                    cropB64 = data.base64EncodedString()
                }
                return SyncedPersonRecord(
                    id: p.id,
                    name: p.name,
                    mediaIds: p.mediaIds,
                    faceKeys: p.faceKeys,
                    rejectedMediaIds: p.rejectedMediaIds,
                    embedding: p.embedding,
                    embeddingKind: p.embeddingKind,
                    exemplars: Array(p.exemplars.prefix(16)),
                    upperEmbedding: p.upperEmbedding,
                    customCover: p.customCover,
                    cropJpegB64: cropB64,
                    coverMediaId: p.coverMediaId
                )
            }
            let payload = SyncedPeoplePayload(
                version: 1,
                updatedAtMs: Int64(Date().timeIntervalSince1970 * 1000),
                people: records
            )
            let plainData = try JSONEncoder().encode(payload)
            let searchKey = PiksCryptoEngine.deriveSearchSubkey(masterKey: mk)
            let iv = PiksCryptoEngine.randomBytes(12)
            let cipher = try PiksCryptoEngine.aesGcmEncrypt(keyBytes: searchKey, nonce: iv, plaintext: plainData)
            _ = try await api.putPeopleSync(
                encryptedBlobB64: cipher.base64EncodedString(),
                ivB64: iv.base64EncodedString()
            )
            await MainActor.run { self.syncedWithAccount = true }
        } catch {
            // Non-fatal; retries on next edit or scan
        }
    }

    /// Sets the user's chosen cover photo for a person from one of their photos.
    /// Automatically crops around the matching face (or center square fallback) and writes a
    /// fresh unique JPEG filename so UI previews in People and Search update immediately.
    @discardableResult
    public func setPersonCoverFromMedia(personId: String, item: MediaItem) async -> PersonCluster? {
        guard let thumb = await prefetcher.loadThumbnail(for: item, maxPixelSize: 1024),
              let cgImg = thumb.cgImage else {
            return nil
        }

        let targetSnapshot: PersonCluster? = lock.withLock {
            clusters.first(where: { $0.id == personId })
        }
        guard let target = targetSnapshot else { return nil }

        guard let finalCG = matchingFaceCrop(cgImage: cgImg, person: target) ?? cropCenterSquare(cgImage: cgImg),
              let jpg = UIImage(cgImage: finalCG).jpegData(compressionQuality: 0.88) else {
            return nil
        }

        let ts = Int64(Date().timeIntervalSince1970 * 1000)
        let newURL = cropsDir.appendingPathComponent("cover_\(personId)_\(ts).jpg")
        guard (try? jpg.write(to: newURL, options: .atomic)) != nil else { return nil }

        var oldCropsToDelete: [String] = []
        var updatedCluster: PersonCluster? = nil
        lock.withLock {
            if let idx = clusters.firstIndex(where: { $0.id == personId }) {
                oldCropsToDelete = clusters[idx].cropFiles.filter { $0 != newURL.path }
                clusters[idx].cropPath = newURL.path
                clusters[idx].coverMediaId = item.id
                clusters[idx].customCover = true
                clusters[idx].altCropPath = nil
                clusters[idx].altCoverMediaId = nil
                updatedCluster = visibleLocked(clusters[idx])
            }
        }
        for del in oldCropsToDelete {
            try? FileManager.default.removeItem(atPath: del)
        }
        savePersistedStore()
        publishPeople()
        await pushToServer()
        return updatedCluster
    }

    /// Crops the face in a photo that belongs to `person` (the closest match when there are several).
    private func matchingFaceCrop(cgImage: CGImage, person: PersonCluster) -> CGImage? {
        let boxes = detectFaceBoxes(cgImage: cgImage)
        if boxes.count == 1 { return cropFace(cgImage: cgImage, normalizedBox: boxes[0]) }

        let exList = person.exemplars.isEmpty ? [person.embedding] : person.exemplars
        var bestCrop: CGImage? = nil
        var bestScore: Float = -2
        for box in boxes.prefix(6) {
            guard let cImg = cropFace(cgImage: cgImage, normalizedBox: box) else { continue }
            let score: Float
            if person.embeddingKind == "clip", let vec = smartSearch.encodeFaceCropEmbedding(cgImage: cImg) {
                score = exList.filter { $0.count == vec.count }.map { cosine(vec, $0) }.max() ?? -1
            } else {
                let vec = computeFaceDescriptor(cgImage: cImg)
                score = exList.filter { $0.count == vec.count }.map { cosine(vec, $0) }.max() ?? -1
            }
            if score > bestScore {
                bestScore = score
                bestCrop = cImg
            }
        }
        return bestCrop
    }

    private func cropCenterSquare(cgImage: CGImage) -> CGImage? {
        let side = min(cgImage.width, cgImage.height)
        let rect = CGRect(
            x: (cgImage.width - side) / 2,
            y: (cgImage.height - side) / 2,
            width: side,
            height: side
        )
        guard let cropped = cgImage.cropping(to: rect) else { return nil }
        let target = CGSize(width: 160, height: 160)
        let renderer = UIGraphicsImageRenderer(size: target)
        return renderer.image { _ in
            UIImage(cgImage: cropped).draw(in: CGRect(origin: .zero, size: target))
        }.cgImage
    }

    private func resolveThresholds() -> GroupingThresholds {
        let strictness = settings.faceGroupingStrictness
        let matchAccessories = settings.faceMatchAccessories
        switch strictness {
        case .strict:
            return GroupingThresholds(
                clipFull: 0.84,
                descFull: 0.91,
                clipUpper: 0.87,
                descUpper: 0.93,
                clipMaskFloor: 0.75,
                descMaskFloor: 0.83,
                allowUpperMask: matchAccessories,
                allowConsolidate: false
            )
        case .balanced:
            return GroupingThresholds(
                clipFull: 0.78,
                descFull: 0.88,
                clipUpper: 0.83,
                descUpper: 0.90,
                clipMaskFloor: 0.70,
                descMaskFloor: 0.79,
                allowUpperMask: matchAccessories,
                allowConsolidate: false
            )
        case .relaxed:
            return GroupingThresholds(
                clipFull: 0.72,
                descFull: 0.83,
                clipUpper: 0.77,
                descUpper: 0.86,
                clipMaskFloor: 0.62,
                descMaskFloor: 0.72,
                allowUpperMask: true,
                allowConsolidate: true
            )
        }
    }

    public func clearAll(alsoClearServer: Bool = false) {
        scanTask?.cancel()
        let seq: Int = lock.withLock {
            scannedIds.removeAll()
            clusters.removeAll()
            ledger = MediaAvailabilityLedger()
            availabilityRevision += 1
            unreadableIds.removeAll()
            coverMissingIds.removeAll()
            coverAttemptedIds.removeAll()
            regroupUnnamedRequested = false
            publishSeq += 1
            return publishSeq
        }
        storeQueue.sync { try? FileManager.default.removeItem(at: storeURL) }
        if let files = try? FileManager.default.contentsOfDirectory(at: cropsDir, includingPropertiesForKeys: nil) {
            for f in files { try? FileManager.default.removeItem(at: f) }
        }
        if alsoClearServer {
            Task.detached(priority: .utility) { [api] in
                try? await api.deletePeopleSync()
            }
        }
        Task { @MainActor in
            self.publishedSeq = max(self.publishedSeq, seq)
            self.people = []
            self.scanning = false
            self.scannedCount = 0
            self.totalToScan = 0
            self.syncedWithAccount = false
        }
    }

    /// Items no scan has looked at yet, leaving out anything in Trash.
    public func unscannedItems(from items: [MediaItem]) -> [MediaItem] {
        lock.withLock {
            items.filter {
                ($0.deletedAt ?? "").isEmpty && ledger.isLive($0.id)
                    && !scannedIds.contains($0.id) && !unreadableIds.contains($0.id)
            }
        }
    }

    /// Call before a pull-to-refresh scan. The scan then also joins unnamed groups that turn out to be
    /// the same person, and tries photos and covers that could not be loaded earlier. Named people keep
    /// their name and every photo they already have; new photos of them can still be added.
    public func prepareForRefresh() {
        lock.withLock { regroupUnnamedRequested = true }
        retryUnreadable()
    }

    public func scanLibrary(items: [MediaItem], forceRescan: Bool = false, preserveNamed: Bool = true) {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-PIKS_SCREENSHOT_DEMO") { return }
        #endif
        guard !items.isEmpty else { return }
        if !forceRescan && scanTask != nil { return }
        scanTask?.cancel()
        scanTask = Task.detached(priority: .utility) { [weak self] in
            guard let self else { return }
            defer { self.scanTask = nil }
            // Pull any encrypted named people synced from the user's other devices before scanning
            if !forceRescan || preserveNamed {
                await self.syncFromServer()
            }
            if forceRescan {
                if preserveNamed {
                    // Keep user-named people (names, custom covers, verified photos/faces, and learned exemplars)
                    // Compare strictly by FILENAME (lastPathComponent) so `/private/var` vs `/var` symlinks
                    // NEVER delete a named person's cover photo, and NEVER delete any `cover_*` file!
                    var keptCropNames = Set<String>()
                    self.lock.withLock {
                        let namedAnchors = self.clusters.filter { !$0.name.isEmpty }
                        self.clusters = namedAnchors
                        for anchor in namedAnchors {
                            for file in anchor.cropFiles {
                                keptCropNames.insert(URL(fileURLWithPath: file).lastPathComponent)
                            }
                        }
                        self.scannedIds.removeAll()
                        self.unreadableIds.removeAll()
                    }
                    if let files = try? FileManager.default.contentsOfDirectory(at: self.cropsDir, includingPropertiesForKeys: nil) {
                        for f in files {
                            let fname = f.lastPathComponent
                            if !keptCropNames.contains(fname) && !fname.hasPrefix("cover_") {
                                try? FileManager.default.removeItem(at: f)
                            }
                        }
                    }
                } else {
                    // Start Fresh: clear all names, groups, and server sync blob, then re-detect from scratch
                    self.lock.withLock {
                        self.clusters.removeAll()
                        self.scannedIds.removeAll()
                        self.unreadableIds.removeAll()
                    }
                    if let files = try? FileManager.default.contentsOfDirectory(at: self.cropsDir, includingPropertiesForKeys: nil) {
                        for f in files { try? FileManager.default.removeItem(at: f) }
                    }
                    try? await self.api.deletePeopleSync()
                }
            }
            // Include BOTH photos AND videos (excluding anything currently in Trash)
            let pending = Array(self.unscannedItems(from: items).prefix(Self.maxItemsPerScan))
            if pending.isEmpty {
                let removed = self.lock.withLock { self.enforceNamedFaceExclusivityLocked() }
                for p in removed { try? FileManager.default.removeItem(atPath: p) }
                if self.regroupUnnamedIfRequested(thresholds: self.resolveThresholds()) {
                    self.savePersistedStore()
                }
                self.publishPeople()
                return
            }
            await MainActor.run {
                self.scanning = true
                self.scannedCount = 0
                self.totalToScan = pending.count
            }
            let thresholds = self.resolveThresholds()
            var done = 0
            for item in pending {
                if Task.isCancelled { break }
                // May have been deleted since the scan started
                let stillInLibrary = self.lock.withLock { self.ledger.isLive(item.id) }
                if stillInLibrary,
                   let thumb = await self.prefetcher.loadThumbnail(for: item, maxPixelSize: 1024),
                   let cgImg = thumb.cgImage {
                    let boxes = self.detectFaceBoxes(cgImage: cgImg)
                    for (fIdx, box) in boxes.prefix(6).enumerated() {
                        // Vision box uses bottom-left origin; convert Y to top-left for consistent spatial key
                        let cx = max(0, min(20, Int((box.midX * 20.0).rounded(.down))))
                        let cy = max(0, min(20, Int(((1.0 - box.midY) * 20.0).rounded(.down))))
                        let faceKey = "\(item.id)@\(cx)_\(cy)"

                        guard let cropCG = self.cropFace(cgImage: cgImg, normalizedBox: box, padRatio: 0.28) else { continue }
                        // Stage 1b: reject clearly unnatural bright neon plastic/toy faces even without CLIP
                        if self.hasUnnaturalNeonPlasticColors(cgImage: cropCG) { continue }

                        let clipVec = self.smartSearch.encodeFaceCropEmbedding(cgImage: cropCG)
                        // Stage 2: zero-shot MobileCLIP Real-Human vs Action Figure/Toy/Statue/Cartoon verifier
                        if let clipVec {
                            let ctxCG = self.cropFace(cgImage: cgImg, normalizedBox: box, padRatio: 0.72) ?? cropCG
                            if !self.smartSearch.isRealHumanFace(faceVec: clipVec, contextCGImage: ctxCG) {
                                continue
                            }
                        }

                        let kind = clipVec != nil ? "clip" : "desc"
                        let vec = clipVec ?? self.computeFaceDescriptor(cgImage: cropCG)
                        // Upper-face crop (top 58%: eyes, brows, forehead, hair) stays consistent under face masks
                        let upperRect = CGRect(
                            x: 0,
                            y: 0,
                            width: cropCG.width,
                            height: max(16, Int(Double(cropCG.height) * 0.58))
                        )
                        let upperVec: [Float]
                        if thresholds.allowUpperMask, let upperCG = cropCG.cropping(to: upperRect) {
                            upperVec = (kind == "clip" ? self.smartSearch.encodeFaceCropEmbedding(cgImage: upperCG) : nil)
                                ?? self.computeFaceDescriptor(cgImage: upperCG)
                        } else {
                            upperVec = []
                        }
                        self.assignFace(
                            mediaId: item.id,
                            faceKey: faceKey,
                            faceIdx: fIdx,
                            cropCG: cropCG,
                            vec: vec,
                            upperVec: upperVec,
                            kind: kind,
                            thresholds: thresholds
                        )
                    }
                    self.lock.withLock { _ = self.scannedIds.insert(item.id) }
                } else if stillInLibrary {
                    // Not scanned (e.g. the vault is locked), so a later refresh must try it again
                    self.lock.withLock { _ = self.unreadableIds.insert(item.id) }
                }
                done += 1
                if done % 4 == 0 || done == pending.count {
                    self.publishPeople()
                    let doneNow = done
                    await MainActor.run { self.scannedCount = doneNow }
                }
                if done % 12 == 0 {
                    self.savePersistedStore()
                }
            }
            if thresholds.allowConsolidate {
                self.consolidateSimilarClusters(thresholds: thresholds)
            }
            self.regroupUnnamedIfRequested(thresholds: thresholds)
            let cleanupCrops = self.lock.withLock { self.enforceNamedFaceExclusivityLocked() }
            for p in cleanupCrops { try? FileManager.default.removeItem(atPath: p) }
            self.savePersistedStore()
            self.publishPeople()
            await self.pushToServer()
            await MainActor.run { self.scanning = false }
        }
    }

    /// Joins unnamed groups that clearly show the same person, using the faces already on record.
    /// Never touches named people, and never joins two groups that appear in the same photo.
    /// Returns true when any groups were joined.
    @discardableResult
    private func regroupUnnamedIfRequested(thresholds: GroupingThresholds) -> Bool {
        let unnamed: [PersonCluster] = lock.withLock {
            guard regroupUnnamedRequested else { return [] }
            regroupUnnamedRequested = false
            return clusters.filter { $0.name.isEmpty }.sorted { $0.mediaIds.count > $1.mediaIds.count }
        }
        guard unnamed.count > 1 else { return false }

        // Compare outside the lock; it can take a moment with many groups
        var groups = unnamed
        var absorbed = Set<Int>()
        var plan: [(keep: String, join: String)] = []
        for i in groups.indices where !absorbed.contains(i) {
            for j in groups.indices where j > i && !absorbed.contains(j) {
                guard shouldJoinUnnamed(groups[i], groups[j], thresholds: thresholds) else { continue }
                groups[i] = joined(groups[i], groups[j])
                absorbed.insert(j)
                plan.append((keep: groups[i].id, join: groups[j].id))
            }
        }
        guard !plan.isEmpty else { return false }

        var cropsToDelete: [String] = []
        let changed: Bool = lock.withLock {
            var any = false
            for step in plan {
                // Skip anything the user named or changed in the meantime
                guard let keepIdx = clusters.firstIndex(where: { $0.id == step.keep && $0.name.isEmpty }),
                      let joinIdx = clusters.firstIndex(where: { $0.id == step.join && $0.name.isEmpty }),
                      Set(clusters[keepIdx].mediaIds).isDisjoint(with: clusters[joinIdx].mediaIds) else { continue }
                cropsToDelete.append(contentsOf: clusters[joinIdx].cropFiles)
                clusters[keepIdx] = joined(clusters[keepIdx], clusters[joinIdx])
                clusters.remove(at: joinIdx)
                any = true
            }
            return any
        }
        for path in cropsToDelete { safeDeleteUnusedCrop(path) }
        return changed
    }

    private func shouldJoinUnnamed(_ a: PersonCluster, _ b: PersonCluster, thresholds: GroupingThresholds) -> Bool {
        guard a.embeddingKind == b.embeddingKind, a.embedding.count == b.embedding.count else { return false }
        let needed: Float = (a.embeddingKind == "clip" ? thresholds.clipFull : thresholds.descFull) + 0.02
        // Cheap check first: groups that are far apart on average are not worth comparing face by face
        guard cosine(a.embedding, b.embedding) >= needed - 0.15,
              Set(a.mediaIds).isDisjoint(with: b.mediaIds),
              Set(a.rejectedMediaIds).isDisjoint(with: b.mediaIds),
              Set(b.rejectedMediaIds).isDisjoint(with: a.mediaIds) else { return false }
        let exA = a.exemplars.isEmpty ? [a.embedding] : a.exemplars
        let exB = b.exemplars.isEmpty ? [b.embedding] : b.exemplars
        return exA.contains { va in
            exB.contains { vb in va.count == vb.count && cosine(va, vb) >= needed }
        }
    }

    private func joined(_ a: PersonCluster, _ b: PersonCluster) -> PersonCluster {
        var out = a
        out.mediaIds.append(contentsOf: b.mediaIds.filter { !a.mediaIds.contains($0) })
        out.faceKeys.append(contentsOf: b.faceKeys.filter { !a.faceKeys.contains($0) })
        out.rejectedMediaIds.append(contentsOf: b.rejectedMediaIds.filter { !a.rejectedMediaIds.contains($0) })
        out.embedding = averageNormalized(a.embedding, b.embedding)
        out.exemplars = combineExemplars(
            a.exemplars.isEmpty ? [a.embedding] : a.exemplars,
            b.exemplars.isEmpty ? [b.embedding] : b.exemplars,
            sameKind: true
        )
        if a.upperEmbedding.isEmpty {
            out.upperEmbedding = b.upperEmbedding
        } else if a.upperEmbedding.count == b.upperEmbedding.count {
            out.upperEmbedding = averageNormalized(a.upperEmbedding, b.upperEmbedding)
        }
        return out
    }

    /// Stage 1 real-human geometry + Apple Vision face capture quality + landmark verification.
    /// Rejects low-quality non-human false positives (action figures, figurines, statues, posters).
    private func detectFaceBoxes(cgImage: CGImage) -> [CGRect] {
        let qualityReq = VNDetectFaceCaptureQualityRequest()
        let landmarksReq = VNDetectFaceLandmarksRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        try? handler.perform([qualityReq, landmarksReq])

        let qualityObs = qualityReq.results ?? []
        let landmarkObs = landmarksReq.results ?? []
        let w = CGFloat(cgImage.width)
        let h = CGFloat(cgImage.height)

        var validBoxes: [CGRect] = []
        let source = landmarkObs.isEmpty ? qualityObs : landmarkObs
        for obs in source {
            let box = obs.boundingBox
            let pxW = box.width * w
            let pxH = box.height * h
            guard box.width >= 0.055, box.height >= 0.055, pxW >= 36, pxH >= 36 else { continue }
            let aspect = pxW / max(1, pxH)
            guard aspect >= 0.55 && aspect <= 1.65 else { continue }
            guard obs.confidence >= 0.72 else { continue }
            if let yaw = obs.yaw?.doubleValue, abs(yaw) > 0.95 { continue }

            // Require real human facial landmarks when landmark detection succeeded
            if let lm = obs.landmarks {
                let hasEye = lm.leftEye != nil || lm.rightEye != nil
                let hasLower = lm.nose != nil || lm.outerLips != nil
                guard hasEye && hasLower else { continue }
            }

            // Match against VNDetectFaceCaptureQualityRequest score (trained on real human portraits)
            if let matchedQuality = qualityObs.first(where: { q in
                let inter = q.boundingBox.intersection(box)
                guard !inter.isNull else { return false }
                let area = max(1e-6, box.width * box.height)
                return (inter.width * inter.height) / area >= 0.5
            })?.faceCaptureQuality {
                guard matchedQuality >= 0.18 else { continue }
            }

            validBoxes.append(box)
        }
        return validBoxes
    }

    /// Rejects brightly painted non-skin synthetic plastic faces (e.g., green/blue/purple action figures).
    private func hasUnnaturalNeonPlasticColors(cgImage: CGImage) -> Bool {
        let size = 32
        var bytes = [UInt8](repeating: 0, count: size * size * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: &bytes,
            width: size,
            height: size,
            bitsPerComponent: 8,
            bytesPerRow: size * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return false }
        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: size, height: size))

        var total = 0
        var neonNonSkin = 0
        for y in 8..<24 {
            for x in 8..<24 {
                let off = (y * size + x) * 4
                let r = Float(bytes[off]) / 255.0
                let g = Float(bytes[off + 1]) / 255.0
                let b = Float(bytes[off + 2]) / 255.0
                let maxC = max(r, max(g, b))
                let minC = min(r, min(g, b))
                let delta = maxC - minC
                let sat = maxC > 1e-5 ? delta / maxC : 0
                var hue: Float = 0
                if delta > 1e-5 {
                    if maxC == r { hue = 60.0 * (((g - b) / delta).truncatingRemainder(dividingBy: 6.0)) }
                    else if maxC == g { hue = 60.0 * (((b - r) / delta) + 2.0) }
                    else { hue = 60.0 * (((r - g) / delta) + 4.0) }
                    if hue < 0 { hue += 360.0 }
                }
                total += 1
                let isHumanSkinHue = hue <= 55.0 || hue >= 330.0
                if sat >= 0.55 && maxC >= 0.22 && !isHumanSkinHue {
                    neonNonSkin += 1
                }
            }
        }
        return total > 0 && (Float(neonNonSkin) / Float(total)) > 0.52
    }

    private func cropFace(cgImage: CGImage, normalizedBox: CGRect, padRatio: CGFloat = 0.28) -> CGImage? {
        let w = CGFloat(cgImage.width)
        let h = CGFloat(cgImage.height)
        // Vision boundingBox uses bottom-left origin; CGImage cropping uses top-left origin
        let bx = normalizedBox.origin.x * w
        let bw = normalizedBox.size.width * w
        let bh = normalizedBox.size.height * h
        let by = (1.0 - normalizedBox.origin.y - normalizedBox.size.height) * h
        let padW = bw * padRatio
        let padH = bh * padRatio
        let rect = CGRect(
            x: max(0, bx - padW),
            y: max(0, by - padH),
            width: min(w - max(0, bx - padW), bw + padW * 2),
            height: min(h - max(0, by - padH), bh + padH * 2)
        ).integral
        guard rect.width >= 16, rect.height >= 16, let cropped = cgImage.cropping(to: rect) else { return nil }
        let target = CGSize(width: 160, height: 160)
        let renderer = UIGraphicsImageRenderer(size: target)
        let resized = renderer.image { _ in
            UIImage(cgImage: cropped).draw(in: CGRect(origin: .zero, size: target))
        }
        return resized.cgImage
    }

    private func assignFace(
        mediaId: String,
        faceKey: String,
        faceIdx: Int,
        cropCG: CGImage,
        vec: [Float],
        upperVec: [Float],
        kind: String,
        thresholds: GroupingThresholds
    ) {
        let fullThresh: Float = (kind == "clip") ? thresholds.clipFull : thresholds.descFull
        let namedFullThresh: Float = fullThresh - 0.02
        let upperThresh: Float = (kind == "clip") ? thresholds.clipUpper : thresholds.descUpper
        let maskFloor: Float = (kind == "clip") ? thresholds.clipMaskFloor : thresholds.descMaskFloor

        func findBestMatchLocked(namedOnly: Bool) -> Int {
            var bestIdx = -1
            var bestScore: Float = -1
            let activeFull = namedOnly ? namedFullThresh : fullThresh
            for i in clusters.indices {
                let c = clusters[i]
                if namedOnly && c.name.isEmpty { continue }
                if !namedOnly && !c.name.isEmpty { continue }
                if c.rejectedMediaIds.contains(mediaId) { continue }
                guard c.embeddingKind == kind, c.embedding.count == vec.count else { continue }
                let exList = c.exemplars.isEmpty ? [c.embedding] : c.exemplars
                var maxFull = cosine(vec, c.embedding)
                for ex in exList where ex.count == vec.count {
                    maxFull = max(maxFull, cosine(vec, ex))
                }
                let upperSim: Float = (thresholds.allowUpperMask && !upperVec.isEmpty && c.upperEmbedding.count == upperVec.count)
                    ? cosine(upperVec, c.upperEmbedding)
                    : 0
                let isMatch = maxFull >= activeFull || (thresholds.allowUpperMask && upperSim >= upperThresh && maxFull >= maskFloor)
                let combined = max(maxFull, upperSim * 0.96)
                if isMatch && combined > bestScore {
                    bestScore = combined
                    bestIdx = i
                }
            }
            return bestIdx
        }

        var handled = false
        lock.withLock {
            // Deleted for good while it was being scanned
            if ledger.purged.contains(mediaId) {
                handled = true
                return
            }
            // If this exact face in this photo/video is already claimed by a named person, do not duplicate it
            if clusters.contains(where: { !$0.name.isEmpty && $0.faceKeys.contains(faceKey) }) {
                handled = true
                return
            }

            // Pass 1: Match user-named people first so naming actively guides future grouping
            let namedIdx = findBestMatchLocked(namedOnly: true)
            let chosenIdx: Int
            if namedIdx >= 0 {
                chosenIdx = namedIdx
            } else {
                // Pass 2: Distinct other people in the same photo/video are still recognized as unnamed!
                chosenIdx = findBestMatchLocked(namedOnly: false)
            }

            if chosenIdx >= 0 {
                var ex = clusters[chosenIdx]
                if !ex.mediaIds.contains(mediaId) { ex.mediaIds.append(mediaId) }
                if !ex.faceKeys.contains(faceKey) { ex.faceKeys.append(faceKey) }
                let n = Float(max(1, ex.mediaIds.count))
                var avg = [Float](repeating: 0, count: vec.count)
                var sumSq: Float = 0
                for k in 0..<vec.count {
                    let v = (ex.embedding[k] * n + vec[k]) / (n + 1)
                    avg[k] = v
                    sumSq += v * v
                }
                let inv = sumSq > 1e-6 ? 1.0 / sqrt(sumSq) : 0
                for k in 0..<vec.count { avg[k] *= inv }
                ex.embedding = avg
                let maxEx = ex.name.isEmpty ? 6 : 16
                var nextEx = ex.exemplars.isEmpty ? [ex.embedding] : ex.exemplars
                if nextEx.count < maxEx && nextEx.allSatisfy({ $0.count == vec.count && cosine(vec, $0) < 0.90 }) {
                    nextEx.append(vec)
                }
                ex.exemplars = nextEx
                if !upperVec.isEmpty && ex.upperEmbedding.count == upperVec.count {
                    ex.upperEmbedding = averageNormalized(ex.upperEmbedding, upperVec)
                } else if ex.upperEmbedding.isEmpty {
                    ex.upperEmbedding = upperVec
                }
                clusters[chosenIdx] = ex
                handled = true
            }
        }
        if handled { return }
        let fname = "face_\(mediaId.prefix(12))_\(faceIdx)_\(UUID().uuidString.prefix(6)).jpg"
        let outURL = cropsDir.appendingPathComponent(fname)
        if let jpg = UIImage(cgImage: cropCG).jpegData(compressionQuality: 0.86),
           (try? jpg.write(to: outURL, options: .atomic)) != nil {
            lock.withLock {
                if ledger.purged.contains(mediaId)
                    || clusters.contains(where: { !$0.name.isEmpty && $0.faceKeys.contains(faceKey) }) {
                    try? FileManager.default.removeItem(at: outURL)
                    return
                }
                clusters.append(
                    PersonCluster(
                        id: "person_\(UUID().uuidString.prefix(8))",
                        name: "",
                        cropPath: outURL.path,
                        mediaIds: [mediaId],
                        embedding: vec,
                        embeddingKind: kind,
                        exemplars: [vec],
                        upperEmbedding: upperVec,
                        faceKeys: [faceKey],
                        coverMediaId: mediaId
                    )
                )
            }
        }
    }

    private func consolidateSimilarClusters(thresholds: GroupingThresholds) {
        lock.withLock {
            var changed = true
            var passes = 0
            while changed && passes < 4 {
                changed = false
                passes += 1
                outer: for i in clusters.indices {
                    for j in (i + 1)..<clusters.count {
                        let a = clusters[i]
                        let b = clusters[j]
                        guard a.embeddingKind == b.embeddingKind, a.embedding.count == b.embedding.count else { continue }
                        if !a.name.isEmpty && !b.name.isEmpty && a.name.caseInsensitiveCompare(b.name) != .orderedSame {
                            continue
                        }
                        let thresh: Float = (a.embeddingKind == "clip") ? (thresholds.clipFull + 0.02) : (thresholds.descFull + 0.02)
                        let exA = a.exemplars.isEmpty ? [a.embedding] : a.exemplars
                        let exB = b.exemplars.isEmpty ? [b.embedding] : b.exemplars
                        var maxSim: Float = 0
                        for va in exA {
                            for vb in exB where va.count == vb.count {
                                maxSim = max(maxSim, cosine(va, vb))
                            }
                        }
                        let upperSim: Float = (thresholds.allowUpperMask && !a.upperEmbedding.isEmpty && a.upperEmbedding.count == b.upperEmbedding.count)
                            ? cosine(a.upperEmbedding, b.upperEmbedding)
                            : 0
                        let upperThresh: Float = (a.embeddingKind == "clip") ? (thresholds.clipUpper + 0.03) : (thresholds.descUpper + 0.03)
                        let maskFloor: Float = (a.embeddingKind == "clip") ? (thresholds.clipMaskFloor + 0.03) : (thresholds.descMaskFloor + 0.03)
                        if maxSim >= thresh || (thresholds.allowUpperMask && upperSim >= upperThresh && maxSim >= maskFloor) {
                            let keepA = a.mediaIds.count >= b.mediaIds.count || (!a.name.isEmpty && b.name.isEmpty)
                            var primary = keepA ? a : b
                            let secondary = keepA ? b : a
                            if primary.name.isEmpty { primary.name = secondary.name }
                            for mid in secondary.mediaIds where !primary.mediaIds.contains(mid) {
                                primary.mediaIds.append(mid)
                            }
                            for fk in secondary.faceKeys where !primary.faceKeys.contains(fk) {
                                primary.faceKeys.append(fk)
                            }
                            primary.embedding = averageNormalized(primary.embedding, secondary.embedding)
                            primary.exemplars = combineExemplars(exA, exB, sameKind: true)
                            if !primary.upperEmbedding.isEmpty && primary.upperEmbedding.count == secondary.upperEmbedding.count {
                                primary.upperEmbedding = averageNormalized(primary.upperEmbedding, secondary.upperEmbedding)
                            } else if primary.upperEmbedding.isEmpty {
                                primary.upperEmbedding = secondary.upperEmbedding
                            }
                            clusters[i] = primary
                            clusters.remove(at: j)
                            changed = true
                            break outer
                        }
                    }
                }
            }
        }
    }

    private func cosine(_ a: [Float], _ b: [Float]) -> Float {
        var dot: Float = 0
        for i in 0..<min(a.count, b.count) { dot += a[i] * b[i] }
        return dot
    }

    private func averageNormalized(_ a: [Float], _ b: [Float]) -> [Float] {
        let count = min(a.count, b.count)
        var out = [Float](repeating: 0, count: count)
        var sumSq: Float = 0
        for i in 0..<count {
            let v = (a[i] + b[i]) * 0.5
            out[i] = v
            sumSq += v * v
        }
        let inv = sumSq > 1e-6 ? 1.0 / sqrt(sumSq) : 0
        for i in 0..<count { out[i] *= inv }
        return out
    }

    private func combineExemplars(_ a: [[Float]], _ b: [[Float]], sameKind: Bool, maxCount: Int = 6) -> [[Float]] {
        if !sameKind { return Array(a.prefix(maxCount)) }
        var out = Array(a.prefix(maxCount))
        for v in b {
            if out.count >= maxCount { break }
            if out.allSatisfy({ $0.count == v.count && cosine($0, v) < 0.90 }) {
                out.append(v)
            }
        }
        return out
    }

    private func computeFaceDescriptor(cgImage: CGImage) -> [Float] {
        var bytes = [UInt8](repeating: 0, count: 8 * 8 * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: &bytes,
            width: 8,
            height: 8,
            bitsPerComponent: 8,
            bytesPerRow: 8 * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return [Float](repeating: 0, count: 64)
        }
        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: 8, height: 8))
        var vec = [Float](repeating: 0, count: 64)
        var mean: Float = 0
        for i in 0..<64 {
            let r = Float(bytes[i * 4])
            let g = Float(bytes[i * 4 + 1])
            let b = Float(bytes[i * 4 + 2])
            let luma = r * 0.299 + g * 0.587 + b * 0.114
            vec[i] = luma
            mean += luma
        }
        mean /= 64.0
        var sumSq: Float = 0
        for i in 0..<64 {
            vec[i] -= mean
            sumSq += vec[i] * vec[i]
        }
        let inv = sumSq > 1e-6 ? 1.0 / sqrt(sumSq) : 0
        for i in 0..<64 { vec[i] *= inv }
        return vec
    }

    // MARK: - ML Duplicate Photo Detection (excludes all items currently in Trash)

    public func scanDuplicates(knownItems: [MediaItem]) async -> [DuplicateGroupUI] {
        var trashedIds = Set<String>()
        var activeKnown: [MediaItem] = []
        var itemMap: [String: MediaItem] = [:]
        for m in knownItems {
            if let del = m.deletedAt, !del.isEmpty {
                trashedIds.insert(m.id)
            } else {
                activeKnown.append(m)
                itemMap[m.id] = m
            }
        }

        var groups: [DuplicateGroupUI] = []
        var usedIds = Set<String>()

        // 1. Server exact hash duplicates (server already filters deleted_at IS NULL; double-guard here)
        if let resp = try? await api.getDuplicates() {
            for dto in resp.groups {
                let liveItems = dto.items.filter { ($0.deletedAt ?? "").isEmpty }
                guard liveItems.count > 1 else { continue }
                let sorted = liveItems.sorted { $0.effectiveSizeBytes > $1.effectiveSizeBytes }
                for m in sorted {
                    itemMap[m.id] = m
                    usedIds.insert(m.id)
                }
                groups.append(DuplicateGroupUI(id: dto.id, reason: "exact", similarity: 1.0, items: sorted))
            }
        }

        // 2. MobileCLIP-S0 ML cosine-similarity near-duplicates (>= 0.945), strictly excluding Trash
        let mlPairs = smartSearch.findMlDuplicatePairs(minCosine: 0.945)
            .filter { !trashedIds.contains($0.0) && !trashedIds.contains($0.1) }
        if !mlPairs.isEmpty {
            var parent: [String: String] = [:]
            var simMap: [String: Float] = [:]
            func find(_ x: String) -> String {
                var cur = x
                while let p = parent[cur], p != cur { cur = p }
                return cur
            }
            for (a, b, sim) in mlPairs where !usedIds.contains(a) && !usedIds.contains(b) {
                let ra = find(a)
                let rb = find(b)
                if ra != rb { parent[rb] = ra }
                simMap[ra] = max(simMap[ra] ?? sim, sim)
            }
            var buckets: [String: [String]] = [:]
            for (a, b, _) in mlPairs where !usedIds.contains(a) && !usedIds.contains(b) {
                let r = find(a)
                var list = buckets[r] ?? []
                if !list.contains(a) { list.append(a) }
                if !list.contains(b) { list.append(b) }
                buckets[r] = list
            }
            for (root, ids) in buckets where ids.count > 1 {
                var resolved: [MediaItem] = []
                for id in ids {
                    if trashedIds.contains(id) { continue }
                    if let cached = itemMap[id] {
                        resolved.append(cached)
                    } else if let fetched = try? await api.getMedia(id: id) {
                        if let del = fetched.deletedAt, !del.isEmpty {
                            trashedIds.insert(id)
                        } else {
                            itemMap[id] = fetched
                            resolved.append(fetched)
                        }
                    }
                }
                resolved.sort { $0.effectiveSizeBytes > $1.effectiveSizeBytes }
                if resolved.count > 1 {
                    for m in resolved { usedIds.insert(m.id) }
                    groups.append(
                        DuplicateGroupUI(
                            id: "ml_\(resolved[0].id)",
                            reason: "ml",
                            similarity: simMap[root] ?? 0.95,
                            items: resolved
                        )
                    )
                }
            }
        }

        // 3. Apple Vision neural FeaturePrint fallback across active non-trashed photos
        let remaining = Array(activeKnown.filter { !$0.isVideo && !usedIds.contains($0.id) }.prefix(80))
        if remaining.count >= 2 {
            var prints: [(MediaItem, VNFeaturePrintObservation)] = []
            for item in remaining {
                if let img = await prefetcher.loadThumbnail(for: item, maxPixelSize: 512),
                   let cg = img.cgImage {
                    let req = VNGenerateImageFeaturePrintRequest()
                    let handler = VNImageRequestHandler(cgImage: cg, options: [:])
                    if (try? handler.perform([req])) != nil, let obs = req.results?.first {
                        prints.append((item, obs))
                    }
                }
            }
            var localUsed = Set<String>()
            for i in 0..<prints.count {
                let (a, fpA) = prints[i]
                if localUsed.contains(a.id) { continue }
                var cluster = [a]
                var minDist: Float = 1.0
                for j in (i + 1)..<prints.count {
                    let (b, fpB) = prints[j]
                    if localUsed.contains(b.id) { continue }
                    var dist: Float = 1.0
                    if (try? fpA.computeDistance(&dist, to: fpB)) != nil, dist <= 0.34 {
                        cluster.append(b)
                        minDist = min(minDist, dist)
                    }
                }
                if cluster.count > 1 {
                    cluster.sort { $0.effectiveSizeBytes > $1.effectiveSizeBytes }
                    for m in cluster { localUsed.insert(m.id) }
                    groups.append(
                        DuplicateGroupUI(
                            id: "vis_\(cluster[0].id)",
                            reason: "ml",
                            similarity: max(0.90, min(0.99, 1.0 - minDist * 0.25)),
                            items: cluster
                        )
                    )
                }
            }
        }

        return groups.sorted { g1, g2 in
            let s1 = g1.items.dropFirst().reduce(Int64(0)) { $0 + $1.effectiveSizeBytes }
            let s2 = g2.items.dropFirst().reduce(Int64(0)) { $0 + $1.effectiveSizeBytes }
            return s1 > s2
        }
    }
}
