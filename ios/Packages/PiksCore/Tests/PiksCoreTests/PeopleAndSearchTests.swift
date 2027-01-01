import XCTest
@testable import PiksCore

final class PeopleAndSearchTests: XCTestCase {
    // MARK: - Media availability

    func testTrashedMediaIsHiddenAndComesBackOnRestore() {
        var ledger = MediaAvailabilityLedger()
        XCTAssertTrue(ledger.markTrashed(["a", "b"]))
        XCTAssertFalse(ledger.markTrashed(["a"]))
        XCTAssertEqual(ledger.live(["a", "b", "c"]), ["c"])

        XCTAssertTrue(ledger.markRestored(["a"]))
        XCTAssertFalse(ledger.markRestored(["a"]))
        XCTAssertEqual(ledger.live(["a", "b", "c"]), ["a", "c"])
        XCTAssertEqual(ledger.withoutPurged(["a", "b", "c"]), ["a", "b", "c"])
    }

    func testPurgedMediaNeverComesBack() {
        var ledger = MediaAvailabilityLedger()
        ledger.markTrashed(["a"])
        XCTAssertTrue(ledger.markPurged(["a"]))
        XCTAssertFalse(ledger.markPurged(["a"]))
        XCTAssertFalse(ledger.markRestored(["a"]))
        XCTAssertFalse(ledger.markTrashed(["a"]))
        XCTAssertFalse(ledger.isLive("a"))
        XCTAssertTrue(ledger.trashed.isEmpty)
        XCTAssertEqual(ledger.unavailable, ["a"])
        // An older synced People copy still listing the photo must not bring it back
        XCTAssertEqual(ledger.withoutPurged(["a", "b"]), ["b"])
    }

    func testLedgerSurvivesEncoding() throws {
        let ledger = MediaAvailabilityLedger(trashed: ["t1", "t2"], purged: ["p1"])
        let decoded = try JSONDecoder().decode(MediaAvailabilityLedger.self, from: JSONEncoder().encode(ledger))
        XCTAssertEqual(decoded, ledger)
    }

    // MARK: - Person covers

    func testCoverOriginIsReadFromCropFilename() {
        let first = "0f8fad5b-d9cb-469f-a165-70867728950e"
        let second = "7c9e6679-7425-40de-944b-e07fc1f90ae7"
        let ids = [first, second]
        XCTAssertEqual(
            PersonCoverPolicy.originMediaId(cropFilename: "face_\(second.prefix(12))_0_A1B2C3.jpg", mediaIds: ids),
            second
        )
        XCTAssertEqual(
            PersonCoverPolicy.originMediaId(cropFilename: "fix_\(first.prefix(12))_1700000000000.jpg", mediaIds: ids),
            first
        )
        XCTAssertNil(PersonCoverPolicy.originMediaId(cropFilename: "cover_person_1_1700000000000.jpg", mediaIds: ids))
        XCTAssertNil(PersonCoverPolicy.originMediaId(cropFilename: "face_ffffffff-fff_0_A1B2C3.jpg", mediaIds: ids))
        XCTAssertNil(PersonCoverPolicy.originMediaId(cropFilename: "face_x.jpg", mediaIds: [""]))
    }

    func testMainCoverIsHiddenOnceItsPhotoIsDeleted() {
        let ledger = MediaAvailabilityLedger(trashed: ["a"])
        let ids = ["a", "b"]
        func canShow(_ origin: String?, custom: Bool, ids: [String]) -> Bool {
            PersonCoverPolicy.canShowMainCover(originMediaId: origin, customCover: custom, mediaIds: ids, ledger: ledger)
        }
        XCTAssertFalse(canShow("a", custom: false, ids: ids))
        XCTAssertFalse(canShow("a", custom: true, ids: ids))
        XCTAssertTrue(canShow("b", custom: false, ids: ids))
        // Unknown source: keep a hand-picked cover, distrust an automatic one while photos are missing
        XCTAssertTrue(canShow(nil, custom: true, ids: ids))
        XCTAssertFalse(canShow(nil, custom: false, ids: ids))
        XCTAssertTrue(canShow(nil, custom: false, ids: ["b"]))
    }

    // MARK: - Search ranking

    func testResultsAreOrderedByTierThenSimilarity() {
        let ranked = SearchRanker.rank([
            (element: "locked", relevance: SearchRelevance(tier: .unverified)),
            (element: "visualLow", relevance: SearchRelevance(tier: .visual, similarity: 0.19)),
            (element: "partialName", relevance: SearchRelevance(tier: .partialDetails, field: .filename, similarity: 0.24)),
            (element: "visualHigh", relevance: SearchRelevance(tier: .visual, similarity: 0.27)),
            (element: "tag", relevance: SearchRelevance(tier: .details, field: .tag)),
            (element: "words", relevance: SearchRelevance(tier: .textWords, similarity: 0.22)),
            (element: "phrase", relevance: SearchRelevance(tier: .textPhrase, similarity: 0.12)),
            (element: "personNew", relevance: SearchRelevance(tier: .person, similarity: 0.10)),
            (element: "personOld", relevance: SearchRelevance(tier: .person, similarity: 0.30)),
        ])
        XCTAssertEqual(ranked.map(\.element), [
            "personNew", "personOld", "phrase", "words", "tag", "visualHigh", "visualLow", "partialName", "locked",
        ])
    }

