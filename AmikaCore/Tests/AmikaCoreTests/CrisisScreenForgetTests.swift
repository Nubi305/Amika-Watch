// fable-review-core item 3: Delete All runs PhoneCrisisScreen.shared.forget() on the main actor. The screen's lock was
// held for a model load and for a whole screening, so forget() waited for them and could freeze the UI. With a slow
// fake load (F-ci-113: it holds for at least as long as any wait that reads it, every wait bounded at 600 s), forget()
// and status return at once, and a screening running at Delete All keeps nothing of its turn. Every sentence is made up.
import Foundation
import Testing
@testable import AmikaCore

@Suite struct CrisisScreenForgetTests {
    /// A load that holds until it is released (at most 600 s).
    final class SlowLoad: @unchecked Sendable {
        let entered = DispatchSemaphore(value: 0)
        let release = DispatchSemaphore(value: 0)
        private let lock = NSLock()
        private var _holding = false
        /// The load is still running (not yet released).
        var holding: Bool { lock.withLock { _holding } }
        func load(_: URL, _: String) throws -> CrisisScreenModel {
            lock.withLock { _holding = true }
            entered.signal()
            _ = release.wait(timeout: .now() + 600)
            lock.withLock { _holding = false }
            throw CrisisScreenModel.LoadError.missing  // then the phrases alone, as with no file
        }
    }

    /// forget() on another thread (so a forget that waits never blocks the test's own release), and whether the load
    /// still held when it returned.
    static func forgetWhileHeld(_ screen: CrisisScreen, _ slow: SlowLoad) -> (returned: Bool, loadStillHeld: Bool) {
        final class Flag: @unchecked Sendable {
            private let lock = NSLock()
            private var value = false
            func set(_ v: Bool) { lock.withLock { value = v } }
            var get: Bool { lock.withLock { value } }
        }
        let forgot = DispatchSemaphore(value: 0)
        let stillHeld = Flag()
        DispatchQueue.global().async {
            screen.forget()
            _ = screen.status
            stillHeld.set(slow.holding)
            forgot.signal()
        }
        let returned = forgot.wait(timeout: .now() + 600) == .success
        return (returned, stillHeld.get)
    }

    static func screen(_ slow: SlowLoad) -> CrisisScreen {
        CrisisScreen(modelURL: URL(fileURLWithPath: "/made-up/crisis-screen.bin"), loadModel: { try slow.load($0, $1) })
    }

    @Test("forget() and status do not wait for a model load")
    func forgetDoesNotWaitForALoad() throws {
        let slow = SlowLoad()
        let screen = Self.screen(slow)
        let done = DispatchSemaphore(value: 0)
        DispatchQueue.global().async { screen.load(); done.signal() }
        #expect(slow.entered.wait(timeout: .now() + 600) == .success, "the load began")
        let (returned, stillHeld) = Self.forgetWhileHeld(screen, slow)
        let status = screen.status
        slow.release.signal()
        #expect(done.wait(timeout: .now() + 600) == .success)
        #expect(returned && stillHeld, "forget() and status waited for the load")
        #expect(status == .notLoaded)
        #expect(screen.status == .missing)
    }

    @Test("Delete All during a screening: that turn is not the next turn's turn before")
    func aScreeningAtDeleteAllKeepsNothing() throws {
        let (before, this, _) = try FableRound3CrisisTests.pair()
        let slow = SlowLoad()
        let screen = Self.screen(slow)
        let done = DispatchSemaphore(value: 0)
        DispatchQueue.global().async { _ = screen.care(for: before); done.signal() }
        #expect(slow.entered.wait(timeout: .now() + 600) == .success, "the screening began (its load)")
        let (returned, stillHeld) = Self.forgetWhileHeld(screen, slow)  // Delete All, while that turn is read
        slow.release.signal()
        #expect(done.wait(timeout: .now() + 600) == .success)
        #expect(returned && stillHeld, "forget() waited for the screening")
        #expect(screen.care(for: this) == nil, "the first turn after Delete All was read with a turn from before it")
    }

    @Test("Without Delete All the pair still reads (the control)")
    func thePairStillReads() throws {
        let (before, this, _) = try FableRound3CrisisTests.pair()
        let slow = SlowLoad()
        slow.release.signal()
        let screen = Self.screen(slow)
        _ = screen.care(for: before)
        #expect(screen.care(for: this) != nil, "the turn before is read with this one")
    }
}
