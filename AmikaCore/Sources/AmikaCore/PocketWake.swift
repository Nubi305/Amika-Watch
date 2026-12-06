import Foundation

// phone-pocket: the background task that keeps the iPhone app running while it answers a Watch Talk with the phone
// locked or the app not in front (docs/briefs/phone-pocket.md). A Watch sendMessage wakes the app in the background
// for an undocumented window; UIApplication.beginBackgroundTask asks for more ("up to 30 seconds, not guaranteed",
// F-phone-01). This is the rule for when to hold one and when to let it go, as a value the tests drive with a fake
// clock (PocketWakeTests); PhonePocket.swift carries out its actions with UIKit.
//
// The rule: a task is held from the first sign of a turn (talk_start or its first chunk) until the turn's last
// reply chunk went to the Watch, the Watch stopped or timed out the turn, or time runs short. One task covers every
// open turn. It always ends: on the last turn's end, on idleness, before iOS's remaining time runs out, and at once
// in the expiration handler; `tick` is called every second while one is held.

public struct PocketWake: Sendable, Equatable {
    public enum Action: Sendable, Equatable {
        /// Call beginBackgroundTask (named for the turn that opened it).
        case begin(turn: String)
        /// Call endBackgroundTask for the task held now.
        case end(reason: EndReason)
        /// Tell the Watch this turn will get no reply (talk_timeout), before the task ends: an open turn is never left
        /// to wait out the Watch's own 40 s (fable-app review, item 6).
        case tellWatch(turn: String)
    }

    public enum EndReason: String, Sendable, Equatable, Codable, CaseIterable {
        /// Every open turn sent its last reply chunk (or was stopped or timed out by the Watch).
        case finished
        /// No sign of progress (chunk in or out, load, prefill, token, voice) for `idleLimit`: the turn was lost; the
        /// Watch is told at once (`tellWatch`).
        case idle
        /// iOS's remaining background time fell under `margin`.
        case outOfTime = "out_of_time"
        /// iOS called the expiration handler.
        case expired
    }

    /// The longest step of an answer that reports no progress on its way: her voice's first sentence (Kokoro).
    public static let voiceBudget: TimeInterval = 6
    /// No sign of progress for this long ends the task. A cold load (PocketReload.loadBudget) and the first sentence's
    /// voice are the longest silent steps, so it covers both with 4 s to spare: 30 s. Under the Watch's wait
    /// (TalkMachine.giveUpAfter, 40 s), so a lost turn still ends here first and the Watch hears why.
    public static let idleLimit: TimeInterval = PocketReload.loadBudget + voiceBudget + 4
    /// End this long before iOS's remaining time runs out: an app that overruns is killed, not suspended.
    public static let margin: TimeInterval = 3

    /// Open turns and when each last moved.
    public private(set) var turns: [String: TimeInterval] = [:]
    /// A task is held now, since this time.
    public private(set) var heldSince: TimeInterval?
    /// Turns that ended: a late chunk of one does not open a new task.
    private var ended: [String] = []

    public init() {}

    public var isHolding: Bool { heldSince != nil }

    /// talk_start, a talk_request chunk or a text_request arrived, or a reply chunk is being sent for this turn.
    public mutating func activity(turn: String, at now: TimeInterval) -> [Action] {
        guard !ended.contains(turn) else { return [] }
        turns[turn] = now
        guard heldSince == nil else { return [] }
        heldSince = now
        return [.begin(turn: turn)]
    }

    /// A sign the turn is still being answered: her mind loading or loaded, the prompt read, a token, a sentence's
    /// voice. It moves an open turn's clock only: it never opens a task or a turn that ended.
    public mutating func progress(turn: String, at now: TimeInterval) {
        guard turns[turn] != nil else { return }
        turns[turn] = now
    }

