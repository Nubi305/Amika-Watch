import Foundation

// The turn's one crisis verdict on the iPhone (D-335), kept out of the app so Linux tests it (phone-turn round 4):
// made once per turn id, off the main actor (until the crisis screen's warm-up has read its model, the first turn's
// screen reads it, and that must never freeze the UI), and the last few kept so the Lite fallback of the same turn
// reuses it. PhoneModel.turnVerdict asks this; the hands, her brain and the card all get the one verdict.

@MainActor
public final class TurnVerdicts {
    /// His words to a verdict: the app's is CrisisScreenChoice on the bundled screen, read with the card on.
    public typealias Screen = @Sendable (String) async -> CareNotice?

    private let screen: Screen
    private let keep: Int
    /// Per turn: each set of words screened and its verdict, newest turn last.
    private var made: [(id: String, words: [String: CareNotice?])] = []
    /// The turn whose first screen started last (it may still run).
    private var newest: String?

    nonisolated public init(keep: Int = 8, screen: @escaping Screen) {
        self.screen = screen
        self.keep = max(1, keep)
    }

    /// The verdict for turn `id` on `text`: screened the first time these words come for the turn (off the main
    /// actor), the same one after. New words for the same turn (the Lite path's second transcription) are screened
    /// too, and a card once given for the turn is never taken back (fable-review-core C2: a hit on the id alone
    /// ignored the words).
    public func verdict(_ id: String, _ text: String) async -> CareNotice? {
        if let known = made.first(where: { $0.id == id })?.words[text] { return strongest(id, known) }
        // Other words for a turn already screened: read with the turn before it, not with its own first reading.
        // (Only when it is the newest turn screened: the screen's last reading is then that turn's.) Review round 6:
        // a turn whose first screen still runs counts as screened (`newest` is set when that screen starts), so
        // words that come meanwhile are a re-read too.
        let rereading = newest == id
        if !made.contains(where: { $0.id == id }) && !rereading { newest = id }  // its first screen starts
        let care = await Self.offMain(text, rereading: rereading, screen)
        if let i = made.firstIndex(where: { $0.id == id }) {
            if made[i].words[text] == nil { made[i].words[text] = .some(care) }  // a second caller with these words may have won
            return strongest(id, made[i].words[text] ?? care)
        }
        made = Array((made + [(id: id, words: [text: care])]).suffix(keep))
        return care
    }

    /// How long a reply made on the iPhone (Lite, an error line) waits for the screen (fable-review-app round 3): the
    /// same 2 s the hands wait for the Bridge's screen.
    public static let replyWait: TimeInterval = 2

    /// `verdict`, but never more than `seconds`: a screen that stalls gives the phrase backstop's verdict instead
    /// (CrisisBackstop, card on), and its own verdict is still kept for the turn when it comes.
    public func verdict(_ id: String, _ text: String, within seconds: TimeInterval) async -> CareNotice? {
        struct Found: Sendable { let care: CareNotice? }
        if let found = await Deadline.value(within: seconds, { Found(care: await self.verdict(id, text)) }) { return found.care }
        timedOut += 1
        return CrisisBackstop.care(forUserText: text, cardEnabled: true)
    }

    /// Of a turn's first verdict and one read again later: the one with a card, else the later (which has the
    /// screen's own reading if it came), else the first.
    nonisolated public static func stronger(_ first: CareNotice?, _ later: CareNotice?) -> CareNotice? {
        if first?.showsCard == true && later?.showsCard != true { return first }
        return later ?? first
    }

    /// Replies that fell back to the phrase backstop because the screen took longer than their wait.
    public private(set) var timedOut = 0

    /// `care`, or a card the turn was given on other words when `care` has none.
    private func strongest(_ id: String, _ care: CareNotice?) -> CareNotice? {
        if care?.showsCard == true { return care }
        let words = made.first(where: { $0.id == id })?.words.values ?? [:].values
        return words.compactMap { $0 }.first(where: \.showsCard) ?? care
    }

    /// Delete All: no verdict of an earlier turn is kept.
    public func forget() { made = []; newest = nil }

    /// Runs `screen` on the global executor, never on the main thread, whoever calls.
    nonisolated public static func offMain(_ text: String, rereading: Bool = false, _ screen: @escaping Screen) async -> CareNotice? {
        await Task.detached(priority: .userInitiated) {
            await CrisisScreen.$rereading.withValue(rereading) { await screen(text) }
        }.value
    }
}
