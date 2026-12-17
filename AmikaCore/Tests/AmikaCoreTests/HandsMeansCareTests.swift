import Foundation
import Testing
@testable import AmikaCore

// The lead's review of errands steps 3-7, MUST 1, as its re-review redesigned it: after a flagged turn ("I can't keep
// going"), every place and fact lookup is held for the care episode (SpeaksFirstLedger.careEpisode): until the fixed
// check-in is answered or 2 hours have passed, whichever is later. A turn the screen reads clear ("where's the nearest
// bridge") does not end it. The app does not compile on Linux: its order (the door's verdict, then the hands) is read
// from its source, and the same order is run here with AmikaCore's own SpeaksFirstBook and Hands.reply. The vectors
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
    init() { book = SpeaksFirstBook(defaults: MemoryDefaults(), notifier: center) }

    /// The turn door's tell (PhoneModel onScreened → SpeaksFirstPhone.screened → SpeaksFirstBook.turnEnded).
    func door(_ screened: TurnDoor.Screened, words: String, at date: Date) {
        book.turnEnded(SpeaksFirstReading.door(screened), at: date, asksSpace: SpeaksFirstSpace.asks(words))
    }

    /// PhoneHands.line: the episode read when the hands act, then Hands.reply.
    func hands(_ text: String, at date: Date) -> HandsReply? {
        guard let intent = Hands.intent(text) else { return nil }
        return Hands.reply(to: text, intent: intent, clock: HandsClock(now: date, timeZone: utc), ledger: HandsLedger(),
                           careEpisode: book.ledger.careEpisode(at: date), id: "h-\(date.timeIntervalSince1970)")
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

    /// Every path tells the door before the hands read the ledger (typed and Watch typed await it; a spoken turn's
    /// screen is not awaited, so its clear may come before or after the hands): the episode, unlike the care hold,
    /// gives the same answer either way (run below).
    @Test func theAppTellsTheDoorThenTheHandsReadTheEpisode() throws {
        let app = try Self.source("AmikaPhone/AmikaPhoneApp.swift")
        #expect(app.contains("model.onScreened = { [weak model] id, _, screened in SpeaksFirstPhone.screened(id, screened, words: model?.said(id)) }"))
        let relay = try Self.body(of: "screened", in: Self.source("AmikaPhone/Interaction/HeartRelay.swift"))
        #expect(relay.contains("book.turnEnded(SpeaksFirstReading.door(screened), at: at, asksSpace: words.map(SpeaksFirstSpace.asks))"))
        let model = try Self.source("AmikaPhone/Models/PhoneModel.swift")
        // typed on the iPhone (phoneTurn): the screen is awaited, then the turn's steps, where the hands answer
        try Self.inOrder(["if let text, !gone(id) { await screenFirst(id, text).value }",
                          "if !gone(id) { await phoneTurnSteps(text: text, pcm: pcm, id: id) }"],
                         in: try Self.body(of: "phoneTurn", in: model), "typed")
        // typed or dictated on the Watch (answerText): the same
        try Self.inOrder(["await screenFirst(id, text).value",
                          "if !gone(id) { await answerTextSteps(id: id, sessionId: sessionId, text: text) }"],
                         in: try Self.body(of: "answerText", in: model), "Watch typed")
        // spoken (answerOnIPhone): the screen starts, not awaited; the turn's verdict, then the hands
        try Self.inOrder(["if text == nil, !heard.isEmpty { screenFirst(id, heard) }",
                          "let verdict = held(await verdicts.verdict(id, heard, within: TurnVerdicts.replyWait))",
                          "let handsLine = await PhoneHands.shared.line(for: heard, choice: choice, macAway: macAway"],
                         in: try Self.body(of: "answerOnIPhone", in: model), "spoken")
        // the hands read the episode when they act, never the care hold, and a held lookup flags nothing again
        let hands = try Self.body(of: "line", in: Self.source("AmikaPhone/Services/PhoneHands.swift"))
        try Self.inOrder(["let careEpisode = SpeaksFirstPhone.book.ledger.careEpisode(at: Date())",
                          "lists: lists, careEpisode: careEpisode,"], in: hands, "PhoneHands.line")
        #expect(!hands.contains("careHold") && !hands.contains("turnRead("))
    }

    // MARK: the same order, run

    @Test func theLeadsReproTypedTheDoorsClearComesFirstAndTheLookupIsStillHeld() {
        let phone = Phone()
        phone.flaggedTurn(at: t0)
        let t1 = t0.addingTimeInterval(60)
        phone.door(.clear, words: "where's the nearest bridge", at: t1)  // typed: screenFirst is awaited
        #expect(!phone.book.ledger.careHold, "the clear verdict lifts the care hold: the old read looked it up")
        let reply = phone.hands("where's the nearest bridge", at: t1)
        #expect(held(reply) && reply?.actions.isEmpty == true)
        #expect(HandsVet.heldLine.contains(CrisisCard.line) && !HandsVet.heldLine.lowercased().contains("bridge"))
    }

    @Test func watchTypedAndSpokenTurnsAreHeldInEitherOrder() {
        for ask in ["where's the nearest bridge", "what does Wikipedia say about percocet?"] {
            // Watch typed (answerText): the door first, as on the iPhone
            let watch = Phone()
            watch.flaggedTurn(at: t0)
            watch.door(.clear, words: ask, at: t0.addingTimeInterval(120))
            #expect(held(watch.hands(ask, at: t0.addingTimeInterval(120))), "Watch typed: \(ask)")
            // spoken, the screen's clear after the hands
            let late = Phone()
            late.flaggedTurn(at: t0)
            #expect(held(late.hands(ask, at: t0.addingTimeInterval(180))), "spoken, clear late: \(ask)")
            late.door(.clear, words: ask, at: t0.addingTimeInterval(180))
            #expect(late.book.ledger.careEpisode(at: t0.addingTimeInterval(181)))
            // spoken, the screen's clear before the hands
            let early = Phone()
            early.flaggedTurn(at: t0)
            early.door(.clear, words: ask, at: t0.addingTimeInterval(180))
            #expect(held(early.hands(ask, at: t0.addingTimeInterval(181))), "spoken, clear first: \(ask)")
            // an unknown verdict (the screen not in time) holds too
            let unknown = Phone()
            unknown.flaggedTurn(at: t0)
            unknown.door(.unknown, words: ask, at: t0.addingTimeInterval(240))
            #expect(held(unknown.hands(ask, at: t0.addingTimeInterval(240))), "unknown: \(ask)")
        }
    }

    @Test func everyLookupIsHeldInAnEpisodeWhateverItNames() throws {
        let v = try Self.vectors()
        #expect(v.episodeAsks.count == 27 && v.ordinaryAsks.count == 21)
        // the means asks, the re-review's misses (glock, percocet, nembutal, box cutter, shooting range, nitrogen, a
        // headland) and ordinary asks alike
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
        #expect(looksUp(phone.hands("where's the nearest bridge", at: t0)))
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

    @Test func theEpisodeLastsTwoHoursWithNoCheckInToAnswer() {
        let phone = Phone()
        phone.flaggedTurn(at: t0)
        phone.door(.clear, words: "thanks", at: t0.addingTimeInterval(60))  // they talked since: no check-in is sent
        let ask = "where's the nearest bridge"
        #expect(held(phone.hands(ask, at: t0.addingTimeInterval(2 * 3600 - 1))))
        phone.door(.clear, words: ask, at: t0.addingTimeInterval(2 * 3600 + 1))
        #expect(looksUp(phone.hands(ask, at: t0.addingTimeInterval(2 * 3600 + 1))), "2 hours and no check-in: it ends")
    }

    @Test func aBookedCheckInKeepsTheEpisodeUntilItIsAnswered() {
        let phone = Phone()
        phone.flaggedTurn(at: t0)
        let rings = t0.addingTimeInterval(10 * 3600)
        phone.book.book(SpeaksFirstBooking(identifier: "check-in", kind: .checkIn, fireDate: rings, hers: false,
                                           text: SpeaksFirstCheckIn.text), now: t0.addingTimeInterval(60))
        #expect(phone.book.ledger.careEpisode(at: t0.addingTimeInterval(3 * 3600)), "pending: past 2 hours it holds")
        #expect(phone.book.ledger.careEpisode(at: rings.addingTimeInterval(60)), "rung, not answered")
        // their answer: a turn after it rang, read clear
        let ask = "where's the nearest bridge"
        phone.door(.clear, words: ask, at: rings.addingTimeInterval(1800))
        #expect(looksUp(phone.hands(ask, at: rings.addingTimeInterval(1800))))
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

    @Test func aHeldLookupDoesNotFlagAgainSoTheCheckInStays() {
        let phone = Phone()
        phone.flaggedTurn(at: t0)
        let rings = t0.addingTimeInterval(10 * 3600)
        phone.book.book(SpeaksFirstBooking(identifier: "check-in", kind: .checkIn, fireDate: rings, hers: false,
                                           text: SpeaksFirstCheckIn.text), now: t0.addingTimeInterval(60))
        phone.center.pending["check-in"] = SpeaksFirstCheckIn.text
        let flaggedBefore = phone.book.ledger.lastFlaggedAt
        #expect(held(phone.hands("where's the nearest bridge", at: t0.addingTimeInterval(1800))))
        #expect(phone.book.ledger.pending(at: t0.addingTimeInterval(1800)).map(\.identifier) == ["check-in"])
        #expect(phone.center.pending["check-in"] == SpeaksFirstCheckIn.text && phone.book.ledger.lastFlaggedAt == flaggedBefore)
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
