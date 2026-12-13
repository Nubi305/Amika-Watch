import Foundation

/// For a test that has to block: on a semaphore, on a sleep, on work another thread does.
///
/// swift-testing runs tests on Swift concurrency's shared pool, one thread per core, and macOS never adds a thread to
/// that pool for one that blocks. A test that blocks holds its pool thread; when as many tests block at once as the
/// machine has cores, no task runs any more. On GitHub's macOS runner (3 cores) three tests did, each waiting for a
/// block on a global queue, and the global queues got no thread either while the pool's three were held: Compile run
/// 47679608659's stack sample shows CrisisScreenForgetTests' two tests and MemoryStoreTests.protectionThatThrows in
/// their waits and no queue thread in the process. The run went silent until its limit (ci.yml run 47668427792).
///
/// So: a blocking body runs on a thread of its own with `OffPool.run` and the test awaits it; what it waits for is
/// started with `OffPool.start`, never on a global queue; and a test that waits for the app's own global-queue work
/// polls with `Task.sleep`, which gives the pool thread back. `#expect` stays in the test, on its task: `run` returns
/// what the body saw.
enum OffPool {
    /// `work` on a thread of its own; the test's pool thread is free while it runs.
    static func run<T: Sendable>(_ work: @escaping @Sendable () throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { (done: CheckedContinuation<T, Error>) in
            Thread { done.resume(with: Result { try work() }) }.start()
        }
    }

    /// Starts `work` on a thread of its own, at once: a new thread never waits for a pool or a queue.
    static func start(_ work: @escaping @Sendable () -> Void) {
        Thread(block: work).start()
    }
}
