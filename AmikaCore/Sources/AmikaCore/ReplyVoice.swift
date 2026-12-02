import Foundation

/// What a Talk reply does with its audio on the Watch. A quiet-hours wake turn (D-007) is text + haptic only,
/// whatever audio the Bridge sends: its audio chunks are dropped, and the turn ends with the text instead of after
/// playback (so the wake mic does not reopen while she is still talking).
public struct ReplyVoice: Sendable, Equatable {
    public var voiceSetting: Bool
    public var quietWakeTurn: Bool
    /// The iPhone is saying this reply (`TalkReplyChunk.spokenOnPhone`, docs/VOICE.md): text only on the Watch.
    public var spokenOnPhone: Bool

    public init(voiceSetting: Bool, quietWakeTurn: Bool = false, spokenOnPhone: Bool = false) {
        self.voiceSetting = voiceSetting
        self.quietWakeTurn = quietWakeTurn
        self.spokenOnPhone = spokenOnPhone
    }

    public var speaks: Bool { voiceSetting && !quietWakeTurn && !spokenOnPhone }
    public var endsWithText: Bool { !speaks }
    public func playable(_ ready: [Data]) -> [Data] { speaks ? ready : [] }
}
