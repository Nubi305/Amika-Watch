import Foundation
@testable import AmikaPhoneTurnKit

/// The channel waits for her turn (CoreTurn runs it as a Task and blocks until it ends), as the executable's main thread
/// does. A test calling it from Swift's shared pool would block a pool thread her turn needs; with every pool thread
/// waiting so, nothing finishes. Each line is answered on a thread of its own, and the test awaits it.
func answer(_ c: Channel, _ request: JSON) async -> JSON {
    let line = request.line()
    nonisolated(unsafe) let channel = c  // one line at a time: the test awaits each answer before the next
    return await withCheckedContinuation { (done: CheckedContinuation<JSON, Never>) in
        Thread { done.resume(returning: channel.handle(line).0) }.start()
    }
}
