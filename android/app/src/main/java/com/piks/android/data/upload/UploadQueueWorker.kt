package com.piks.android.data.upload

import android.content.Context
import android.os.SystemClock
import androidx.work.CoroutineWorker
import androidx.work.Data
import androidx.work.ForegroundInfo
import androidx.work.WorkerParameters
import com.piks.android.AppContainer
import com.piks.android.PiksApplication
import com.piks.android.data.db.UploadOrigin
import com.piks.android.data.db.UploadTaskEntity
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

/**
 * WorkManager CoroutineWorker promoted to a dataSync Foreground Service while uploading.
 * Drains queued manual, Share-sheet, and auto-backup uploads concurrently (up to 4 at once)
 * reliably even when Piks is closed.
 */
class UploadQueueWorker(
    appContext: Context,
    params: WorkerParameters,
) : CoroutineWorker(appContext, params) {

    override suspend fun getForegroundInfo(): ForegroundInfo =
        UploadNotifications.buildForegroundInfo(
            context = applicationContext,
            title = "Backing up to Piks",
            subtitle = "Preparing background upload…",
            progress = 0,
            indeterminate = true,
        )

    override suspend fun doWork(): Result {
        val container = (applicationContext as PiksApplication).container
        container.ensureServerUrlLoaded()
        if (!container.cookieJar.hasSessionCookie() || container.api.baseUrl().isBlank()) {
            return Result.success()
        }

        // The watchdog has nothing to do while another worker uploads; one started for new uploads waits for its turn
        return container.uploadQueueDrain.exclusively(waitForOther = !isWatchdog(inputData)) { uploadQueue(container) }
            ?: Result.success()
    }

    private suspend fun uploadQueue(container: AppContainer): Result {
        val queueDao = container.database.uploadQueueDao()
        val pipeline = container.uploadPipeline
        val forceImmediate = inputData.getBoolean(KEY_FORCE_IMMEDIATE, false)
        val backupSettings = container.settingsStore.getBackupSettings()

        fun isTaskAllowedNow(task: UploadTaskEntity): Boolean {
            if (forceImmediate || task.origin != UploadOrigin.AUTO_BACKUP) return true
            return BackupConditionEvaluator.evaluate(applicationContext, backupSettings) == BackupConditionBlocker.NONE
        }

        val allInitialTasks = queueDao.getRunnableTasks()
        if (allInitialTasks.isEmpty()) {
            return Result.success()
        }
        val initialTasks = allInitialTasks.filter(::isTaskAllowedNow)
        if (initialTasks.isEmpty()) {
            // Auto-backup tasks exist, but device conditions (e.g. Wi-Fi only while on cellular) are not met yet.
            return Result.retry()
        }

        val stateMutex = Mutex()
        val inFlightIds = LinkedHashSet<Long>()
        val activeProgress = HashMap<Long, Int>()
        var uploadedCount = 0
        var duplicateCount = 0
        var failedCount = 0
        var completedCount = 0
        var remainingUnclaimed = initialTasks.size
        var hadRetryableError = false
        var hadVaultLocked = false
        var lastNotifyElapsedMs = 0L

        suspend fun publishForegroundProgress(
            latestStage: String,
            latestName: String,
            force: Boolean = false,
        ) {
            val snapshot = stateMutex.withLock {
                val now = SystemClock.elapsedRealtime()
                if (!force && now - lastNotifyElapsedMs < NOTIFY_MIN_INTERVAL_MS) {
                    return@withLock null
                }
                lastNotifyElapsedMs = now
                val activeCount = inFlightIds.size
                val totalForRun = maxOf(1, completedCount + activeCount + remainingUnclaimed)
                val progressPoints = (completedCount * 100) + activeProgress.values.sum()
                val overallPct = (progressPoints / totalForRun).coerceIn(0, 100)
                Triple(activeCount, completedCount to totalForRun, overallPct)
            } ?: return

            val (activeCount, counts, overallPct) = snapshot
            val (doneSoFar, totalForRun) = counts
            val title = if (activeCount > 1) {
                "Backing up $activeCount items ($doneSoFar/$totalForRun done)"
            } else {
                "Backing up ${minOf(doneSoFar + 1, totalForRun)} of $totalForRun"
            }
            val subtitle = if (activeCount > 1) {
                "$latestStage · $latestName · $overallPct%"
            } else {
                "$latestStage · $latestName ($overallPct%)"
            }
            try {
                setForeground(
                    UploadNotifications.buildForegroundInfo(
                        context = applicationContext,
                        title = title,
                        subtitle = subtitle,
                        progress = overallPct,
                        indeterminate = false,
                    ),
                )
            } catch (_: Throwable) {
            }
        }

        try {
            setForeground(
                UploadNotifications.buildForegroundInfo(
                    context = applicationContext,
                    title = "Backing up to Piks",
                    subtitle = "Preparing ${initialTasks.size} ${if (initialTasks.size == 1) "item" else "items"}…",
                    progress = 0,
                    indeterminate = true,
                ),
            )
        } catch (_: Throwable) {
            // Continue even if ForegroundInfo cannot be promoted on restricted OEMs / background start
        }

        container.uploadQueueDrain.uploadAll(
            slots = minOf(MAX_CONCURRENT_UPLOADS, initialTasks.size),
            isStopped = { isStopped },
            isAllowed = ::isTaskAllowedNow,
        ) { claimed ->
            stateMutex.withLock {
                inFlightIds.add(claimed.id)
                activeProgress[claimed.id] = claimed.progress.coerceIn(0, 99)
                remainingUnclaimed = queueDao.getQueuedTasks().count(::isTaskAllowedNow)
            }

            val outcome = pipeline.execute(claimed) { pct, stage ->
                stateMutex.withLock {
                    activeProgress[claimed.id] = pct.coerceIn(0, 100)
                }
                publishForegroundProgress(stage, claimed.displayName, force = false)
            }

            var shouldRefreshLibrary = false
            stateMutex.withLock {
                inFlightIds.remove(claimed.id)
                activeProgress.remove(claimed.id)
                completedCount += 1

                when (outcome) {
                    is UploadOutcome.Uploaded -> {
                        uploadedCount += 1
                        if (uploadedCount % MAX_CONCURRENT_UPLOADS == 0) {
                            shouldRefreshLibrary = true
                        }
                    }
                    is UploadOutcome.Duplicate -> duplicateCount += 1
                    is UploadOutcome.VaultLocked -> {
                        hadVaultLocked = true
                        // Mark remaining unclaimed encrypted queued tasks as paused so workers do not spin
                        queueDao.pauseQueuedEncrypted("Unlock Vault or enable background encrypted backup")
                    }
                    is UploadOutcome.RetryableError -> {
                        failedCount += 1
                        hadRetryableError = true
                    }
                    is UploadOutcome.PermanentError -> {
                        failedCount += 1
                    }
                }
                remainingUnclaimed = queueDao.getQueuedTasks().size
            }

            if (shouldRefreshLibrary) {
                container.notifyMediaLibraryChanged()
            }
            publishForegroundProgress("Synced", claimed.displayName, force = true)
        }

        if (hadVaultLocked) {
            UploadNotifications.notifyVaultLocked(applicationContext)
        }
        UploadNotifications.notifySummary(
            context = applicationContext,
            uploaded = uploadedCount,
            skippedDuplicates = duplicateCount,
            failed = failedCount,
        )

        if (uploadedCount > 0) {
            container.notifyMediaLibraryChanged()
        }

        // If the OS stopped/preempted this worker or deferred auto-backup items still remain, retry cleanly
        val remainingRunnable = queueDao.getRunnableTasks()
        if (remainingRunnable.isNotEmpty() && (isStopped || remainingRunnable.any { !isTaskAllowedNow(it) })) {
            return Result.retry()
        }

        return if (hadRetryableError && runAttemptCount < 4) {
            queueDao.requeueFailedAndPaused()
            Result.retry()
        } else {
            Result.success()
        }
    }

    companion object {
        const val KEY_FORCE_IMMEDIATE = "force_immediate"
        const val MAX_CONCURRENT_UPLOADS = 4
        private const val NOTIFY_MIN_INTERVAL_MS = 450L

        /** Only the watchdog has no input, also the one that an older version scheduled and that stays scheduled. */
        fun isWatchdog(input: Data): Boolean = KEY_FORCE_IMMEDIATE !in input.keyValueMap
    }
}
