import Foundation

// talk-flow (docs/briefs/talk-flow.md): a talk that needs no touch and no Mac.
//
// Item 1, phone-first wake: the iPhone-alone wake request and the Home Talk button take the same route and order as
// Chat's Talk button (PhoneModel.phoneTurn): her mind on the iPhone first, the Mac only where that path asks it. A
// person who never paired a Mac never sees or hears a line about a Mac or a Bridge on that turn (`NoMacText`).
// Item 2, a stop phrase took the turn (StopPhrase): nothing is answered; on a Watch turn the Watch gets the end of a
// stopped turn (`StopEnding`), the message it already handles for Stop (her voice stops, no bubble, Talk ready).

public enum NoMacText {
    /// Said in place of a Mac or Bridge line to a person who never paired a Mac: in her voice, no Mac, no Bridge.
    public static let line = "I can't answer just now. Try me again in a moment."

    /// `text` as shown and said: unchanged once a Mac is paired; with none, a line naming the Mac, the Bridge or
    /// OpenAmika (BridgeError.userMessage, LiteReason.fallbackText) becomes `line`.
    /// The net, not the fix (the lead's ruling): every swap is counted, and a swap in a test is a bug for the path
    /// that made the line. The gate shows 0 fires on the no-Mac paths once their causes are fixed.
    public static func shown(_ text: String, paired: Bool) -> String {
        guard !paired, mentionsMac(text) else { return text }
        fired.add()
        return line
    }

    /// A reply the app made, the only kind the net reads (the lead's ruling on 7368574, D-431): an error line (a
    /// non-empty `error`: "bridge", "busy", "speech_off", LiteReason.fallbackText), or the Bridge's own fallback reply
    /// carried as `original`. Never Amika Lite's answer or her mind's words (`.lite(answer)`, error ""): a model that
    /// repeats "the Brooklyn Bridge" or "a Big Mac" keeps its answer.
    public static func appMade(_ reply: TalkResponse, original: TalkResponse?) -> Bool {
        !reply.error.isEmpty || (original != nil && reply == original)
    }

    /// `reply` with `shown` applied to its text when it is an app-made line; a model's words unchanged.
    public static func shown(_ reply: TalkResponse, original: TalkResponse?, paired: Bool) -> TalkResponse {
        guard appMade(reply, original: original) else { return reply }
        var reply = reply
        reply.text = shown(reply.text, paired: paired)
        return reply
    }

    /// How many lines were swapped since launch (or since `resetFires`).
    public static var fires: Int { fired.value }
    public static func resetFires() { fired.reset() }

    private static let fired = FireCount()
    private final class FireCount: @unchecked Sendable {
        private let lock = NSLock()
        private var count = 0
        func add() { lock.lock(); count += 1; lock.unlock() }
        func reset() { lock.lock(); count = 0; lock.unlock() }
        var value: Int { lock.lock(); defer { lock.unlock() }; return count }
    }

    /// The words a person with no Mac must never be shown or told on a turn (whole words, any case).
    public static func mentionsMac(_ text: String) -> Bool {
        text.range(of: #"\b(?:mac|macs|bridge|openamika)\b"#, options: [.regularExpression, .caseInsensitive]) != nil
    }
}

public enum StopEnding {
    /// The one message a Watch turn gets when a stop phrase took it: the end of a stopped turn (error "interrupted",
    /// text and audio final, nothing in them). WatchViewModel stops her voice, shows no bubble and makes Talk ready.
    public static func watchMessage(id: String, sessionId: String, timestamp: TimeInterval) -> TalkReplyChunk {
        TalkReplyChunk(id: id, sessionId: sessionId, textChunk: "", textIsFinal: true, audioChunk: nil, audioChunkIndex: 0,
                       audioTotalChunks: 0, audioIsFinal: true, avatarState: "idle", fallback: false, error: "interrupted",
                       timestamp: timestamp)
    }
}

public enum WakeWait {
    /// How long a wake request waits for another iPhone turn to end before it ends quietly itself (the lead's review
    /// of 7368574): the turn's own budget, BridgeClient.turnTimeout. A wake never hangs the mic owner.
    public static let limit: TimeInterval = BridgeClient.turnTimeout
    /// The poll step of that wait.
    public static let step: TimeInterval = 0.1

    /// Whether a wake that has waited `waited` seconds for the turn before it gives up.
    public static func givesUp(waited: TimeInterval) -> Bool { waited >= limit }
}
