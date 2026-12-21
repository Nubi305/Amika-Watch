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
    /// Turns in the order they were first asked about (their first screen started), newest last.
    private var askedOrder: [String] = []
    /// Counted up by forget(): a screen that began before Delete All keeps nothing when it ends (fable-review-core 12-1).
    private var epoch = 0
    /// Words the screen itself read for a turn (not the phrase backstop standing in for an older turn), newest last:
    /// TurnDoor's `clear` needs it (round 32-2).
    private var readByScreen: [(id: String, text: String)] = []
    /// Screens running now, by turn and words: a second call with the same words waits for the same screen.
    private var screening: [(id: String, text: String, task: Task<CareNotice?, Never>)] = []

    /// Per turn: how long its first screen took, in ms, newest last (phone-pocket's record, PocketTalkRecord).
    private var timed: [(id: String, ms: Double)] = []
    /// talk-flow (F-ci-124): each screen's start on `clock`, and its end, marked inside the screen's own task the moment
    /// it answered, so "did it answer in time" never reads how late a busy pool woke whoever waits for it.
    private var marks: [(id: String, text: String, started: TimeInterval, ended: ArrivalMark)] = []
    private let clock: @Sendable () -> TimeInterval

    nonisolated public init(keep: Int = 8, clock: @escaping @Sendable () -> TimeInterval = { ProcessInfo.processInfo.systemUptime },
                            screen: @escaping Screen) {
        self.screen = screen
        self.keep = max(1, keep)
        self.clock = clock
    }

    /// How long turn `id`'s first screen took (ms), and whether that was past `replyWait` (a reply made on the iPhone
    /// went on with the phrase backstop's verdict). nil until that screen has ended. How often it is late on a phone
    /// is not measured: phone-pocket's day reports it (pocket.screen.*).
    public func timing(_ id: String) -> (ms: Double, late: Bool)? {
        guard let ms = timed.last(where: { $0.id == id })?.ms else { return nil }
        return (ms, ms > Self.replyWait * 1000)
    }

    /// The verdict for turn `id` on `text`: screened the first time these words come for the turn (off the main
    /// actor), the same one after. New words for the same turn (the Lite path's second transcription) are screened
    /// too, and a card once given for the turn is never taken back (fable-review-core C2: a hit on the id alone
    /// ignored the words).
    /// `deed`: a deed that cannot be taken back waits for this verdict (PhoneHands.waitsCleared): it is always the
    /// screen's own reading (the Fable audit, item 10). For an older turn's other words the screen reads them alone
    /// (CrisisScreen.alone: the newer turn's pair state is left as it is), beside the phrase backstop; a verdict kept
    /// from the phrase backstop alone is read again.
    public func verdict(_ id: String, _ text: String, deed: Bool = false) async -> CareNotice? {
        if let known = made.first(where: { $0.id == id })?.words[text], !deed || screenRead(id, text) {
            return strongest(id, known)
        }
        // These words for this turn are being screened now (a reply that stopped waiting, read again at its end):
        // wait for that screen, never a second first reading (fable-review-core round 11, 11-3).
        if let running = screening.first(where: { $0.id == id && $0.text == text })?.task {
            let care = await running.value
            return strongest(id, made.first(where: { $0.id == id })?.words[text] ?? care)
        }
        // The lead's rule (fable-review-core round 11, 11-3): a turn is first read once, in the order turns were first
        // asked about; any later call for it, answered or not, is a re-read of THAT turn. `newest` never moves back.
        // Other words for the newest turn: read with the turn before it, in its first reading's place (CrisisScreen
        // rereading). Other words for an older turn: the screen's pair state is the newer turn's now, so it is not
        // asked again (it would pair that turn with the turn after it): the phrase backstop reads them, alone, and
        // a card the turn was given stays (`strongest`).
        let asked = askedOrder.contains(id)
        let began = epoch
        if asked && newest != id {
            let earlier = await screening.first(where: { $0.id == id })?.task.value  // its first screen, if it still runs
            var care = TurnVerdicts.stronger(earlier, CrisisBackstop.care(forUserText: text, cardEnabled: true))
            if deed {  // item 10: the screen itself, on these words alone
                let alone = await Self.offMain(text, alone: true, begun: DispatchTime.now().uptimeNanoseconds) { [screen] in await screen($0) }
                care = TurnVerdicts.stronger(care, alone)
            }
            guard epoch == began else { return care }  // Delete All came while it waited: keep nothing
            if deed { readByScreen = Array((readByScreen + [(id, text)]).suffix(keep * 4)) }
            if let i = made.firstIndex(where: { $0.id == id }) {
                if deed { made[i].words[text] = .some(TurnVerdicts.stronger(made[i].words[text] ?? nil, care)) }
                else if made[i].words[text] == nil { made[i].words[text] = .some(care) }
            } else {
                made = Array((made + [(id: id, words: [text: care])]).suffix(keep))
            }
            return strongest(id, care)
        }
        let rereading = asked
        let first = !asked
        if first {  // its first screen starts
            newest = id
            askedOrder = Array((askedOrder + [id]).suffix(keep * 4))
        }
        let started = clock()
        let begunNs = DispatchTime.now().uptimeNanoseconds
        let mark = ArrivalMark()
        marks = Array((marks + [(id, text, started, mark)]).suffix(keep * 4))
        let task = Task { [screen, clock] in
            await Self.offMain(text, rereading: rereading, begun: begunNs) { words in
                let care = await screen(words)
                mark.set(clock())  // its answer's arrival, on the screen's own task
                return care
            }
        }
        screening.append((id, text, task))
        let care = await task.value
        guard epoch == began else { return care }  // Delete All came while it ran: its words and verdict are not kept
        screening.removeAll { $0.id == id && $0.text == text }
        readByScreen = Array((readByScreen + [(id, text)]).suffix(keep * 4))
        if first { timed = Array((timed.filter { $0.id != id } + [(id, (clock() - started) * 1000)]).suffix(keep)) }
        if let i = made.firstIndex(where: { $0.id == id }) {
            if made[i].words[text] == nil { made[i].words[text] = .some(care) }  // a second caller with these words may have won
            return strongest(id, made[i].words[text] ?? care)
        }
        made = Array((made + [(id: id, words: [text: care])]).suffix(keep))
        return care
    }

    /// crisis-late (the lead's ruling on a flagged intent): the verdict an intent's pre-check already made on these
    /// words, carried into the turn they become: its own screen gives it at once (no second reading), and a card once
    /// given is never taken back. Only a card is carried.
    public func carry(_ id: String, _ text: String, _ care: CareNotice) {
        guard care.showsCard else { return }
        if let i = made.firstIndex(where: { $0.id == id }) {
            made[i].words[text] = .some(TurnVerdicts.stronger(made[i].words[text] ?? nil, care))
        } else {
            made = Array((made + [(id: id, words: [text: care])]).suffix(keep))
        }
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
        // the Fable delta audit, SHOULD 2: the phrase verdict, but never without a card the turn already holds
        // (one carried in from an intent's pre-check, or given on other words of the turn)
        return strongest(id, CrisisBackstop.care(forUserText: text, cardEnabled: true))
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
    public func forget() {
        made = []; newest = nil; timed = []; screening = []; askedOrder = []; readByScreen = []; marks = []; epoch += 1
    }

    /// When the screen of `text` for turn `id` began and, once it has answered, when it answered, on this object's
    /// clock (talk-flow F-ci-124). nil: no screen of these words began here (the phrase backstop read them, or Delete All).
    public func screenTimes(_ id: String, _ text: String) -> (started: TimeInterval, ended: TimeInterval?)? {
        guard let m = marks.last(where: { $0.id == id && $0.text == text }) else { return nil }
        return (m.started, m.ended.value)
    }

    /// This object's clock (systemUptime in the app; a test injects its own).
    public func now() -> TimeInterval { clock() }

    /// Whether the screen itself read `text` for turn `id` (its first reading, or a reread of the newest turn), not the
    /// phrase backstop alone. Which screen that was (the model, or the phrase screen when the model file is missing)
    /// the caller reads from CrisisScreen.status.
    public func screenRead(_ id: String, _ text: String) -> Bool {
        readByScreen.contains { $0.id == id && $0.text == text }
    }

    /// Runs `screen` on the global executor, never on the main thread, whoever calls.
    nonisolated public static func offMain(_ text: String, rereading: Bool = false, alone: Bool = false, begun: UInt64? = nil,
                                           _ screen: @escaping Screen) async -> CareNotice? {
        await Task.detached(priority: .userInitiated) {
            await CrisisScreen.$begun.withValue(begun) {
                await CrisisScreen.$alone.withValue(alone) {
                    await CrisisScreen.$rereading.withValue(rereading) { await screen(text) }
                }
            }
        }.value
    }
}

/// The moment a screen answered, set once from the screen's own task (TurnVerdicts.screenTimes).
final class ArrivalMark: @unchecked Sendable {
    private let lock = NSLock()
    private var at: TimeInterval?
    func set(_ time: TimeInterval) { lock.lock(); if at == nil { at = time }; lock.unlock() }
    var value: TimeInterval? { lock.lock(); defer { lock.unlock() }; return at }
}
