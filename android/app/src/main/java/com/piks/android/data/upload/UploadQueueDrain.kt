package com.piks.android.data.upload

import com.piks.android.data.db.UploadQueueDao
import com.piks.android.data.db.UploadTaskEntity
import com.piks.android.data.db.UploadTaskStatus
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex

/**
 * Makes sure that every queued row is uploaded by one worker only. Several workers can run at the same time: the one
 * started for new uploads, the watchdog, and one that was just replaced but still waits for its last request.
 */
class UploadQueueDrain(private val queueDao: UploadQueueDao) {
    private val oneAtATime = Mutex()

    /**
     * Runs [block] while no other worker empties the queue. Null when another one does and [waitForOther] is false.
     * Rows left half-way by a worker that is gone are back in the queue when [block] starts.
     */
    suspend fun <T : Any> exclusively(waitForOther: Boolean, block: suspend () -> T): T? {
        if (waitForOther) {
            oneAtATime.lock()
        } else if (!oneAtATime.tryLock()) {
            return null
        }
        try {
            queueDao.requeueInterrupted()
            return block()
        } finally {
            oneAtATime.unlock()
        }
    }

    /** Uploads everything that is waiting and allowed, [slots] at a time. Call it inside [exclusively]. */
    suspend fun uploadAll(
        slots: Int,
        isStopped: () -> Boolean,
        isAllowed: (UploadTaskEntity) -> Boolean,
        upload: suspend (UploadTaskEntity) -> Unit,
    ) = coroutineScope {
        repeat(slots) {
            launch(Dispatchers.IO) {
                while (!isStopped()) upload(claimNext(isAllowed) ?: break)
            }
        }
    }

    private suspend fun claimNext(isAllowed: (UploadTaskEntity) -> Boolean): UploadTaskEntity? {
        for (task in queueDao.getQueuedTasks()) {
            if (isAllowed(task) && queueDao.claim(task.id) == 1) return task.copy(status = UploadTaskStatus.HASHING)
        }
        return null
    }
}

/** Lets uploads of the same content go one after the other, whichever rows they come from. */
class SameContentLocks {
    private class Entry {
        val mutex = Mutex()
        var users = 0
    }

    private val entries = HashMap<String, Entry>()

    /** Call the returned function when done. */
    suspend fun acquire(contentHash: String): () -> Unit {
        val entry = synchronized(entries) { entries.getOrPut(contentHash) { Entry() }.also { it.users += 1 } }
        fun leave() = synchronized(entries) {
            entry.users -= 1
            if (entry.users == 0) entries.remove(contentHash)
        }
        try {
            entry.mutex.lock()
        } catch (e: Throwable) {
            leave()
            throw e
        }
        return {
            entry.mutex.unlock()
            leave()
        }
    }
}
