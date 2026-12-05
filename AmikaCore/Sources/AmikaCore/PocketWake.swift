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
    }

    public enum EndReason: String, Sendable, Equatable, Codable, CaseIterable {
        /// Every open turn sent its last reply chunk (or was stopped or timed out by the Watch).
        case finished
        /// No chunk in or out for `idleLimit`: the turn was lost; the iPhone's own timeouts tell the Watch.
        case idle
        /// iOS's remaining background time fell under `margin`.
        case outOfTime = "out_of_time"
        /// iOS called the expiration handler.
        case expired
    }

    /// No chunk in or out for this long ends the task. Longer than the Watch's wait (TalkMachine.giveUpAfter, 40 s)
    /// would be pointless: iOS gives far less anyway.
    public static let idleLimit: TimeInterval = 25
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
        turns = turns.filter { now - $0.value < Self.idleLimit }
        if turns.isEmpty { return release(.idle) }
        return []
    }

    /// iOS's expiration handler: end now, whatever is open.
    public mutating func expired() -> [Action] {
        guard heldSince != nil else { return [] }
        return release(.expired)
    }

    private mutating func release(_ reason: EndReason) -> [Action] {
        heldSince = nil
        for turn in turns.keys { ended.append(turn) }
        turns = [:]
        if ended.count > 64 { ended.removeFirst(ended.count - 64) }
        return [.end(reason: reason)]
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
        case .talkInterrupted(let id, _), .talkTimeout(let id, _): .finished(id)
        case .talkReply(let chunk): isLast(chunk) ? .finished(chunk.id) : .activity(chunk.id)
        default: nil
        }
    }
}