    /// The turn's last reply chunk was sent, or the Watch stopped it (talk_interrupted), or it timed out.
    public mutating func finished(turn: String, at now: TimeInterval) -> [Action] {
        guard turns.removeValue(forKey: turn) != nil else { return [] }
        ended.append(turn)
        if ended.count > 64 { ended.removeFirst(ended.count - 64) }
        guard turns.isEmpty, heldSince != nil else { return [] }
        return release(.finished)
    }

    /// Every second while a task is held. `remaining` is UIApplication.backgroundTimeRemaining (huge in front).
    public mutating func tick(at now: TimeInterval, remaining: TimeInterval) -> [Action] {
        guard heldSince != nil else { return [] }
        if remaining < Self.margin { return release(.outOfTime) }
        let lost = turns.filter { now - $0.value >= Self.idleLimit }.keys.sorted()
        guard !lost.isEmpty else { return [] }
        for turn in lost { turns[turn] = nil; ended.append(turn) }
        let told = lost.map { Action.tellWatch(turn: $0) }
        return turns.isEmpty ? told + release(.idle) : told
    }

    /// Her mind dropped this turn without a word (Delete All came while it waited: BrainTurnFailed.deleted): no reply
    /// is coming, so the Watch is told at once, the same release as a turn lost to `idleLimit` (`tick`), instead of
    /// after 30 s of silence. Nothing for a turn that already ended (its last chunk went out, or the Watch stopped it).
    public mutating func dropped(turn: String, at now: TimeInterval) -> [Action] {
        guard turns.removeValue(forKey: turn) != nil else { return [] }
        ended.append(turn)
        if ended.count > 64 { ended.removeFirst(ended.count - 64) }
        let told = [Action.tellWatch(turn: turn)]
        return turns.isEmpty && heldSince != nil ? told + release(.idle) : told
    }

    /// iOS's expiration handler: end now, whatever is open.
    public mutating func expired() -> [Action] {
        guard heldSince != nil else { return [] }
        return release(.expired)
    }

    /// Every turn still open is told first (talk_timeout), then the task ends.
    private mutating func release(_ reason: EndReason) -> [Action] {
        heldSince = nil
        let open = turns.keys.sorted()
        ended += open
        turns = [:]
        if ended.count > 64 { ended.removeFirst(ended.count - 64) }
        return open.map { Action.tellWatch(turn: $0) } + [.end(reason: reason)]
    }

    /// The reply chunk that ends a turn: the whole text sent and no more voice to come (ReplyRelay's last chunk, a
    /// text-only reply, StreamRelay's closing chunk), or an error reply.
    public static func isLast(_ chunk: TalkReplyChunk) -> Bool {
        if !chunk.error.isEmpty { return true }
        guard chunk.audioIsFinal else { return false }
        return chunk.textIsFinal || chunk.audioTotalChunks > 0
    }

    /// The turn a Watch message opens, moves or ends, for the iPhone's receive path.
    public enum Event: Sendable, Equatable {
        case activity(String)
        case finished(String)
    }

    public static func event(for message: WCMessage) -> Event? {
        switch message {
        case .talkStart(let id, _, _): .activity(id)
        case .talkRequest(let chunk): .activity(chunk.id)
        case .textRequest(let request): .activity(request.id)
        case .talkInterrupted(let id, _, _), .talkTimeout(let id, _): .finished(id)
        case .talkReply(let chunk): isLast(chunk) ? .finished(chunk.id) : .activity(chunk.id)
        default: nil
        }
    }
}

extension PocketWake {
    /// Her reply's snapshots as they come, each one also a sign of progress (`onProgress`, then PocketWake.progress):
    /// a long answer that sends no chunk yet (a cold prompt, a long first sentence) keeps its background task.
    public static func watching(_ snapshots: AsyncThrowingStream<String, Error>,
                                onProgress: @escaping @Sendable () -> Void) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    for try await snapshot in snapshots {
                        onProgress()
                        continuation.yield(snapshot)
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
