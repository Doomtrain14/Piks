package com.piks.android.data

import android.app.Activity
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.util.Log

/** Changes the launcher icon by turning on exactly one of the launcher entries in the manifest. */
object AppIconSwitcher {
    /** The icon the system shows right now. */
    fun current(context: Context): PiksAppIcon = PiksAppIcons.all.firstOrNull { icon ->
        icon != PiksAppIcons.default &&
            context.packageManager.getComponentEnabledSetting(component(context, icon)) ==
            PackageManager.COMPONENT_ENABLED_STATE_ENABLED
    } ?: PiksAppIcons.default

    /** Returns false when the system refused; the old icon then stays. */
    fun select(context: Context, icon: PiksAppIcon): Boolean = try {
        // Android closes an app that was opened through an entry that gets turned off. Starting our singleTask activity
        // again doesn't restart it: with relinquishTaskIdentity (see the manifest) it only ties the open app to the
        // activity itself, which is never turned off.
        if (context is Activity) context.startActivity(Intent(context, context.javaClass))

        // The new entry goes first, so there is never a moment without one
        val changes = (listOf(icon) + (PiksAppIcons.all - icon)).map { component(context, it) to stateOf(it, selected = it == icon) }
        val pm = context.packageManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.setComponentEnabledSettings(
                changes.map { (component, state) ->
                    PackageManager.ComponentEnabledSetting(component, state, PackageManager.DONT_KILL_APP)
                },
            )
        } else {
            changes.forEach { (component, state) ->
                pm.setComponentEnabledSetting(component, state, PackageManager.DONT_KILL_APP)
            }
        }
        current(context) == icon
    } catch (e: RuntimeException) {
        Log.w("AppIconSwitcher", "Could not switch the app icon to ${icon.id}", e)
        false
    }

    /** The manifest turns on only the default entry, so that is what "default" means for each of them. */
    private fun stateOf(icon: PiksAppIcon, selected: Boolean): Int = when {
        selected == (icon == PiksAppIcons.default) -> PackageManager.COMPONENT_ENABLED_STATE_DEFAULT
        selected -> PackageManager.COMPONENT_ENABLED_STATE_ENABLED
        else -> PackageManager.COMPONENT_ENABLED_STATE_DISABLED
    }

    private fun component(context: Context, icon: PiksAppIcon) =
        ComponentName(context.packageName, "com.piks.android.${icon.launcherAlias}")
}
