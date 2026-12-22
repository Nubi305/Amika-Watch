import Foundation

// Crash-hunt review-62: every wait a turn makes on something outside this app's own code has a limit, so a call that
// never answers costs her one answer and never the Chat behind it. The limits, in one place; each is chosen, not
// measured, unless it says otherwise. Not here, on purpose: iOS's own permission prompts, which wait for the person
// (cutting one would say "I couldn't" while the prompt is still up, and a late yes would then do it).

public enum AwaitBound {
    /// iOS's notification settings (whether she may ring, whether the Lock Screen shows words).
    public static let settings: TimeInterval = 3
    /// A firm reminder's follow-ups, all of them, after the reminder itself is booked.
    public static let followUps: TimeInterval = 10
    /// Arming or stopping one place watch (CLMonitor).
    public static let placeWatch: TimeInterval = 10
    /// One Maps search; a travel time after it.
    public static let maps: TimeInterval = 10
    public static let travelTime: TimeInterval = 5
    /// One web lookup in all (the request's own 8 s counts silence only).
    public static let web: TimeInterval = 15
    /// Their music library read for a mood or an artist.
    public static let library: TimeInterval = 10
    /// iOS opening the call prompt or Shortcuts. Past it she never says it failed: it may still open.
    public static let open: TimeInterval = 10
    /// One Health query.
    public static let health: TimeInterval = 10
    /// The launch's check of her model's file (a small record and a file size).
    public static let mindFile: TimeInterval = 3
    /// The pocket plan, which can wait behind a load of her model: the slowest load seen took 25 s (Compile
    /// 50778812266, the simulator's CPU), so a slow load still gets her answer.
    public static let plan: TimeInterval = 30
    /// Her learner told that they are talking, and that a turn carries shared words.
    public static let learnerNote: TimeInterval = 2
    /// Her learner given a finished turn (one database write).
    public static let learnerKeep: TimeInterval = 5
    /// SpeechAnalyzer, its set-up included (its own 10 s starts after the set-up).
    public static let speechToText: TimeInterval = 15
    /// One recording, in real time: the recorder's own 5 s and 10 s count sound, and a microphone that gives none
    /// would never reach them.
    public static let recording: TimeInterval = 20
    /// Their calendar or contacts read (EventKit, Contacts): off the main thread, and she says so past it.
    public static let personalRead: TimeInterval = 8
    /// The next turn's wait for one Stop ended whose hands have not let go yet.
    public static let olderTurn: TimeInterval = 10
    /// How long a paused voice (a call, Siri) holds its turn. After it the turn ends and Chat is free; Resume still
    /// plays the rest.
    public static let pausedVoice: TimeInterval = 60
    /// The Bridge's stream with keep-alives and no event of her reply (the Bridge's own longest wait for a talk is
    /// shorter: BridgeClient.turnTimeout).
    public static let bridgeSilence: TimeInterval = 60
}

/// A value of the system's that is not marked Sendable, handed whole from one side of a bounded wait to the other
/// (Deadline.value). Only for a value nobody else touches after.
public struct Handed<Value>: @unchecked Sendable {
    public let value: Value
    public init(_ value: Value) { self.value = value }
}
