package com.piks.android.data.upload

import android.app.Application
import android.net.Uri
import androidx.room.Room
import androidx.work.workDataOf
import com.piks.android.crypto.AndroidKeyStoreHelper
import com.piks.android.crypto.VaultManager
import com.piks.android.data.api.PiksApiClient
import com.piks.android.data.db.BackedUpMediaEntity
import com.piks.android.data.db.PiksDatabase
import com.piks.android.data.db.UploadOrigin
import com.piks.android.data.db.UploadQueueDao
import com.piks.android.data.db.UploadTaskEntity
import com.piks.android.data.db.UploadTaskStatus
import com.piks.android.data.prefs.BackupSettings
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import okhttp3.OkHttpClient
import okhttp3.mockwebserver.Dispatcher
import okhttp3.mockwebserver.MockResponse
import okhttp3.mockwebserver.MockWebServer
import okhttp3.mockwebserver.RecordedRequest
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import java.io.File
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.CopyOnWriteArrayList
import java.util.concurrent.atomic.AtomicInteger

/** Uploads through the real queue and pipeline to a server that, like Piks, only recognizes finished uploads. */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], application = Application::class)
class DoubleUploadTest {
    private class FakePiks : Dispatcher() {
        val stored = CopyOnWriteArrayList<String>()
        val started = AtomicInteger()
        private val sessions = ConcurrentHashMap<String, String>()

        fun startSession(id: String, contentHash: String) {
            sessions[id] = contentHash
        }

        override fun dispatch(request: RecordedRequest): MockResponse {
            val path = request.requestUrl!!.encodedPath
            val id = path.removePrefix("/api/uploads/").substringBefore('/')
            return when {
                path.endsWith("/check-duplicate") -> {
                    val match = stored.contains(hashIn(request))
                    json(if (match) """{"duplicate":{"id":"m","takenAt":"$DATE"}}""" else """{"duplicate":null}""")
                }
                path.endsWith("/init") -> {
                    val upload = "u${started.incrementAndGet()}"
                    startSession(upload, hashIn(request))
                    json("""{"uploadId":"$upload","chunkSize":1048576}""")
                }
                path.endsWith("/chunk") -> {
                    Thread.sleep(REQUEST_MS)
                    val end = request.requestUrl!!.queryParameter("offset")!!.toLong() + request.bodySize
                    json("""{"uploadedBytes":$end,"totalBytes":$end}""")
                }
                path.endsWith("/complete") -> {
                    Thread.sleep(REQUEST_MS)
                    stored += sessions.getValue(id)
                    json(
                        """{"item":{"id":"m${stored.size}","userId":"u","mediaType":"photo","isEncrypted":false,""" +
                            """"sizeBytes":1,"takenAt":"$DATE","createdAt":"$DATE"}}""",
                    )
                }
                else -> MockResponse().setResponseCode(404)
            }
        }

        private fun hashIn(request: RecordedRequest) =
            Regex(""""contentHash":"(\w+)"""").find(request.body.readUtf8())!!.groupValues[1]

        private fun json(body: String) = MockResponse().setHeader("Content-Type", "application/json").setBody(body)
    }

    @get:Rule
    val folder = TemporaryFolder()

    private val context get() = RuntimeEnvironment.getApplication()
    private val piks = FakePiks()
    private val server = MockWebServer()
    private val scope = CoroutineScope(Dispatchers.IO)
    private lateinit var db: PiksDatabase
    private lateinit var queue: UploadQueueDao
    private lateinit var pipeline: UploadPipeline
    private lateinit var drain: UploadQueueDrain

    @Before
    fun setUp() {
        server.dispatcher = piks
        server.start()
        val baseUrl = server.url("/").toString().trimEnd('/')
        val api = PiksApiClient(OkHttpClient()) { baseUrl }
        db = Room.databaseBuilder(context, PiksDatabase::class.java, "double-upload-test.db").build()
        queue = db.uploadQueueDao()
        pipeline = UploadPipeline(context, api, VaultManager(api, AndroidKeyStoreHelper(context), scope), db)
        drain = UploadQueueDrain(queue)
    }

    @After
    fun tearDown() {
        db.close()
        context.deleteDatabase("double-upload-test.db")
        server.shutdown()
    }

    private fun photo(id: Long?, content: String = "photo $id", origin: String = UploadOrigin.AUTO_BACKUP): UploadTaskEntity {
        val file = File(folder.root, "$content.jpg").apply { writeText(content) }
        return UploadTaskEntity(
            uriString = Uri.fromFile(file).toString(),
            displayName = file.name,
            mimeType = "image/jpeg",
            mediaType = "photo",
            fileSize = file.length(),
            mediaStoreId = id,
            dateModifiedSec = 1_700_000_000L,
            encrypt = false,
            compress = false,
            origin = origin,
        )
    }

    private fun photos(count: Int) = (1L..count).map { photo(it) }

    /** What UploadQueueWorker does. */
    private suspend fun work(watchdog: Boolean = false) = drain.exclusively(waitForOther = !watchdog) {
        drain.uploadAll(slots = 4, isStopped = { false }, isAllowed = { true }) { task -> pipeline.execute(task) { _, _ -> } }
    }

    private suspend fun rows() = queue.observeAll().first()

    private fun assertEachStoredOnce(count: Int) {
        assertEquals(count, piks.stored.toSet().size)
        assertEquals(count, piks.stored.size)
    }

