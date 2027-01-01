import Foundation

/// A paid Piks Cloud plan: the one in-app copy of its name, size and built-in price.
public struct PiksCloudPlan: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let storageLabel: String
    public let storageBytes: Int64
    public let tagline: String
    public let monthlyPrice: String
    public let yearlyPrice: String
    public let recommended: Bool

    /// "Starter · 50 GB"
    public var title: String { "\(name) · \(storageLabel)" }
}

/// Paid plans and the rules around them. Keep in step with `PiksCloudPlans` on Android.
public enum PiksCloudPlans {
    public static let freeTier = "free"

    private static let gb: Int64 = 1024 * 1024 * 1024

    /// Smallest to largest.
    public static let paid: [PiksCloudPlan] = [
        PiksCloudPlan(
            id: "starter", name: "Starter", storageLabel: "50 GB", storageBytes: 50 * gb,
            tagline: "Everyday backup for your favorite moments",
            monthlyPrice: "$1.99", yearlyPrice: "$19.90", recommended: false
        ),
        PiksCloudPlan(
            id: "plus", name: "Plus", storageLabel: "100 GB", storageBytes: 100 * gb,
            tagline: "For growing personal photo libraries",
            monthlyPrice: "$2.99", yearlyPrice: "$29.90", recommended: false
        ),
        PiksCloudPlan(
            id: "pro", name: "Pro", storageLabel: "250 GB", storageBytes: 250 * gb,
            tagline: "Best value for photos & videos",
            monthlyPrice: "$5.49", yearlyPrice: "$54.90", recommended: true
        ),
        PiksCloudPlan(
            id: "proplus", name: "Pro+", storageLabel: "500 GB", storageBytes: 500 * gb,
            tagline: "For heavy photo & 4K video libraries",
            monthlyPrice: "$7.99", yearlyPrice: "$79.90", recommended: false
        ),
        PiksCloudPlan(
            id: "max", name: "Max", storageLabel: "1 TB", storageBytes: 1024 * gb,
            tagline: "Massive encrypted archive for everything",
            monthlyPrice: "$10.99", yearlyPrice: "$109.90", recommended: false
        ),
    ]

    /// The paid plan for a server tier id, or nil for free and unknown tiers.
    public static func plan(forTier tier: String) -> PiksCloudPlan? {
        let id = tier.lowercased()
        return paid.first { $0.id == id }
    }

    /// The next plan up, or nil on the largest plan and for unknown tiers.
    public static func nextPlan(afterTier tier: String) -> PiksCloudPlan? {
        let id = tier.lowercased()
        if id == freeTier { return paid.first }
        guard let index = paid.firstIndex(where: { $0.id == id }), index + 1 < paid.count else { return nil }
        return paid[index + 1]
    }

    /// Storage an admin gave this account for free (0 = unlimited), or nil when there is no grant.
    /// Uses the explicit `adminGrantedQuotaBytes`, or (for accounts granted before server v0.1.45) detects a
    /// non-admin free user with Unlimited (`0`) or a quota larger than the default free tier.
    public static func resolvedAdminGrantedQuotaBytes(
        tier: String,
        isAdmin: Bool,
        quotaBytes: Int64,
        adminGrantedQuotaBytes: Int64?,
        defaultFreeQuotaBytes: Int64
    ) -> Int64? {
        if isAdmin { return nil }
        if let explicit = adminGrantedQuotaBytes { return explicit }
        if tier.lowercased() == freeTier,
           quotaBytes == 0 || (defaultFreeQuotaBytes > 0 && quotaBytes > defaultFreeQuotaBytes) {
            return quotaBytes
        }
        return nil
    }

    /// The plan to offer in the storage box, or nil when nothing should be offered: self-hosted servers, admins,
    /// accounts with granted or unlimited storage, the largest plan, and anyone who already has that much space.
    public static func storageOffer(
        tier: String,
        isCloudServer: Bool,
        isAdmin: Bool,
        quotaBytes: Int64,
        adminGrantedQuotaBytes: Int64?,
        defaultFreeQuotaBytes: Int64
    ) -> PiksCloudPlan? {
        guard isCloudServer, !isAdmin, quotaBytes > 0 else { return nil }
        let granted = resolvedAdminGrantedQuotaBytes(
            tier: tier,
            isAdmin: false,
            quotaBytes: quotaBytes,
            adminGrantedQuotaBytes: adminGrantedQuotaBytes,
            defaultFreeQuotaBytes: defaultFreeQuotaBytes
        )
        guard granted == nil, let next = nextPlan(afterTier: tier), next.storageBytes > quotaBytes else { return nil }
        return next
    }
}
