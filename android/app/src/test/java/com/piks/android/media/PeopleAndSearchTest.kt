package com.piks.android.media

import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test

class PeopleAndSearchTest {

    private fun person(
        id: String,
        name: String = "",
        media: List<String>,
        crop: String = "/crops/cover_$id.jpg",
        vec: List<Float> = listOf(1f, 0f),
        customCover: Boolean = false,
        coverMediaId: String? = null,
        rejected: List<String> = emptyList(),
    ) = PersonCluster(
        id = id,
        name = name,
        cropPath = crop,
        mediaIds = media,
        embedding = vec,
        exemplars = listOf(vec),
        customCover = customCover,
        faceKeys = media.map { "$it@1_1" },
        rejectedMediaIds = rejected,
        coverMediaId = coverMediaId,
    )

    // --- Media availability ---

    @Test
    fun trashedMediaIsHiddenAndComesBackOnRestore() {
        val trashed = MediaAvailabilityLedger().markTrashed(listOf("a", "b"))
        assertEquals(listOf("c"), trashed.live(listOf("a", "b", "c")))
        assertSame(trashed, trashed.markTrashed(listOf("a")))

        val restored = trashed.markRestored(listOf("a"))
        assertEquals(listOf("a", "c"), restored.live(listOf("a", "b", "c")))
        assertSame(restored, restored.markRestored(listOf("a")))
    }

    @Test
    fun purgedMediaNeverComesBack() {
        val ledger = MediaAvailabilityLedger().markTrashed(listOf("a")).markPurged(listOf("a"))
        assertSame(ledger, ledger.markPurged(listOf("a")))
        assertSame(ledger, ledger.markRestored(listOf("a")))
        assertSame(ledger, ledger.markTrashed(listOf("a")))
        assertFalse(ledger.isLive("a"))
        assertTrue(ledger.trashed.isEmpty())
        // An older synced People copy still listing the photo must not bring it back
        assertEquals(listOf("b"), ledger.withoutPurged(listOf("a", "b")))
    }

    @Test
    fun ledgerSurvivesEncodingAndMerging() {
        val ledger = MediaAvailabilityLedger(trashed = setOf("t1", "t2"), purged = setOf("p1"))
        assertEquals(ledger, Json.decodeFromString<MediaAvailabilityLedger>(Json.encodeToString(ledger)))
        assertEquals(
            MediaAvailabilityLedger(trashed = setOf("t2"), purged = setOf("p1", "t1")),
            ledger.mergedWith(MediaAvailabilityLedger(purged = setOf("t1"))),
        )
    }

    // --- What People shows after a delete ---

    @Test
    fun namedPersonDisappearsWithTheirLastPhotoAndReturnsWithTheirName() {
        val anna = person("p1", name = "Anna", media = listOf("a", "b"))
        val oneLeft = MediaAvailabilityLedger().markTrashed(listOf("a"))
        assertEquals(1, anna.visible(oneLeft, coverMissing = false)?.photoCount)

        val noneLeft = oneLeft.markTrashed(listOf("b"))
        assertNull(anna.visible(noneLeft, coverMissing = false))

        val back = anna.visible(noneLeft.markRestored(listOf("a", "b")), coverMissing = false)
        assertEquals("Anna", back?.name)
        assertEquals(2, back?.photoCount)
    }

    @Test
    fun coverNeverComesFromADeletedPhoto() {
        val ledger = MediaAvailabilityLedger().markTrashed(listOf("a"))
        val p = person("p1", media = listOf("a", "b"), crop = "/crops/main.jpg", coverMediaId = "a")
        assertTrue(p.needsReplacementCover(ledger))
        assertEquals("", p.visible(ledger, coverMissing = true)?.cropPath)

        val withAlt = p.copy(altCropPath = "/crops/alt.jpg", altCoverMediaId = "b")
        assertFalse(withAlt.needsReplacementCover(ledger))
        assertEquals("/crops/alt.jpg", withAlt.visible(ledger, coverMissing = false)?.cropPath)
        // Restoring the photo brings the original cover back
        assertEquals("/crops/main.jpg", withAlt.visible(MediaAvailabilityLedger(), coverMissing = false)?.cropPath)
    }

