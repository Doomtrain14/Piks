package com.piks.android.data

/** A paid Piks Cloud plan: the one in-app copy of its name, size and built-in price. */
data class PiksCloudPlan(
    val id: String,
    val name: String,
    val storageLabel: String,
    val storageBytes: Long,
    val tagline: String,
    val monthlyPrice: String,
    val yearlyPrice: String,
    val recommended: Boolean = false,
) {
    /** "Starter · 50 GB" */
    val title: String get() = "$name · $storageLabel"
}

/** Paid plans and the rules around them. Keep in step with `PiksCloudPlans` in PiksCore (iOS). */
object PiksCloudPlans {
    const val FREE_TIER = "free"

    private const val GB = 1024L * 1024L * 1024L

    /** Smallest to largest. */
    val paid: List<PiksCloudPlan> = listOf(
        PiksCloudPlan("starter", "Starter", "50 GB", 50L * GB, "Everyday backup for your favorite moments", "$1.99", "$19.90"),
        PiksCloudPlan("plus", "Plus", "100 GB", 100L * GB, "For growing personal photo libraries", "$2.99", "$29.90"),
        PiksCloudPlan("pro", "Pro", "250 GB", 250L * GB, "Best value for photos & videos", "$5.49", "$54.90", recommended = true),
        PiksCloudPlan("proplus", "Pro+", "500 GB", 500L * GB, "For heavy photo & 4K video libraries", "$7.99", "$79.90"),
        PiksCloudPlan("max", "Max", "1 TB", 1024L * GB, "Massive encrypted archive for everything", "$10.99", "$109.90"),
    )

    /** The paid plan for a server tier id, or null for free and unknown tiers. */
    fun forTier(tier: String): PiksCloudPlan? = paid.firstOrNull { it.id == tier.lowercase() }

    /** The next plan up, or null on the largest plan and for unknown tiers. */
    fun nextAfter(tier: String): PiksCloudPlan? {
        if (tier.lowercase() == FREE_TIER) return paid.first()
        val index = paid.indexOfFirst { it.id == tier.lowercase() }
        return if (index < 0) null else paid.getOrNull(index + 1)
    }

    /** Storage an admin gave this account for free (0 = unlimited), or null when there is no grant. */
    fun resolvedAdminGrantedQuotaBytes(
        tier: String,
        isAdmin: Boolean,
        quotaBytes: Long,
        adminGrantedQuotaBytes: Long?,
        defaultFreeQuotaBytes: Long,
    ): Long? = when {
        isAdmin -> null
        adminGrantedQuotaBytes != null -> adminGrantedQuotaBytes
        tier.lowercase() == FREE_TIER &&
            (quotaBytes == 0L || (defaultFreeQuotaBytes > 0L && quotaBytes > defaultFreeQuotaBytes)) -> quotaBytes
        else -> null
    }

    /**
     * The plan to offer in the storage box, or null when nothing should be offered: self-hosted servers, admins,
     * accounts with granted or unlimited storage, the largest plan, and anyone who already has that much space.
     */
    fun storageOffer(
        tier: String,
        isCloudServer: Boolean,
        isAdmin: Boolean,
        quotaBytes: Long,
        adminGrantedQuotaBytes: Long?,
        defaultFreeQuotaBytes: Long,
    ): PiksCloudPlan? {
        if (!isCloudServer || isAdmin || quotaBytes <= 0L) return null
        val granted = resolvedAdminGrantedQuotaBytes(
            tier = tier,
            isAdmin = false,
            quotaBytes = quotaBytes,
            adminGrantedQuotaBytes = adminGrantedQuotaBytes,
            defaultFreeQuotaBytes = defaultFreeQuotaBytes,
        )
        if (granted != null) return null
        return nextAfter(tier)?.takeIf { it.storageBytes > quotaBytes }
    }
}
