package com.piks.android.data

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class PiksCloudPlansTest {
    private val gb = 1024L * 1024L * 1024L

    private fun offer(
        tier: String,
        isCloudServer: Boolean = true,
        isAdmin: Boolean = false,
        quotaBytes: Long = PiksCloudPlans.forTier(tier)?.storageBytes ?: gb,
        adminGrantedQuotaBytes: Long? = null,
        defaultFreeQuotaBytes: Long = gb,
    ): String? = PiksCloudPlans.storageOffer(
        tier = tier,
        isCloudServer = isCloudServer,
        isAdmin = isAdmin,
        quotaBytes = quotaBytes,
        adminGrantedQuotaBytes = adminGrantedQuotaBytes,
        defaultFreeQuotaBytes = defaultFreeQuotaBytes,
    )?.let { "${it.name} ${it.storageLabel} ${it.monthlyPrice}" }

    @Test
    fun offersTheNextPlanUp() {
        assertEquals("Starter 50 GB $1.99", offer("free"))
        assertEquals("Plus 100 GB $2.99", offer("starter"))
        assertEquals("Pro 250 GB $5.49", offer("plus"))
        assertEquals("Pro+ 500 GB $7.99", offer("pro"))
        assertEquals("Max 1 TB $10.99", offer("proplus"))
        assertNull(offer("max"))
    }

    @Test
    fun tierIdsIgnoreCaseAndUnknownTiersGetNothing() {
        assertEquals("Plus 100 GB $2.99", offer("Starter"))
        assertEquals("Starter 50 GB $1.99", offer("FREE"))
        assertNull(offer("enterprise"))
        assertNull(offer(""))
        assertEquals("Pro+", PiksCloudPlans.forTier("ProPlus")?.name)
        assertNull(PiksCloudPlans.forTier("free"))
        assertNull(PiksCloudPlans.forTier("enterprise"))
    }

    @Test
    fun selfHostedServersAndAdminsGetNothing() {
        assertNull(offer("free", isCloudServer = false))
        assertNull(offer("starter", isCloudServer = false))
        assertNull(offer("free", isAdmin = true))
        assertNull(offer("pro", isAdmin = true))
    }

    @Test
    fun grantedOrUnlimitedStorageGetsNothing() {
        // Recorded grants, including unlimited (0) and a grant on top of a paid plan
        assertNull(offer("free", quotaBytes = 20 * gb, adminGrantedQuotaBytes = 20 * gb))
        assertNull(offer("free", quotaBytes = 0L, adminGrantedQuotaBytes = 0L))
        assertNull(offer("starter", quotaBytes = 80 * gb, adminGrantedQuotaBytes = 80 * gb))
        // Older servers: no grant field, only a quota above the free default
        assertNull(offer("free", quotaBytes = 5 * gb))
        assertNull(offer("free", quotaBytes = 0L))
        assertNull(offer("plus", quotaBytes = 0L))
    }

    @Test
    fun freeDefaultFollowsTheServer() {
        assertEquals("Starter 50 GB $1.99", offer("free", quotaBytes = 5 * gb, defaultFreeQuotaBytes = 5 * gb))
        assertEquals("Starter 50 GB $1.99", offer("free", quotaBytes = gb / 2))
    }

    @Test
    fun neverOffersAPlanThatIsNotBigger() {
        assertNull(offer("starter", quotaBytes = 100 * gb))
        assertNull(offer("free", quotaBytes = 60 * gb, defaultFreeQuotaBytes = 60 * gb))
    }

    @Test
    fun resolvesGrants() {
        fun granted(tier: String, quota: Long, grant: Long?, isAdmin: Boolean = false) =
            PiksCloudPlans.resolvedAdminGrantedQuotaBytes(tier, isAdmin, quota, grant, gb)
        assertEquals(5 * gb, granted("free", 5 * gb, null))
        assertEquals(0L, granted("free", 0L, null))
        assertEquals(20 * gb, granted("plus", 100 * gb, 20 * gb))
        assertNull(granted("free", gb, null))
        assertNull(granted("plus", 100 * gb, null))
        assertNull(granted("free", 5 * gb, 5 * gb, isAdmin = true))
    }
}
