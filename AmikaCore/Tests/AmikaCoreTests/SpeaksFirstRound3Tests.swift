import Foundation
import Testing
@testable import AmikaCore

// speaks-first, round 3 (the lead's ruling): the code decides what she opens with and the form; no model text in a
// first word. Made-up words only.

@Suite("speaks-first round 3: their own frames")
struct SpeaksFirstFrameTests {
    @Test func hisOwnPositiveFramesGiveTheThing() {
        let cases: [(String, String)] = [
            ("I have a job interview on Tuesday.", "job interview"),
            ("I've got a dentist appointment tomorrow", "dentist appointment"),
            ("I have my driving test on Friday", "driving test"),
            ("I'm having surgery on Thursday.", "surgery"),
            ("I'm taking my final exam this week", "final exam"),
            ("I'm sitting my history exam next Monday", "history exam"),
            ("I'm starting a new job next week", "new job"),
            ("My court date is on the 14th", "court date"),
            ("my piano recital is tomorrow", "piano recital"),
            ("So I have a first date tonight!", "first date"),
            ("Tomorrow I have a big presentation at work", "big presentation"),
            ("He has a long walk planned with his dog", "long walk"),
            ("He's got a hospital appointment on Monday", "hospital appointment"),
            ("He is starting a pottery class", "pottery class"),
            ("His moving day is on Saturday", "moving day"),
        ]
        for (text, thing) in cases { #expect(SpeaksFirstOpening.thing(text) == thing, "\(text)") }
    }

    @Test func anythingElseOpensNothing() {
        let none = [
            "Sam's party is on Friday",                   // another person's
            "My sister's friend's wedding is on Tuesday", // another person's, past one relation
            "My friend has a hard week ahead",            // a relation word: another person's trouble
            "We have a dinner party on Saturday",         // "we": none in version 1
            "We're moving on Saturday",
            "I have a meeting with her on Monday",        // another person in it
            "I have court on Monday",                     // no a/an/my: not a frame
            "I have a Zoom call at 3",                    // a capitalised word inside the thing
            "I have a lot on this week",                  // no topic word
            "I have a funeral on Friday",                 // grief: never opened by code
            "The thing I told you about is tomorrow",     // not their frame
            "I went to the dentist yesterday",            // not a frame of something ahead
            "I'm having a hard time and want to end it all",  // distress
            "Mira has an exam tomorrow",                  // someone else
            "I have a meeting with Mira on Monday",       // a name memory holds
        ]
        for text in none { #expect(SpeaksFirstOpening.thing(text, people: ["Mira"]) == nil, "\(text)") }
    }

    @Test func aContractionOfIsIsNotAPossessive() {
        #expect(SpeaksFirstOpening.thing("My exam's on Friday") == "exam")  // round 4: "my X's on D" is "my X is on D"
        #expect(SpeaksFirstOpening.thing("My exam is on Friday") == "exam")
    }
}

@Suite("speaks-first round 3: the forms read right for any day")
struct SpeaksFirstFormTests {
    /// A made-up list of 20 things of mixed tone, as they would say them.
    static let events: [(said: String, thing: String)] = [
        ("I have an exam on Tuesday", "exam"), ("I'm having surgery on Tuesday", "surgery"),
        ("My court date is on Tuesday", "court date"), ("I have a first date on Tuesday", "first date"),
        ("I have a party on Tuesday", "party"), ("I have a dentist appointment on Tuesday", "dentist appointment"),
        ("My moving day is on Tuesday", "moving day"), ("I have a job interview on Tuesday", "job interview"),
        ("I'm taking my driving test on Tuesday", "driving test"), ("I have a biopsy on Tuesday", "biopsy"),
        ("I have a hearing on Tuesday", "hearing"), ("I have a performance review on Tuesday", "performance review"),
        ("I'm starting a new job on Tuesday", "new job"), ("I have a marathon on Tuesday", "marathon"),
        ("I have a therapy session on Tuesday", "therapy session"), ("I have a big presentation on Tuesday", "big presentation"),
        ("I have a scan on Tuesday", "scan"), ("I'm having a root canal on Tuesday", "root canal"),
        ("I have a recital on Tuesday", "recital"), ("I have an audition on Tuesday", "audition"),
    ]

    @Test func everyFormTimesEveryEventIsHisThingAndPassesTheGate() {
        var lines: [String] = []
        for event in Self.events {
            #expect(SpeaksFirstOpening.thing(event.said) == event.thing, "\(event.said)")
            for kind in [SpeaksFirstKind.morning, .followUp] {
                for relation in SpeaksFirstRelation.allCases {
                    for seed in 0..<2 {
                        let line = SpeaksFirstOpening.line(kind, relation, thing: event.thing, seed: seed) ?? ""
                        lines.append(line)
                        #expect(line.contains("your \(event.thing)"))
                        #expect(line.count <= SpeaksFirstPlan.maxCharacters)
                        // tone-neutral: no wish of luck or fun, no feeling put on them
                        #expect(!line.lowercased().contains("luck") && !line.lowercased().contains("fun") && !line.contains("!"))
                        let thread = SpeaksFirstThread(key: "k", text: event.said)
                        let day = relation == .onTheDay ? "2026-12-08" : relation == .dayAfter ? "2026-12-07" : nil
                        let verdict = SpeaksFirstGate.check(line, kind: kind, thread: kind == .followUp ? thread : nil, known: [],
                                                            opener: SpeaksFirstOpener(text: event.said, eventOn: day), ringDay: "2026-12-08")
                        if case .drop(let why) = verdict { Issue.record("\(line): \(why)") }
                    }
                }
            }
        }
        #expect(lines.count == 20 * 2 * 3 * 2)
    }

    @Test func onTheDayTheMorningOnlyThinksOfHim() {
        for seed in 0..<2 {
            let line = SpeaksFirstOpening.line(.morning, .onTheDay, thing: "exam", seed: seed) ?? ""
            #expect(line.contains("thinking of you") || line.contains("Thinking of you"))
            #expect(!line.contains("?"))
        }
    }
}

@Suite("speaks-first round 3: what the code picks")
struct SpeaksFirstPickTests {
    let cal = newYork()
    let said = at(2026, 12, 5, 20, 0).timeIntervalSince1970

    func source(_ text: String, on day: String?, key: String = "k") -> SpeaksFirstSource {
        SpeaksFirstSource(key: key, text: text, eventOn: day, at: said)
    }

    func pick(_ kind: SpeaksFirstKind, at ring: Date, _ dated: [SpeaksFirstSource], open: SpeaksFirstSource? = nil,
              heard: [SpeaksFirstHeard] = [], asked: Set<String> = []) -> SpeaksFirstPick? {
        SpeaksFirstOpening.pick(kind: kind, ring: ring, calendar: cal, dated: dated, open: open, heard: heard, asked: asked)
    }

    @Test func theRelationsAreClosed() {
        let morning = at(2026, 12, 8, 7, 10)
        let today = pick(.morning, at: morning, [source("I have an exam on Tuesday", on: "2026-12-08")])
        #expect(today?.relation == .onTheDay && today?.asks == false && today?.line.contains("your exam") == true)
        let after = pick(.morning, at: morning, [source("I have an exam on Monday", on: "2026-12-07")])
        #expect(after?.relation == .dayAfter && after?.asks == true && after?.line.hasSuffix("?") == true)
        #expect(pick(.morning, at: morning, [source("I have an exam", on: "2026-12-06")]) == nil)   // two days after: none
        #expect(pick(.morning, at: morning, [source("I have an exam", on: "2026-12-09")]) == nil)   // ahead: none
        let open = pick(.morning, at: morning, [], open: source("I'm starting a pottery class", on: nil))
        #expect(open?.relation == .open && open?.line == "Good morning. How's your pottery class going?")
        // the day first, then the day after, then open
        let both = pick(.morning, at: morning, [source("I have an exam", on: "2026-12-07", key: "a"),
                                                source("I have a party", on: "2026-12-08", key: "b")])
        #expect(both?.source.key == "b")
        // another person's thing only through "my <relation>'s THING" (round 4), never through a name
        #expect(pick(.morning, at: morning, [source("My sister's wedding is on Tuesday", on: "2026-12-08")])?.thing == "sister's wedding")
        #expect(pick(.morning, at: morning, [source("Sam's wedding is on Tuesday", on: "2026-12-08")]) == nil)
    }

    @Test func oneAskPerThingEver() {
        let thing = source("I have an exam on Monday", on: "2026-12-07")
        #expect(pick(.morning, at: at(2026, 12, 8, 7, 10), [thing], asked: ["k"]) == nil)    // asked (or booked to be): never again
        #expect(pick(.followUp, at: at(2026, 12, 8, 18, 10), [thing], asked: ["k"]) == nil)
        // a morning wish is not an ask: the evening of its day may still ask
        let today = source("I have an exam on Tuesday", on: "2026-12-08")
        #expect(pick(.morning, at: at(2026, 12, 8, 7, 10), [today], asked: ["k"])?.asks == false)
    }

    @Test func theEveningAsksAboutTodayOnlyWhenItsTimeHasPassed() {
        let evening = at(2026, 12, 8, 18, 10)
        func asks(_ text: String) -> Bool { pick(.followUp, at: evening, [source(text, on: "2026-12-08")]) != nil }
        #expect(asks("I have an exam on Tuesday"))                       // no time given
        #expect(asks("I have an exam on Tuesday at 2pm"))                // 14:00 + 2 h <= 18:10
        #expect(asks("I have a dentist appointment at 11:30 am"))
        #expect(asks("I have a job interview on Tuesday afternoon"))     // 15:00
        #expect(!asks("I have an exam on Tuesday at 5pm"))               // 17:00 + 2 h > 18:10
        #expect(!asks("I have a first date tonight"))
        #expect(!asks("I have a party on Tuesday evening"))
        #expect(!asks("I have an exam on Tuesday at 7"))                 // not a clear time: none
        #expect(!asks("I have an exam at 16:30"))
        #expect(asks("I have an exam at 15:30"))
    }

    @Test func whatHeToldOrCalledOffIsNotAsked() {
        let morning = at(2026, 12, 8, 7, 10)
        let thing = source("I have a job interview on Monday", on: "2026-12-07")
        let onTheDay = at(2026, 12, 7, 19, 0).timeIntervalSince1970
        // one of its topic words on or after its day
        #expect(pick(.morning, at: morning, [thing], heard: [SpeaksFirstHeard(text: "The interview was fine.", at: onTheDay)]) == nil)
        // the first turn after its day carries an outcome form, with no topic word
        #expect(pick(.morning, at: morning, [thing], heard: [SpeaksFirstHeard(text: "It went great, I got it!", at: onTheDay)]) == nil)
        // a turn before its day tells nothing
        let before = at(2026, 12, 6, 19, 0).timeIntervalSince1970
        #expect(pick(.morning, at: morning, [thing], heard: [SpeaksFirstHeard(text: "Nervous about the interview", at: before)]) != nil)
        // a later turn about something else, not its first: not told
        #expect(pick(.morning, at: morning, [thing], heard: [SpeaksFirstHeard(text: "Made pasta tonight", at: onTheDay),
                                                              SpeaksFirstHeard(text: "it was good", at: onTheDay + 60)]) != nil)
        // moved or called off, any time after they said it
        let moved = SpeaksFirstHeard(text: "The interview got moved to Friday", at: before)
        #expect(pick(.morning, at: morning, [thing], heard: [moved]) == nil)
        let today = source("I have an exam on Tuesday", on: "2026-12-08")
        #expect(pick(.morning, at: morning, [today], heard: [SpeaksFirstHeard(text: "the exam got cancelled", at: before)]) == nil)
    }

    @Test func aTurnOfHisTakesBackAPendingLineAboutWhatHeTold() {
        var ledger = SpeaksFirstLedger()
        let ring = at(2026, 12, 8, 18, 10)
        ledger.book(SpeaksFirstBooking(identifier: "a", kind: .followUp, fireDate: ring, hers: true, threadKey: "k",
                                       text: "How did your exam go today?", about: "I have an exam on Tuesday", aboutOn: "2026-12-08"),
                    now: at(2026, 12, 8, 7, 0))
        #expect(ledger.heard("made pasta", at: at(2026, 12, 8, 12, 0), calendar: cal).isEmpty)
        #expect(ledger.heard("the exam is tomorrow, nervous", at: at(2026, 12, 7, 20, 0), calendar: cal).isEmpty)  // before its day
        #expect(ledger.heard("The exam went fine", at: at(2026, 12, 8, 13, 0), calendar: cal) == ["a"])
        #expect(ledger.bookings.isEmpty)
        ledger.book(SpeaksFirstBooking(identifier: "b", kind: .morning, fireDate: at(2026, 12, 9, 7, 10), hers: true,
                                       text: "Good morning. Thinking of you today, with your exam.", about: "I have an exam on Wednesday",
                                       aboutOn: "2026-12-09"), now: at(2026, 12, 8, 7, 0))
        #expect(ledger.heard("they postponed the exam", at: at(2026, 12, 8, 20, 0), calendar: cal) == ["b"])  // called off: any time
        #expect(ledger.askedKeys.isEmpty)
    }
}

