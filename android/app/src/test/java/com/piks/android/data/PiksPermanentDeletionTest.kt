package com.piks.android.data

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class PiksPermanentDeletionTest {
    @Test
    fun `accepts the word in any case and with spaces around it`() {
        for (input in listOf("delete", "DELETE", "Delete", "  delete ", "delete\n")) {
            assertTrue(input, PiksPermanentDeletion.isConfirmed(input))
        }
    }

    @Test
    fun `rejects everything else`() {
        for (input in listOf("", " ", "delet", "deleted", "de lete", "delete forever", "yes")) {
            assertFalse(input, PiksPermanentDeletion.isConfirmed(input))
        }
    }

    @Test
    fun `says how many items go`() {
        assertEquals("12 items will be deleted forever. This can't be undone.", PiksPermanentDeletion.message(12))
        assertEquals("1 item will be deleted forever. This can't be undone.", PiksPermanentDeletion.message(1))
        assertEquals(
            "12 items (48 MB) will be deleted forever. This can't be undone.",
            PiksPermanentDeletion.message(12, "48 MB"),
        )
        assertEquals(
            "Everything in Trash will be deleted forever. This can't be undone.",
            PiksPermanentDeletion.message(0),
        )
    }
}
