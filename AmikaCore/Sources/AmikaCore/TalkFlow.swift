import Foundation

// talk-flow (docs/briefs/talk-flow.md): a talk that needs no touch and no Mac.
//
// Item 1, phone-first wake: the iPhone-alone wake request and the Home Talk button take the same route and order as
// Chat's Talk button (PhoneModel.phoneTurn): her mind on the iPhone first, the Mac only where that path asks it. A
// person who never paired a Mac never sees or hears a line about a Mac or a Bridge on that turn (`NoMacText`).
// Item 2, a stop phrase took the turn (StopPhrase): nothing is answered; on a Watch turn the Watch gets the end of a
// stopped turn (`StopEnding`), the message it already handles for Stop (her voice stops, no bubble, Talk ready), naming
// the act (`stop_phrase`); `StopEnding.talkInput` tells Voice Chat to listen again ("stop") or end ("that's all").

/// crash-hunt: why nothing on this iPhone answered a person with no Mac (NoMacText.line). `liteOff`: Apple
/// Intelligence is off on an iPhone that has it, so turning it on gives them Lite Amika.
public enum NoAnswerWhy: Sendable, Equatable {
    case mindNotDownloaded(liteOff: Bool)
    case mindDownloading(percent: Int?)
    case mindOffAfterCrash(liteOff: Bool)
    case mindNotReady
    /// crash-shield: the app started in Safe Mode after closing unexpectedly; her mind is resting (SafeMode).
    case safeMode

    /// From what the app knows at the turn's end.
    public static func of(mindReady: Bool, downloading: Bool, done: Int?, total: Int, mindOff: Bool,
                          lite: LiteAvailability, safeMode: Bool = false) -> NoAnswerWhy {
        let liteOff = lite == .appleIntelligenceNotEnabled
        if safeMode { return .safeMode }
        if mindOff { return .mindOffAfterCrash(liteOff: liteOff) }
        if mindReady { return .mindNotReady }
        if downloading { return .mindDownloading(percent: done.flatMap { total > 0 ? min(99, $0 * 100 / total) : nil }) }
        return .mindNotDownloaded(liteOff: liteOff)
    }
}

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

    /// crash-hunt: `shown` with the line that says what is missing and what to do (NoAnswerWhy), not "try again".
    public static func shown(_ text: String, paired: Bool, why: NoAnswerWhy?) -> String {
        guard !paired, mentionsMac(text) else { return text }
        fired.add()
        return line(why)
    }

    /// crash-hunt: `shown(_:original:paired:)` with the line for `why`.
    public static func shown(_ reply: TalkResponse, original: TalkResponse?, paired: Bool, why: NoAnswerWhy?) -> TalkResponse {
        guard appMade(reply, original: original) else { return reply }
        var reply = reply
        reply.text = shown(reply.text, paired: paired, why: why)
        return reply
    }

    /// The line for a person with no Mac when nothing on this iPhone could answer: what is missing and what to do,
    /// in one plain line; `line` when nothing better is known (her mind is there but not ready this moment).
    public static func line(_ why: NoAnswerWhy?) -> String {
        guard let why else { return line }
        let intelligence = " Or turn on Apple Intelligence in iPhone Settings for Lite Amika."
        switch why {
        case .mindNotDownloaded(let liteOff):
            return "I can't answer yet: my mind isn't on this iPhone. Download it in Settings > Her Mind." + (liteOff ? intelligence : "")
        case .mindDownloading(let percent):
            return "My mind is still downloading" + (percent.map { " (\($0)%)" } ?? "") + ". I'll answer as soon as it's here."
        case .mindOffAfterCrash(let liteOff):
            return "My mind is off on this version after a crash. Turn it back on with Try again in Settings > About > Crashes and Hangs, or wait for the next update." + (liteOff ? intelligence : "")
        case .mindNotReady:
            return "I couldn't answer that just now. Try me again; if it keeps happening, restart the app, and you can share what happened from Settings > About > Crashes and Hangs."
        case .safeMode:
            return SafeMode.chatLine
        }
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
    /// text and audio final, nothing in them), carrying which phrase took it (`stop_phrase`). WatchViewModel stops her
    /// voice, shows no bubble and makes Talk ready, then hands `talkInput(after:)` to its TalkModeController.
    public static func watchMessage(_ stop: StopPhrase.Outcome, id: String, sessionId: String,
                                    timestamp: TimeInterval) -> TalkReplyChunk {
        var chunk = TalkReplyChunk(id: id, sessionId: sessionId, textChunk: "", textIsFinal: true, audioChunk: nil,
                                   audioChunkIndex: 0, audioTotalChunks: 0, audioIsFinal: true, avatarState: "idle",
                                   fallback: false, error: "interrupted", timestamp: timestamp)
        chunk.stopPhrase = stop
        return chunk
    }

    /// What the Watch's talk modes are told once a stopped turn's message is handled (reviewer 38-9), so the two
    /// phrases do as their names say: "stop" (`.stopVoice`) stops her and Voice Chat listens again (`.replyFinished`,
    /// which opens the mic only while a Voice Chat is open); "that's all" (`.endTalk`) ends the open Voice Chat
    /// (`.stop`). Any other message, a Watch Stop tap's "interrupted" included: nil, nothing is told (as before).
    public static func talkInput(after chunk: TalkReplyChunk) -> TalkInput? {
        guard chunk.error == "interrupted", chunk.textIsFinal, let stop = chunk.stopPhrase else { return nil }
        switch stop {
        case .stopVoice: return .replyFinished
        case .endTalk: return .stop
        }
    }
}

