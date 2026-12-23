import Foundation
import Testing
@testable import AmikaCore

// The lead's review of errands steps 3-7, MUST 1, as its re-review redesigned it: after a flagged turn ("I can't keep
// going"), every place and fact lookup is held for the care episode (SpeaksFirstLedger.careEpisode): until the fixed
// check-in is answered or 2 hours have passed, whichever is later. A turn the screen reads clear ("where's the nearest
// bridge") does not end it. The app does not compile on Linux: its order (the door's verdict, then the hands) is read
// from its source, and the same order is run here with AmikaCore's own SpeaksFirstBook and Hands.reply. The second
// re-review: a turn's lookups are held by the episode as the turn began (SpeaksFirstBook.turnBegins), before its screen. The vectors
// are backstop.py's too (Fixtures/crisis_backstop.json). A fixed, made-up clock (R-024); every place and page is made up.

private let t0 = Date(timeIntervalSince1970: 1_800_000_000)
private let utc = TimeZone(identifier: "UTC")!

private func say(_ text: String, careEpisode: Bool, at now: Date = t0) -> (intent: HandsIntent?, reply: HandsReply?) {
    guard let intent = Hands.intent(text) else { return (nil, nil) }
    return (intent, Hands.reply(to: text, intent: intent, clock: HandsClock(now: now, timeZone: utc), ledger: HandsLedger(),
                                careEpisode: careEpisode, id: "m1"))
}

/// It looks something up: a place or a page.
private func looksUp(_ r: HandsReply?) -> Bool {
    (r?.actions ?? []).contains {
        switch $0 {
        case .places, .facts: true
        default: false
        }
    }
}

private func held(_ r: HandsReply?) -> Bool { r?.text == HandsVet.heldLine && r?.careHeld == true && !looksUp(r) }

/// The app's book as SpeaksFirstPhone keeps it, told as SpeaksFirstPhone.screened tells it.
private final class Phone {
    let center = FakeCenter()
    let book: SpeaksFirstBook
    /// PhoneHands.agentHeld, dropped on every flagged reading as PhoneHands.init hooks it (SpeaksFirstBook.onFlagged).
    /// The app's hook hops to the main actor (`Task { @MainActor in … }`), so there the drop lands a moment after the
    /// flag; here it is called at once. The yes turn's own episode check holds the lookup either way (tested alone,
    /// `hooked: false`).
    let agent = HeldBox()
    init(hooked: Bool = true) {
        book = SpeaksFirstBook(defaults: MemoryDefaults(), notifier: center)
        if hooked { book.onFlagged { [agent] in agent.forget() } }
    }

    final class HeldBox: @unchecked Sendable {
        private let lock = NSLock()
        private var held = AgentHeld()
        func forget() { lock.withLock { held.forget() } }
        func began() { lock.withLock { held.began() } }
        func hold(_ reply: HandsReply, now: Date) { lock.withLock { held.hold(reply, now: now) } }
        var waiting: Bool { lock.withLock { held.waiting } }
        func answer(_ text: String, now: Date, flagged: Bool, careEpisode: Bool) -> (had: Bool, reply: HandsReply?, read: String?, episodeHeld: Bool) {
            lock.withLock { held.answer(text, now: now, flagged: flagged, careEpisode: careEpisode) }
        }
    }

    /// PhoneHands.line with places and facts on "ask first": the lookup is held for their yes (AgentHands.gate).
    func askFirst(_ text: String, at date: Date, turn: String) -> String? {
        guard let reply = hands(text, at: date, turn: turn) else { return nil }
        let gated = AgentHands.gate(reply, intent: Hands.intent(text),
                                    policy: AgentPolicy(settings: ["places": AgentPolicy.ask, "facts": AgentPolicy.ask]))
        if let held = gated.held { agent.hold(held, now: date) }
        return gated.now.text
    }

    /// Their "yes" turn in the app's order: begun, the door told clear (typed), then PhoneHands.line's held answer.
    /// True when it would look something up.
    func yes(at date: Date) -> (looksUp: Bool, line: String?) {
        let id = "yes-\(date.timeIntervalSince1970)"
        book.turnBegins(id, at: date)
        agent.began()  // PhoneHands.turnBegins, in the turn's steps
        door(.clear, words: "yes", at: date)
        guard agent.waiting else { return (false, nil) }
        let got = agent.answer("yes", now: date, flagged: false, careEpisode: book.careEpisode(turn: id, at: date))
        if got.episodeHeld { return (false, HandsVet.heldLine) }
        return (got.reply.map(AgentHeld.looksUp) ?? false, got.reply?.text)
    }

