import Foundation

// One owner for the Watch's shared audio session (watch-real, docs/COMPANION_NEXT.md problem 1).
// Every part of the Watch that needs the session (Talk, the wake mic, the hour line, an hourly clip, a Look answer,
// the Lab) says so here, and lets go here. The owner says when to set the category, when to activate and when to
// deactivate: only when the last holder lets go. Nothing else on the Watch touches AVAudioSession's active state.
// Pure, so the rules are tested on Linux; the Watch applies the actions on its audio queue (AudioSessionDriver).

/// Who holds the Watch's audio session.
public enum AudioHolder: String, Sendable, CaseIterable, Hashable {
    /// A Talk turn, from the start of listening to the end of her reply.
    case talk
    /// Always Listening's wake mic, while it captures.
    case wakeMic
    /// Her spoken hour line (Companion Mode: a clip or the system voice).
    case hourLine
    /// An hourly clip the person tapped.
    case clip
    /// A Look answer spoken outside a Talk turn.
    case look
    /// A Lab check (loopback, a played tone).
    case lab

    /// True when this holder records: the session must allow the mic.
    public var records: Bool {
        switch self {
        case .talk, .wakeMic, .lab: true
        case .hourLine, .clip, .look: false
        }
    }
}

/// The category and mode the session runs with. Mirrors the AVAudioSession values the Watch uses.
public enum AudioSessionConfig: String, Sendable, Equatable {
    /// Talk: play-and-record, voice chat mode, Bluetooth A2DP allowed (VoicePlayer.activateSession before watch-real).
    case talk
    /// The wake mic alone: play-and-record, default mode (AlwaysListeningEngine before watch-real).
    case listen
    /// Playback only: spoken audio (the hour line, a clip, a Look answer).
    case playback

    public var records: Bool { self != .playback }
}

/// What the Watch must do to the session, in order.
public enum AudioSessionAction: Sendable, Equatable {
    case setCategory(AudioSessionConfig)
    case activate
    /// Deactivate, letting other apps' audio resume (`.notifyOthersOnDeactivation`).
    case deactivate
}

public struct AudioSessionOwner: Sendable, Equatable {
    public private(set) var holders: Set<AudioHolder> = []
    /// The config set on the session now; nil before the first set.
    public private(set) var config: AudioSessionConfig?
    public private(set) var active = false
    /// Counts, for the Lab and the tests.
    public private(set) var activations = 0
    public private(set) var deactivations = 0

    public init() {}

    /// The config the holders want. A recording holder wins over playback; Talk's voice chat mode over the wake mic's.
    public static func wanted(for holders: Set<AudioHolder>) -> AudioSessionConfig? {
        if holders.isEmpty { return nil }
        if holders.contains(.talk) || holders.contains(.lab) { return .talk }
        if holders.contains(.wakeMic) { return .listen }
        return .playback
    }

    /// `holder` needs the session. Returns what to do (nothing when it is already set up as needed).
    public mutating func acquire(_ holder: AudioHolder) -> [AudioSessionAction] {
        holders.insert(holder)
        return settle()
    }

    /// `holder` is done. The session is deactivated only when no holder is left.
    public mutating func release(_ holder: AudioHolder) -> [AudioSessionAction] {
        guard holders.remove(holder) != nil else { return [] }
        return settle()
    }

    /// Warm-up (the Talk screen appeared): the category `holder` will need, set ahead while nothing holds the
    /// session, so the tap that starts a turn only activates. Never while active: that could change the category
    /// under a holder that is playing or listening. Changes `config` only, holds nothing.
    public mutating func prepare(for holder: AudioHolder) -> [AudioSessionAction] {
        guard !active, let want = Self.wanted(for: holders.union([holder])), config != want else { return [] }
        config = want
        return [.setCategory(want)]
    }

    /// The system deactivated the session under us (an interruption): the next acquire activates again.
    public mutating func systemDeactivated() {
        active = false
    }

    public func holds(_ holder: AudioHolder) -> Bool { holders.contains(holder) }

    private mutating func settle() -> [AudioSessionAction] {
        guard let want = Self.wanted(for: holders) else {
            guard active else { return [] }
            active = false
            deactivations += 1
            return [.deactivate]
        }
        var actions: [AudioSessionAction] = []
        if config != want, !keepsOpenMic(changingTo: want) {
            config = want
            actions.append(.setCategory(want))
        }
        if !active {
            active = true
            activations += 1
            actions.append(.activate)
        }
        return actions
    }

    /// While the session is active and records, its config is not changed: changing the mode under a running mic
    /// reconfigures its engine (the wake mic stops on a configuration change), so Talk joining the open wake mic
    /// records in the wake mic's mode. A playback holder joining a recording session plays through it unchanged, and
    /// a recorder leaving keeps the config until the last holder goes, so a clip never switches the category under
    /// the wake mic. A session that only plays is changed to record when a recorder comes.
    private func keepsOpenMic(changingTo want: AudioSessionConfig) -> Bool {
        active && config?.records == true
    }
}