/// When the iPhone tells the Watch about the Bridge. Only with a Mac paired (an API key saved): with none there is no
/// Bridge to report, and the Watch's "Bridge offline - Check Mac is on" banner comes only from this message, so a
/// person who never set up a Mac never sees it (review E1; the lead's no-Mac walk).
public enum BridgeStatusReport {
    public static func message(apiKey: String, bridgeUp: Bool, brainUp: Bool,
                               id: String = UUID().uuidString, at: TimeInterval = Date().timeIntervalSince1970) -> WCMessage? {
        guard !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return .bridgeStatus(BridgeStatus(id: id, timestamp: at, bridgeConnected: bridgeUp, openAmikaConnected: brainUp))
    }
}

/// voice-turns, the lead's step 4: a turn whose words came back empty (the iPhone's or the Bridge's speech-to-text
/// heard nothing: error "stt_empty", the didNotHear line as its text) is not an answer. In an open Voice Chat the
/// Watch listens again, quietly: no line, no voice, no transcript entry, nothing booked; the empty listens in a row
/// still end the talk at `TalkModeController.emptyListensToEnd` (`TalkInput.heardNothing`, as for a listen the
/// Watch's own VAD found empty). Tap and hold keep the line: nobody is listening for a next turn there.
public enum EmptyWords {
    public static let error = "stt_empty"

    /// The Watch: the end of this turn means "listen again" rather than a line to show. Never for a reply that carries
    /// the crisis card (crisis audit hole 9): its line and card are shown, whatever its error says.
    public static func listensAgain(after chunk: TalkReplyChunk, mode: TalkMode, conversationActive: Bool) -> Bool {
        chunk.care?.showsCard != true && chunk.error == error && chunk.textIsFinal && mode == .voiceChat
            && conversationActive
    }

    /// The iPhone: a Watch turn that heard nothing is not a turn (no Chat line, not said here); the Watch still gets
    /// the reply and decides by its mode. A turn made on the iPhone keeps its line: someone there is looking. A reply
    /// that carries the crisis card is never quiet (crisis audit hole 9): its Chat line and card are kept.
    public static func quietOnPhone(_ reply: TalkResponse, repliesToWatch: Bool) -> Bool {
        reply.care?.showsCard != true && reply.error == error && repliesToWatch
    }
}
