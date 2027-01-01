package com.piks.android.data.prefs

import org.junit.Assert.assertEquals
import org.junit.Test

class PeopleGridColumnsTest {
    @Test
    fun `stored sizes stay between 2 and 5`() {
        assertEquals(listOf(2, 2, 3, 4, 5, 5), listOf(0, 2, 3, 4, 5, 9).map(SettingsStore::clampPeopleGridColumns))
    }

    @Test
    fun `the button reaches every size and starts over`() {
        val sizes = generateSequence(SettingsStore.DEFAULT_PEOPLE_GRID_COLUMNS, SettingsStore::nextPeopleGridColumns)
        assertEquals(listOf(3, 4, 5, 2, 3), sizes.take(5).toList())
    }
}