@Suite("speaks-first round 3: their ask for space")
struct SpeaksFirstSpaceRound3Tests {
    @Test func theNewFamiliesAndTheirTraps() {
        let asks = [
            "I'd rather not be checked on for a while. I'll get in touch when I'm ready.",
            "I'll reach out when I'm ready, give me some time",
            "Please don't check on me",
            "stop checking in on me",
            "No need to check on me.",
            "give me some time",
            "I need some time.",
            "I'll be in touch when I'm ready",
            "leave me alone", "I need some space", "don't message me",
        ]
        for text in asks { #expect(SpeaksFirstSpace.asks(text), "\(text)") }
        let traps = [
            "check on me tomorrow, okay?", "can you check on the order", "don't stop checking on me",
            "I'll reach out to my boss when I'm ready", "I'll let you know when I'm ready to order",
            "give me a minute", "I need some time off work", "give me time to finish this sentence",
            "leave it alone", "leave me a note", "please don't leave me alone",
        ]
        for text in traps { #expect(!SpeaksFirstSpace.asks(text), "\(text)") }
    }

    @Test func aHeldFactSaysItInTheThirdPerson() {
        for fact in ["He asked to be left alone for a while", "He'd rather not be checked on", "He'll reach out when he's ready",
                     "He wants some space"] {
            #expect(SpeaksFirstSpace.held(fact), "\(fact)")
        }
        #expect(!SpeaksFirstSpace.held("He wants some time off work"))
        #expect(!SpeaksFirstSpace.held("He has a long walk planned with his dog"))
    }

    @Test func itHoldsUntilHeStartsAConversationOfHisOwn() {
        let t = at(2026, 12, 7, 20, 0).timeIntervalSince1970
        let ask = SpeaksFirstHeard(text: "leave me alone", at: t)
        #expect(SpeaksFirstSpace.inForce(heard: [ask], facts: []))
        // words after the ask in the same conversation lift nothing
        #expect(SpeaksFirstSpace.inForce(heard: [ask, SpeaksFirstHeard(text: "thanks", at: t + 60),
                                                 SpeaksFirstHeard(text: "I mean it", at: t + 120)], facts: []))
        // a later conversation of theirs lifts it, unless it is itself an ask
        #expect(!SpeaksFirstSpace.inForce(heard: [ask, SpeaksFirstHeard(text: "morning!", at: t + 3600)], facts: []))
        #expect(SpeaksFirstSpace.inForce(heard: [ask, SpeaksFirstHeard(text: "I still need some space", at: t + 7200)], facts: []))
        // an ask in an earlier turn, not their last, still holds
        #expect(SpeaksFirstSpace.inForce(heard: [SpeaksFirstHeard(text: "I need some space", at: t),
                                                 SpeaksFirstHeard(text: "bye", at: t + 30)], facts: []))
        // a held fact holds the same way, and lifts the same way
        let fact = SpeaksFirstHeard(text: "He asked to be left alone", at: t)
        #expect(SpeaksFirstSpace.inForce(heard: [], facts: [fact]))
        #expect(!SpeaksFirstSpace.inForce(heard: [SpeaksFirstHeard(text: "hey, I'm back", at: t + 4000)], facts: [fact]))
    }

    @Test func theLedgerLiftsOnlyOnALaterConversation() {
        var ledger = SpeaksFirstLedger()
        let t = at(2026, 12, 7, 20, 0)
        ledger.turnEnded(.clear, at: t, asksSpace: true)
        ledger.turnEnded(.clear, at: t.addingTimeInterval(60), asksSpace: false)        // "thanks"
        #expect(ledger.spaceAskedAt == t)
        ledger.turnEnded(.clear, at: t.addingTimeInterval(3600), asksSpace: false)      // a conversation of theirs
        #expect(ledger.spaceAskedAt == nil)
    }

    @Test func theSettingsFooterSaysWhatSheDoesNow() {
        // D-27851: the switch's footer says what she does in either state; the check-in footer stays its own
        #expect(SpeaksFirstPlan.eventLinesFooter(on: true).contains("On the morning of something you told her about"))
        #expect(SpeaksFirstPlan.eventLinesFooter(on: false).contains("doesn't bring up things you told her"))
        #expect(SpeaksFirstPlan.footer.contains("check-in") && !SpeaksFirstPlan.footer.contains("bring up"))
    }

    @Test func thePlanHoldsEveryLineForAFactOrAnEarlierTurn() {
        let d = SpeaksFirstPlan.decide(now: at(2026, 12, 7, 20, 0), calendar: newYork(), settings: AmikaSettings(), ledger: SpeaksFirstLedger(),
                                       thread: SpeaksFirstThread(key: "k", text: "x"), macCounts: false, eventLines: true, spaceAsked: true)
        #expect(d.slots.isEmpty && d.cancelPending && d.reason == "asked for space")
    }
}

