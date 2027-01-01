import XCTest
@testable import PiksCore

final class PiksCloudPlansTests: XCTestCase {
    private let gb: Int64 = 1024 * 1024 * 1024

    private func offer(
        _ tier: String,
        isCloudServer: Bool = true,
        isAdmin: Bool = false,
        quotaBytes: Int64? = nil,
        adminGrantedQuotaBytes: Int64? = nil,
        defaultFreeQuotaBytes: Int64? = nil
    ) -> String? {
        PiksCloudPlans.storageOffer(
            tier: tier,
            isCloudServer: isCloudServer,
            isAdmin: isAdmin,
            quotaBytes: quotaBytes ?? PiksCloudPlans.plan(forTier: tier)?.storageBytes ?? gb,
            adminGrantedQuotaBytes: adminGrantedQuotaBytes,
            defaultFreeQuotaBytes: defaultFreeQuotaBytes ?? gb
        ).map { "\($0.name) \($0.storageLabel) \($0.monthlyPrice)" }
    }

    func testOffersTheNextPlanUp() {
        XCTAssertEqual(offer("free"), "Starter 50 GB $1.99")
        XCTAssertEqual(offer("starter"), "Plus 100 GB $2.99")
        XCTAssertEqual(offer("plus"), "Pro 250 GB $5.49")
        XCTAssertEqual(offer("pro"), "Pro+ 500 GB $7.99")
        XCTAssertEqual(offer("proplus"), "Max 1 TB $10.99")
        XCTAssertNil(offer("max"))
    }

    func testTierIdsIgnoreCaseAndUnknownTiersGetNothing() {
        XCTAssertEqual(offer("Starter"), "Plus 100 GB $2.99")
        XCTAssertEqual(offer("FREE"), "Starter 50 GB $1.99")
        XCTAssertNil(offer("enterprise"))
        XCTAssertNil(offer(""))
        XCTAssertEqual(PiksCloudPlans.plan(forTier: "ProPlus")?.name, "Pro+")
        XCTAssertNil(PiksCloudPlans.plan(forTier: "free"))
        XCTAssertNil(PiksCloudPlans.plan(forTier: "enterprise"))
    }

    func testSelfHostedServersAndAdminsGetNothing() {
        XCTAssertNil(offer("free", isCloudServer: false))
        XCTAssertNil(offer("starter", isCloudServer: false))
        XCTAssertNil(offer("free", isAdmin: true))
        XCTAssertNil(offer("pro", isAdmin: true))
    }

    func testGrantedOrUnlimitedStorageGetsNothing() {
        // Recorded grants, including unlimited (0) and a grant on top of a paid plan
        XCTAssertNil(offer("free", quotaBytes: 20 * gb, adminGrantedQuotaBytes: 20 * gb))
        XCTAssertNil(offer("free", quotaBytes: 0, adminGrantedQuotaBytes: 0))
        XCTAssertNil(offer("starter", quotaBytes: 80 * gb, adminGrantedQuotaBytes: 80 * gb))
        // Older servers: no grant field, only a quota above the free default
        XCTAssertNil(offer("free", quotaBytes: 5 * gb))
        XCTAssertNil(offer("free", quotaBytes: 0))
        XCTAssertNil(offer("plus", quotaBytes: 0))
    }

    func testFreeDefaultFollowsTheServer() {
        XCTAssertEqual(offer("free", quotaBytes: 5 * gb, defaultFreeQuotaBytes: 5 * gb), "Starter 50 GB $1.99")
        XCTAssertEqual(offer("free", quotaBytes: gb / 2), "Starter 50 GB $1.99")
    }

    func testNeverOffersAPlanThatIsNotBigger() {
        XCTAssertNil(offer("starter", quotaBytes: 100 * gb))
        XCTAssertNil(offer("free", quotaBytes: 60 * gb, defaultFreeQuotaBytes: 60 * gb))
    }

    func testResolvesGrants() {
        func granted(_ tier: String, _ quota: Int64, _ grant: Int64?, isAdmin: Bool = false) -> Int64? {
            PiksCloudPlans.resolvedAdminGrantedQuotaBytes(
                tier: tier,
                isAdmin: isAdmin,
                quotaBytes: quota,
                adminGrantedQuotaBytes: grant,
                defaultFreeQuotaBytes: gb
            )
        }
        XCTAssertEqual(granted("free", 5 * gb, nil), 5 * gb)
        XCTAssertEqual(granted("free", 0, nil), 0)
        XCTAssertEqual(granted("plus", 100 * gb, 20 * gb), 20 * gb)
        XCTAssertNil(granted("free", gb, nil))
        XCTAssertNil(granted("plus", 100 * gb, nil))
        XCTAssertNil(granted("free", 5 * gb, 5 * gb, isAdmin: true))
    }
}
