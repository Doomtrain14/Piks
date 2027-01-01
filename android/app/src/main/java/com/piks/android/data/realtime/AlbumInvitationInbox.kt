package com.piks.android.data.realtime

import com.piks.android.data.PiksAlbumSharing
import com.piks.android.data.api.AlbumInvitation
import com.piks.android.data.api.AlbumSummary
import com.piks.android.data.api.ApiException
import com.piks.android.data.api.PiksApiClient
import com.piks.android.data.api.RealtimeServerEvent
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import java.util.concurrent.atomic.AtomicInteger

/**
 * Invitations to other people's albums that wait for an answer. The screens, the live connection and the
 * background check all use this one list, so each invitation is announced once and disappears everywhere.
 */
class AlbumInvitationInbox(
    private val api: PiksApiClient,
    private val alerts: Alerts,
) {
    interface Alerts {
        /** Called for every invitation that is waiting; announces each one only once. */
        fun announce(invitation: AlbumInvitation)
        fun withdraw(invitationId: String)

        /** Removes what is still on display for invitations that no longer wait. */
        fun keepOnly(invitationIds: Set<String>)
    }

    private val _invitations = MutableStateFlow<List<AlbumInvitation>>(emptyList())
    val invitations: StateFlow<List<AlbumInvitation>> = _invitations.asStateFlow()

    /** Older servers don't know invitations, and asking them every time would be pointless. */
    @Volatile
    private var supported = false

    /** Goes up with every change, so an answer that was requested before the change doesn't undo it. */
    private val changes = AtomicInteger()

    /** Loads the list again. Returns false when it couldn't be loaded. */
    suspend fun refresh(): Boolean {
        repeat(3) {
            val before = changes.get()
            val loaded = try {
                api.listInvitations()
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                if (e is ApiException && e.status == 404) supported = false
                return false
            }
            if (!changes.compareAndSet(before, before + 1)) return@repeat
            supported = true
            _invitations.value = loaded
            alerts.keepOnly(loaded.mapTo(mutableSetOf()) { it.id })
            loaded.asReversed().forEach(alerts::announce)
            return true
        }
        return false
    }

    /** The regular check only brings a number. Null means that the server has no invitations. */
    suspend fun onPendingCount(count: Int?) {
        supported = count != null
        if (count != null && count != _invitations.value.size) refresh()
    }

    /** Events from before a reconnect are lost, so the list is loaded again. */
    suspend fun onConnected() {
        if (supported) refresh()
    }

    fun onEvent(event: RealtimeServerEvent) {
        when (event.type) {
            "invitation_received", "invitation_updated" -> {
                val invitation = event.invitation ?: return
                changes.incrementAndGet()
                supported = true
                _invitations.update { PiksAlbumSharing.withInvitation(it, invitation) }
                if (event.type == "invitation_received") alerts.announce(invitation)
            }
            "invitation_removed" -> remove(event.invitationId ?: return)
        }
    }

    suspend fun accept(id: String): AlbumSummary = answer(id) { api.acceptInvitation(id) }

    suspend fun decline(id: String) = answer(id) { api.declineInvitation(id) }

    private inline fun <T> answer(id: String, request: () -> T): T {
        val result = try {
            request()
        } catch (e: ApiException) {
            // Cancelled, or answered on another device
            if (e.code == "INVITATION_NOT_FOUND") remove(id)
            throw e
        }
        remove(id)
        return result
    }

    private fun remove(id: String) {
        changes.incrementAndGet()
        _invitations.update { list -> list.filterNot { it.id == id } }
        alerts.withdraw(id)
    }

    fun clear() {
        changes.incrementAndGet()
        supported = false
        _invitations.value = emptyList()
        alerts.keepOnly(emptySet())
    }
}
