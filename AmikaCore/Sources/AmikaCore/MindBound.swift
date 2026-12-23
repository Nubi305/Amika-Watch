import Foundation

// crash-hunt stall step 2 (the lead's R-27801 task, journey 1: she answers when texted): a time bound on her own mind's
// reply. No first token within `firstToken` seconds of the request, or no new token for `quiet` seconds once tokens
// came, ends the reply cleanly with `MindStalled`: the model is stopped (the stream's end stops it, as a Stop does),
// her turn ends with nothing more from her mind, and the app says an honest line and answers through the next rung.
// A reply that is slow but moving (each token within `quiet` of the last) is never cut, however long it runs.

/// The two limits on her mind's reply, in seconds.
public struct MindBound: Sendable, Equatable {
    /// From the request to the first token: waiting for the engine, loading it, and reading her prompt (prefill).
    public var firstToken: Double
    /// Between two tokens, once the first came.
    public var quiet: Double

    public init(firstToken: Double, quiet: Double) { (self.firstToken, self.quiet) = (firstToken, quiet) }
}

/// Her mind's reply was cut by its bound.
public struct MindStalled: Error, Equatable, Sendable {
    public enum Kind: String, Sendable { case noFirstToken = "no first token", stalled = "stalled mid-reply" }
    public var kind: Kind
    /// Tokens that came before the cut.
    public var tokens: Int

    /// How her session's error event names this failure ("model failed: MindStalled"): the app reads it to tell a cut
    /// from a model that failed.
    public static let eventName = "MindStalled"
}

/// Her model with `bound` on each reply (wraps BrainMindModel in the app).
public final class BoundedBrainModel: BrainModel, @unchecked Sendable {
    public let inner: BrainModel
    public let bound: MindBound
    /// How often the bound is checked (a quarter of the smaller limit, at most a second).
    let tick: Double
    let now: @Sendable () -> Double
    let pause: @Sendable (Double) async -> Void

    public convenience init(_ inner: BrainModel, bound: MindBound) {
        self.init(inner, bound: bound, now: { ProcessInfo.processInfo.systemUptime },
                  pause: { try? await Task.sleep(nanoseconds: UInt64(max(0, $0) * 1_000_000_000)) })
    }

    init(_ inner: BrainModel, bound: MindBound, now: @escaping @Sendable () -> Double,
         pause: @escaping @Sendable (Double) async -> Void) {
        (self.inner, self.bound, self.now, self.pause) = (inner, bound, now, pause)
        tick = min(1, min(bound.firstToken, bound.quiet) / 4)
    }

    public func stream(_ messages: [BrainMessage]) -> AsyncThrowingStream<String, Error> {
        bound.stream(inner.stream(messages), tick: tick, now: now, pause: pause)
    }
}

extension MindBound {
    /// Any model's reply with this bound (Apple's on-device model has no BrainModel to wrap: Lite and the phone brain).
    /// `onCut`: the bound cut it, told before the stream breaks.
    public func stream(_ upstream: AsyncThrowingStream<String, Error>,
                       onCut: @escaping @Sendable () -> Void = {}) -> AsyncThrowingStream<String, Error> {
        stream(upstream, onCut: onCut, tick: min(1, min(firstToken, quiet) / 4), now: { ProcessInfo.processInfo.systemUptime },
               pause: { try? await Task.sleep(nanoseconds: UInt64(max(0, $0) * 1_000_000_000)) })
    }

    /// `stage`: what the probe's stage log calls a cut (her mind's, or the Bridge's stream). `cut`: what a cut throws.
    func stream<Piece: Sendable>(_ reply: AsyncThrowingStream<Piece, Error>, onCut: @escaping @Sendable () -> Void = {},
                                 stage: String = "mind-cut", cut: @escaping @Sendable (MindStalled) -> any Error = { $0 }, tick: Double, now: @escaping @Sendable () -> Double,
                                 pause: @escaping @Sendable (Double) async -> Void) -> AsyncThrowingStream<Piece, Error> {
        let (upstream, bound) = (UncheckedBox(reply), self)
        return AsyncThrowingStream { go in
            let progress = ReplyProgress()
            let reader = Task {
                do {
                    for try await token in upstream.value {
                        guard progress.took() else { return }
                        go.yield(token)
                    }
                    if progress.end() { go.finish() }
                } catch {
                    if progress.end() { go.finish(throwing: error) }
                }
            }
            let watch = Task {
                // The time watched, not the time passed: a tick that took far longer than asked is the app suspended (they
                // left it mid-reply), when no token could come, and it counts as two ticks at most.
                var (seen, waited, last) = (0, 0.0, now())
                while !Task.isCancelled {
                    await pause(tick)
                    guard !Task.isCancelled, let tokens = progress.tokensIfRunning else { return }
                    let time = now()
                    waited += min(time - last, 2 * tick)
                    last = time
                    if tokens != seen {
                        (seen, waited) = (tokens, 0)
                        continue
                    }
                    let limit = tokens == 0 ? bound.firstToken : bound.quiet
                    guard waited >= limit else { continue }
                    guard progress.end() else { return }
                    let kind: MindStalled.Kind = tokens == 0 ? .noFirstToken : .stalled
                    TurnStages.mark(stage, "\(kind.rawValue) n=\(tokens)")
                    reader.cancel()  // her model's stream ends cancelled: it is stopped, as a Stop stops it
                    onCut()
                    go.finish(throwing: cut(MindStalled(kind: kind, tokens: tokens)))
                    return
                }
            }
            go.onTermination = { _ in
                reader.cancel()
                watch.cancel()
            }
        }
    }
}