    @Test
    fun permanentDeleteForgetsPhotosFacesAndCover() {
        val ledger = MediaAvailabilityLedger().markPurged(listOf("a"))
        val p = person("p1", name = "Anna", media = listOf("a", "b"), customCover = true, coverMediaId = "a", rejected = listOf("a", "z"))
        val left = p.withoutDeleted(setOf("a"), ledger)!!
        assertEquals(listOf("b"), left.mediaIds)
        assertEquals(listOf("b@1_1"), left.faceKeys)
        assertEquals(listOf("z"), left.rejectedMediaIds)
        assertTrue(left.needsReplacementCover(ledger))

        val promoted = p.copy(altCropPath = "/crops/alt.jpg", altCoverMediaId = "b").withoutDeleted(setOf("a"), ledger)!!
        assertEquals("/crops/alt.jpg", promoted.cropPath)
        assertEquals("b", promoted.coverMediaId)
        assertFalse(promoted.needsReplacementCover(ledger))

        assertNull(person("p2", name = "Ben", media = listOf("a")).withoutDeleted(setOf("a"), ledger))
        val untouched = person("p3", media = listOf("x"))
        assertSame(untouched, untouched.withoutDeleted(setOf("a"), ledger))
    }

    @Test
    fun coverOriginIsReadFromCropFilename() {
        val first = "0f8fad5b-d9cb-469f-a165-70867728950e"
        val second = "7c9e6679-7425-40de-944b-e07fc1f90ae7"
        val ids = listOf(first, second)
        assertEquals(second, PersonCoverPolicy.originMediaId("face_${second.take(12)}_0_a1b2c3.jpg", ids))
        assertEquals(first, PersonCoverPolicy.originMediaId("fix_${first.take(12)}_1700000000000.jpg", ids))
        assertNull(PersonCoverPolicy.originMediaId("cover_person_1_1700000000000.jpg", ids))
        assertNull(PersonCoverPolicy.originMediaId("face_ffffffff-fff_0_a1b2c3.jpg", ids))
    }

    @Test
    fun coverWithUnknownSourceIsKeptOnlyWhenPickedByHand() {
        val ledger = MediaAvailabilityLedger().markTrashed(listOf("a"))
        assertTrue(PersonCoverPolicy.canShowMainCover(null, customCover = true, mediaIds = listOf("a", "b"), ledger = ledger))
        assertFalse(PersonCoverPolicy.canShowMainCover(null, customCover = false, mediaIds = listOf("a", "b"), ledger = ledger))
        assertTrue(PersonCoverPolicy.canShowMainCover(null, customCover = false, mediaIds = listOf("b"), ledger = ledger))
    }

    // --- Pull-to-refresh regrouping ---

    @Test
    fun refreshJoinsLookalikeUnnamedGroupsButNeverNamedOnes() {
        val people = listOf(
            person("named", name = "Anna", media = listOf("n1")),
            person("u1", media = listOf("a", "b")),
            person("u2", media = listOf("c")),
            person("other", media = listOf("d"), vec = listOf(0f, 1f)),
        )
        assertEquals(listOf(JoinStep(keepId = "u1", joinId = "u2")), PeopleGrouping.planUnnamedJoins(people) { 0.8f })
    }

    @Test
    fun refreshKeepsPeopleInTheSamePhotoApart() {
        val twins = listOf(person("u1", media = listOf("a", "b")), person("u2", media = listOf("b")))
        assertTrue(PeopleGrouping.planUnnamedJoins(twins) { 0.8f }.isEmpty())
        // Joining u1 with u3 puts them in photo "c", so u4 (also in "c") must stay separate
        val chain = listOf(
            person("u1", media = listOf("a", "b")),
            person("u3", media = listOf("c")),
            person("u4", media = listOf("c")),
        )
        assertEquals(1, PeopleGrouping.planUnnamedJoins(chain) { 0.8f }.size)
    }

