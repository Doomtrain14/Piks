package com.piks.android.media

import kotlin.math.sqrt

internal data class JoinStep(val keepId: String, val joinId: String)

/** Joins unnamed groups that clearly show the same person, using the faces already on record. */
internal object PeopleGrouping {
    /** Groups averaging further apart than this are not worth comparing face by face. */
    private const val AVERAGE_MARGIN = 0.15f

    /** Decides which unnamed groups to join. Named people in [people] are ignored. */
    fun planUnnamedJoins(people: List<PersonCluster>, minSimilarity: (kind: String) -> Float): List<JoinStep> {
        val groups = people.filter { it.name.isBlank() }.sortedByDescending { it.mediaIds.size }.toMutableList()
        val absorbed = HashSet<Int>()
        val plan = ArrayList<JoinStep>()
        for (i in groups.indices) {
            if (i in absorbed) continue
            for (j in i + 1 until groups.size) {
                if (j in absorbed || !samePerson(groups[i], groups[j], minSimilarity(groups[i].embeddingKind))) continue
                plan += JoinStep(keepId = groups[i].id, joinId = groups[j].id)
                groups[i] = joined(groups[i], groups[j])
                absorbed += j
            }
        }
        return plan
    }

    /** Two groups that appear in the same photo are two different people, however alike they look. */
    fun sharesPhoto(a: PersonCluster, b: PersonCluster): Boolean {
        val ids = a.mediaIds.toHashSet()
        return b.mediaIds.any { it in ids }
    }

    private fun samePerson(a: PersonCluster, b: PersonCluster, needed: Float): Boolean {
        if (a.embeddingKind != b.embeddingKind || a.embedding.isEmpty() || a.embedding.size != b.embedding.size) return false
        if (cosineLists(a.embedding, b.embedding) < needed - AVERAGE_MARGIN) return false
        if (sharesPhoto(a, b)) return false
        if (a.rejectedMediaIds.any { it in b.mediaIds } || b.rejectedMediaIds.any { it in a.mediaIds }) return false
        val exA = a.exemplars.ifEmpty { listOf(a.embedding) }
        val exB = b.exemplars.ifEmpty { listOf(b.embedding) }
        return exA.any { va -> exB.any { vb -> va.size == vb.size && cosineLists(va, vb) >= needed } }
    }

    fun joined(a: PersonCluster, b: PersonCluster): PersonCluster = a.copy(
        mediaIds = (a.mediaIds + b.mediaIds).distinct(),
        faceKeys = (a.faceKeys + b.faceKeys).distinct(),
        rejectedMediaIds = (a.rejectedMediaIds + b.rejectedMediaIds).distinct(),
        embedding = averageNormalized(a.embedding, b.embedding),
        exemplars = combineExemplars(
            a.exemplars.ifEmpty { listOf(a.embedding) },
            b.exemplars.ifEmpty { listOf(b.embedding) },
            sameKind = true,
        ),
        upperEmbedding = when {
            a.upperEmbedding.isEmpty() -> b.upperEmbedding
            a.upperEmbedding.size == b.upperEmbedding.size -> averageNormalized(a.upperEmbedding, b.upperEmbedding)
            else -> a.upperEmbedding
        },
    )
}

internal fun combineExemplars(
    a: List<List<Float>>,
    b: List<List<Float>>,
    sameKind: Boolean,
    maxCount: Int = 6,
): List<List<Float>> {
    if (!sameKind) return a.take(maxCount)
    val out = a.take(maxCount).toMutableList()
    for (vec in b) {
        if (out.size >= maxCount) break
        if (out.all { it.size == vec.size && cosineLists(it, vec) < 0.90f }) {
            out.add(vec)
        }
    }
    return out
}

internal fun averageNormalized(a: List<Float>, b: List<Float>): List<Float> {
    val out = FloatArray(a.size) { i -> (a[i] + b[i]) * 0.5f }
    normalizeInPlace(out)
    return out.toList()
}

internal fun cosineLists(a: List<Float>, b: List<Float>): Float {
    var dot = 0f
    for (i in a.indices) dot += a[i] * b[i]
    return dot
}

internal fun normalizeInPlace(v: FloatArray) {
    var sumSq = 0f
    for (x in v) sumSq += x * x
    val norm = sqrt(sumSq.toDouble()).toFloat()
    if (norm > 1e-6f) {
        for (i in v.indices) v[i] /= norm
    }
}
