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
    fun `launcher entries keep their names so home screen icons survive updates`() {
        fun alias(icon: PiksAppIcon, theme: PiksAppIconTheme) = PiksAppIconChoice(icon, theme).launcherAlias
        assertEquals("MainActivity", alias(blue, PiksAppIconTheme.AUTO))
        assertEquals("AppIconBlueLight", alias(blue, PiksAppIconTheme.LIGHT))
        assertEquals("AppIconCoral", alias(coral, PiksAppIconTheme.AUTO))
        assertEquals("AppIconCoralDark", alias(coral, PiksAppIconTheme.DARK))
    }

    @Test
    fun `finds the choice behind the launcher entry that is on`() {
        for (choice in PiksAppIcons.choices) {
            assertEquals(choice, PiksAppIcons.choiceForAlias("com.piks.android.${choice.launcherAlias}"))
        }
        assertEquals(PiksAppIcons.defaultChoice, PiksAppIcons.choiceForAlias("com.piks.android.Gone"))
        assertEquals(PiksAppIcons.defaultChoice, PiksAppIcons.choiceForAlias(null))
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
    fun `colors are hidden on self-hosted servers except for admins`() {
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
    fun `every choice has its launcher entry and only the default one starts enabled`() {
        val manifest = File("src/main/AndroidManifest.xml").readText()
        val entries = Regex("<activity-alias(.*?)</activity-alias>", RegexOption.DOT_MATCHES_ALL).findAll(manifest)
            .map { it.groupValues[1] }
            .filter { "android.intent.category.LAUNCHER" in it }
            .associate { attribute(it, "name") to listOf(attribute(it, "enabled"), attribute(it, "icon")) }
        assertEquals(
            PiksAppIcons.choices.associate { choice ->
                val name = if (choice.icon == blue && choice.theme == PiksAppIconTheme.AUTO) "" else "_${choice.icon.id}"
                val look = if (choice.theme == PiksAppIconTheme.AUTO) "" else "_${choice.theme.label.lowercase()}"
                ".${choice.launcherAlias}" to
                    listOf((choice == PiksAppIcons.defaultChoice).toString(), "@mipmap/ic_launcher$name$look")
            },
            entries,
        )
        assertEquals(PiksAppIcons.choices.size, Regex("android.intent.category.LAUNCHER").findAll(manifest).count())
    }

    @Test
    fun `launcher icons have the same colors as the dialog`() {
        val colors = Regex("<color name=\"app_icon_(\\w+)\">#(\\w{6})</color>")
            .findAll(File("src/main/res/values/app_icon_colors.xml").readText())
            .associate { it.groupValues[1] to (0xFF000000 or it.groupValues[2].toLong(16)) }
        assertEquals(
            PiksAppIcons.all.flatMap { listOf("${it.id}_light" to it.lightGround, "${it.id}_dark" to it.darkGround) }.toMap(),
            colors,
        )
    }

    private fun attribute(tag: String, name: String) =
        Regex("android:$name=\"([^\"]*)\"").find(tag)?.groupValues?.get(1)
}