    // --- Search ranking ---

    @Test
    fun resultsAreOrderedByTierThenSimilarity() {
        fun r(name: String, tier: SearchRelevance.Tier, sim: Float? = null) = RankedResult(name, SearchRelevance(tier, similarity = sim))
        val ranked = SearchRanker.rank(
            listOf(
                r("locked", SearchRelevance.Tier.UNVERIFIED),
                r("visualLow", SearchRelevance.Tier.VISUAL, 0.19f),
                r("partialName", SearchRelevance.Tier.PARTIAL_DETAILS, 0.24f),
                r("visualHigh", SearchRelevance.Tier.VISUAL, 0.27f),
                r("tag", SearchRelevance.Tier.DETAILS),
                r("words", SearchRelevance.Tier.TEXT_WORDS, 0.22f),
                r("phrase", SearchRelevance.Tier.TEXT_PHRASE, 0.12f),
                r("personNew", SearchRelevance.Tier.PERSON, 0.10f),
                r("personOld", SearchRelevance.Tier.PERSON, 0.30f),
            ),
        )
        assertEquals(
            listOf("personNew", "personOld", "phrase", "words", "tag", "visualHigh", "visualLow", "partialName", "locked"),
            ranked.map { it.element },
        )
    }

    @Test
    fun badgeShowsTheScoreOnlyForVisualMatches() {
        assertEquals("27%", SearchRelevance(SearchRelevance.Tier.VISUAL, similarity = 0.274f).badgeText)
        assertEquals("Person", SearchRelevance(SearchRelevance.Tier.PERSON, similarity = 0.2f).badgeText)
        assertEquals("Text", SearchRelevance(SearchRelevance.Tier.TEXT_PHRASE, similarity = 0.2f).badgeText)
        assertEquals("Tag", SearchRelevance(SearchRelevance.Tier.DETAILS, SearchRelevance.Field.TAG).badgeText)
        assertEquals("Details", SearchRelevance(SearchRelevance.Tier.PARTIAL_DETAILS).badgeText)
        assertNull(SearchRelevance(SearchRelevance.Tier.UNVERIFIED).badgeText)
    }

    @Test
    fun wholeWordDetailsOutrankPartialOnes() {
        val details = SearchRelevance.Tier.DETAILS
        val partial = SearchRelevance.Tier.PARTIAL_DETAILS
        assertEquals(SearchRelevance(details, SearchRelevance.Field.TAG), SearchableDetails(tags = listOf("Cat")).relevance("cat"))
        assertEquals(SearchRelevance(partial, SearchRelevance.Field.FILENAME), SearchableDetails(filename = "vacation.jpg").relevance("cat"))
        assertEquals(
            SearchRelevance(details, SearchRelevance.Field.FILENAME),
            SearchableDetails(tags = listOf("vacation"), filename = "cat.jpg").relevance("cat"),
        )
        assertEquals(
            SearchRelevance(partial, SearchRelevance.Field.CAMERA, 0.2f),
            SearchableDetails(camera = listOf("Canon", "EOS R6")).relevance("canon", 0.2f),
        )
        assertNull(SearchableDetails(tags = listOf("dog"), filename = "a.jpg").relevance("cat"))
        assertNull(SearchableDetails(tags = listOf("dog")).relevance("  "))
    }

    @Test
    fun fileNumbersMatchWhileStillTyping() {
        val item = SearchableDetails(filename = "IMG_1234.HEIC")
        for (q in listOf("IMG_1234", "img_12", "1234", "IMG_1234.HEIC")) {
            assertEquals(q, SearchRelevance(SearchRelevance.Tier.DETAILS, SearchRelevance.Field.FILENAME), item.relevance(q))
        }
        assertEquals(SearchRelevance(SearchRelevance.Tier.PARTIAL_DETAILS, SearchRelevance.Field.FILENAME), item.relevance("234"))
    }
}
