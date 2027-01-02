package com.piks.android

import android.app.Application
import android.content.res.Configuration
import com.piks.android.data.AppIconSwitcher
import com.piks.android.data.upload.UploadNotifications
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.launch

class PiksApplication : Application() {
    lateinit var container: AppContainer
        private set
    private var appIconReload: Job? = null

    override fun onCreate() {
        super.onCreate()
        container = AppContainer(this)
        UploadNotifications.ensureChannels(this)
        reloadAppIconIfNeeded()

        // Warm cached server URL, re-arm auto-backup schedules, and resume any interrupted background uploads
        container.appScope.launch {
            try {
                if (container.settingsStore.moveToCurrentCloudAddress()) {
                    // The old address turned these uploads away, which counts as failed for good
                    container.database.uploadQueueDao().requeueFailedAndPaused()
                }
                val url = container.settingsStore.getServerUrl()
                container.updateCachedServerUrl(url)
                if (container.cookieJar.hasSessionCookie()) {
                    val backupSettings = container.settingsStore.backupSettingsFlow.first()
                    container.syncLiveBackupMonitors(
                        autoBackupEnabled = backupSettings.autoBackupEnabled,
                        includeVideos = backupSettings.includeVideos,
                        alwaysOnMonitor = backupSettings.alwaysOnMonitor,
                        allowStartForegroundService = false,
                    )
                    if (backupSettings.autoBackupEnabled) {
                        container.uploadScheduler.syncAutoBackupSchedules(
                            settings = backupSettings,
                            resetContentObserver = false,
                        )
                    }
                    if (container.database.uploadQueueDao().getRunnableTasks().isNotEmpty()) {
                        container.uploadScheduler.wakeUploadWorkerIfIdle(
                            respectBackupConstraints = true,
                            forceImmediate = false,
                        )
                    }
                }
            } catch (_: Throwable) {
                // Never allow background scheduler initialization to crash app startup
            }
        }
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        reloadAppIconIfNeeded()
    }

    /** An Auto app icon follows the phone's dark mode, which may also have changed while Piks wasn't running. */
    private fun reloadAppIconIfNeeded() {
        appIconReload?.cancel()
        appIconReload = container.appScope.launch(Dispatchers.Default) {
            // The launcher gets the same change at the same moment; let it switch over first
            delay(1_500)
            AppIconSwitcher.reloadAfterDarkModeChange(this@PiksApplication)
        }
    }
}
