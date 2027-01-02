package com.piks.android.data.prefs

/**
 * Hosts Piks Cloud used before. Phones keep the address they first connected to, so an old one has to lead to the current
 * one. Otherwise people who update lose their sign-in, and the app takes their account for a different one.
 */
object PiksCloudAddress {
    private val MOVED = mapOf("piks.doomtrain.org" to "piks.doomlabs.cc")

    /** [normalizedUrl], or today's address when it is one Piks Cloud no longer uses. */
    fun current(normalizedUrl: String): String {
        val host = MOVED[normalizedUrl.substringAfter("://")] ?: return normalizedUrl
        return "https://$host"
    }

    fun currentHost(host: String): String = MOVED[host.lowercase()] ?: host
}
