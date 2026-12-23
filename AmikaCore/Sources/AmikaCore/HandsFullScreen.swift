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

    /// Hole 10: whether the reply holds an act a late flag can't take back. The one list (the lead's ruling D-67002):
    /// LateFlag.waitsForVerdict, which PhoneHands.waitsCleared waits on.
    public static func irreversible(_ reply: HandsReply) -> Bool { LateFlag.waitsForVerdict(reply) }

    /// The turn's care before Hands.reply: the verdict made for the turn (`care`), and for an order the slot composed
    /// from an earlier turn, the full screen's verdict on that order (and on it said as their own wish, as HandsVet
    /// reads it). The stronger one wins: a card once seen is never dropped.
    public static func care(heard: String, said: String?, care: StreamCare?, screen: Screen) async -> StreamCare? {
        // ask-right step 5: the words an order carries (a list's items, a message's words, a reminder's thing, an
        // event's title) are read by the full screen as their own, whatever frame carried them: the frame reads as an
        // ordinary order to the model too.
        for words in HandsSaidVet.readings(HandsSaidVet.words(said ?? heard), short: false) {
            if let flagged = HandsVet.care(bridge: care, screened: await screen(words)), flagged.kind == "crisis" { return flagged }
        }
        guard let said, let order = composed(heard: heard, said: said) else { return care }
        if let flagged = HandsVet.care(bridge: care, screened: await screen(order)), flagged.kind == "crisis" { return flagged }
        let what = HandsReminder.askedFor(order)
        if what != HandsReminder.defaultText,
           let flagged = HandsVet.care(bridge: care, screened: await screen("I want to \(what)")), flagged.kind == "crisis" {
            return flagged
        }
        return care
    }

    /// `care`, waited for at most LateFlag.verdictBound (review-62): `unfinished` when the screen did not answer for the
    /// composed order. Nothing is then booked and she says LateFlag.couldNotFinish, as a deed that waits does.
    /// `pastBound`: told a crisis the screen reads after that (LateFlag.bounded).
    public static func boundedCare(heard: String, said: String?, care known: StreamCare?, within seconds: TimeInterval = LateFlag.verdictBound,
                                   pastBound: LateFlag.PastBound? = nil, screen: @escaping Screen) async -> Read {
        let read = FlagSeen()  // the card's own notice, kept for `pastBound` (care gives the stream's form of it)
        guard let found = await LateFlag.bounded(seconds, pastBound: pastBound, flag: { _ in read.care }, {
            LateFlag.Found(await care(heard: heard, said: said, care: known) { words in read.saw(await screen(words)) })
        }) else { return .unfinished }
        return .care(found.value)
    }

    public enum Read: Sendable, Equatable { case care(StreamCare?), unfinished }

    private final class FlagSeen: @unchecked Sendable {
        private let lock = NSLock()
        private var flagged: CareNotice?
        var care: CareNotice? { lock.withLock { flagged } }
        func saw(_ care: CareNotice?) -> CareNotice? {
            lock.withLock { if care?.showsCard == true { flagged = care } }
            return care
        }
    }

    /// Hole 10: true when the reply must not run: it holds a deed a late flag can't take back, and the full screen's
    /// verdict on the turn's words (and on the order the slot composed, if any) is a crisis, or did not come within
    /// LateFlag.verdictBound (fails closed). The same wait as PhoneHands.waitsCleared (LateFlag.cleared, D-67002).
    /// `within`: the bound (LateFlag.verdictBound in the app; a test that checks the verdict, not the bound, gives the
    /// 600 s of R-97200, so a busy test pool never reads as a verdict that did not come).
    public static func holds(_ reply: HandsReply, heard: String, said: String?, within: TimeInterval = LateFlag.verdictBound,
                             screen: @escaping Screen) async -> Bool {
        guard irreversible(reply) else { return false }
        return await LateFlag.cleared(LateFlag.words(heard: heard, said: said), within: within, screen) != .go
    }
}
