package com.piks.android.media

import com.piks.android.data.api.MediaItem
import kotlin.math.roundToInt

/** How a photo's recognized text matched the query. */
enum class TextMatch { NONE, WORDS, PHRASE }

/**
 * Why a search result matched and how well. Results are ordered by [tier] first and by
 * [similarity] within a tier, and the badge shows exactly the value used for that ordering.
 */
data class SearchRelevance(
    val tier: Tier,
    val field: Field? = null,
    /** Cosine similarity between the query and the photo, when Smart Search computed one. */
    val similarity: Float? = null,
) {
    /** Best first. */
    enum class Tier { PERSON, TEXT_PHRASE, TEXT_WORDS, DETAILS, VISUAL, PARTIAL_DETAILS, UNVERIFIED }

    enum class Field(val label: String) {
        TAG("Tag"),
        ALBUM("Album"),
        PLACE("Place"),
        DESCRIPTION("Description"),
        FILENAME("Name"),
        CAMERA("Camera"),
        OTHER("Details"),
    }

    /**
     * Visual matches show their similarity. Literal matches either match or they don't, so they
     * show what matched instead of a made-up number. Unverified items show nothing.
     */
    val badgeText: String?
        get() = when (tier) {
            Tier.PERSON -> "Person"
            Tier.TEXT_PHRASE, Tier.TEXT_WORDS -> "Text"
            Tier.DETAILS, Tier.PARTIAL_DETAILS -> (this.field ?: Field.OTHER).label
            Tier.VISUAL -> similarity?.let { "${percent(it)}%" }
            Tier.UNVERIFIED -> null
        }

    val isSmartMatch: Boolean
        get() = tier == Tier.VISUAL || tier == Tier.TEXT_PHRASE || tier == Tier.TEXT_WORDS

    companion object {
        /** Lowest image/text similarity Smart Search treats as a confident visual match. */
        const val CONFIDENT_SIMILARITY = 0.175f

        fun percent(similarity: Float): Int = (similarity * 100f).roundToInt().coerceIn(0, 100)
    }
}

/** Everything written about an item that a query can match literally. */
data class SearchableDetails(
    val tags: List<String> = emptyList(),
    val albumNames: List<String> = emptyList(),
    val places: List<String> = emptyList(),
    val description: String? = null,
    val filename: String? = null,
    val camera: List<String> = emptyList(),
) {
    /**
     * Whole-word matches rank above visual matches. Partial ones ("cat" in "vacation.jpg") and
     * camera or lens names rank below them. Returns null when nothing matches.
     */
    fun relevance(query: String, similarity: Float? = null): SearchRelevance? {
        val q = query.trim().lowercase()
        if (q.isEmpty()) return null
        val fields = listOf(
            SearchRelevance.Field.TAG to tags,
            SearchRelevance.Field.ALBUM to albumNames,
            SearchRelevance.Field.PLACE to places,
            SearchRelevance.Field.DESCRIPTION to listOfNotNull(description),
            SearchRelevance.Field.FILENAME to listOfNotNull(filename),
        )
        var partial: SearchRelevance.Field? = null
        for ((field, values) in fields) {
            val allowPartialEnd = field == SearchRelevance.Field.FILENAME && q.any { it.isDigit() }
            for (value in values) {
                val text = value.lowercase()
                if (!text.contains(q)) continue
                if (containsWholeWords(q, text, allowPartialEnd)) {
                    return SearchRelevance(SearchRelevance.Tier.DETAILS, field, similarity)
                }
                if (partial == null) partial = field
            }
        }
        if (partial == null && camera.any { it.lowercase().contains(q) }) partial = SearchRelevance.Field.CAMERA
        return partial?.let { SearchRelevance(SearchRelevance.Tier.PARTIAL_DETAILS, it, similarity) }
    }

    /** [allowPartialEnd] lets a half-typed file number ("img_12") count as a name match. */
    private fun containsWholeWords(query: String, text: String, allowPartialEnd: Boolean): Boolean {
        var at = text.indexOf(query)
        while (at >= 0) {
            val end = at + query.length
            val startsWord = at == 0 || !text[at - 1].isLetterOrDigit()
            val endsWord = end == text.length || !text[end].isLetterOrDigit()
            if (startsWord && (endsWord || allowPartialEnd)) return true
            at = text.indexOf(query, at + 1)
        }
        return false
    }
}

data class RankedResult<T>(val element: T, val relevance: SearchRelevance)

/** The type and encryption filters shown above results ("all" lets everything through). */
fun MediaItem.matchesSearchFilters(typeFilter: String, encFilter: String): Boolean {
    val typeMatches = when (typeFilter) {
        "photo" -> !isVideo
        "video" -> isVideo
        else -> true
    }
    val encryptionMatches = when (encFilter) {
        "true" -> isEncrypted
        "false" -> !isEncrypted
        else -> true
    }
    return typeMatches && encryptionMatches
}

object SearchRanker {
    /**
     * Orders candidates best match first. People matches keep the order they came in (newest first);
     * every other tier is ordered by similarity, then by the order they came in.
     */
    fun <T> rank(candidates: List<RankedResult<T>>): List<RankedResult<T>> = candidates.sortedWith(
        compareBy<RankedResult<T>> { it.relevance.tier }
            .thenByDescending {
                if (it.relevance.tier == SearchRelevance.Tier.PERSON) 0f else it.relevance.similarity ?: -1f
            },
    )
}
