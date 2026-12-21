import Foundation

// ways-in take 1 (docs/research/TAKE_SHEETS_2026-12.md section 6; idea from VivaDicta, no code copied, R-017): the iPhone
// answers what the Watch sends with no Mac. What already did: a Watch Talk (TalkChunk.streams is always set, so the
// iPhone's own brain is asked first, PhoneModel.answerAudioSteps) and an errand (PhoneWristErrands, the one door). The gap
// closed here: a turn typed or dictated on the Watch (TextRequest) never asked for a reply in parts, and the iPhone asks
// its own brain only for a turn that did (PhoneModel.answerTextSteps), so with no Mac it went to Lite or a fixed line,
// never her mind. Still waiting on the Mac: Quick Ideas (IdeaRelay); where an idea lands without one is the lead's call.

public enum WatchTurnBrain {
    /// A Watch turn typed or dictated: asks for her reply in parts, as a Talk does, so this iPhone's brain may answer it.
    public static func textRequest(id: String, sessionId: String, text: String, timestamp: TimeInterval,
                                   context: WatchContext) -> TextRequest {
        var request = TextRequest(id: id, sessionId: sessionId, text: text, timestamp: timestamp, context: context)
        request.streams = true
        return request
    }

    /// Whether the Mac counts as away for this turn: the rule PhoneModel.answerOnIPhone writes out on its own line
    /// (MacNeedTalkTests pins that line; WatchTurnBrainTests checks it is still this rule). In Lite, or, with her mind
    /// ready, a Mac never paired or not heard from (MacPresence). Away, a turn without a Mac part is hers on this iPhone.
    /// Before her mind is ready a Mac never paired is not "away": the turn tries the Mac's route, which fails at once
    /// with no Bridge address, and Lite answers on this iPhone (LiteSwitch).
    public static func macAway(paired: Bool, lite: LiteSwitch, herMindReady: Bool, now: TimeInterval) -> Bool {
        lite.mode == .lite || (herMindReady && MacPresence.of(paired: paired, lite: lite, now: now) == .away)
    }
}
