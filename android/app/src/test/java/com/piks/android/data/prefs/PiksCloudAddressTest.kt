package com.piks.android.data.prefs

import android.app.Application
import androidx.datastore.preferences.core.PreferenceDataStoreFactory
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.preferencesDataStoreFile
import com.piks.android.data.api.SessionCookieJar
import com.piks.android.data.api.StoredCookie
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

/** People who used Piks before its address changed, and then update the app. */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], application = Application::class)
class PiksCloudAddressTest {
    private val old = "https://piks.doomtrain.org"
    private val today = "https://piks.doomlabs.cc"

    private fun cookie(domain: String, value: String, expiresAt: Long = 2_000) =
        StoredCookie("piks_session", value, expiresAt, domain, "/", secure = true, httpOnly = true, hostOnly = true)

    @Test
    fun theOldAddressIsPiksCloudAndOtherServersAreLeftAlone() {
        for (saved in listOf(old, "$old/", "http://piks.doomtrain.org", "Piks.Doomtrain.org")) {
            assertEquals(today, SettingsStore.normalizeServerUrl(saved))
            assertTrue(SettingsStore.isCloudServerUrl(saved))
        }
        for (own in listOf("https://photos.example.com", "https://my.piks.doomtrain.org", "http://10.0.0.5:8080")) {
            assertEquals(own, SettingsStore.normalizeServerUrl(own))
        }
    }

    @Test
    fun whatThePhoneSavedStillBelongsToTheSameAccount() = runBlocking {
        val context = RuntimeEnvironment.getApplication()
        val serverUrl = stringPreferencesKey("server_url")
        val writer = Job()
        PreferenceDataStoreFactory.create(scope = CoroutineScope(Dispatchers.IO + writer)) {
            context.preferencesDataStoreFile("piks_settings")
        }.edit {
            it[serverUrl] = old
            it[stringPreferencesKey("onboarded_accounts")] = "$old|u1"
            it[stringPreferencesKey("cached_user_profile_server")] = old
            it[stringPreferencesKey("cached_user_profile_json")] =
                """{"id":"u1","username":"ana","displayName":"Ana","role":"user"}"""
        }
        writer.cancelAndJoin()

        val store = SettingsStore(context)
        assertEquals(today, store.getServerUrl())
        assertEquals("ana", store.getCachedUserProfile(today)?.username)
        assertTrue(store.hasCompletedOnboarding("$today|u1"))
        assertEquals("$today|u1", SettingsStore.normalizeAccountKey("$old|u1"))

        assertTrue(store.moveToCurrentCloudAddress())
        assertFalse("Only the first start moves", store.moveToCurrentCloudAddress())
        assertEquals(today, store.getServerUrl())
    }

    @Test
    fun theSignInCarriesOverUnlessThereIsANewerOne() {
        fun signIns(vararg stored: StoredCookie) =
            SessionCookieJar.usableCookies(stored.toList(), now = 1_000).values.map { "${it.domain} ${it.value}" }

        val before = cookie("piks.doomtrain.org", "before")
        val after = cookie("piks.doomlabs.cc", "after")
        assertEquals(listOf("piks.doomlabs.cc before"), signIns(before))
        assertEquals(listOf("piks.doomlabs.cc after"), signIns(before, after))
        assertEquals(listOf("piks.doomlabs.cc after"), signIns(after, before))
        assertEquals(listOf("photos.example.com own"), signIns(cookie("photos.example.com", "own")))
        assertTrue(signIns(cookie("piks.doomtrain.org", "expired", expiresAt = 1_000)).isEmpty())
    }
}