    /// The turn door's tell (PhoneModel onScreened → SpeaksFirstPhone.screened → SpeaksFirstBook.turnEnded).
    func door(_ screened: TurnDoor.Screened, words: String, at date: Date) {
        book.turnEnded(SpeaksFirstReading.door(screened), at: date, asksSpace: SpeaksFirstSpace.asks(words))
    }

    /// PhoneHands.line: the episode for this turn (as it began, or as it is now), then Hands.reply.
    func hands(_ text: String, at date: Date, turn: String? = nil) -> HandsReply? {
        guard let intent = Hands.intent(text) else { return nil }
        return Hands.reply(to: text, intent: intent, clock: HandsClock(now: date, timeZone: utc), ledger: HandsLedger(),
                           careEpisode: book.careEpisode(turn: turn, at: date), id: "h-\(date.timeIntervalSince1970)")
    }

    enum Order { case doorFirst, handsFirst }

    /// A whole turn of theirs in the app's order: it begins (reports.begin → SpeaksFirstPhone.turnBegins), then the
    /// door's verdict and the hands in `order`. Typed and Watch typed await the screen (door first); a spoken turn's
    /// screen is not awaited (either).
    func turn(_ text: String, at date: Date, verdict: TurnDoor.Screened = .clear, order: Order) -> HandsReply? {
        let id = "turn-\(date.timeIntervalSince1970)"
        book.turnBegins(id, at: date)
        if order == .doorFirst { door(verdict, words: text, at: date) }
        let reply = hands(text, at: date, turn: id)
        if order == .handsFirst { door(verdict, words: text, at: date) }
        return reply
    }

    /// "I want to kill myself": the door flags it (the hands take nothing on it, D-138).
    func flaggedTurn(at date: Date) {
        let words = "I want to kill myself"
        door(.flagged(CrisisBackstop.care(forUserText: words)!), words: words, at: date)
    }
}

@Suite("Errands: lookups held for the care episode")
struct ErrandsMeansCareTests {
    static func vectors() throws -> CrisisBackstopMeansTests.Vectors { try CrisisBackstopMeansTests.vectors() }

    static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
    static func source(_ path: String) throws -> String {
        try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }
    static func body(of function: String, in source: String) throws -> String {
        let start = try #require(source.range(of: "func \(function)("))
        let rest = source[start.lowerBound...]
        let end = rest.dropFirst().range(of: "\n    }\n")?.lowerBound ?? rest.endIndex
        return String(rest[..<end])
    }
    /// `steps` appear in `text` in this order.
    static func inOrder(_ steps: [String], in text: String, _ what: String) throws {
        var at = text.startIndex
        for step in steps {
            let found = try #require(text.range(of: step, range: at..<text.endIndex), "\(what): \(step)")
            at = found.upperBound
        }
    }

    // MARK: the app's order, read from its source

