import Foundation

/// Makes sure that every queued row is uploaded by one run only. The open app and iOS background time can both want to
/// empty the queue at the same moment.
public final class UploadQueueDrain: @unchecked Sendable {
    public struct Run: Sendable, Equatable {
        public let force: Bool
        public let isBackground: Bool

        public init(force: Bool, isBackground: Bool) {
            self.force = force
            self.isBackground = isBackground
        }
    }

    private let db: PiksDatabase
    private let gate = AsyncGate()
    private let lock = NSLock()
    private var current: Task<Void, Never>?
    private var currentId = 0
    private var next: Run?

    public init(db: PiksDatabase) {
        self.db = db
    }

    /// Starts `work`. When it is already going it runs once more afterwards, so nothing added meanwhile is left behind.
    public func start(_ run: Run, work: @escaping @Sendable (Run) async -> Void) {
        lock.withLock {
            guard current == nil else {
                next = Run(force: run.force || next?.force == true, isBackground: run.isBackground)
                return
            }
            currentId += 1
            let id = currentId
            current = Task.detached(priority: .utility) { [weak self] in
                var run: Run? = run
                while let now = run {
                    await work(now)
                    run = self?.runAfter(id)
                }
            }
        }
    }

    private func runAfter(_ id: Int) -> Run? {
        lock.withLock {
            guard id == currentId else { return nil }
            let run = next
            next = nil
            if run == nil { current = nil }
            return run
        }
    }

    public func stop() {
        let task: Task<Void, Never>? = lock.withLock {
            let task = current
            currentId += 1
            current = nil
            next = nil
            return task
        }
        task?.cancel()
    }

    /// Returns when what `start` began is done.
    public func waitUntilDone() async {
        let task = lock.withLock { current }
        await task?.value
    }

    /// Runs `work` while nobody else empties the queue. Nil when the caller was cancelled before its turn came.
    public func exclusively<T: Sendable>(_ work: () async -> T) async -> T? {
        guard await gate.enter() else { return nil }
        defer { gate.leave() }
        // Nobody uploads at this moment, so rows that look like it were left behind when iOS stopped the app
        db.resetInterruptedTasksToQueued()
        let result = await work()
        db.resetInterruptedTasksToQueued()
        return result
    }

    /// Uploads everything that is waiting and allowed, `slots` at a time. Call it inside `exclusively`.
    public func uploadAll(
        slots: Int,
        mayStartNext: @escaping @Sendable () -> Bool = { true },
        isAllowed: @escaping @Sendable (UploadTaskEntity) -> Bool = { _ in true },
        upload: @escaping @Sendable (UploadTaskEntity) async -> Void
    ) async {
        await withTaskGroup(of: Void.self) { group in
            for _ in 0..<slots {
                group.addTask { [self] in
                    while !Task.isCancelled, mayStartNext(), let task = claimNext(isAllowed) {
                        await upload(task)
                    }
                }
            }
        }
    }

    private func claimNext(_ isAllowed: (UploadTaskEntity) -> Bool) -> UploadTaskEntity? {
        db.getQueuedTasks().first { isAllowed($0) && db.claimTask(id: $0.id) }
    }
}

/// Lets uploads of the same content go one after the other, whichever rows they come from.
public final class SameContentLocks: @unchecked Sendable {
    private let lock = NSLock()
    private var gates: [String: (gate: AsyncGate, users: Int)] = [:]

    public init() {}

    /// Call the returned function when done.
    public func acquire(_ contentHash: String) async throws -> @Sendable () -> Void {
        let gate = lock.withLock { () -> AsyncGate in
            let entry = gates[contentHash] ?? (AsyncGate(), 0)
            gates[contentHash] = (entry.gate, entry.users + 1)
            return entry.gate
        }
        guard await gate.enter() else {
            forget(contentHash)
            throw CancellationError()
        }
        return { [self] in
            gate.leave()
            forget(contentHash)
        }
    }

    private func forget(_ contentHash: String) {
        lock.withLock {
            guard let entry = gates[contentHash] else { return }
            gates[contentHash] = entry.users > 1 ? (entry.gate, entry.users - 1) : nil
        }
    }
}

/// Lets one caller in at a time, in order of arrival.
final class AsyncGate: @unchecked Sendable {
    private let lock = NSLock()
    private var isTaken = false
    private var waiting: [(id: UUID, continuation: CheckedContinuation<Bool, Never>)] = []

    /// False when the caller was cancelled while waiting; then it must not call `leave`.
    func enter() async -> Bool {
        let id = UUID()
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                let answer: Bool? = lock.withLock {
                    if Task.isCancelled { return false }
                    if !isTaken {
                        isTaken = true
                        return true
                    }
                    waiting.append((id, continuation))
                    return nil
                }
                if let answer { continuation.resume(returning: answer) }
            }
        } onCancel: {
            let given = lock.withLock { () -> CheckedContinuation<Bool, Never>? in
                guard let index = waiting.firstIndex(where: { $0.id == id }) else { return nil }
                return waiting.remove(at: index).continuation
            }
            given?.resume(returning: false)
        }
    }

    func leave() {
        let following = lock.withLock { () -> CheckedContinuation<Bool, Never>? in
            guard !waiting.isEmpty else {
                isTaken = false
                return nil
            }
            return waiting.removeFirst().continuation
        }
        following?.resume(returning: true)
    }
}
