package com.piks.android.data

/** One color of the Piks app icon: the white mark on a solid ground, or the dark mark on a lighter one. */
data class PiksAppIcon(
    val id: String,
    val name: String,
    /** Under the white mark (ARGB). The launcher icons have the same colors in `app_icon_colors.xml`. */
    val lightGround: Long,
    /** Under the dark mark (ARGB). */
    val darkGround: Long,
)

enum class PiksAppIconTheme(val label: String) {
    /** Follows the phone's dark mode. */
    AUTO("Auto"),
    LIGHT("Light"),
    DARK("Dark"),
}

/** What people pick: a color and a theme. Every combination has its own launcher entry in the manifest. */
data class PiksAppIconChoice(val icon: PiksAppIcon, val theme: PiksAppIconTheme) {
    /** Class name of the launcher entry, relative to the app's package. */
    val launcherAlias: String
        get() {
            // Home screens have pointed to this name since the first release
            if (this == PiksAppIcons.defaultChoice) return "MainActivity"
            val suffix = if (theme == PiksAppIconTheme.AUTO) "" else theme.label
            return "AppIcon${icon.id.replaceFirstChar(Char::uppercase)}$suffix"
        }
}

/** The app icons and who may pick them. Keep in step with `PiksAppIcons` in PiksCore (iOS). */
object PiksAppIcons {
    val default = PiksAppIcon("blue", "Piks blue", 0xFF3F7BF2, 0xFF6BA0FF)

    val all: List<PiksAppIcon> = listOf(
        default,
        PiksAppIcon("blush", "Blush", 0xFFE5628A, 0xFFF8B4C2),
        PiksAppIcon("coral", "Coral", 0xFFEA6130, 0xFFFF9A76),
        PiksAppIcon("crimson", "Crimson", 0xFFA5142F, 0xFFE8485F),
        PiksAppIcon("violet", "Violet", 0xFF7A55E0, 0xFFAD94FF),
        PiksAppIcon("green", "Green", 0xFF1E8757, 0xFF55C48D),
        PiksAppIcon("amber", "Amber", 0xFFCC7D00, 0xFFFFBC2E),
        PiksAppIcon("ink", "Ink", 0xFF1E2030, 0xFF9AA1B9),
    )

    val defaultChoice = PiksAppIconChoice(default, PiksAppIconTheme.AUTO)

    val choices: List<PiksAppIconChoice> =
        all.flatMap { icon -> PiksAppIconTheme.entries.map { PiksAppIconChoice(icon, it) } }

    /** The choice behind a launcher entry's class name, with or without the package. */
    fun choiceForAlias(className: String?): PiksAppIconChoice =
        choices.firstOrNull { it.launcherAlias == className?.substringAfterLast('.') } ?: defaultChoice

    /**
     * Colors to list in the app icon dialog; an empty list hides them. Self-hosted servers have no plans to buy, so
     * people there only see them when they still have a color from elsewhere, to be able to go back to the default.
     */
    fun listed(current: PiksAppIcon, isCloudServer: Boolean, isAdmin: Boolean): List<PiksAppIcon> = when {
        isCloudServer || isAdmin -> all
        current == default -> emptyList()
        else -> listOf(default, current)
    }

    /**
     * Colors come with any paid plan. Everyone may use the default and keep the color they already have. Themes are
     * never locked.
     */
    fun isLocked(icon: PiksAppIcon, current: PiksAppIcon, tier: String, isAdmin: Boolean): Boolean =
        icon != default && icon != current && !isAdmin && PiksCloudPlans.forTier(tier) == null
}
