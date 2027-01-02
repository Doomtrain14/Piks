package com.piks.android.ui.components

import androidx.compose.ui.geometry.Rect
import org.junit.Assert.assertEquals
import org.junit.Test

class ToastDistanceTest {
    private val page = Rect(0f, 0f, 400f, 800f)
    private val free = Rect(0f, 30f, 400f, 780f)

    private fun distance(
        atTop: Boolean = false,
        bars: List<Rect> = emptyList(),
        buttons: List<Rect> = emptyList(),
        page: Rect = this.page,
        free: Rect = this.free,
    ) = toastDistance(page, free, bars, buttons, height = 60f, atTop = atTop)

    private fun row(top: Float, bottom: Float) = Rect(0f, top, 400f, bottom)

    @Test
    fun staysOutsideSystemBarsKeyboardAndBars() {
        assertEquals(20f, distance(), 0f)
        assertEquals(30f, distance(atTop = true), 0f)
        assertEquals(300f, distance(free = free.copy(bottom = 500f)), 0f)
        // Selection bar on top of the bottom bar, and a header that matters only at the top
        val bars = listOf(row(700f, 800f), row(0f, 90f), row(600f, 690f))
        assertEquals(200f, distance(bars = bars), 0f)
        assertEquals(90f, distance(atTop = true, bars = bars), 0f)
    }

    @Test
    fun takesTheNearestSpotThatCoversNoButton() {
        assertEquals(110f, distance(buttons = listOf(row(690f, 740f))), 0f)
        assertEquals("Fits below this button", 20f, distance(buttons = listOf(row(600f, 715f))), 0f)
        assertEquals("No room between these two", 180f, distance(buttons = listOf(row(620f, 670f), row(690f, 740f))), 0f)
        assertEquals(150f, distance(atTop = true, bars = listOf(row(0f, 90f)), buttons = listOf(row(100f, 150f))), 0f)
    }

    @Test
    fun staysNearTheEdgeOfAPageFullOfButtons() {
        val buttons = List(12) { row(100f + it * 55f, 150f + it * 55f) }
        assertEquals(100f, distance(bars = listOf(row(700f, 800f)), buttons = buttons), 0f)
    }

    @Test
    fun staysOnScreenInAHalfOpenSheet() {
        assertEquals(220f, distance(page = Rect(0f, 400f, 400f, 1000f)), 0f)
    }
}
