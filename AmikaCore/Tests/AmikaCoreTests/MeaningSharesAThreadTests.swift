import Dispatch
import Foundation
import Synchronization
import Testing
@testable import AmikaCore

/// Compile 49059212581: core-mac stalled because a loop of `MeaningEncoder.vectors` with the gate free never gave up
/// its pool thread, and core-mac had one left, so the test that would cancel it never ran again. `vectors` yields after
/// each window; here two tasks share ONE thread, and the second must run while meaning reads without a pause.
@Suite("Meaning vectors share a thread with the tasks beside them")
struct MeaningSharesAThreadTests {
    /// Every job on one serial queue: one thread for all the tasks that prefer it.
    final class OneThread: TaskExecutor, @unchecked Sendable {
        let queue = DispatchQueue(label: "meaning.one-thread")
        func enqueue(_ job: consuming ExecutorJob) {
            let job = UnownedJob(job)
            queue.async { job.runSynchronously(on: self.asUnownedTaskExecutor()) }
        }
    }

    @Test(.timeLimit(.minutes(25))) func aTaskBesideAnEndlessFillRunsOnTheSameThread() async throws {
        let (encoder, fixture) = try tinyMeaning()
        let texts = Array(fixture.texts.map(\.text).prefix(8))
        let one = OneThread()
        let started = Atomic<Bool>(false)
        let reading = Task(executorPreference: one) { () throws -> Int in
            var rounds = 0
            while !Task.isCancelled {  // no yield of its own: only vectors' own can let the other task in
                _ = try await encoder.vectors(texts)
                started.store(true, ordering: .relaxed)
                rounds += 1
            }
            return rounds
        }
        while !started.load(ordering: .relaxed) { try await Task.sleep(for: .milliseconds(5)) }
        let ran = Atomic<Bool>(false)
        let beside = Task(executorPreference: one) { ran.store(true, ordering: .relaxed) }
        let deadline = ContinuousClock.now + .seconds(600)  // R-97200: a full runner left it waiting past a minute (Compile 50986832529)
        while !ran.load(ordering: .relaxed), ContinuousClock.now < deadline { try await Task.sleep(for: .milliseconds(5)) }
        let ranBeside = ran.load(ordering: .relaxed)
        reading.cancel()  // vectors checks for it, so the loop ends either way and the test fails instead of hanging
        _ = try? await reading.value
        await beside.value
        #expect(ranBeside, "a task on meaning's thread did not run in 600 s while vectors read: vectors must yield")
    }
}
