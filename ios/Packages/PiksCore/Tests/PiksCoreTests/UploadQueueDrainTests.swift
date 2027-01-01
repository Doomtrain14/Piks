import XCTest
@testable import PiksCore

/// Uploads to a server that, like Piks, only recognizes finished uploads.
final class UploadQueueDrainTests: XCTestCase {
    private actor FakePiks {
        private(set) var stored: [String] = []
        private(set) var started = 0
        private(set) var resumed: [String] = []

        func isStored(_ content: String) -> Bool { stored.contains(content) }

        func upload(_ content: String, session: String?) async {
            started += 1
            if let session { resumed.append(session) }
            // Not cancellable, like an answer that is already on its way
            await Task.detached { try? await Task.sleep(nanoseconds: 40_000_000) }.value
            stored.append(content)
        }
    }

    private var dbURL: URL!
    private var db: PiksDatabase!
    private var drain: UploadQueueDrain!
    private let piks = FakePiks()
    private let contentLocks = SameContentLocks()

    override func setUpWithError() throws {
        dbURL = FileManager.default.temporaryDirectory.appendingPathComponent("piks_drain_\(UUID().uuidString).sqlite")
        db = try PiksDatabase(dbURL: dbURL)
        drain = UploadQueueDrain(db: db)
    }

    override func tearDown() {
        drain = nil
        db = nil
        for suffix in ["", "-wal", "-shm"] { try? FileManager.default.removeItem(atPath: dbURL.path + suffix) }
    }

    private func photo(
        _ asset: String?,
        content: String? = nil,
        status: String = UploadTaskStatus.queued,
        origin: String = UploadOrigin.autoBackup
    ) -> UploadTaskEntity {
        UploadTaskEntity(
            uriString: "phasset://\(asset ?? "file")",
            displayName: content ?? asset ?? "",
            mimeType: "image/jpeg",
            mediaType: "photo",
            fileSize: 10,
            assetLocalId: asset,
            origin: origin,
            status: status
        )
    }

    private func photos(_ count: Int) -> [UploadTaskEntity] { (1...count).map { photo("asset \($0)") } }

    /// What UploadPipeline does.
    private func upload(_ task: UploadTaskEntity) async {
        guard let release = try? await contentLocks.acquire(task.displayName) else { return }
        defer { release() }
        if await piks.isStored(task.displayName) {
            db.updateProgress(id: task.id, status: UploadTaskStatus.duplicate, progress: 100)
            return
        }
        db.updateProgress(id: task.id, status: UploadTaskStatus.uploading, progress: 20, uploadedBytes: 5)
        await piks.upload(task.displayName, session: task.serverUploadId)
        if Task.isCancelled { return }
        db.updateProgress(id: task.id, status: UploadTaskStatus.done, progress: 100)
    }

    /// What the open app does.
    private func startForegroundRun() {
        drain.start(UploadQueueDrain.Run(force: true, isBackground: false)) { [self] _ in _ = await emptyQueue() }
    }

    /// What iOS background time does, too.
    private func emptyQueue() async -> Bool? {
        await drain.exclusively {
            await drain.uploadAll(slots: 4) { [self] in await upload($0) }
            return true
        }
    }

    private func assertEachStoredOnce(_ count: Int, line: UInt = #line) async {
        let stored = await piks.stored
        XCTAssertEqual(Set(stored).count, count, line: line)
        XCTAssertEqual(stored.count, count, line: line)
    }

    private func waitForUploads(_ count: Int) async throws {
        while await piks.started < count { try await Task.sleep(nanoseconds: 2_000_000) }
    }

    func testBackgroundTimeAndTheOpenAppSendAPhotoOnce() async throws {
        db.enqueueMissing(photos(6))
        startForegroundRun()
        async let background = emptyQueue()
        startForegroundRun()
        _ = await background
        await drain.waitUntilDone()
        await assertEachStoredOnce(6)
        XCTAssertTrue(db.getAllTasks().allSatisfy { $0.status == UploadTaskStatus.done })
    }

