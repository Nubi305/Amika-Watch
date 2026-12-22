import Foundation

/// The iPhone's order for a turn her soul may answer (the independent review of 7b7792df, M1d, and the lead's ruling
/// on fb2f8a51), run here and called by PhoneModel, so the order is executed in tests rather than read from source:
/// 1. the crisis verdict on the whole message (the card reads all of it);
/// 2. the whole screen on the whole message (and the line it would propose) before ANY soul answer, a refusal or an
///    edit, unless the verdict already flagged it;
/// 3. her soul's answer; a pet-name ask is refused even on a flagged turn (the refusal changes nothing of her soul);
/// 4. her mind gets what the soul's answer does not cover (`Soul.mindText`): never fewer words than they said, and on
///    a flagged turn always something, so crisis care answers it. Mirrors brain.py's soul step.
public struct SoulTurnOrder: Sendable, Equatable {
    public enum Step: Sendable, Equatable {
        /// No soul answer: her mind gets the whole message.
        case mind
        /// The soul's answer is the whole reply: nothing else was said.
        case soulOnly(String)
        /// The soul's fixed line first, then her mind answers this text (never empty).
        case soulThenMind(String, String)
    }

    public let step: Step
    /// The turn is crisis care's: the verdict or the soul's own screen flagged the whole message.
    public let flagged: Bool
    /// The crisis card for the whole message (CrisisBackstop.care: the phrase backstop and the verdict).
    public let care: CareNotice?
    /// The lead's ruling on c5a421a0 (MUST 3): the verdict every later step of the turn reads (her mind, the card, what
    /// she learns), as brain.py's `crisis = ... or soul_flagged`: the turn's own verdict, or, when only the soul's
    /// screen flagged the whole message, a crisis notice from that screen, so crisis care answers it.
    public let verdict: CareNotice?

    public init(step: Step, flagged: Bool, care: CareNotice?, verdict: CareNotice? = nil) {
        self.step = step
        self.flagged = flagged
        self.care = care
        self.verdict = verdict
    }

    /// `verdict` raised by the soul's own screen.
    static func raised(_ verdict: CareNotice?, flagged: Bool) -> CareNotice? {
        guard flagged, verdict?.kind != "crisis" else { return verdict }
        return CareNotice(categories: [], sources: ["soul_screen"])
    }

    /// What her mind is given, or nil when the soul's answer is the whole reply.
    public func mindText(_ heard: String) -> String? {
        switch step {
        case .mind: return heard
        case .soulOnly: return nil
        case .soulThenMind(_, let rest): return rest
        }
    }

    /// `talk` nil: the soul does not take this turn (the hands answered, an App Intent, no SOUL.md here).
    /// `screen`: the whole crisis screen (PhoneCrisisScreen.flags), off the main actor.
    @MainActor
    public static func run(_ heard: String, verdict: CareNotice?, talk: SoulTalk?, cardEnabled: Bool = true,
                           now: Date = Date(), within: TimeInterval = LateFlag.verdictBound,
                           screen: @escaping @Sendable (String) -> Bool) async -> SoulTurnOrder {
        let care = CrisisBackstop.care(forUserText: heard, screened: verdict, cardEnabled: cardEnabled)
        var flagged = verdict?.kind == "crisis"
        let line = SoulTalk.lineFor(heard)
        if !flagged, talk != nil, line != nil || !Soul.askedLine(heard).kind.isEmpty {
            let raw = [heard] + (line.map { [Soul.cardLine($0)] } ?? [])
            // review 7: canonical too. review-62: a screen that never answers changes nothing of her soul, and she says so.
            guard let read = await Deadline.value(within: within, { await Task.detached { Soul.screenTexts(raw).contains { screen($0) } }.value }) else {
                return SoulTurnOrder(step: .soulOnly(LateFlag.couldNotFinish), flagged: false, care: care, verdict: verdict)
            }
            flagged = read
        }
        let turnVerdict = raised(verdict, flagged: flagged)
        guard let talk else { return SoulTurnOrder(step: .mind, flagged: flagged, care: care, verdict: turnVerdict) }
        var answer = talk.turn(heard, flagged: flagged, now: now)
        if answer == nil, flagged, Soul.petRest(heard) != nil { answer = Soul.refusedReply }
        guard let answer else { return SoulTurnOrder(step: .mind, flagged: flagged, care: care, verdict: turnVerdict) }
        if let rest = Soul.mindText(heard) ?? (flagged ? heard : nil) {
            return SoulTurnOrder(step: .soulThenMind(answer, rest), flagged: flagged, care: care, verdict: turnVerdict)
        }
        return SoulTurnOrder(step: .soulOnly(answer), flagged: flagged, care: care, verdict: turnVerdict)
    }
}
