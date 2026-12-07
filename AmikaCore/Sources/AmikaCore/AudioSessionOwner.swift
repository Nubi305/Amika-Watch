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
    /// How many holds each kind has: two users of one kind (a Lab tone and a Lab loopback) each hold, and the kind
    /// lets go when the last of them does.
    public private(set) var holdCounts: [AudioHolder: Int] = [:]
    /// The kinds holding now.
    public var holders: Set<AudioHolder> { Set(holdCounts.keys) }
    /// The config set on the session now; nil before the first set (and after a media-services reset).
    public private(set) var config: AudioSessionConfig?
    public private(set) var active = false
    /// The system deactivated the session under us (an interruption) and it has not been activated since. A release
    /// in this time never activates: only an acquire (someone asks now) or the interruption's end does.
    public private(set) var interrupted = false
    /// The one-time warm cycle ran this launch.
    public private(set) var warmed = false
    /// Counts, for the Lab and the tests (the warm cycle is counted apart, in `warmCycles`).
    public private(set) var activations = 0
    public private(set) var deactivations = 0
    public private(set) var warmCycles = 0

    /// watch-real, lead's point 3: the first activation after launch is reported to take seconds on a real Watch
    /// (route negotiation with the iPhone; one developer's report, not measured here). When the Talk screen first
    /// appears, the session is activated once and let go if nobody holds it, so a tap does not pay it. Its cost:
    /// other audio on the Watch is interrupted once. The Lab shows "First activation: N ms" for the Device day.
    public static let warmsFirstActivation = true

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
        holdCounts[holder, default: 0] += 1
        return settle(mayActivate: true)
    }

    /// One hold of `holder` is done. The session is deactivated only when no hold is left. Never activates.
    public mutating func release(_ holder: AudioHolder) -> [AudioSessionAction] {
        guard let n = holdCounts[holder] else { return [] }
        if n > 1 { holdCounts[holder] = n - 1 } else { holdCounts[holder] = nil }
        return settle(mayActivate: false)
    }

    /// The activation the last actions asked for was refused by the system: the session is not active, and the next
    /// acquire (or the interruption's end) tries again.
    public mutating func activationFailed() {
        if active { activations -= 1 }
        active = false
    }

    /// Warm-up (the Talk screen appeared): the category `holder` will need, set ahead while nothing holds the
    /// session, so the tap that starts a turn only activates. Never while active: that could change the category
    /// under a holder that is playing or listening. Changes `config` only, holds nothing.
    public mutating func prepare(for holder: AudioHolder) -> [AudioSessionAction] {
        guard !active, let want = Self.wanted(for: holders.union([holder])), config != want else { return [] }
        config = want
        return [.setCategory(want)]
    }

    /// The one-time warm cycle (`warmsFirstActivation`): once per launch, only while nothing holds the session and it
    /// is inactive. Activate and deactivate, so the first real activation is already paid.
    public mutating func warmUp(for holder: AudioHolder = .talk) -> [AudioSessionAction] {
        guard Self.warmsFirstActivation, !warmed, holdCounts.isEmpty, !active else { return [] }
        warmed = true
        warmCycles += 1
        var actions = prepare(for: holder)
        actions += [.activate, .deactivate]
        return actions
    }

    /// The system deactivated the session under us (an interruption began): the holders stay; the interruption's
    /// end, or the next acquire, activates again.
    public mutating func systemDeactivated() {
        active = false
        interrupted = true
    }

    /// The interruption ended. With holders left: activate again (each recording holder then restarts its engine,
    /// `recordersToRestart`). With none: nothing.
    public mutating func interruptionEnded() -> [AudioSessionAction] {
        interrupted = false
        return settle(mayActivate: true)
    }

    /// The media services were reset: the session lost its category and is inactive. With holders left the category
    /// is set again and the session activated.
    public mutating func mediaServicesReset() -> [AudioSessionAction] {
        config = nil
        active = false
        interrupted = false
        return settle(mayActivate: true)
    }

    /// The holders whose engines must start again after the session came back (they record).
    public var recordersToRestart: [AudioHolder] {
        AudioHolder.allCases.filter { holdCounts[$0] != nil && $0.records }
    }

    public func holds(_ holder: AudioHolder) -> Bool { holdCounts[holder] != nil }

    private mutating func settle(mayActivate: Bool) -> [AudioSessionAction] {
        guard let want = Self.wanted(for: holders) else {
            guard active else { return [] }
            active = false
            deactivations += 1
            return [.deactivate]
        }
        var actions: [AudioSessionAction] = []
        if config != want, !keepsOpenMic(changingTo: want), active || mayActivate {
            config = want
            actions.append(.setCategory(want))
        }
        if !active, mayActivate {
            active = true
            interrupted = false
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
