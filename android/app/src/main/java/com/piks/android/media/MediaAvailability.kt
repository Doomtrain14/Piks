package com.piks.android.media

import kotlinx.serialization.Serializable
import java.io.File

/**
 * Remembers which media IDs are in Trash and which are gone for good, so People and Search can
 * hide them right away without forgetting who was in them.
 *
 * - [trashed] is reversible: a restored photo counts toward its person again, name included.
 * - [purged] is final: those IDs are dropped, and stay dropped even if an older synced copy lists them.
 *
 * The `mark*` functions return the same instance when nothing changed.
 */
@Serializable
data class MediaAvailabilityLedger(
    val trashed: Set<String> = emptySet(),
    val purged: Set<String> = emptySet(),
) {
    val unavailable: Set<String> get() = trashed + purged

    fun isLive(id: String): Boolean = id !in trashed && id !in purged

    /** IDs that are neither in Trash nor deleted, in their original order. */
    fun live(ids: List<String>): List<String> = ids.filter { isLive(it) }

    fun withoutPurged(ids: List<String>): List<String> = ids.filterNot { it in purged }

    fun markTrashed(ids: Collection<String>): MediaAvailabilityLedger {
        val added = ids.filter { isLive(it) }
        return if (added.isEmpty()) this else copy(trashed = trashed + added)
    }

    fun markRestored(ids: Collection<String>): MediaAvailabilityLedger {
        val back = ids.filter { it in trashed }
        return if (back.isEmpty()) this else copy(trashed = trashed - back.toSet())
    }

    fun markPurged(ids: Collection<String>): MediaAvailabilityLedger {
        val added = ids.filterNot { it in purged }
        return if (added.isEmpty()) this else copy(trashed = trashed - added.toSet(), purged = purged + added)
    }

    fun mergedWith(other: MediaAvailabilityLedger): MediaAvailabilityLedger {
        val allPurged = purged + other.purged
        return MediaAvailabilityLedger(trashed = (trashed + other.trashed) - allPurged, purged = allPurged)
    }
}

object PersonCoverPolicy {
    /**
     * Automatic face crops are named `face_<first 12 characters of the media ID>_…` (or `fix_…`),
     * which tells us the source photo of covers saved before it was recorded explicitly.
     */
    fun originMediaId(cropFilename: String, mediaIds: List<String>): String? {
        val marker = listOf("face_", "fix_").firstOrNull { cropFilename.startsWith(it) } ?: return null
        val rest = cropFilename.removePrefix(marker)
        return mediaIds.firstOrNull { it.isNotEmpty() && rest.startsWith("${it.take(12)}_") }
    }

    /**
     * Whether a person's main cover may be shown. A cover whose source photo is unknown is kept when
     * the user picked it by hand; otherwise it is only trusted while none of the photos are missing.
     */
    fun canShowMainCover(
        originMediaId: String?,
        customCover: Boolean,
        mediaIds: List<String>,
        ledger: MediaAvailabilityLedger,
    ): Boolean = when {
        originMediaId != null -> ledger.isLive(originMediaId)
        customCover -> true
        else -> mediaIds.all { ledger.isLive(it) }
    }
}

internal val PersonCluster.cropFiles: List<String> get() = listOfNotNull(cropPath, altCropPath)

internal fun PersonCluster.coverOrigin(): String? =
    coverMediaId ?: PersonCoverPolicy.originMediaId(File(cropPath).name, mediaIds)

internal fun PersonCluster.canShowMainCover(ledger: MediaAvailabilityLedger): Boolean =
    PersonCoverPolicy.canShowMainCover(coverOrigin(), customCover, mediaIds, ledger)

internal fun PersonCluster.hasLiveAltCover(ledger: MediaAvailabilityLedger): Boolean =
    altCropPath != null && altCoverMediaId != null && ledger.isLive(altCoverMediaId)

internal fun PersonCluster.needsReplacementCover(ledger: MediaAvailabilityLedger): Boolean =
    !canShowMainCover(ledger) && !hasLiveAltCover(ledger) && mediaIds.any { ledger.isLive(it) }

/**
 * What the UI may show of a person: only photos still in the library, and a cover from one of them.
 * Returns null when nothing is left to show. A blank `cropPath` means "show a placeholder".
 */
internal fun PersonCluster.visible(ledger: MediaAvailabilityLedger, coverMissing: Boolean): PersonCluster? {
    val live = ledger.live(mediaIds)
    if (live.isEmpty()) return null
    val shownCrop = when {
        canShowMainCover(ledger) -> cropPath
        hasLiveAltCover(ledger) -> altCropPath ?: cropPath
        coverMissing -> ""
        else -> cropPath
    }
    return copy(mediaIds = live, cropPath = shownCrop)
}

/** Forgets photos deleted for good. [ledger] must already list them as purged. Null when nobody is left. */
internal fun PersonCluster.withoutDeleted(gone: Set<String>, ledger: MediaAvailabilityLedger): PersonCluster? {
    val remaining = mediaIds.filterNot { it in gone }
    if (remaining.size == mediaIds.size) return this
    if (remaining.isEmpty()) return null
    val origin = coverOrigin()
    val mainCoverIsGone = if (origin != null) origin in ledger.purged else !customCover
    val base = when {
        !mainCoverIsGone -> this
        hasLiveAltCover(ledger) -> copy(
            cropPath = altCropPath ?: cropPath,
            coverMediaId = altCoverMediaId,
            customCover = false,
            altCropPath = null,
            altCoverMediaId = null,
        )
        // Remember that this cover's photo is gone until a replacement is ready
        else -> copy(coverMediaId = origin ?: mediaIds.first { it in gone })
    }
    return base.copy(
        mediaIds = remaining,
        faceKeys = faceKeys.filterNot { it.substringBefore('@') in gone },
        rejectedMediaIds = rejectedMediaIds.filterNot { it in gone },
    )
}
