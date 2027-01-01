import Foundation
import BackgroundTasks
import Network
import Photos
import UIKit
import PiksCore

public struct BackupDiagnosticBanner: Equatable, Sendable {
    public enum Severity: Equatable, Sendable { case info, warning, error }
    public let title: String
    public let detail: String
    public let severity: Severity
}

/// What one run of the queue did so far.
private final class UploadCounts: @unchecked Sendable {
    private let lock = NSLock()
    private var started = 0
    private var uploaded = 0
    private var duplicates = 0
    private var failed = 0
    private var lastUploadedName: String?

    func startNext(limit: Int?) -> Bool {
        lock.withLock {
            if let limit, started >= limit { return false }
            started += 1
            return true
        }
    }

    /// True after every `batch` uploads, when the library should show them.
    func record(_ outcome: UploadOutcome, name: String, batch: Int) -> Bool {
        lock.withLock {
            switch outcome {
            case .uploaded:
                uploaded += 1
                lastUploadedName = name
                return uploaded % batch == 0
            case .duplicate:
                duplicates += 1
            case .vaultLocked:
                break
            case .retryableError, .permanentError:
                failed += 1
            }
            return false
        }
    }

    var result: (uploaded: Int, duplicates: Int, failed: Int, lastUploadedName: String?) {
        lock.withLock { (uploaded, duplicates, failed, lastUploadedName) }
    }
}

/// Coordinates foreground queue execution, PhotoKit auto-backup scans,
/// and iOS BGProcessingTask / BGAppRefreshTask background scheduling.
public final class BackgroundBackupCoordinator: @unchecked Sendable {
    public static let uploadTaskIdentifier = "com.piks.ios.backup.upload"
    public static let scanTaskIdentifier = "com.piks.ios.backup.scan"

    private let db: PiksDatabase
    private let settings: SettingsStore
    private let pipeline: UploadPipeline
    private let drain: UploadQueueDrain
    private let onUploadedMedia: @Sendable () -> Void
    private let onCheckNotifications: (@Sendable () async -> Void)?

    private let lock = NSLock()
    private var graceBackgroundTaskId: UIBackgroundTaskIdentifier = .invalid
    private var isWifi: Bool = true
    private var isOnline: Bool = true
    private let pathMonitor = NWPathMonitor()
    private let monitorQueue = DispatchQueue(label: "com.piks.ios.backup.net")

    public init(
        db: PiksDatabase,
        settings: SettingsStore,
        pipeline: UploadPipeline,
        onUploadedMedia: @escaping @Sendable () -> Void,
        onCheckNotifications: (@Sendable () async -> Void)? = nil
    ) {
        self.db = db
        self.settings = settings
        self.pipeline = pipeline
        self.drain = UploadQueueDrain(db: db)
        self.onUploadedMedia = onUploadedMedia
        self.onCheckNotifications = onCheckNotifications

        pathMonitor.pathUpdateHandler = { [weak self] path in
            guard let self else { return }
            let nextOnline = (path.status == .satisfied)
            let nextWifi = path.usesInterfaceType(.wifi) || path.usesInterfaceType(.wiredEthernet)
            let shouldResume: Bool = self.lock.withLock {
                let wasOnline = self.isOnline
                let wasWifi = self.isWifi
                self.isOnline = nextOnline
                self.isWifi = nextWifi
                return nextOnline && ((!wasOnline) || (!wasWifi && nextWifi))
            }
            if shouldResume && self.db.getPendingCount() > 0 {
                self.triggerQueueProcessing(force: false)
            }
        }
        pathMonitor.start(queue: monitorQueue)
    }

    deinit {
        pathMonitor.cancel()
    }

    public func cancelActiveUploads() {
        drain.stop()
    }

