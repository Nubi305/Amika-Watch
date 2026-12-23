import Foundation

// Her turn's model (BrainModel) on phone-mind's MindGovernor: `reply(_ request, onToken:)` blocks, so it runs on a
// background thread; each token is yielded as the model writes it; the stream ending (her turn done, Stop, barge-in)
// stops the reply (`stop()` and onToken's false). Her prompt goes as messages; Mind applies gemma3's template.
//
// Written against BrainMindBackend, whose requirements are MindGovernor's own signatures
// (phone-mind 9348a6a); the conformance is in BrainStoreConformance.swift. Built as:
//
//     extension MindGovernor: BrainMindBackend {}
//     BrainMindModel(governor, prefixCount: persona.prefixMessages) { @Sendable messages, prefix in
//         MindRequest(messages: messages.map { MindMessage(role: $0.role, content: $0.content) }, prefixCount: prefix,
//                     sampling: .her(seed: ...))
//     }

/// The model her turn needs (MindGovernor's signatures, word for word).
public protocol BrainMindBackend: AnyObject, Sendable {
    associatedtype Request: Sendable
    associatedtype Counts: Sendable
    associatedtype Stop: Sendable

    func reply(_ request: Request, onToken: (String) -> Bool) throws -> (Counts, Stop)
    func stop()
    /// A ticket for one reply, so that its end stops that reply only (nil: the backend has none, `stop()` is used).
    func talkTicket() -> MindTicket?
    func reply(_ request: Request, ticket: MindTicket?, onToken: (String) -> Bool) throws -> (Counts, Stop)
    func stop(_ ticket: MindTicket)
}

extension BrainMindBackend {
    public func talkTicket() -> MindTicket? { nil }
    public func reply(_ request: Request, ticket: MindTicket?, onToken: (String) -> Bool) throws -> (Counts, Stop) {
        try reply(request, onToken: onToken)
    }
    public func stop(_ ticket: MindTicket) { stop() }
}

public final class BrainMindModel<Backend: BrainMindBackend>: BrainModel, @unchecked Sendable {
    public let backend: Backend
    /// Her fixed prefix (system prompt and example exchanges): the messages Mind keeps the read state of.
    public let prefixCount: Int
    /// Made in the app's @MainActor code (PhoneHerMind.prepareIfReady) and called by `stream` on her turn's thread:
    /// @Sendable, so it is never inferred main-actor isolated and checked there (crash-hunt, F-crash-27800: build 28
    /// trapped here when they texted her).
    let makeRequest: @Sendable ([BrainMessage], Int) -> Backend.Request
    private let lock = NSLock()
    private var _last: (counts: Backend.Counts, stop: Backend.Stop)?

    /// What the last finished reply counted and why it ended (first token, tokens per second: phone-eval's numbers).
    public var last: (counts: Backend.Counts, stop: Backend.Stop)? { lock.lock(); defer { lock.unlock() }; return _last }

    public init(_ backend: Backend, prefixCount: Int, makeRequest: @escaping @Sendable ([BrainMessage], Int) -> Backend.Request) {
        (self.backend, self.prefixCount, self.makeRequest) = (backend, prefixCount, makeRequest)
    }

    public func stream(_ messages: [BrainMessage]) -> AsyncThrowingStream<String, Error> {
        let request = makeRequest(messages, min(prefixCount, messages.count))
        TurnStages.mark("mind-request", "messages=\(messages.count)")
        // Crash-hunt (review-62 SHOULD 2): her reply holds a ticket, so its end (her bound's cut, Stop, barge-in)
        // stops this reply only: one still waiting for the engine leaves the queue and never reads her prompt, and
        // the reply that holds the engine meanwhile (the turn before, her learn call) is not cut in its place.
        let ticket = backend.talkTicket()
        let ended = Flag()
        return AsyncThrowingStream { go in
            let thread = Thread { [self] in
                TurnStages.mark("mind-thread")
                var tokens = 0
                do {
                    let result = try backend.reply(request, ticket: ticket) { token in
                        if ended.isSet { return false }
                        tokens += 1
                        if tokens == 1 || tokens % 10 == 0 { TurnStages.mark(tokens == 1 ? "first-token" : "token", "n=\(tokens)") }
                        go.yield(token)
                        return !ended.isSet
                    }
                    lock.lock(); _last = result; lock.unlock()
                    TurnStages.mark("mind-done", "n=\(tokens) stop=\(result.1)")
                    go.finish()
                } catch {
                    TurnStages.mark("mind-error", "n=\(tokens) \(type(of: error))")
                    go.finish(throwing: error)
                }
            }
            go.onTermination = { [backend = self.backend] reason in
                ended.set()
                if case .cancelled = reason {
                    if let ticket { backend.stop(ticket) } else { backend.stop() }
                }
            }
            thread.stackSize = 1 << 20
            thread.start()
        }
    }
}

/// A flag set once, read from any thread.
final class Flag: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false
    var isSet: Bool { lock.lock(); defer { lock.unlock() }; return value }
    func set() { lock.lock(); value = true; lock.unlock() }
}

extension BrainPersona {
    /// How many of her prompt's messages are fixed (the system prompt and the example exchanges): Mind caches them.
    public var prefixMessages: Int { 1 + 2 * examples.count }

    /// Her fixed prefix, as BrainSession.messages lays it out, and one short message of nobody's, asked for a single
    /// token, greedy: what MindGovernor.prime reads ahead of their first message (the lead, D-27836). It holds nothing
    /// the person said and nothing from her memory.
    public func primeRequest() -> MindRequest {
        var messages = [MindMessage(role: "system", content: stablePrompt())]
        for (he, she) in examples {
            messages += [MindMessage(role: "user", content: he), MindMessage(role: "assistant", content: she)]
        }
        let prefix = messages.count
        return MindRequest(messages: messages + [MindMessage(role: "user", content: Self.primeWords)], prefixCount: prefix,
                           sampling: .greedy(maxTokens: 1))
    }

    /// The prime's one message.
    public static let primeWords = "Hi"
}