    @Test
    fun theWatchdogLeavesARunningUploadAlone() = runBlocking {
        queue.enqueueMissing(photos(6))
        coroutineScope {
            launch { work() }
            launch { work(watchdog = true) }
        }
        assertEachStoredOnce(6)
        assertTrue(rows().all { it.status == UploadTaskStatus.DONE })
    }

    @Test
    fun aNewWorkerWaitsForTheOneItReplaces() = runBlocking {
        queue.enqueueMissing(photos(4))
        val replaced = launch(Dispatchers.IO) { work() }
        while (piks.started.get() < 4) delay(5)
        replaced.cancel()
        work()
        assertEachStoredOnce(4)
        replaced.cancelAndJoin()
    }

    @Test
    fun aRowIsGivenToOneWorkerOnly() = runBlocking {
        repeat(20) {
            queue.clearAll()
            queue.insert(photo(1))
            val id = queue.getQueuedTasks().single().id
            val claims = (1..8).map { async(Dispatchers.IO) { queue.claim(id) } }.awaitAll()
            assertEquals(1, claims.sum())
        }
    }

    @Test
    fun overlappingScansQueueAPhotoOnce() = runBlocking {
        repeat(10) {
            queue.clearAll()
            val found = photos(40)
            val added = (1..4).map { async(Dispatchers.IO) { queue.enqueueMissing(found) } }.awaitAll()
            assertEquals(40, added.sum())
            assertEquals(40, queue.getQueuedTasks().size)
        }
    }

    @Test
    fun aQueueThatAlreadyHoldsPhotosTwiceStoresThemOnce() = runBlocking {
        queue.insertAll(photos(5) + photos(5))
        work()
        assertEachStoredOnce(5)
        assertEquals(
            mapOf(UploadTaskStatus.DONE to 5, UploadTaskStatus.DUPLICATE to 5),
            rows().groupingBy { it.status }.eachCount(),
        )
    }

    @Test
    fun theSamePhotoFromTheShareSheetAndAutoBackupIsStoredOnce() = runBlocking {
        queue.enqueueMissing(listOf(photo(1, "beach")))
        queue.enqueuePicked(photo(null, "beach", UploadOrigin.SHARE))
        work()
        assertEachStoredOnce(1)
    }

    @Test
    fun theWatchdogFinishesWhatAKilledAppLeftBehind() = runBlocking {
        val task = photo(1)
        val hash = com.piks.android.crypto.PiksCryptoEngine.sha256Hex(File(Uri.parse(task.uriString).path!!).inputStream())
        piks.startSession("old", hash)
        queue.insertAll(
            listOf(
                task.copy(status = UploadTaskStatus.UPLOADING, serverUploadId = "old", uploadedBytes = 3L),
                photo(2).copy(status = UploadTaskStatus.HASHING),
                photo(3),
            ),
        )
        work(watchdog = true)
        assertEachStoredOnce(3)
        assertEquals("the first one goes on in its old session", 2, piks.started.get())
    }

    @Test
    fun aScanSkipsWhatIsBackedUpAndReplacesAFailedTry() = runBlocking {
        val (same, edited, failed) = photos(3)
        for (photo in listOf(same, edited)) {
            db.backedUpMediaDao().upsert(
                BackedUpMediaEntity(photo.mediaStoreId!!, "hash", "m", photo.fileSize, photo.dateModifiedSec),
            )
        }
        queue.insert(failed.copy(status = UploadTaskStatus.FAILED))
        val found = listOf(same, edited.copy(dateModifiedSec = edited.dateModifiedSec + 60), failed)
        assertEquals(2, queue.enqueueMissing(found))
        assertEquals(0, queue.enqueueMissing(found))
        assertEquals(listOf(2L, 3L), rows().mapNotNull { it.mediaStoreId }.sorted())
    }

    @Test
    fun aPickedPhotoTakesThePlaceOfTheWaitingBackup() = runBlocking {
        queue.enqueueMissing(photos(2))
        val picked = photo(1, origin = UploadOrigin.MANUAL).copy(albumId = "album")
        assertTrue(queue.enqueuePicked(picked))
        assertFalse(queue.enqueuePicked(picked))
        assertEquals(0, queue.enqueueMissing(photos(2)))
        val waiting = queue.getQueuedTasks()
        assertEquals(listOf(1L, 2L), waiting.map { it.mediaStoreId })
        assertEquals("album", waiting.first().albumId)

        // One that is being uploaded stays
        assertEquals(1, queue.claim(waiting.last().id))
        queue.enqueuePicked(photo(2, origin = UploadOrigin.MANUAL).copy(albumId = "album"))
        assertEquals(3, rows().size)
    }

    @Test
    fun onlyTheWatchdogCountsAsOne() {
        val request = BackgroundUploadScheduler.buildUploadWorkRequest(
            settings = BackupSettings(),
            respectBackupConstraints = true,
            forceImmediate = false,
            conditionsMetNow = true,
        )
        assertFalse(UploadQueueWorker.isWatchdog(request.workSpec.input))
        assertTrue(UploadQueueWorker.isWatchdog(workDataOf()))
    }

    @Test
    fun theWatchdogDoesNotWait() = runBlocking {
        drain.exclusively(waitForOther = true) { assertNull(drain.exclusively(waitForOther = false) { 1 }) }
        assertEquals(1, drain.exclusively(waitForOther = false) { 1 })
    }

    private companion object {
        const val DATE = "2026-01-01T00:00:00.000Z"
        const val REQUEST_MS = 60L
    }
}