    func testEqualScoresKeepTheirOriginalOrder() {
        let same = SearchRelevance(tier: .visual, similarity: 0.2)
        let ranked = SearchRanker.rank((0..<50).map { (element: $0, relevance: same) })
        XCTAssertEqual(ranked.map(\.element), Array(0..<50))
    }

    func testBadgeShowsTheScoreOnlyForVisualMatches() {
        XCTAssertEqual(SearchRelevance(tier: .visual, similarity: 0.274).badgeText, "27%")
        XCTAssertEqual(SearchRelevance(tier: .visual, similarity: SearchRelevance.confidentSimilarity).badgeText, "18%")
        XCTAssertEqual(SearchRelevance(tier: .person, similarity: 0.2).badgeText, "Person")
        XCTAssertEqual(SearchRelevance(tier: .textPhrase, similarity: 0.2).badgeText, "Text")
        XCTAssertEqual(SearchRelevance(tier: .details, field: .tag).badgeText, "Tag")
        XCTAssertEqual(SearchRelevance(tier: .partialDetails).badgeText, "Details")
        XCTAssertNil(SearchRelevance(tier: .unverified).badgeText)
    }

    func testWholeWordDetailsOutrankPartialOnes() {
        XCTAssertEqual(SearchableDetails(tags: ["Cat"]).relevance(query: "cat"), SearchRelevance(tier: .details, field: .tag))
        XCTAssertEqual(
            SearchableDetails(filename: "vacation.jpg").relevance(query: "cat"),
            SearchRelevance(tier: .partialDetails, field: .filename)
        )
        // A partial filename match must not hide a whole-word match elsewhere, or the other way round
        XCTAssertEqual(
            SearchableDetails(tags: ["vacation"], filename: "cat.jpg").relevance(query: "cat"),
            SearchRelevance(tier: .details, field: .filename)
        )
        XCTAssertEqual(
            SearchableDetails(filename: "education cat.png").relevance(query: "cat"),
            SearchRelevance(tier: .details, field: .filename)
        )
        XCTAssertEqual(
            SearchableDetails(camera: ["Canon", "EOS R6"]).relevance(query: "canon", similarity: 0.2),
            SearchRelevance(tier: .partialDetails, field: .camera, similarity: 0.2)
        )
        XCTAssertNil(SearchableDetails(tags: ["dog"], filename: "a.jpg").relevance(query: "cat"))
        XCTAssertNil(SearchableDetails(tags: ["dog"]).relevance(query: "  "))
    }

    func testFileNumbersMatchWhileStillTyping() {
        let details = SearchableDetails(filename: "IMG_1234.HEIC")
        for query in ["IMG_1234", "img_12", "1234", "IMG_1234.HEIC"] {
            XCTAssertEqual(details.relevance(query: query), SearchRelevance(tier: .details, field: .filename), query)
        }
        XCTAssertEqual(details.relevance(query: "234"), SearchRelevance(tier: .partialDetails, field: .filename))
    }

    func testDeletingSearchIndexRowsOnlyRemovesThoseItems() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("piks_search_index_test_\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let db = try PiksDatabase(dbURL: dir.appendingPathComponent("db.sqlite"))
        for i in 0..<900 {
            db.upsertSearchIndex(LocalSearchIndexEntity(
                mediaId: "m\(i)",
                modelId: "test",
                embeddingInt8: nil,
                ocrText: "text",
                updatedAt: "2026-01-01T00:00:00Z",
                syncedToServer: true
            ))
        }
        // More IDs than one SQL batch holds
        db.deleteSearchIndex(mediaIds: (1..<899).map { "m\($0)" } + ["missing"])
        XCTAssertEqual(Set(db.getAllSearchIndexEntries().map(\.mediaId)), ["m0", "m899"])
        db.deleteSearchIndex(mediaIds: [])
        XCTAssertEqual(db.getSearchIndexCount(), 2)
    }

    // MARK: - People grid size

    func testPeopleGridColumnsPersistAndClamp() {
        let suiteName = "piks_people_grid_test_\(UUID().uuidString)"
        defer { UserDefaults.standard.removePersistentDomain(forName: suiteName) }

        let store = SettingsStore(suiteName: suiteName)
        XCTAssertEqual(store.peopleGridColumns, 3)
        store.setPeopleGridColumns(5)
        XCTAssertEqual(SettingsStore(suiteName: suiteName).peopleGridColumns, 5)
        store.setPeopleGridColumns(9)
        XCTAssertEqual(store.peopleGridColumns, 5)
        store.setPeopleGridColumns(1)
        XCTAssertEqual(SettingsStore(suiteName: suiteName).peopleGridColumns, 2)
    }
}
