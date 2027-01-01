package com.piks.android.data

import android.app.Activity
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.os.Build
import android.util.Log

/** Changes the launcher icon by turning on exactly one of the launcher entries in the manifest. */
object AppIconSwitcher {
    /** Not a launcher entry; see the manifest. */
    private const val LOADED_IN_DARK_MODE = "AppIconLoadedInDarkMode"

    /** The icon the system shows right now. */
    fun current(context: Context): PiksAppIconChoice = PiksAppIcons.choiceForAlias(
        context.packageManager.getLaunchIntentForPackage(context.packageName)?.component?.className,
    )

    /** Returns false when the system refused; the old icon then stays. */
    fun select(context: Context, choice: PiksAppIconChoice): Boolean = try {
        // Android closes an app that was opened through an entry that gets turned off. Starting our singleTask activity
        // again doesn't restart it: with relinquishTaskIdentity (see the manifest) it only ties the open app to the
        // activity itself, which is never turned off.
        if (context is Activity) context.startActivity(Intent(context, context.javaClass))

        // The new entry goes first, so there is never a moment without one
        val changes = (listOf(choice) + (PiksAppIcons.choices - choice)).map {
            component(context, it.launcherAlias) to stateOf(it, selected = it == choice)
        } + (component(context, LOADED_IN_DARK_MODE) to loadedState(isDarkMode(context)))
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
        current(context) == choice
    } catch (e: RuntimeException) {
        Log.w("AppIconSwitcher", "Could not switch the app icon to ${choice.launcherAlias}", e)
        false
    }

    /**
     * Launchers keep showing the icon they once loaded, so after the phone's dark mode changed this makes them load an
     * Auto icon again. The launcher entry itself stays as it is, so the icon keeps its place on the home screen.
     */
    fun reloadAfterDarkModeChange(context: Context) {
        try {
            val dark = isDarkMode(context)
            val marker = component(context, LOADED_IN_DARK_MODE)
            val pm = context.packageManager
            if (pm.getComponentEnabledSetting(marker) == loadedState(dark)) return
            if (current(context).theme != PiksAppIconTheme.AUTO) return
            pm.setComponentEnabledSetting(marker, loadedState(dark), PackageManager.DONT_KILL_APP)
        } catch (e: RuntimeException) {
            Log.w("AppIconSwitcher", "Could not reload the app icon", e)
        }
    }

    private fun isDarkMode(context: Context): Boolean =
        context.applicationContext.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK ==
            Configuration.UI_MODE_NIGHT_YES

    private fun loadedState(dark: Boolean): Int =
        if (dark) PackageManager.COMPONENT_ENABLED_STATE_ENABLED else PackageManager.COMPONENT_ENABLED_STATE_DEFAULT

    /** The manifest turns on only the default entry, so that is what "default" means for each of them. */
    private fun stateOf(choice: PiksAppIconChoice, selected: Boolean): Int = when {
        selected == (choice == PiksAppIcons.defaultChoice) -> PackageManager.COMPONENT_ENABLED_STATE_DEFAULT
        selected -> PackageManager.COMPONENT_ENABLED_STATE_ENABLED
        else -> PackageManager.COMPONENT_ENABLED_STATE_DISABLED
    }

    private fun component(context: Context, alias: String) = ComponentName(context.packageName, "com.piks.android.$alias")
}
