import Foundation
import Testing
@testable import AmikaCore

// BrainMindModel on a backend shaped like phone-mind's MindGovernor (blocking reply, onToken, stop()): tokens come
// through as written, a stream ended early stops the reply, an error ends the stream, and her turn reads it.

struct FakeMindRequest { var messages: [BrainMessage]; var prefixCount: Int }
enum FakeMindStop: Equatable { case end, stopped }
struct FakeMindFailure: Error {}

final class BrainFakeMind: BrainMindBackend, @unchecked Sendable {
    var tokens: [String]
    var fail = false
    var delay: TimeInterval = 0
    /// After this many tokens the engine waits (up to 600 s) to be stopped: a reply still in the engine at a barge-in.
    /// Longer than any wait in a test that reads it: a busy runner left a reader unscheduled for over a minute, the
    /// hold ran out and the reply ended by itself (Swift coverage run 47601670118).
    var holdAfter: Int?
    private let lock = NSLock()
    private var _requests: [FakeMindRequest] = []
    private var _stops = 0
    private var _cancelled = false
    var requests: [FakeMindRequest] { lock.lock(); defer { lock.unlock() }; return _requests }
    var stops: Int { lock.lock(); defer { lock.unlock() }; return _stops }

    init(_ tokens: [String]) { self.tokens = tokens }

    func reply(_ request: FakeMindRequest, onToken: (String) -> Bool) throws -> (Int, FakeMindStop) {
        lock.lock(); _requests.append(request); _cancelled = false; lock.unlock()
        if fail { throw FakeMindFailure() }
        var said = 0
        for token in tokens {
            if said == holdAfter {
                for _ in 0..<600_000 {
                    lock.lock(); let cancelled = _cancelled; lock.unlock()
                    if cancelled { break }
                    Thread.sleep(forTimeInterval: 0.001)
                }
            }
            if delay > 0 { Thread.sleep(forTimeInterval: delay) }
            lock.lock(); let cancelled = _cancelled; lock.unlock()
            if cancelled || !onToken(token) { return (said, .stopped) }
            said += 1
        }
        return (said, .end)
    }

    func stop() { lock.lock(); _stops += 1; _cancelled = true; lock.unlock() }
}

private func model(_ mind: BrainFakeMind) -> BrainMindModel<BrainFakeMind> {
    BrainMindModel(mind, prefixCount: 5) { FakeMindRequest(messages: $0, prefixCount: $1) }
}

@Suite("Her model on a MindGovernor") struct BrainMindModelTests {
    @Test func tokensComeThroughAsWritten() async throws {
        let mind = BrainFakeMind(["[casual_happy]", "\"Hi", " there", ".\""])
        let brainModel = model(mind)
        var got: [String] = []
        for try await token in brainModel.stream([BrainMessage(role: "system", content: "s"), BrainMessage(role: "user", content: "hi")]) {
            got.append(token)
        }
        #expect(got == ["[casual_happy]", "\"Hi", " there", ".\""])
        #expect(mind.requests.first?.prefixCount == 2)  // never more than the prompt holds
        #expect(brainModel.last?.counts == 4 && brainModel.last?.stop == .end)
        #expect(mind.stops == 0)
    }

    @Test func aStreamEndedEarlyStopsTheReply() async throws {
        let mind = BrainFakeMind(Array(repeating: "la ", count: 200))
        mind.holdAfter = 3
        let brainModel = model(mind)
        var taken = 0
        for try await _ in brainModel.stream([BrainMessage(role: "user", content: "sing")]) {
            taken += 1
            if taken == 3 { break }
        }
        // ends as soon as the reply has ended; bounded at 600 s, since a busy runner can be over a minute late
        for _ in 0..<60_000 where brainModel.last == nil { try await Task.sleep(nanoseconds: 10_000_000) }
        #expect(mind.stops == 1)
        #expect(brainModel.last?.stop == .stopped && (brainModel.last?.counts ?? 200) < 200)
    }

    @Test func anErrorEndsTheStream() async {
        let mind = BrainFakeMind(["x"])
        mind.fail = true
        await #expect(throws: FakeMindFailure.self) {
            for try await _ in model(mind).stream([BrainMessage(role: "user", content: "hi")]) {}
        }
    }

    /// Her whole turn on the adapter: the prompt goes as messages with her fixed prefix counted, her reply is read.
    @Test func herTurnRunsOnIt() async throws {
        let persona = try BrainPersona(folder: BrainVectors.personaFolder)
        let mind = BrainFakeMind(["[casual_smile]", "\"Morning", ". Coffee", " first?\""])
        let brainModel = BrainMindModel(mind, prefixCount: persona.prefixMessages) { FakeMindRequest(messages: $0, prefixCount: $1) }
        let session = BrainSession(persona: persona, memory: ReplayMemory(restored: []), model: brainModel, maxTurns: 12) {
            BrainClock(year: 2026, month: 12, day: 3, hour: 8)
        }
        let got = await session.turn("Morning!", context: "[Context: time 08:00]")
        #expect(got.segments.map(\.text).joined(separator: " ") == "Morning. Coffee first?")
        let request = try #require(mind.requests.first)
        #expect(request.messages == got.messages && request.prefixCount == 1 + 2 * persona.examples.count)
        #expect(request.messages.prefix(request.prefixCount).last?.role == "assistant" || persona.examples.isEmpty)
    }
}
