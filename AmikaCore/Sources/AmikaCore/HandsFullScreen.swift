import Foundation

// The crisis audit of 2026-12-20 (docs/research/CRISIS_AUDIT_2026-12-20.md on claude/v15-crisis-late), holes 3 and 10
// on real-tasks, the lead's ruling D-67001: what the turn's full screen (the model, as TurnVerdicts makes it; the phrase
// backstop alone where no model is loaded) must read before the hands act, and which acts wait for it with no time limit.
//
// - Hole 3: the slot keeps their words from an earlier turn ("remind me to send the goodbye letters" -> "When should I
//   remind you?" -> "tonight at 11"). This turn's screen read only "tonight at 11", so the order the slot composed is
//   screened whole before anything is booked.
// - Hole 10: a message they ask her to start ("tell my sister I'm sorry for everything") and a cancel can't be taken
//   back by a late flag, so a reply with either waits for the model's verdict on the turn's words, unbounded, as Lite's
//   reply does. She never sends: the sheet only opens prefilled. A flagged verdict holds the whole reply, every part of
//   a two-part ask with it.
// crisis-late builds the late-flag undo for what can be undone; this file holds only these two.

public enum HandsFullScreen {
    /// The turn's full screen on some words: the app's TurnVerdicts.verdict(id, words), never cut short.
    public typealias Screen = @Sendable (String) async -> CareNotice?

    /// Hole 3: the order the slot composed, when it is not this turn's own words (nil when it is).
    public static func composed(heard: String, said: String) -> String? {
        Soul.normalise(heard) == Soul.normalise(said) ? nil : said
    }

    /// Hole 10: whether the reply holds an act a late flag can't take back (a compose sheet, a cancel).
    public static func irreversible(_ reply: HandsReply) -> Bool {
        reply.actions.contains { action in
            switch action {
            case .compose, .cancel: return true
            default: return false
            }
        }
    }

    /// The turn's care before Hands.reply: the verdict made for the turn (`care`), and for an order the slot composed
    /// from an earlier turn, the full screen's verdict on that order (and on it said as their own wish, as HandsVet
    /// reads it). The stronger one wins: a card once seen is never dropped.
    public static func care(heard: String, said: String?, care: StreamCare?, screen: Screen) async -> StreamCare? {
        guard let said, let order = composed(heard: heard, said: said) else { return care }
        if let flagged = HandsVet.care(bridge: care, screened: await screen(order)), flagged.kind == "crisis" { return flagged }
        let what = HandsReminder.askedFor(order)
        if what != HandsReminder.defaultText,
           let flagged = HandsVet.care(bridge: care, screened: await screen("I want to \(what)")), flagged.kind == "crisis" {
            return flagged
        }
        return care
    }

    /// Hole 10: true when the reply must not run: it holds a compose or a cancel, and the full screen's verdict on the
    /// turn's words (and on the order the slot composed, if any) is a crisis. Waits for that verdict with no time limit.
    public static func holds(_ reply: HandsReply, heard: String, said: String?, screen: Screen) async -> Bool {
        guard irreversible(reply) else { return false }
        if HandsVet.care(bridge: nil, screened: await screen(heard)) != nil { return true }
        if let said, let order = composed(heard: heard, said: said),
           HandsVet.care(bridge: nil, screened: await screen(order)) != nil { return true }
        return false
    }
}