    /// Stops uploads and background backup for good.
    public func cancelEverything() {
        cancelActiveUploads()
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.uploadTaskIdentifier)
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.scanTaskIdentifier)
        BackgroundURLSessionUploader.shared.cancelEverything()
    }

    public func registerBackgroundTasks() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: Self.uploadTaskIdentifier, using: nil) { [weak self] task in
            guard let processing = task as? BGProcessingTask else {
                task.setTaskCompleted(success: false)
                return
            }
            self?.handleUploadProcessingTask(processing)
        }
        BGTaskScheduler.shared.register(forTaskWithIdentifier: Self.scanTaskIdentifier, using: nil) { [weak self] task in
            guard let refresh = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            self?.handleScanRefreshTask(refresh)
        }
    }

    public func scheduleBackgroundTasks() {
        let cfg = settings.backupSettings
        let pending = db.getPendingCount()
        if pending > 0 || cfg.autoBackupEnabled {
            let req = BGProcessingTaskRequest(identifier: Self.uploadTaskIdentifier)
            req.requiresNetworkConnectivity = true
            req.requiresExternalPower = cfg.chargingOnly
            req.earliestBeginDate = Date(timeIntervalSinceNow: pending > 0 ? 15 : 60)
            try? BGTaskScheduler.shared.submit(req)
        }
        if cfg.autoBackupEnabled || onCheckNotifications != nil {
            let scanReq = BGAppRefreshTaskRequest(identifier: Self.scanTaskIdentifier)
            scanReq.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60)
            try? BGTaskScheduler.shared.submit(scanReq)
        }
    }

    /// Requests a UIKit background execution grace window (~30–180s) when transitioning to background
    /// so in-flight uploads finish cleanly instead of being immediately suspended by iOS.
    public func extendExecutionOnAppBackground() {
        scheduleBackgroundTasks()
        let pending = db.getPendingCount()
        guard pending > 0 || settings.backupSettings.autoBackupEnabled else { return }

        Task { @MainActor [weak self] in
            guard let self else { return }
            let existingId = self.lock.withLock { () -> UIBackgroundTaskIdentifier in
                let prev = self.graceBackgroundTaskId
                self.graceBackgroundTaskId = .invalid
                return prev
            }
            if existingId != .invalid {
                UIApplication.shared.endBackgroundTask(existingId)
            }

            let newId = UIApplication.shared.beginBackgroundTask(withName: "com.piks.ios.upload.grace") { [weak self] in
                guard let self else { return }
                self.scheduleBackgroundTasks()
                let idToEnd = self.lock.withLock { () -> UIBackgroundTaskIdentifier in
                    let cur = self.graceBackgroundTaskId
                    self.graceBackgroundTaskId = .invalid
                    return cur
                }
                if idToEnd != .invalid {
                    DispatchQueue.main.async {
                        UIApplication.shared.endBackgroundTask(idToEnd)
                    }
                }
            }
            guard newId != .invalid else { return }
            self.lock.withLock { self.graceBackgroundTaskId = newId }

            self.triggerQueueProcessing(force: false, isBackground: true)
            await self.drain.waitUntilDone()
            self.scheduleBackgroundTasks()
            let idToEnd = self.lock.withLock { () -> UIBackgroundTaskIdentifier in
                let cur = self.graceBackgroundTaskId
                self.graceBackgroundTaskId = .invalid
                return cur
            }
            if idToEnd != .invalid {
                UIApplication.shared.endBackgroundTask(idToEnd)
            }
        }
    }

    public func triggerQueueProcessing(force: Bool = false, isBackground: Bool = false) {
        drain.start(UploadQueueDrain.Run(force: force, isBackground: isBackground)) { [weak self] run in
            await self?.drainQueue(force: run.force, isBackground: run.isBackground)
        }
    }

    @discardableResult
    public func scanAndEnqueueAutoBackup(triggerUpload: Bool = true) -> Int {
        let cfg = settings.backupSettings
        guard cfg.autoBackupEnabled else { return 0 }
        let enabledBuckets = db.getEnabledBackupBucketIds()
        guard !enabledBuckets.isEmpty else { return 0 }

        let alreadyBackedUp = db.getAllBackedUpIds()
        let candidates = DeviceMediaScanner.scanUnbackedUpAssets(
            enabledBucketIds: enabledBuckets,
            includeVideos: cfg.includeVideos,
            alreadyBackedUpIds: alreadyBackedUp
        )

        let cachedRequireEnc = settings.loadCachedUserProfile(forServerUrl: settings.serverUrl)?.requireEncryption ?? true
        let effectiveEncrypt = cachedRequireEnc || cfg.encryptAutoBackup
        let added = db.enqueueMissing(candidates.map { asset in
            UploadTaskEntity(
                uriString: "phasset://\(asset.localIdentifier)",
                displayName: asset.displayName,
                mimeType: asset.mimeType,
                mediaType: asset.mediaType,
                fileSize: asset.fileSize,
                assetLocalId: asset.localIdentifier,
                dateModifiedSec: asset.dateModifiedSec,
                encrypt: effectiveEncrypt,
                compress: cfg.shouldCompress(mediaType: asset.mediaType),
                albumId: cfg.targetAlbumId.isEmpty ? nil : cfg.targetAlbumId,
                origin: UploadOrigin.autoBackup
            )
        })
        if added > 0 {
            scheduleBackgroundTasks()
        }
        settings.setLastScanEpochMs(Int64(Date().timeIntervalSince1970 * 1000))
        if triggerUpload && (added > 0 || db.getPendingCount() > 0) {
            triggerQueueProcessing(force: false)
        }
        return added
    }

    public func evaluateDiagnosticBanner(
        pendingCount: Int,
        pausedVaultCount: Int,
        failedCount: Int,
        enabledFolderCount: Int
    ) -> BackupDiagnosticBanner? {
        let cfg = settings.backupSettings
        let photoStatus = PHPhotoLibrary.authorizationStatus(for: .readWrite)

        if pausedVaultCount > 0 {
            return BackupDiagnosticBanner(
                title: "\(pausedVaultCount) encrypted upload\(pausedVaultCount == 1 ? "" : "s") paused",
                detail: "Unlock your Vault or enable Background Keychain Persistence in Backup settings.",
                severity: .warning
            )
        }
        if failedCount > 0 {
            return BackupDiagnosticBanner(
                title: "\(failedCount) upload\(failedCount == 1 ? "" : "s") failed",
                detail: "Check your server connection and tap Retry Failed.",
                severity: .error
            )
        }
        if cfg.autoBackupEnabled && photoStatus != .authorized && photoStatus != .limited {
            return BackupDiagnosticBanner(
                title: "Photo Library permission required",
                detail: "Grant Photos access in iOS Settings so Auto Backup can scan new photos and videos.",
                severity: .warning
            )
        }
        if cfg.autoBackupEnabled && enabledFolderCount == 0 {
            return BackupDiagnosticBanner(
                title: "No backup albums selected",
                detail: "Enable at least one iOS album (e.g. Recents) in Auto Backup settings.",
                severity: .info
            )
        }
        let (online, wifi) = lock.withLock { (isOnline, isWifi) }
        if pendingCount > 0 && !online {
            return BackupDiagnosticBanner(
                title: "Waiting for network",
                detail: "\(pendingCount) item\(pendingCount == 1 ? "" : "s") queued — uploads resume automatically when online.",
                severity: .info
            )
        }
        if pendingCount > 0 && cfg.wifiOnly && !wifi {
            return BackupDiagnosticBanner(
                title: "Waiting for Wi-Fi",
                detail: "\(pendingCount) item\(pendingCount == 1 ? "" : "s") waiting because Wi-Fi Only is enabled.",
                severity: .info
            )
        }
        return nil
    }

    public static let maxConcurrentUploads = 4
    public static let maxBackgroundConcurrentUploads = 2

    @discardableResult
    private func drainQueue(
        force: Bool,
        maxItems: Int? = nil,
        timeBudgetSec: TimeInterval? = nil,
        isBackground: Bool = false
    ) async -> Int {
        PiksNotificationManager.shared.requestAuthorizationIfNeeded()
        // Another run may be going; this one waits and then takes what is left
        return await drain.exclusively {
            await uploadQueue(
                force: force,
                maxItems: maxItems,
                timeBudgetSec: timeBudgetSec,
                isBackground: isBackground
            )
        } ?? 0
    }

    private func uploadQueue(
        force: Bool,
        maxItems: Int?,
        timeBudgetSec: TimeInterval?,
        isBackground: Bool
    ) async -> Int {
        let cfg = settings.backupSettings
        let (online, wifi) = lock.withLock { (isOnline, isWifi) }
        if !force && !online { return 0 }

        var autoBackupAllowed = force || !cfg.wifiOnly || wifi
        if autoBackupAllowed && !force && (cfg.chargingOnly || cfg.batteryNotLow) {
            let (charging, lowBattery) = await MainActor.run {
                UIDevice.current.isBatteryMonitoringEnabled = true
                let isCharging = UIDevice.current.batteryState == .charging || UIDevice.current.batteryState == .full
                let lvl = UIDevice.current.batteryLevel
                let isLow = lvl >= 0 && lvl < 0.15
                return (isCharging, isLow)
            }
            if cfg.chargingOnly && !charging { autoBackupAllowed = false }
            if cfg.batteryNotLow && lowBattery { autoBackupAllowed = false }
        }

        let allowAuto = autoBackupAllowed
        let isAllowed: @Sendable (UploadTaskEntity) -> Bool = { task in
            let isManual = (task.origin == UploadOrigin.manual || task.origin == UploadOrigin.share)
            return force || isManual || allowAuto
        }
        let initialEligible = db.getQueuedTasks().filter(isAllowed)
        guard !initialEligible.isEmpty else { return 0 }

        let startedAt = Date()
        let counts = UploadCounts()

        let concurrencyCap = isBackground ? Self.maxBackgroundConcurrentUploads : Self.maxConcurrentUploads
        let workerCount = min(concurrencyCap, max(1, initialEligible.count))

        await drain.uploadAll(
            slots: workerCount,
            mayStartNext: {
                if let timeBudgetSec, Date().timeIntervalSince(startedAt) >= timeBudgetSec { return false }
                return counts.startNext(limit: maxItems)
            },
            isAllowed: isAllowed
        ) { [pipeline, onUploadedMedia] task in
            let outcome = await pipeline.execute(task: task, preferBackgroundSession: isBackground)
            if counts.record(outcome, name: task.displayName, batch: concurrencyCap) {
                onUploadedMedia()
            }
            if case .retryableError = outcome {
                try? await Task.sleep(nanoseconds: 1_500_000_000)
            }
        }

        let (finalUploaded, finalDup, finalFailed, finalSingleName) = counts.result
        if finalUploaded > 0 {
            onUploadedMedia()
        }
        if finalUploaded > 0 || finalFailed > 0 {
            PiksNotificationManager.shared.notifyUploadComplete(
                uploaded: finalUploaded,
                skippedDuplicates: finalDup,
                failed: finalFailed,
                singleFilename: finalUploaded == 1 ? finalSingleName : nil
            )
        }
        return finalUploaded
    }

    private func handleUploadProcessingTask(_ task: BGProcessingTask) {
        scheduleBackgroundTasks()
        let work = Task { [weak self] in
            guard let self else {
                task.setTaskCompleted(success: false)
                return
            }
            _ = self.scanAndEnqueueAutoBackup(triggerUpload: false)
            let uploaded = await self.drainQueue(force: false, maxItems: nil, timeBudgetSec: nil, isBackground: true)
            self.settings.recordBackgroundRun(uploadedCount: uploaded)
            if self.db.getPendingCount() > 0 {
                self.scheduleBackgroundTasks()
            }
            task.setTaskCompleted(success: true)
        }
        task.expirationHandler = { [weak self] in
            work.cancel()
            self?.scheduleBackgroundTasks()
        }
    }

    private func handleScanRefreshTask(_ task: BGAppRefreshTask) {
        scheduleBackgroundTasks()
        let work = Task { [weak self] in
            guard let self else {
                task.setTaskCompleted(success: false)
                return
            }
            if let checkNotifs = self.onCheckNotifications {
                await checkNotifs()
            }
            _ = self.scanAndEnqueueAutoBackup(triggerUpload: false)
            // Actively upload a quick batch inside BGAppRefreshTask (~20s budget) so new photos
            // back up throughout the day instead of waiting for overnight BGProcessingTask!
            let uploaded = await self.drainQueue(force: false, maxItems: 6, timeBudgetSec: 20, isBackground: true)
            self.settings.recordBackgroundRun(uploadedCount: uploaded)
            if self.db.getPendingCount() > 0 {
                self.scheduleBackgroundTasks()
            }
            task.setTaskCompleted(success: true)
        }
        task.expirationHandler = { [weak self] in
            work.cancel()
            self?.scheduleBackgroundTasks()
        }
    }
}