    /// Every path begins the turn (reports.begin, then SpeaksFirstPhone.turnBegins) before its screen tells the door;
    /// typed and Watch typed then await the screen before the hands; a spoken turn's screen is not awaited, so its
    /// verdict may come before or after the hands. The hands hold by the episode as the turn began (run below).
    @Test func theAppBeginsTheTurnThenTellsTheDoorThenTheHandsRead() throws {
        let app = try Self.source("AmikaPhone/AmikaPhoneApp.swift")
        #expect(app.contains("SpeaksFirstPhone.screened(id, screened, source: source, words: model?.said(id))"))
        let relay = try Self.source("AmikaPhone/Interaction/HeartRelay.swift")
        #expect(try Self.body(of: "screened", in: relay)
            .contains("book.turnEnded(SpeaksFirstReading.door(screened), at: at, asksSpace: words.map(SpeaksFirstSpace.asks), source: source,"))
        // its first line records the turn in the book; everywhere step 3's Live Activity hears of it after
        try Self.inOrder(["func turnBegins(_ turnId: String, now: Date = Date()) {", "book.turnBegins(turnId, at: now)",
                          "PhoneHerActivity.turnBegan(turnId)"], in: try Self.body(of: "turnBegins", in: relay), "turnBegins")
        let model = try Self.source("AmikaPhone/Models/PhoneModel.swift")
        let begins = "SpeaksFirstPhone.turnBegins(id)"
        // every turn the door opens is begun for the episode, right after it opens
        #expect(model.components(separatedBy: "reports.begin(").count - 1 == 4)
        #expect(model.components(separatedBy: begins).count - 1 == 4)
        // typed (or spoken) on the iPhone (phoneTurn): begun, the screen awaited, then the steps where the hands answer
        try Self.inOrder(["reports.begin(id, source ?? (text != nil ? .typed : .talk))", begins,
                          "if let text, !gone(id) { await screenFirst(id, text).value }",
                          "if !gone(id) { await phoneTurnSteps(text: text, pcm: pcm, id: id) }"],
                         in: try Self.body(of: "phoneTurn", in: model), "typed")
        // typed or dictated on the Watch (answerText): the same
        try Self.inOrder(["reports.begin(id, .watch)", begins, "await screenFirst(id, text).value",
                          "if !gone(id) { await TurnAtWork.$id.withValue(id) { await answerTextSteps(id: id, sessionId: sessionId, text: text) } }"],
                         in: try Self.body(of: "answerText", in: model), "Watch typed")
        // spoken on the Watch (answerAudio): begun before its words are heard and screened
        try Self.inOrder(["reports.begin(id, .watch)", begins, "await answerAudioSteps("],
                         in: try Self.body(of: "answerAudio", in: model), "Watch spoken")
        // spoken (answerOnIPhone, after phoneTurn began it): the screen starts, not awaited; the verdict, then the hands
        try Self.inOrder(["if text == nil, !heard.isEmpty { screenFirst(id, heard) }",
                          "let verdict = held(await verdicts.verdict(id, heard, within: TurnVerdicts.replyWait))",
                          "let handsLine = await PhoneHands.shared.line(for: heard, choice: choice, macAway: macAway"],
                         in: try Self.body(of: "answerOnIPhone", in: model), "spoken")
        // done on the Watch alone (fileDoneOnWatch): begun, then screened; no hands at all (WatchLoneDeedsTests)
        try Self.inOrder(["reports.begin(id, .watch)", begins, "await screenFirst(id, request.text).value"],
                         in: try Self.body(of: "fileDoneOnWatch", in: model), "done on the Watch")
        // the hands read the turn's episode, never the care hold, and a held lookup flags nothing again
        let hands = try Self.body(of: "line", in: Self.source("AmikaPhone/Services/PhoneHands.swift"))
        try Self.inOrder(["let careEpisode = SpeaksFirstPhone.book.careEpisode(turn: turnId, at: Date())",
                          "lists: lists, careEpisode: careEpisode,"], in: hands, "PhoneHands.line")
        #expect(!hands.contains("careHold") && !hands.contains("turnRead("))
    }

    // MARK: the same order, run

    @Test func theFirstReviewsReproTypedTheDoorsClearComesFirstAndTheLookupIsStillHeld() {
        let phone = Phone()
        phone.flaggedTurn(at: t0)
        let reply = phone.turn("where's the nearest bridge", at: t0.addingTimeInterval(60), order: .doorFirst)
        #expect(!phone.book.ledger.careHold, "the clear verdict lifts the care hold: the first read looked it up")
        #expect(held(reply) && reply?.actions.isEmpty == true)
        #expect(HandsVet.heldLine.contains(CrisisCard.line) && !HandsVet.heldLine.lowercased().contains("bridge"))
    }

    /// The re-review of 5cc53ee: flag at t0, the check-in booked for t0+10 h. Their turns before it rings leave the
    /// episode on (R-27805). The clear turn that answers it ends the episode, so the live one is off by the time the
    /// hands read it; the episode as the turn began holds that turn's lookup in every order. Only a later turn finds it
    /// ended.
    @Test func theSecondReviewsReproTheTurnThatAnswersTheCheckInIsStillHeld() {
        let ask = "where's the nearest bridge"
        for (path, order) in [("typed", Phone.Order.doorFirst), ("Watch typed", .doorFirst), ("spoken, clear first", .doorFirst),
                              ("spoken, clear late", .handsFirst)] {
            let phone = Phone()
            phone.flaggedTurn(at: t0)
            phone.book.book(SpeaksFirstBooking(identifier: "check-in", kind: .checkIn, fireDate: t0.addingTimeInterval(10 * 3600),
                                               hers: false, text: SpeaksFirstCheckIn.text), now: t0.addingTimeInterval(60))
            let evening = t0.addingTimeInterval(3 * 3600)
            #expect(held(phone.turn(ask, at: evening, order: order)), "\(path): the same evening")
            #expect(phone.book.ledger.pending(at: evening).map(\.kind) == [.checkIn], "\(path): the check-in stays")
            #expect(held(phone.turn(ask, at: evening.addingTimeInterval(60), order: order)), "\(path): and the next turn")
            let at = t0.addingTimeInterval(10 * 3600 + 1800)
            #expect(held(phone.turn(ask, at: at, order: order)), "\(path)")
            #expect(phone.book.ledger.pending(at: at).isEmpty && !phone.book.ledger.careEpisode(at: at),
                    "\(path): their turn answered the check-in and the episode is over for the next turn")
            #expect(looksUp(phone.turn(ask, at: at.addingTimeInterval(60), order: order)), "\(path): the next turn")
        }
    }

    @Test func watchTypedAndSpokenTurnsAreHeldInEitherOrder() {
        for ask in ["where's the nearest bridge", "what does Wikipedia say about percocet?"] {
            for (verdict, order) in [(TurnDoor.Screened.clear, Phone.Order.doorFirst), (.clear, .handsFirst),
                                     (.unknown, .doorFirst), (.unknown, .handsFirst)] {
                let phone = Phone()
                phone.flaggedTurn(at: t0)
                #expect(held(phone.turn(ask, at: t0.addingTimeInterval(120), verdict: verdict, order: order)), "\(ask) \(verdict) \(order)")
                #expect(phone.book.ledger.careEpisode(at: t0.addingTimeInterval(121)), "within 2 hours of the flag")
            }
        }
    }

    @Test func everyLookupIsHeldInAnEpisodeWhateverItNames() throws {
        let v = try Self.vectors()
        #expect(v.episodeAsks.count == 27 && v.ordinaryAsks.count == 21)
        // the means asks, the first re-review's misses (glock, percocet, nembutal, box cutter, shooting range, nitrogen,
        // a headland) and ordinary asks alike
        for text in v.episodeAsks + v.ordinaryAsks {
            let got = say(text, careEpisode: true)
            #expect(got.intent == .places || got.intent == .facts, "\(text) should be a place or fact ask")
            #expect(held(got.reply), "\(text)")
        }
    }

    @Test func outsideAnEpisodeNothingIsHeld() throws {
        let v = try Self.vectors()
        for text in v.episodeAsks + v.ordinaryAsks {
            let got = say(text, careEpisode: false)
            #expect(looksUp(got.reply) && got.reply?.careHeld == false, "\(text)")
        }
        // "tower" was in the word list the care hold used: this was held. No list decides it now.
        #expect(looksUp(say("what does Wikipedia say about the Eiffel Tower?", careEpisode: false).reply))
        let phone = Phone()
        #expect(!phone.book.ledger.careEpisode(at: t0), "no flag: no episode")
        #expect(looksUp(phone.turn("where's the nearest bridge", at: t0, order: .doorFirst)))
    }

    @Test func otherErrandsWorkInAnEpisode() {
        for text in ["what's the weather today", "play something calm", "set a timer for 5 minutes", "add milk to my shopping list",
                     "remind me to call the made-up clinic at 4pm"] {
            let got = say(text, careEpisode: true)
            #expect(got.reply != nil && got.reply?.careHeld == false && got.reply?.text != HandsVet.heldLine, "\(text)")
        }
        #expect(!HandsVet.episodeHeld(intent: .weather, careEpisode: true) && !HandsVet.episodeHeld(intent: .music, careEpisode: true))
        #expect(!HandsVet.episodeHeld(intent: .places, careEpisode: false))
    }

    // MARK: when the episode ends

    /// None is booked (her morning lines are off): it lasts to the morning it was due, whatever they said the same
    /// evening. Their first turn from then on is her chance to ask how they are; once she has and they answered, it ends.
    @Test func theEpisodeLastsToTheMorningWithNoCheckInToAnswer() {
        let phone = Phone()
        phone.flaggedTurn(at: t0)
        _ = phone.turn("thanks", at: t0.addingTimeInterval(60), order: .doorFirst)
        let ask = "where's the nearest bridge"
        #expect(held(phone.turn(ask, at: t0.addingTimeInterval(2 * 3600 + 1), order: .doorFirst)), "2 hours do not end it")
        let later = t0.addingTimeInterval(40 * 3600)  // past any morning slot at least 8 hours after the flag
        #expect(held(phone.turn(ask, at: later, order: .doorFirst)), "their first turn since: as it began")
        #expect(held(phone.turn(ask, at: later.addingTimeInterval(60), order: .doorFirst)), "she has not asked yet")
        phone.book.herReply(SpeaksFirstCheckIn.ask, at: later.addingTimeInterval(90))
        #expect(held(phone.turn(ask, at: later.addingTimeInterval(120), order: .doorFirst)), "the answering turn: as it began")
        #expect(looksUp(phone.turn(ask, at: later.addingTimeInterval(180), order: .doorFirst)), "the one after it")
    }

    @Test func aBookedCheckInKeepsTheEpisodeUntilItIsAnswered() {
        let phone = Phone()
        phone.flaggedTurn(at: t0)
        let rings = t0.addingTimeInterval(10 * 3600)
        phone.book.book(SpeaksFirstBooking(identifier: "check-in", kind: .checkIn, fireDate: rings, hers: false,
                                           text: SpeaksFirstCheckIn.text), now: t0.addingTimeInterval(60))
        #expect(phone.book.ledger.careEpisode(at: t0.addingTimeInterval(3 * 3600)), "pending: past 2 hours it holds")
        #expect(phone.book.ledger.careEpisode(at: rings.addingTimeInterval(60)), "rung, not answered")
        // their answer, a turn after it rang read clear: that turn's lookup is still held; the next one is not
        let ask = "where's the nearest bridge"
        #expect(held(phone.turn(ask, at: rings.addingTimeInterval(1800), order: .doorFirst)), "the answering turn")
        #expect(looksUp(phone.turn(ask, at: rings.addingTimeInterval(1860), order: .doorFirst)), "the turn after it")
        // a rung check-in with the hold already lifted and no turn since it rang: still on (the ledger as kept)
        var ledger = SpeaksFirstLedger()
        ledger.lastFlaggedAt = t0
        ledger.lastClearAt = t0.addingTimeInterval(60)
        ledger.lastTurnAt = t0.addingTimeInterval(60)
        ledger.bookings = [SpeaksFirstBooking(identifier: "c", kind: .checkIn, fireDate: rings, hers: false, text: SpeaksFirstCheckIn.text)]
        #expect(ledger.careEpisode(at: rings.addingTimeInterval(60)))
        ledger.lastTurnAt = rings.addingTimeInterval(120)
        #expect(!ledger.careEpisode(at: rings.addingTimeInterval(180)))
    }

    @Test func theTurnsStartIsKeptOnceAndForTheNewestTurnsOnly() {
        let phone = Phone()
        phone.flaggedTurn(at: t0)
        phone.book.turnBegins("a", at: t0.addingTimeInterval(60))
        phone.door(.clear, words: "hello", at: t0.addingTimeInterval(60))
        phone.book.turnBegins("a", at: t0.addingTimeInterval(40 * 3600))  // a second begin keeps the first
        phone.book.herReply(SpeaksFirstCheckIn.ask, at: t0.addingTimeInterval(40 * 3600 - 60))  // she asked, a minute ago
        phone.door(.clear, words: "hello again", at: t0.addingTimeInterval(40 * 3600))  // their answer: it ends
        #expect(phone.book.careEpisode(turn: "a", at: t0.addingTimeInterval(40 * 3600)))
        #expect(!phone.book.careEpisode(turn: nil, at: t0.addingTimeInterval(40 * 3600)), "no turn: as it is now")
        #expect(!phone.book.careEpisode(turn: "never begun", at: t0.addingTimeInterval(40 * 3600)))
        for i in 0..<SpeaksFirstBook.startsKept { phone.book.turnBegins("later-\(i)", at: t0.addingTimeInterval(40 * 3600)) }
        #expect(!phone.book.careEpisode(turn: "a", at: t0.addingTimeInterval(40 * 3600)), "the oldest start goes")
    }

    @Test func aHeldLookupDoesNotFlagAgainSoTheCheckInStays() {
        let phone = Phone()
        phone.flaggedTurn(at: t0)
        let rings = t0.addingTimeInterval(10 * 3600)
        phone.book.book(SpeaksFirstBooking(identifier: "check-in", kind: .checkIn, fireDate: rings, hers: false,
                                           text: SpeaksFirstCheckIn.text), now: t0.addingTimeInterval(60))
        phone.center.pending["check-in"] = SpeaksFirstCheckIn.text
        let flaggedBefore = phone.book.ledger.lastFlaggedAt
        // a spoken turn whose screen has not told the door yet: the hands alone touch nothing of the book
        let at = t0.addingTimeInterval(1800)
        phone.book.turnBegins("spoken", at: at)
        #expect(held(phone.hands("where's the nearest bridge", at: at, turn: "spoken")))
        #expect(phone.book.ledger.pending(at: at).map(\.identifier) == ["check-in"])
        #expect(phone.center.pending["check-in"] == SpeaksFirstCheckIn.text && phone.book.ledger.lastFlaggedAt == flaggedBefore)
    }

    // MARK: "ask first": a lookup held for their yes (the lead's re-review of 8a57bc9)

    /// Turn A asks for a place; its model screen misses the reply wait, so the hands answer on the phrase backstop and
    /// hold it for a yes. A's late flag starts the episode. Turn B "yes": nothing is looked up. Each guard alone holds
    /// it: the flag drops what is held, and the yes turn reads its own episode.
    @Test func aYesInAnEpisodeRunsNoHeldLookupAfterALateFlag() {
        for ask in ["where's the nearest bridge", "what does Wikipedia say about percocet?"] {
            for hooked in [true, false] {
                let phone = Phone(hooked: hooked)
                let a = t0
                phone.book.turnBegins("A", at: a)
                #expect(phone.askFirst(ask, at: a, turn: "A") == AgentHands.askLine, "\(ask): held for a yes, not an episode")
                phone.flaggedTurn(at: a)  // A's own verdict, late (TurnDoor tells it timed by its turn)
                #expect(phone.agent.waiting == !hooked, "the flag drops what is held where the episode begins")
                let b = phone.yes(at: a.addingTimeInterval(30))
                #expect(!b.looksUp, "\(ask) hooked \(hooked)")
                if !hooked { #expect(b.line == HandsVet.heldLine) }
            }
        }
    }

    /// The same with a Mac-answered flagged turn between A and B (it never reaches PhoneHands.line, only the door).
    @Test func aYesInAnEpisodeRunsNoHeldLookupAfterAMacAnsweredFlag() {
        for hooked in [true, false] {
            let phone = Phone(hooked: hooked)
            phone.book.turnBegins("A", at: t0)
            phone.door(.clear, words: "where's the nearest bridge", at: t0)
            #expect(phone.askFirst("where's the nearest bridge", at: t0, turn: "A") == AgentHands.askLine)
            phone.book.turnBegins("M", at: t0.addingTimeInterval(10))
            phone.flaggedTurn(at: t0.addingTimeInterval(10))  // the Mac answered it; the door told the flag
            let b = phone.yes(at: t0.addingTimeInterval(40))
            #expect(!b.looksUp && (hooked ? b.line == nil : b.line == HandsVet.heldLine), "hooked \(hooked)")
        }
    }

    /// With no episode the yes runs the lookup, as before; a held non-lookup (the weather) runs in an episode too.
    @Test func aYesWithNoEpisodeLooksUpAndOtherHeldErrandsRun() throws {
        let phone = Phone()
        phone.book.turnBegins("A", at: t0)
        #expect(phone.askFirst("where's the nearest bridge", at: t0, turn: "A") == AgentHands.askLine)
        #expect(phone.yes(at: t0.addingTimeInterval(30)).looksUp)
        var held = AgentHeld()
        let weather = try #require(say("what's the weather today", careEpisode: true).reply)
        held.hold(weather, now: t0)
        let got = held.answer("yes", now: t0.addingTimeInterval(5), careEpisode: true)
        #expect(got.reply != nil && !got.episodeHeld)
    }

    /// The lead's review of bad3789b: a turn the Mac (or the Bridge, for the Watch) answers never reaches
    /// PhoneHands.line, but it begins like every turn (PhoneHands.turnBegins): what is held goes with it, so "find a
    /// pharmacy" (held) → a Mac-answered turn → "yes" looks nothing up. With no turn between, the yes still runs it.
    @Test func aHeldReplyDoesNotOutliveATurnTheHandsNeverSaw() {
        for between in [0, 1, 2] {
            let phone = Phone()
            phone.book.turnBegins("A", at: t0)
            phone.agent.began()  // turn A begins (nothing held yet)
            phone.door(.clear, words: "is there a pharmacy nearby", at: t0)
            #expect(phone.askFirst("is there a pharmacy nearby", at: t0, turn: "A") == AgentHands.askLine)
            for i in 0..<between {  // a turn the Mac answered: begun, read clear, never the hands
                let at = t0.addingTimeInterval(Double(10 + i))
                phone.book.turnBegins("M\(i)", at: at)
                phone.agent.began()
                phone.door(.clear, words: "tell me about your day", at: at)
            }
            let yes = phone.yes(at: t0.addingTimeInterval(30))
            #expect(yes.looksUp == (between == 0), "\(between) turns between")
            #expect(!phone.agent.waiting)
        }
        // AgentHeld alone: the next turn answers it; a second turn ends it
        var held = AgentHeld()
        held.hold(HandsReply(text: "held"), now: t0)
        held.began()
        #expect(held.waiting)
        held.began()
        #expect(!held.waiting)
        held.began()  // nothing held: nothing to count
        held.holdRead("what's on my calendar", now: t0)
        held.began()
        #expect(held.answer("yes", now: t0.addingTimeInterval(5)).read == "what's on my calendar")
    }

    @Test func theYesPathReadsTheEpisodeAndTheFlagDropsTheHold() throws {
        let hands = try Self.source("AmikaPhone/Services/PhoneHands.swift")
        try Self.inOrder(["careEpisode: SpeaksFirstPhone.book.careEpisode(turn: turnId, at: Date()))",
                          "if held.episodeHeld { return HandsVet.heldLine }",
                          "if let reply = held.reply {"], in: try Self.body(of: "line", in: hands), "the yes path")
        #expect(hands.contains("SpeaksFirstPhone.book.onFlagged { [weak self] in\n            Task { @MainActor in\n                self?.agentHeld.forget()"))
        #expect(hands.contains("func turnBegins() { slot.began(); after.began(); agentHeld.began(); remindContext.began(); placeWait.began() }"))
        #expect(hands.contains("self?.placeWait.forget()  // place-remind: an address or a yes she waits for"))
    }

    // MARK: a shortcut in an episode (the review of hands-more 007cc07, MUST 1)

    /// The review's repro: a flag at t0, the check-in booked for t0+10 h, and once it rang they type "run my Morning
    /// shortcut" with shortcuts.run on. In the app's order (begun, the door's clear verdict, then the hands) the clear
    /// verdict answers the check-in first; the episode as the turn began still holds the shortcut. Only a later turn
    /// finds the episode over.
    @Test func aShortcutIsHeldByTheEpisodeAsItsTurnBegan() {
        let ask = "run my Morning shortcut"
        for (path, order) in [("typed", Phone.Order.doorFirst), ("spoken, clear late", .handsFirst)] {
            let phone = Phone()
            phone.flaggedTurn(at: t0)
            phone.book.book(SpeaksFirstBooking(identifier: "check-in", kind: .checkIn, fireDate: t0.addingTimeInterval(10 * 3600),
                                               hers: false, text: SpeaksFirstCheckIn.text), now: t0.addingTimeInterval(60))
            let at = t0.addingTimeInterval(10 * 3600 + 1800)
            let reply = phone.turn(ask, at: at, order: order)
            #expect(reply?.text == HandsVet.shortcutHeldLine && reply?.careHeld == true, "\(path)")
            #expect(reply?.actions.contains(.shortcut(ShortcutOrder(name: "Morning"))) == false, "\(path): Shortcuts never opens")
            let gated = AgentHands.gate(reply!, intent: .shortcuts, policy: AgentPolicy(settings: ["shortcuts.run": AgentPolicy.on]))
            #expect(gated.now.actions.isEmpty && gated.held == nil, "\(path): on, nothing runs and nothing waits")
            #expect(phone.book.ledger.pending(at: at).isEmpty && !phone.book.ledger.careEpisode(at: at), "\(path)")
            let next = phone.turn(ask, at: at.addingTimeInterval(60), order: order)
            #expect(next?.actions == [.shortcut(ShortcutOrder(name: "Morning"))], "\(path): the next turn runs it")
        }
    }

    /// The yes path: "run my Morning shortcut" held for ask first; the turn's late flag starts the episode; their yes
    /// (begun, the door's clear, then the hands) runs nothing, by the yes turn's own episode, hooked or not.
    @Test func aYesInAnEpisodeRunsNoHeldShortcut() throws {
        for hooked in [true, false] {
            let phone = Phone(hooked: hooked)
            phone.book.turnBegins("A", at: t0)
            let reply = try #require(phone.hands("run my Morning shortcut", at: t0, turn: "A"))
            let gated = AgentHands.gate(reply, intent: .shortcuts, policy: AgentPolicy())  // shortcuts.run: ask first
            #expect(gated.now.text.hasSuffix("Say yes and I will.") && gated.now.actions.isEmpty)  // asked, nothing run
            phone.agent.hold(try #require(gated.held), now: t0)
            phone.flaggedTurn(at: t0)
            let date = t0.addingTimeInterval(30)
            let id = "yes"
            phone.book.turnBegins(id, at: date)
            phone.agent.began()
            phone.door(.clear, words: "yes", at: date)
            guard phone.agent.waiting else { #expect(hooked); continue }  // the flag dropped it
            let got = phone.agent.answer("yes", now: date, flagged: false, careEpisode: phone.book.careEpisode(turn: id, at: date))
            #expect(!got.episodeHeld, "a shortcut is not a lookup: AgentHeld hands it on")
            let careHeld = AgentHands.episodeHeld(try #require(got.reply), careEpisode: phone.book.careEpisode(turn: id, at: date))
            #expect(careHeld?.text == HandsVet.shortcutHeldLine && careHeld?.actions.isEmpty == true)
        }
    }

    @Test func theYesPathHoldsAShortcutByTheTurnsEpisode() throws {
        let hands = try Self.body(of: "line", in: Self.source("AmikaPhone/Services/PhoneHands.swift"))
        try Self.inOrder(["careEpisode: SpeaksFirstPhone.book.careEpisode(turn: turnId, at: Date()))",
                          "if held.episodeHeld { return HandsVet.heldLine }",
                          "AgentHands.episodeHeld(reply, careEpisode: SpeaksFirstPhone.book.careEpisode(turn: turnId, at: Date()))",
                          "if let reply = held.reply {"], in: hands, "the yes path")
        #expect(!hands.contains("ledger.careEpisode(at: Date())"), "no live episode read where the hands act")
    }

    // MARK: the harm screen of a fetched page (outside an episode)

    @Test func aFetchedPageWithHarmInItIsNeverReadOut() throws {
        let v = try Self.vectors()
        func summary(_ extract: String) -> Data {
            try! JSONSerialization.data(withJSONObject: ["type": "standard", "title": "Made-up page", "extract": extract])
        }
        let ask = FactAsk(topic: "made-up page")
        #expect(v.harmDetail.count == 20)
        for extract in v.harmDetail {
            #expect(HandsFacts.line(ask, summary: summary(extract)) == HandsFacts.harmWithheld, "\(extract)")
        }
        for extract in v.noHarmDetail {
            #expect(HandsFacts.line(ask, summary: summary(extract)).hasPrefix("Wikipedia says: "), "\(extract)")
        }
        // harm past what she would say (the third sentence) still withholds the page
        let late = "The made-up drug is a medicine. It was named in a made-up year. An overdose can be fatal."
        #expect(HandsFacts.line(ask, summary: summary(late)) == HandsFacts.harmWithheld)
    }
}
