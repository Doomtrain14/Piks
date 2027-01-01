package com.piks.android.data.prefs

/** The switch for signing in to a person's own Piks server. Off for now, so new sign-ins always use Piks Cloud. */
object SelfHosting {
    /** True brings back the choice and the address field on the sign-in screen. */
    val OFFERED = false

    /**
     * Where a sign-in goes. While the choice is off that is Piks Cloud, or the server this app already used: sessions end
     * after a while, and people with their own server must be able to sign in to it again.
     */
    fun signInServer(requested: String, saved: String, offered: Boolean = OFFERED): String {
        val url = SettingsStore.normalizeServerUrl(requested)
        val isSaved = url.isNotBlank() && url == SettingsStore.normalizeServerUrl(saved)
        return if (offered || isSaved) url else SettingsStore.defaultCloudUrl
    }
}
