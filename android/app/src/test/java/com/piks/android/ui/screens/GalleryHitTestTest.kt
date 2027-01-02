package com.piks.android.ui.screens

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class GalleryHitTestTest {
    private val items = listOf(
        GridItemHitBox(key = "day-2027-01-02", left = 0, top = 0, width = 900, height = 80),
        GridItemHitBox(key = "p1", left = 0, top = 90, width = 290, height = 290),
        GridItemHitBox(key = "p2", left = 300, top = 90, width = 290, height = 290),
        GridItemHitBox(key = "p3", left = 0, top = 390, width = 290, height = 290),
        GridItemHitBox(key = "p4", left = 300, top = 390, width = 290, height = 290),
    )
    private val indexById = mapOf("p1" to 0, "p2" to 1, "p3" to 2, "p4" to 3)

    @Test
    fun `selects pressed tile rather than row below when top content padding is present`() {
        val topBarPadding = 260
        val startPadding = 12

        // Finger presses center of p1 on screen: (12 + 145, 260 + 90 + 145) = (157, 495)
        // Without subtracting beforeContentPadding, y=495 would wrongly hit p3 (top=390..680).
        val hitP1 = resolveGridMediaIndexAt(
            posX = 157f,
            posY = 495f,
            startContentPadding = startPadding,
            beforeContentPadding = topBarPadding,
            visibleItems = items,
            mediaIndexById = indexById,
        )
        assertEquals(0, hitP1)

        // Finger presses center of p4 on screen: (12 + 445, 260 + 390 + 145) = (457, 795)
        val hitP4 = resolveGridMediaIndexAt(
            posX = 457f,
            posY = 795f,
            startContentPadding = startPadding,
            beforeContentPadding = topBarPadding,
            visibleItems = items,
            mediaIndexById = indexById,
        )
        assertEquals(3, hitP4)
    }

    @Test
    fun `returns null when pressing day header or outside media tiles`() {
        val hitHeader = resolveGridMediaIndexAt(
            posX = 150f,
            posY = 300f, // contentY = 40 -> inside day header (0..80)
            startContentPadding = 12,
            beforeContentPadding = 260,
            visibleItems = items,
            mediaIndexById = indexById,
        )
        assertNull(hitHeader)
    }
}