@Suite("speaks-up: a line of her mind that fails the check gives way to the fixed line", .serialized)
struct SpeaksFirstRound3WriterTests {
    let cal = newYork()

    func slot(_ kind: SpeaksFirstKind, _ fire: Date) -> SpeaksFirstSlot {
        SpeaksFirstSlot(kind: kind, fireDate: fire, identifier: SpeaksFirstPlan.identifier(kind, on: fire, calendar: cal), thread: nil)
    }

    @Test func aLineWithoutTheirWordsIsDroppedForTheFixedLineOfTheSameKind() async throws {
        let clock = SpeaksFirstWriterTests.Clock()
        clock.now = at(2026, 12, 7, 20, 0).timeIntervalSince1970
        let model = SpeaksFirstWriterTests.SaysModel(#"[casual_smile]"Made-up words of hers.""#)
        let (turn, store) = try SpeaksFirstWriterTests().turn(model, clock: clock, opener: false)
        _ = try store.learnFrom("I have a job interview on Tuesday.", at: clock.now)
        let w = await SpeaksFirstWriter.write(slot(.morning, at(2026, 12, 8, 7, 10)), turn: turn, now: Date(timeIntervalSince1970: clock.now),
                                              calendar: cal, clock: .twelve, seed: 0)
        // D-27851: her mind is asked (twice); neither line names their thing, so the fixed line of the same kind goes:
        // their sentence whole, the day word by the code
        #expect(w.hers && w.by == "fixed" && w.text == "You told me: \"I have a job interview on Tuesday.\" That's today. I'm thinking of you.", "\(w.dropped)")
        #expect(model.prompts.count == 2 && w.failed.count == 2)
        #expect(w.slot.thread == nil)                // a wish is not an ask
        #expect(w.pick?.relation == .onTheDay && w.pick?.source.eventOn == "2026-12-08")
        #expect(turn.session.history.isEmpty)
        // the evening of its day asks how it went (no time given: it has ended by the evening), once; asked, the
        // next morning does not ask again
        let e = await SpeaksFirstWriter.write(slot(.followUp, at(2026, 12, 8, 18, 10)), turn: turn,
                                              now: Date(timeIntervalSince1970: clock.now), calendar: cal, clock: .twelve, seed: 0)
        #expect(e.text == "You told me: \"I have a job interview on Tuesday.\" How did it go?" && e.slot.thread != nil)
        let next = await SpeaksFirstWriter.write(slot(.morning, at(2026, 12, 9, 7, 10)), turn: turn,
                                                 now: Date(timeIntervalSince1970: clock.now), calendar: cal, clock: .twelve,
                                                 asked: [e.slot.thread?.key ?? ""], seed: 0)
        #expect(next.text == nil && next.dropped == "no opener")
    }

    @Test func aToldOutcomeClosesTheMorningAskAndTheFollowUp() async throws {
        let clock = SpeaksFirstWriterTests.Clock()
        clock.now = at(2026, 12, 7, 20, 0).timeIntervalSince1970
        let model = SpeaksFirstWriterTests.SaysModel(#"[casual_smile]"Made-up words of hers.""#)
        let (turn, store) = try SpeaksFirstWriterTests().turn(model, clock: clock, opener: false)
        _ = try store.learnFrom("I have a job interview on Tuesday.", at: clock.now)
        // their telling on its day, with "it": memory's own rule leaves the thread open; speaks-first reads it as told
        let told = at(2026, 12, 8, 19, 0).timeIntervalSince1970
        try store.addTurn(turnId: "t2", userText: "It went great, I got it!", replyText: "", replyRaw: "", kind: "talk", at: told)
        _ = try store.learnFrom("It went great, I got it!", at: told)
        #expect(try store.threads().first?.state == "open")
        let m = await SpeaksFirstWriter.write(slot(.morning, at(2026, 12, 9, 7, 10)), turn: turn, now: Date(timeIntervalSince1970: told),
                                              calendar: cal, clock: .twelve)
        #expect(m.text == nil && m.dropped == "no opener")
        let e = await SpeaksFirstWriter.write(slot(.followUp, at(2026, 12, 9, 18, 10)), turn: turn, now: Date(timeIntervalSince1970: told),
                                              calendar: cal, clock: .twelve)
        #expect(e.text == nil && e.dropped == "no thread")
    }

    @Test func aHeldFactOfSpaceWritesNothing() async throws {
        let clock = SpeaksFirstWriterTests.Clock()
        clock.now = at(2026, 12, 7, 20, 0).timeIntervalSince1970
        let model = SpeaksFirstWriterTests.SaysModel(#"[casual_smile]"Made-up words of hers.""#)
        let (turn, store) = try SpeaksFirstWriterTests().turn(model, clock: clock)
        _ = try store.learn(key: "said:space", kind: "said", text: "He'd rather not be checked on", at: clock.now)
        let w = await SpeaksFirstWriter.write(slot(.morning, at(2026, 12, 8, 7, 10)), turn: turn, now: Date(timeIntervalSince1970: clock.now),
                                              calendar: cal, clock: .twelve)
        #expect(w.text == nil && w.dropped == "asked for space")
    }
}
