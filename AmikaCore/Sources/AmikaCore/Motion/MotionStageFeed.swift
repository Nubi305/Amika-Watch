import Foundation

/// What the iPhone's 3D stage tells MotionDirector each frame (take sheet live-3d take 6): her state, the person's
/// Reduce Motion, whether this is a care turn, her voice's loudness while she talks, and her line's tone; and the
/// person's voice while she listens, read for nods and for when they stop (ListenCues, the drawn look's own reading).
/// Pure, so it is tested on Linux; Live3DStage holds one and passes it what the phone knows.
public struct MotionStageFeed: Sendable, Equatable {
    private var listen = ListenCues()
    private var readySent: TimeInterval?

    public init() {}

    /// The frame's input. `voiceLevel`: her audio's loudness (0...1) while it plays, nil when silent or unknown;
    /// `care`: the turn she is answering was flagged (CareNotice), so her body keeps still and her face takes no
    /// happy or surprised.
    public static func input(state: PetState, reduceMotion: Bool, talking: Bool, voiceLevel: Double?, care: Bool,
                             tone: MotionToneCue? = nil) -> MotionInput {
        MotionInput(state: talking ? .talking : state,
                    voice: talking ? voiceLevel.map { MotionVoice(loudness: min(1, max(0, $0))) } : nil,
                    conditions: MotionConditions(reduceMotion: reduceMotion, care: care),
                    tone: tone)
    }

    /// One reading of the person's loudness at `t` (the director's clock): the cues it gives, each with the time to
    /// pass to `MotionDirector.cue` (the director adds its own nod and reaction delays).
    public mutating func hear(level: Double, at t: TimeInterval) -> [(cue: MotionCue, at: TimeInterval)] {
        listen.hear(level: level, at: t)
        var out: [(MotionCue, TimeInterval)] = []
        if let nod = listen.takeNod(at: t + ListenCues.nodDelay) {
            out.append((.lowPitchStretch, nod - ListenCues.nodDelay))
        }
        if let ready = listen.readying, readySent != ready {
            readySent = ready
            out.append((.personFinished, ready - ListenCues.readyAfter))
        }
        if listen.readying == nil { readySent = nil }
        return out
    }
}
