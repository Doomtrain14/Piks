package com.piks.android.data

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

class PiksAppIconsTest {
    private val blue = PiksAppIcons.default
    private val coral = PiksAppIcons.all.first { it.id == "coral" }

    private fun locked(tier: String, current: PiksAppIcon = blue, isAdmin: Boolean = false) =
        PiksAppIcons.all.filter { PiksAppIcons.isLocked(it, current, tier, isAdmin) }.map { it.id }

    @Test
    fun `lists the eight colors with blue as the default`() {
        assertEquals(
            listOf("Piks blue", "Blush", "Coral", "Crimson", "Violet", "Green", "Amber", "Ink"),
            PiksAppIcons.all.map { it.name },
        )
        assertEquals("blue", blue.id)
        assertEquals(blue, PiksAppIcons.all.first())
    }

    @Test
    fun `any paid plan unlocks every color`() {
        for (plan in PiksCloudPlans.paid) assertEquals(plan.id, emptyList<String>(), locked(plan.id))
        assertEquals(emptyList<String>(), locked("PRO"))
    }

    @Test
    fun `admins get every color`() {
        assertEquals(emptyList<String>(), locked("free", isAdmin = true))
    }

    @Test
    fun `free and unknown tiers only get the default`() {
        val others = PiksAppIcons.all.map { it.id } - "blue"
        assertEquals(others, locked("free"))
        assertEquals(others, locked("enterprise"))
    }

    @Test
    fun `an ended plan keeps the current color and can go back to the default`() {
        val locked = locked("free", current = coral)
        assertFalse("coral" in locked)
        assertFalse("blue" in locked)
        assertEquals(6, locked.size)
    }

    @Test
    fun `the picker is hidden on self-hosted servers except for admins`() {
        assertEquals(PiksAppIcons.all, PiksAppIcons.listed(blue, isCloudServer = true, isAdmin = false))
        assertEquals(PiksAppIcons.all, PiksAppIcons.listed(blue, isCloudServer = false, isAdmin = true))
        assertEquals(emptyList<PiksAppIcon>(), PiksAppIcons.listed(blue, isCloudServer = false, isAdmin = false))
    }

    @Test
    fun `a leftover color on a self-hosted server can still be reset`() {
        val listed = PiksAppIcons.listed(coral, isCloudServer = false, isAdmin = false)
        assertEquals(listOf(blue, coral), listed)
        assertTrue(listed.none { PiksAppIcons.isLocked(it, coral, "free", isAdmin = false) })
    }

    @Test
    fun `every color has its launcher entry and only the default one starts enabled`() {
        val manifest = File("src/main/AndroidManifest.xml").readText()
        val entries = Regex("<activity-alias(.*?)>", RegexOption.DOT_MATCHES_ALL).findAll(manifest).associate { match ->
            fun attribute(name: String) = Regex("android:$name=\"([^\"]*)\"").find(match.groupValues[1])?.groupValues?.get(1)
            attribute("name") to attribute("enabled")
        }
        assertEquals(
            PiksAppIcons.all.associate { ".${it.launcherAlias}" to (it == blue).toString() },
            entries,
        )
        assertEquals(PiksAppIcons.all.size, Regex("android.intent.category.LAUNCHER").findAll(manifest).count())
    }
}