    func testANewRunWaitsForTheOneThatWasStopped() async throws {
        db.enqueueMissing(photos(4))
        startForegroundRun()
        try await waitForUploads(4)
        drain.stop()
        startForegroundRun()
        await drain.waitUntilDone()
        await assertEachStoredOnce(4)
        XCTAssertEqual(db.getPendingCount(), 0)
    }

    func testPhotosAddedAtTheEndOfARunAreUploadedToo() async throws {
        drain.start(UploadQueueDrain.Run(force: true, isBackground: false)) { [self] _ in
            _ = await emptyQueue()
            guard db.getAllTasks().isEmpty else { return }
            db.enqueueMissing(photos(3))
            startForegroundRun()
        }
        await drain.waitUntilDone()
        await assertEachStoredOnce(3)
    }

    func testBackgroundTimeThatRunsOutWhileWaitingGivesUp() async throws {
        db.enqueueMissing(photos(2))
        startForegroundRun()
        try await waitForUploads(1)
        let background = Task { await emptyQueue() }
        background.cancel()
        let result = await background.value
        XCTAssertNil(result)
        await drain.waitUntilDone()
        await assertEachStoredOnce(2)
        let afterwards = await emptyQueue()
        XCTAssertEqual(afterwards, true)
    }

    func testARowIsGivenToOneUploaderOnly() async throws {
        for _ in 0..<20 {
            db.clearAllTasks()
            let id = db.insertTask(photo("a"))
            let claims = await withTaskGroup(of: Bool.self) { group in
                for _ in 0..<8 { group.addTask { [db] in db!.claimTask(id: id) } }
                return await group.reduce(into: 0) { $0 += $1 ? 1 : 0 }
            }
            XCTAssertEqual(claims, 1)
        }
    }

    func testOverlappingScansQueueAPhotoOnce() async throws {
        let found = photos(40)
        for _ in 0..<10 {
            db.clearAllTasks()
            let added = await withTaskGroup(of: Int.self) { group in
                for _ in 0..<4 { group.addTask { [db] in db!.enqueueMissing(found) } }
                return await group.reduce(0, +)
            }
            XCTAssertEqual(added, 40)
            XCTAssertEqual(db.getQueuedTasks().count, 40)
        }
    }

    func testAQueueThatAlreadyHoldsPhotosTwiceStoresThemOnce() async throws {
        db.insertTasks(photos(5) + photos(5))
        _ = await emptyQueue()
        await assertEachStoredOnce(5)
        let states = Dictionary(grouping: db.getAllTasks(), by: \.status).mapValues(\.count)
        XCTAssertEqual(states, [UploadTaskStatus.done: 5, UploadTaskStatus.duplicate: 5])
    }

    func testTheSamePhotoFromTheShareSheetAndAutoBackupIsStoredOnce() async throws {
        db.insertTasks([photo("a", content: "beach"), photo(nil, content: "beach", origin: UploadOrigin.share)])
        _ = await emptyQueue()
        await assertEachStoredOnce(1)
    }

    func testRowsLeftBehindByAStoppedAppGoOn() async throws {
        db.insertTasks([photo("a"), photo("b", status: UploadTaskStatus.hashing)])
        let first = try XCTUnwrap(db.getQueuedTasks().first)
        db.updateProgress(id: first.id, status: UploadTaskStatus.uploading, progress: 50, uploadedBytes: 5, serverUploadId: "old")
        XCTAssertEqual(db.getQueuedTasks().count, 0)
        _ = await emptyQueue()
        await assertEachStoredOnce(2)
        let resumed = await piks.resumed
        XCTAssertEqual(resumed, ["old"])
    }

    func testAScanSkipsWhatIsBackedUpAndReplacesAFailedTry() throws {
        db.upsertBackedUp(BackedUpMediaEntity(
            assetLocalId: "asset 1", contentHash: "h", serverMediaId: "m", fileSize: 10, dateModifiedSec: 0
        ))
        db.insertTask(photo("asset 2", status: UploadTaskStatus.failed))
        XCTAssertEqual(db.enqueueMissing(photos(3)), 2)
        XCTAssertEqual(db.enqueueMissing(photos(3)), 0)
        XCTAssertEqual(db.getAllTasks().compactMap(\.assetLocalId).sorted(), ["asset 2", "asset 3"])
    }
}
