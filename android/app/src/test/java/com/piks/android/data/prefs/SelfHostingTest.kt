package com.piks.android.data.prefs

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Test

class SelfHostingTest {
    private val cloud = SettingsStore.defaultCloudUrl
    private val own = "https://photos.example.com"

    @Test
    fun newSignInsAlwaysGoToPiksCloud() {
        assertFalse(SelfHosting.OFFERED)
        for (requested in listOf(cloud, own, "http://10.0.0.5:8080", "")) {
            for (saved in listOf("", cloud)) {
                assertEquals(cloud, SelfHosting.signInServer(requested, saved))
            }
        }
    }

    @Test
    fun peopleWithTheirOwnServerCanSignInToItAgain() {
        val lan = "http://10.0.0.5:8080"
        assertEquals(own, SelfHosting.signInServer("$own/", saved = own))
        assertEquals(lan, SelfHosting.signInServer(lan, saved = lan))
        assertEquals(cloud, SelfHosting.signInServer("https://other.example.com", saved = own))
        assertEquals(cloud, SelfHosting.signInServer(cloud, saved = own))
    }

    @Test
    fun theSwitchBringsTheChoiceBack() {
        assertEquals(own, SelfHosting.signInServer(own, saved = "", offered = true))
        assertEquals("", SelfHosting.signInServer("", saved = own, offered = true))
    }
}