/// Tokens so far and whether the reply ended (by its model or by the bound), read from the reader and the watch.
final class ReplyProgress: @unchecked Sendable {
    private let lock = NSLock()
    private var tokens = 0
    private var ended = false

    /// A token came: false once the reply ended (the bound cut it), so nothing more is handed on.
    func took() -> Bool { lock.withLock { if ended { return false }; tokens += 1; return true } }

    /// Ends the reply: true for the first caller only.
    func end() -> Bool { lock.withLock { if ended { return false }; ended = true; return true } }

    var tokensIfRunning: Int? { lock.withLock { ended ? nil : tokens } }
}

/// What follows a reply her bound cut (the app's step after her turn): never a Stop left showing with nothing coming.
public enum MindCut {
    /// Said before the next rung's answer (Apple Intelligence on this iPhone, Lite).
    public static let leadLine = "My mind on this iPhone got stuck on that, so I stopped it. Here's a quicker answer:"
    /// Said alone when no rung is there (no Mac, no Apple Intelligence): what happened, and what to do.
    public static let aloneLine = "My mind on this iPhone got stuck on that, so I stopped it. Ask me again in a moment?"
    /// After a reply cut partway: what was said stands, and this says why it ends there.
    public static let partLine = "My mind got stuck partway there, so I stopped it."

    public enum Next: Sendable, Equatable {
        /// The Mac is there: the same turn goes to it (as any failure before a word).
        case mac
        /// No Mac: the lead line, then the next rung's answer.
        case nextRung
        /// No Mac and no rung: the honest line alone.
        case lineAlone
        /// Part of her reply went out: it ends there, with the part line.
        case endWithPartLine
    }

    public static func next(sentAnything: Bool, macAway: Bool, rungAvailable: Bool) -> Next {
        if sentAnything { return .endWithPartLine }
        if !macAway { return .mac }
        return rungAvailable ? .nextRung : .lineAlone
    }

    /// Her session's events say the bound cut her reply ("model failed: MindStalled").
    public static func wasCut(_ events: [BrainEvent]) -> Bool {
        events.contains { if case .error(let e) = $0 { e.hasSuffix(MindStalled.eventName) } else { false } }
    }

    /// The next rung's answer as she says it.
    public static func withLead(_ answer: String) -> String { "\(leadLine) \(answer)" }

    /// Her reply's snapshots (BrainPhoneTurn.snapshots), ending with `partLine` when her bound cut it partway
    /// (review-62 SHOULD 5): the part line is then the end of her reply, so it is voiced, sent to the Watch and kept
    /// in Chat with the rest of it, as any sentence of hers. `cut` is read once the stream broke (her session's
    /// `finished` sets it first). Anything else passes through unchanged: a cut before a word still breaks the
    /// stream (the next rung answers), and a failure that is not a cut still fails.
    public static func endingWithPartLine(_ snapshots: AsyncThrowingStream<String, Error>,
                                          cut: @escaping @Sendable () -> Bool) -> AsyncThrowingStream<String, Error> {
        let upstream = UncheckedBox(snapshots)
        return AsyncThrowingStream { go in
            let task = Task {
                var latest = ""
                do {
                    for try await snapshot in upstream.value {
                        latest = snapshot
                        go.yield(snapshot)
                    }
                    go.finish()
                } catch {
                    let said = latest.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !Task.isCancelled, cut(), !said.isEmpty else { return go.finish(throwing: error) }
                    TurnStages.mark("mind-part-line")
                    go.yield("\(said) \(partLine)")
                    go.finish()
                }
            }
            go.onTermination = { _ in task.cancel() }  // Stop, barge-in: her turn's stream ends, and her model with it
        }
    }
}

extension MindBound {
    /// Her mind's bound on this iPhone, from the release probe's stage log (Compile 50778812266, the iOS simulator's
    /// CPU, the slowest place she has run: F-crash-hunt-56407). Her first token came 122 s after the request with a
    /// cold load (25 s load, 97 s reading 26 messages) and 13 s warm: 180 s is 1.5x the slowest, so a slow first
    /// token is never cut. Once tokens came, ten of them took 35-59 s (3.5-5.9 s each); 30 s of quiet is 5x the
    /// slowest average gap. Neither reply ever stopped moving: those were slow, not stalled.
    public static let onDevice = MindBound(firstToken: 180, quiet: 30)

    /// Apple's on-device model (Lite, and the phone brain without her mind): it had no bound, so a reply that never
    /// came held the turn open and every later Send only queued. Chosen, not measured (the simulator can't run it):
    /// far past the second or so a reply should take to begin, short enough that Chat comes back.
    public static let apple = MindBound(firstToken: 60, quiet: 30)
}
