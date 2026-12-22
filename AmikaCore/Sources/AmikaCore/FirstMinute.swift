import Foundation

// She answers from the first minute (docs/briefs/first-run.md step 6, from the lead after build 26): with no Mac ever
// paired and her mind not downloaded yet, Lite Amika (Apple's on-device model, docs/LITE.md) answers typed and spoken
// turns on the iPhone alone. Before this, such a turn went to the Mac's path first (the auto choice had fewer than
// three Mac turns measured, so it picked the Mac), failed there, and only then reached Lite; with Apple Intelligence
// off it ended on "I can't answer just now", which said nothing true about why. Plain logic, tested on Linux; the
// app (PhoneModel answerOnIPhone, liteRoute, liteUnavailable) wires it. The crisis screen still runs first on every
// one of these paths: the turn's verdict is made before any reply (phoneTurn's screenFirst, TurnVerdicts) and the
// reply goes through CrisisBackstop (onPhone), the line below included.

public enum PhoneOnlyTurn {
    /// Whether the Mac is away for a turn, known before it begins. Never paired: away, whatever else is true (nothing
    /// to try, and no Bridge timeout to wait out). Paired: away while in Lite, or, with her mind ready, while nothing
    /// was heard from it lately (MacPresence); without her mind a paired Mac not heard from is tried, as before.
    public static func macAway(paired: Bool, liteMode: Bool, herMindReady: Bool, presence: MacPresence) -> Bool {
        !paired || liteMode || (herMindReady && presence == .away)
    }

    /// The route of a turn the iPhone's own minds did not take: with no Mac ever paired there is nothing to ask, so
    /// the iPhone answers (Lite, or the line saying why it can't). A paired Mac: LiteSwitch's route, unchanged.
    public static func route(_ lite: LiteSwitch, paired: Bool, now: TimeInterval, liteCanRun: Bool) -> TurnRoute {
        guard paired else { return .lite(.pcAsleep) }
        return lite.route(now: now, liteCanRun: liteCanRun)
    }

    /// The one line she says when nothing on this iPhone can answer and no Mac is paired: why, and the exact place to
    /// fix it. nil while Lite can run, or once a Mac is paired (its own lines say what is wrong there).
    public static func unavailableLine(paired: Bool, lite: LiteAvailability) -> String? {
        guard !paired, !lite.isAvailable else { return nil }
        return lite.firstMinuteLine
    }

    /// Settings > Apple Intelligence & Siri, as iOS names it.
    public static let settingsPath = "Settings \u{2192} Apple Intelligence & Siri"
}

extension LiteAvailability {
    /// Her line when she can't answer on this iPhone yet, with the fix in plain words (no Mac, no Bridge: a person
    /// with only an iPhone and a Watch reads it).
    public var firstMinuteLine: String {
        let path = PhoneOnlyTurn.settingsPath
        switch self {
        case .available:
            return ""
        case .appleIntelligenceNotEnabled:
            return "I can't answer yet: Apple Intelligence is off. Turn it on in \(path), or wait until my mind has downloaded."
        case .modelNotReady:
            return "I can't answer yet: Apple Intelligence is still getting its model ready (see \(path)). Or wait until my mind has downloaded."
        case .deviceNotEligible:
            return "I can't answer yet: this iPhone has no Apple Intelligence, so I answer once my mind has downloaded."
        case .unsupportedLanguage:
            return "I can't answer yet: Apple Intelligence doesn't support this iPhone's language (see \(path)). Or wait until my mind has downloaded."
        case .unknown:
            return "I can't answer yet: Apple Intelligence isn't available right now (see \(path)). Or wait until my mind has downloaded."
        }
    }
}
