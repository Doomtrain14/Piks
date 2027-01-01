package com.piks.android.data

/** One color of the Piks app icon: the same mark on a different solid ground. */
data class PiksAppIcon(
    val id: String,
    val name: String,
    /** Ground color (ARGB). Launchers don't reliably follow dark mode, so Android has one per icon. */
    val ground: Long,
    /** Class name of the launcher entry in the manifest, relative to the app's package. */
    val launcherAlias: String,
)

/** The app icon colors and who may pick them. Keep in step with `PiksAppIcons` in PiksCore (iOS). */
object PiksAppIcons {
    /** Keeps the component name that home screens already point to. */
    val default = PiksAppIcon("blue", "Piks blue", 0xFF3F7BF2, "MainActivity")

    val all: List<PiksAppIcon> = listOf(
        default,
        PiksAppIcon("blush", "Blush", 0xFFE5628A, "AppIconBlush"),
        PiksAppIcon("coral", "Coral", 0xFFEA6130, "AppIconCoral"),
        PiksAppIcon("crimson", "Crimson", 0xFFA5142F, "AppIconCrimson"),
        PiksAppIcon("violet", "Violet", 0xFF7A55E0, "AppIconViolet"),
        PiksAppIcon("green", "Green", 0xFF1E8757, "AppIconGreen"),
        PiksAppIcon("amber", "Amber", 0xFFCC7D00, "AppIconAmber"),
        PiksAppIcon("ink", "Ink", 0xFF1E2030, "AppIconInk"),
    )

    /**
     * Colors to list in Settings; an empty list hides the picker. Self-hosted servers have no plans to buy, so people
     * there only see it when they still have a color from elsewhere, to be able to go back to the default.
     */
    fun listed(current: PiksAppIcon, isCloudServer: Boolean, isAdmin: Boolean): List<PiksAppIcon> = when {
        isCloudServer || isAdmin -> all
        current == default -> emptyList()
        else -> listOf(default, current)
    }

    /** Colors come with any paid plan. Everyone may use the default and keep the icon they already have. */
    fun isLocked(icon: PiksAppIcon, current: PiksAppIcon, tier: String, isAdmin: Boolean): Boolean =
        icon != default && icon != current && !isAdmin && PiksCloudPlans.forTier(tier) == null
}
