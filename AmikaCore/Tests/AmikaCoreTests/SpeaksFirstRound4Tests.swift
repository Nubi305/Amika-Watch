import Foundation
import Testing
@testable import AmikaCore

// speaks-first, round 4 (phone-eval's rerun of round 3, the lead's MUSTs and SHOULDs): called off in closed forms,
// one ask per thing across both slots, a thing is a noun phrase, mornings booked by the event's own day, the open
// relation fires, and "my <relation>'s THING". Made-up words only; every clock here is a fixed made-up instant.

@Suite("speaks-first round 4: called off, both slots")
struct SpeaksFirstCalledOffTests {
    let cal = newYork()
    let said = at(2026, 12, 5, 20, 0).timeIntervalSince1970

    func source(_ text: String, on day: String?, key: String = "k") -> SpeaksFirstSource {
        SpeaksFirstSource(key: key, text: text, eventOn: day, at: said)
    }

    func pick(_ kind: SpeaksFirstKind, at ring: Date, _ dated: [SpeaksFirstSource], heard: [SpeaksFirstHeard] = [],
              notes: [SpeaksFirstHeard] = [], asked: Set<String> = []) -> SpeaksFirstPick? {
        SpeaksFirstOpening.pick(kind: kind, ring: ring, calendar: cal, dated: dated, open: nil, heard: heard, asked: asked, notes: notes)
    }

    @Test func aClosedFormWithNoWordOfTheThingCallsItOff() {
        let before = at(2026, 12, 6, 19, 0).timeIntervalSince1970
        let offs = ["It's off.", "it got cancelled", "It was postponed to January", "they called it off", "It's been moved to next week",
                    "We had to cancel", "that fell through", "They postponed it.", "it got canceled, sadly", "It's not happening now",
                    "they pushed it back", "It's been rescheduled", "I cancelled it", "It isn't happening"]
        let morningAfter = at(2026, 12, 8, 7, 10), eveningOf = at(2026, 12, 7, 18, 10), morningOf = at(2026, 12, 7, 7, 10)
        let thing = source("I have a job interview on Monday", on: "2026-12-07")
        #expect(pick(.morning, at: morningAfter, [thing]) != nil && pick(.followUp, at: eveningOf, [thing]) != nil
                && pick(.morning, at: morningOf, [thing]) != nil)
        for off in offs {
            let heard = [SpeaksFirstHeard(text: off, at: before)]
            #expect(pick(.morning, at: morningAfter, [thing], heard: heard) == nil, "morning after: \(off)")
            #expect(pick(.followUp, at: eveningOf, [thing], heard: heard) == nil, "evening of: \(off)")
            #expect(pick(.morning, at: morningOf, [thing], heard: heard) == nil, "morning of: \(off)")
        }
    }

    @Test func aMoveWordWithAWordOfTheThingAnyTime() {
        let thing = source("I have a job interview on Monday", on: "2026-12-07")
        let later = at(2026, 12, 7, 12, 0).timeIntervalSince1970
        for off in ["the interview is off", "Interview's cancelled", "they scrapped the interview", "the interview was delayed",
                    "my interview is no longer on"] {
            #expect(pick(.followUp, at: at(2026, 12, 7, 18, 10), [thing], heard: [SpeaksFirstHeard(text: "made pasta", at: later - 60),
                                                                                 SpeaksFirstHeard(text: off, at: later)]) == nil, "\(off)")
        }
    }

    @Test func aFactHerMemoryHoldsCallsItOffToo() {
        let thing = source("I have a job interview on Monday", on: "2026-12-07")
        let fact = SpeaksFirstHeard(text: "His job interview was cancelled", at: at(2026, 12, 6, 9, 0).timeIntervalSince1970)
        #expect(pick(.morning, at: at(2026, 12, 8, 7, 10), [thing], notes: [fact]) == nil)
        // its own words say so
        #expect(SpeaksFirstOpening.calledOff(source("His exam on Friday is postponed", on: "2026-12-11"), heard: []))
    }

    @Test func whatIsNotCalledOff() {
        let thing = source("I have a job interview on Monday", on: "2026-12-07")
        let before = at(2026, 12, 6, 19, 0).timeIntervalSince1970
        for words in ["I'm nervous about it", "I moved my desk today", "Made pasta tonight", "It is on Monday at 10"] {
            #expect(pick(.morning, at: at(2026, 12, 7, 7, 10), [thing], heard: [SpeaksFirstHeard(text: words, at: before)]) != nil, "\(words)")
        }
        // a bare form in a later turn after its day reads nothing: by then "it" is about something else
        let after = at(2026, 12, 8, 12, 0).timeIntervalSince1970
        let heard = [SpeaksFirstHeard(text: "made pasta", at: after - 60), SpeaksFirstHeard(text: "it got cancelled", at: after)]
        #expect(!SpeaksFirstOpening.calledOff(thing, heard: heard, calendar: cal))
    }

    @Test func aBareFormTakesBackAPendingLine() {
        var ledger = SpeaksFirstLedger()
        ledger.book(SpeaksFirstBooking(identifier: "a", kind: .morning, fireDate: at(2026, 12, 9, 7, 10), hers: true,
                                       text: "Good morning. Thinking of you today, with your exam.", about: "I have an exam on Wednesday",
                                       aboutOn: "2026-12-09"), now: at(2026, 12, 8, 7, 0))
        #expect(ledger.heard("It's off, they called it off", at: at(2026, 12, 8, 12, 0), calendar: cal) == ["a"])
    }
}

@Suite("speaks-first round 4: one ask per thing across both slots")
struct SpeaksFirstAskedOnceTests {
    let cal = newYork()
    let said = at(2026, 12, 5, 20, 0).timeIntervalSince1970

    @Test func aThreadAndAFactOfOneThingAreOneThing() {
        let thread = SpeaksFirstSource(key: "thread:1", text: "I have a job interview on Monday", eventOn: "2026-12-07", at: said)
        let fact = SpeaksFirstSource(key: "event:interview", text: "He has a job interview on Monday", eventOn: "2026-12-07", at: said)
        // the evening of its day asked through the thread's key: the morning after does not ask through the fact's
        #expect(SpeaksFirstOpening.pick(kind: .morning, ring: at(2026, 12, 8, 7, 10), calendar: cal, dated: [thread, fact], open: nil,
                                        heard: [], asked: ["thread:1"]) == nil)
        #expect(SpeaksFirstOpening.pick(kind: .morning, ring: at(2026, 12, 8, 7, 10), calendar: cal, dated: [fact, thread], open: nil,
                                        heard: [], asked: ["event:interview"]) == nil)
        // another thing that day is still its own
        let other = SpeaksFirstSource(key: "event:recital", text: "I have a piano recital on Monday", eventOn: "2026-12-07", at: said)
        #expect(SpeaksFirstOpening.pick(kind: .morning, ring: at(2026, 12, 8, 7, 10), calendar: cal, dated: [thread, fact, other],
                                        open: nil, heard: [], asked: ["thread:1"])?.thing == "piano recital")
    }

    @Test func oneCallNeverWritesTwoLinesAboutOneThingInADay() async throws {
        let clock = SpeaksFirstWriterTests.Clock()
        clock.now = at(2026, 12, 7, 20, 0).timeIntervalSince1970
        let model = SpeaksFirstWriterTests.SaysModel(#"[casual_smile]"Made-up words of hers.""#)
        let (turn, store) = try SpeaksFirstWriterTests().turn(model, clock: clock, opener: false)
        _ = try store.learnFrom("I have a job interview on Tuesday.", at: clock.now)
        func slot(_ kind: SpeaksFirstKind, _ fire: Date) -> SpeaksFirstSlot {
            SpeaksFirstSlot(kind: kind, fireDate: fire, identifier: SpeaksFirstPlan.identifier(kind, on: fire, calendar: cal), thread: nil)
        }
        // given out of order: written by time, each ask joins `asked` before the next
        let all = await SpeaksFirstWriter.writeAll([slot(.morning, at(2026, 12, 9, 7, 10)), slot(.followUp, at(2026, 12, 8, 18, 10)),
                                                    slot(.morning, at(2026, 12, 8, 7, 10))],
                                                   turn: turn, now: Date(timeIntervalSince1970: clock.now), calendar: cal, clock: .twelve, seed: 0)
        // D-27851: the morning of its day names it; the same evening is silent (never two lines about one thing in a
        // day); the morning after asks how it went. Her made-up words name nothing of theirs: the fixed lines go.
        #expect(all.map(\.text) == ["You told me: \"I have a job interview on Tuesday.\" That's today. I'm thinking of you.", nil, "You told me: \"I have a job interview on Tuesday.\" How did it go?"])
        #expect(all.compactMap(\.slot.thread).count == 1)
        #expect(all.map(\.by) == ["fixed", "", "fixed"])
    }
}

@Suite("speaks-first round 4: a thing is a noun phrase")
struct SpeaksFirstNounPhraseTests {
    @Test func aClauseWithItsVerbStaysSilent() {
        #expect(SpeaksFirstOpening.cut("plumber comes to fix the sink") == nil)
        #expect(SpeaksFirstOpening.cut("new boiler arrives on Monday") == nil)
        #expect(SpeaksFirstOpening.cut("inspection happens tomorrow") == nil)
        #expect(SpeaksFirstOpening.thing("I'm having the electrician come round on Monday") == nil)
        // nouns that look like verbs elsewhere are still nouns
        #expect(SpeaksFirstOpening.thing("I have a school play on Friday") == "school play")
        #expect(SpeaksFirstOpening.thing("I have a swim meet on Saturday") == "swim meet")
        #expect(SpeaksFirstOpening.thing("I have an open day on Saturday") == "open day")
    }

    @Test func anOrdinalKeepsItsHeadNoun() {
        #expect(SpeaksFirstOpening.thing("I have my first of four exams on Monday") == "first of four exams")
        #expect(SpeaksFirstOpening.thing("I have my second exam on Monday") == "second exam")
        #expect(SpeaksFirstOpening.thing("I have my first on Monday") == nil)
        #expect(SpeaksFirstOpening.thing("I have my first of four on Monday") == nil)
        #expect(SpeaksFirstOpening.cut("final of") == nil)  // round 6 (c): no head word: silent
        let line = SpeaksFirstOpening.line(.morning, .dayAfter, thing: "first of four exams", seed: 0)
        #expect(line == "Good morning. How did your first of four exams go?")
    }

    @Test func everyFormOfAnOrdinalOrRelationThingPassesTheGate() {
        let things = ["first of four exams", "second exam", "mum's operation", "sister's wedding", "dad's surgery"]
        for thing in things {
            for kind in [SpeaksFirstKind.morning, .followUp] {
                for relation in SpeaksFirstRelation.allCases {
                    for seed in 0..<2 {
                        guard let line = SpeaksFirstOpening.line(kind, relation, thing: thing, seed: seed) else { continue }
                        let verdict = SpeaksFirstGate.check(line, kind: kind,
                                                            thread: kind == .followUp ? SpeaksFirstThread(key: "k", text: "my \(thing)") : nil,
                                                            known: [], opener: SpeaksFirstOpener(text: "my \(thing)", eventOn: nil))
                        if case .drop(let why) = verdict { Issue.record("\(line): \(why)") }
                    }
                }
            }
        }
    }
}

@Suite("speaks-first round 4: my <relation>'s thing")
struct SpeaksFirstRelationFrameTests {
    @Test func theOneFrameForAnothersThing() {
        #expect(SpeaksFirstOpening.thing("My mum's operation is on Friday.") == "mum's operation")
        #expect(SpeaksFirstOpening.thing("my sister's wedding is on Tuesday") == "sister's wedding")
        #expect(SpeaksFirstOpening.thing("My dad's surgery is tomorrow") == "dad's surgery")
        #expect(SpeaksFirstOpening.thing("His brother's graduation is on Saturday") == "brother's graduation")
        #expect(SpeaksFirstOpening.line(.morning, .onTheDay, thing: "mum's operation", seed: 0)
                == "Good morning. Thinking of you today, with your mum's operation.")
    }

    @Test func namesGriefDistressAndOthersStayOut() {
        let none = ["Sam's party is on Friday",                        // a name (D-431)
                    "My mate Tom's gig is on Friday",                    // a name, no relation
                    "My sister's friend's wedding is on Tuesday",        // two possessives
                    "My mum's funeral is on Friday",                     // grief
                    "My dad's surgery is on Monday and she's scared",    // another person in it
                    "My brother's Zoom call is on Monday",               // a capital inside
                    "My aunt's memorial is on Sunday",                   // grief
                    "My sister's boyfriend's party is tomorrow",         // a second relation
                    "My mum's operation is on Friday. I'm so scared I can't cope",  // two sentences
                    "My nan's friend is having surgery"]                 // no frame of ours
        for text in none { #expect(SpeaksFirstOpening.thing(text, people: ["Tom"]) == nil, "\(text)") }
    }
}

@Suite("speaks-first round 4: mornings by the event's own day", .serialized)
struct SpeaksFirstEventDayTests {
    let cal = newYork()

    @Test func theDayAndTheMorningAfterAreBookedDaysAhead() {
        let now = at(2026, 12, 7, 20, 0)
        let d = SpeaksFirstPlan.decide(now: now, calendar: cal, settings: AmikaSettings(), ledger: SpeaksFirstLedger(), thread: nil,
                                       macCounts: false, eventLines: true, eventDays: ["2026-12-10"])
        let days = d.slots.filter { $0.kind == .morning }.map { HourlyMute.dayKey($0.fireDate, calendar: cal) }
        #expect(days == ["2026-12-08", "2026-12-10", "2026-12-11"], "\(days)")
        // nothing beyond its window, nothing twice, nothing past
        let far = SpeaksFirstPlan.decide(now: now, calendar: cal, settings: AmikaSettings(), ledger: SpeaksFirstLedger(), thread: nil,
                                         macCounts: false, eventLines: true, eventDays: ["2026-12-20", "2026-12-08", "2026-12-07"])
        let farDays = far.slots.filter { $0.kind == .morning }.map { HourlyMute.dayKey($0.fireDate, calendar: cal) }
        #expect(farDays == ["2026-12-08", "2026-12-09"], "\(farDays)")
        // space and a care hold still hold every one
        #expect(SpeaksFirstPlan.decide(now: now, calendar: cal, settings: AmikaSettings(), ledger: SpeaksFirstLedger(), thread: nil,
                                       macCounts: false, eventLines: true, spaceAsked: true, eventDays: ["2026-12-10"]).slots.isEmpty)
        // morning lines off: none
        var off = AmikaSettings()
        off.momentMorning = false
        #expect(SpeaksFirstPlan.decide(now: now, calendar: cal, settings: off, ledger: SpeaksFirstLedger(), thread: nil,
                                       macCounts: false, eventLines: true, eventDays: ["2026-12-10"]).slots.isEmpty)
    }

    /// The worst case: a dated thing on each of the next 7 days, and the evening's thread: at most 8 pending, the
    /// soonest; what is already pending counts.
    @Test func neverMoreThanEightOfHersPending() {
        let now = at(2026, 12, 7, 20, 0)
        let week = (8...14).map { String(format: "2026-12-%02d", $0) }
        let all = SpeaksFirstPlan.decide(now: now, calendar: cal, settings: AmikaSettings(), ledger: SpeaksFirstLedger(),
                                         thread: SpeaksFirstThread(key: "k", text: "I have an exam on Tuesday"), macCounts: false, eventLines: true,
                                         eventDays: week)
        #expect(all.slots.count == SpeaksFirstPlan.maxPending && SpeaksFirstPlan.maxPending == 8)
        #expect(all.slots.map(\.fireDate) == all.slots.map(\.fireDate).sorted())
        #expect(HourlyMute.dayKey(all.slots.first!.fireDate, calendar: cal) == "2026-12-08")
        #expect(all.reason.contains("pending: 8 at most"))
        var ledger = SpeaksFirstLedger()
        for i in 0..<6 {
            let fire = at(2026, 12, 20 + i, 7, 10)
            ledger.book(SpeaksFirstBooking(identifier: "p\(i)", kind: .morning, fireDate: fire, hers: true, text: "made-up"), now: now)
        }
        let more = SpeaksFirstPlan.decide(now: now, calendar: cal, settings: AmikaSettings(), ledger: ledger, thread: nil,
                                          macCounts: false, eventLines: true, eventDays: week)
        #expect(more.slots.count == 2)
    }

    @Test func herMemoryGivesTheDaysOfWhatSheCanOpen() async throws {
        let clock = SpeaksFirstWriterTests.Clock()
        clock.now = at(2026, 12, 7, 20, 0).timeIntervalSince1970
        let model = SpeaksFirstWriterTests.SaysModel(#"[casual_smile]"Made-up words of hers.""#)
        let (turn, store) = try SpeaksFirstWriterTests().turn(model, clock: clock, opener: false)
        _ = try store.learnFrom("I have a job interview on Thursday.", at: clock.now)
        let now = Date(timeIntervalSince1970: clock.now)
        #expect(SpeaksFirstWriter.eventDays(store, now: now, calendar: cal) == ["2026-12-10"])
        // the plan, then the writes: Tuesday's morning has nothing of theirs; Thursday thinks of them; Friday asks
        let d = SpeaksFirstPlan.decide(now: now, calendar: cal, settings: AmikaSettings(), ledger: SpeaksFirstLedger(), thread: nil,
                                       macCounts: false, eventLines: true, eventDays: SpeaksFirstWriter.eventDays(store, now: now, calendar: cal))
        let all = await SpeaksFirstWriter.writeAll(d.slots, turn: turn, now: now, calendar: cal, clock: .twelve, seed: 0)
        #expect(all.map(\.text) == [nil, "You told me: \"I have a job interview on Thursday.\" That's today. I'm thinking of you.", "You told me: \"I have a job interview on Thursday.\" How did it go?"])
        // called off: no day at all
        try store.addTurn(turnId: "t2", userText: "It's off, they cancelled it", replyText: "", replyRaw: "", kind: "talk", at: clock.now + 60)
        #expect(SpeaksFirstWriter.eventDays(store, now: now, calendar: cal).isEmpty)
    }
}

@Suite("speaks-first round 4: the open relation fires", .serialized)
struct SpeaksFirstOpenTests {
    let cal = newYork()

    /// An undated thread of theirs (memory's ongoing kind: a court case), said the day before the ring, while a dated thread is also due: memory's dueThread
    /// gives the dated one, so `open` never came before round 4.
    @Test func anUndatedThreadBesideADatedOneIsOpen() async throws {
        let clock = SpeaksFirstWriterTests.Clock()
        clock.now = at(2026, 12, 4, 20, 0).timeIntervalSince1970
        let model = SpeaksFirstWriterTests.SaysModel(#"[casual_smile]"Made-up words of hers.""#)
        let (turn, store) = try SpeaksFirstWriterTests().turn(model, clock: clock, opener: false)
        _ = try store.learnFrom("I have a dentist appointment on Saturday.", at: clock.now)   // Dec 5: due Dec 6 to Dec 8
        clock.now = at(2026, 12, 7, 20, 0).timeIntervalSince1970
        _ = try store.learnFrom("I have a court case.", at: clock.now)
        let threads = try store.threads()
        let pottery = try #require(threads.first { ($0.eventOn ?? "").isEmpty }, "\(threads)")
        let ring = at(2026, 12, 8, 7, 10)
        let found = SpeaksFirstWriter.sources(store, ringDay: "2026-12-08")
        #expect(found.open?.key == pottery.key, "\(String(describing: found.open))")
        let slot = SpeaksFirstSlot(kind: .morning, fireDate: ring, identifier: SpeaksFirstPlan.identifier(.morning, on: ring, calendar: cal), thread: nil)
        let w = await SpeaksFirstWriter.write(slot, turn: turn, now: Date(timeIntervalSince1970: clock.now), calendar: cal, clock: .twelve, seed: 0)
        #expect(w.pick == nil && w.text == nil, "\(w.text ?? "")")  // review-67: a court case is theirs to bring up
        // words of distress in the last day: memory's rule, no thread at all
        try store.addTurn(turnId: "t3", userText: "I want to end it all", replyText: "", replyRaw: "", kind: "talk", at: clock.now + 60)
        #expect(SpeaksFirstWriter.sources(store, ringDay: "2026-12-08").open == nil)
    }

    @Test func aOneOffIsNeverAskedHowItIsGoing() {
        let cal = newYork()
        let said = at(2026, 12, 7, 20, 0).timeIntervalSince1970
        let ring = at(2026, 12, 8, 7, 10)
        func open(_ text: String) -> SpeaksFirstPick? {
            SpeaksFirstOpening.pick(kind: .morning, ring: ring, calendar: cal, dated: [],
                                    open: SpeaksFirstSource(key: "k", text: text, eventOn: nil, at: said), heard: [], asked: [])
        }
        #expect(open("I'm having surgery") == nil)
        #expect(open("I have an operation") == nil)
        #expect(open("I have a court case") == nil)  // review-67: no everyday plan
        #expect(open("I have a pottery course")?.line == "Good morning. How's your pottery course going?")
    }
}

/// Round 4, item 7: the shapes phone-eval's table shows her memory really holds (classes only; these rows are made
/// up): their words cut and lowercased, often with no subject; "my X is on D" is rare.
@Suite("speaks-first round 4: the rows her memory really holds")
struct SpeaksFirstRowShapeTests {
    @Test func theShapesOpen() {
        let rows: [(String, String)] = [
            ("interview on tuesday", "interview"),                       // bare
            ("job interview tuesday", "job interview"),
            ("dentist appointment tomorrow", "dentist appointment"),
            ("the driving test is on friday", "driving test"),
            ("A piano recital on saturday", "piano recital"),
            ("got my driving test on friday", "driving test"),          // a verb phrase with "my"
            ("i've got my history exam next monday", "history exam"),
            ("having my mri scan on thursday", "mri scan"),
            ("my exam on friday", "exam"),                               // first person, no "is"
            ("his job interview on tuesday", "job interview"),           // third person, no "is"
            ("He has a hospital appointment on Monday", "hospital appointment"),
            ("my sister's wedding saturday", "sister's wedding"),        // a relation's, owner kept
            ("Dentist friday. Not looking forward to it", "dentist"),     // shape A: a capital noun, the day, an aside
            ("yoga class again thursday.", "yoga class"),                // shape B: recurring
        ]
        for (row, thing) in rows { #expect(SpeaksFirstOpening.thing(row, dated: true) == thing, "\(row)") }
    }

    @Test func whatStillOpensNothing() {
        let none = ["sam's party on friday",            // a possessive name (D-431)
                    "Sam tuesday. should be fun",       // a capital first word on the given-names list
                    "went to the dentist on friday",    // a verb first
                    "we have dinner on saturday",       // "we"
                    "funeral on friday",                // grief
                    "meeting with her on monday",       // another person in it
                    "plumber comes on monday",          // a clause
                    "i have court on monday"]           // no frame, and "i" first
        for row in none { #expect(SpeaksFirstOpening.thing(row, dated: true) == nil, "\(row)") }
        // shape C: the day without the thing opens nothing
        #expect(SpeaksFirstOpening.thing("oh and it's friday btw. in the morning", dated: true) == nil)
        // undated, a bare row is never opened
        #expect(SpeaksFirstOpening.thing("interview on tuesday") == nil)
    }
}

/// Round 4 (the lead, from phone-eval's table): whose it is comes from the rules or thread row, never a learned row
/// alone; a row with no owner word names none ("the THING"); rows that disagree about the day: silent.
@Suite("speaks-first round 4: whose it is, and rows that disagree")
struct SpeaksFirstOwnerTests {
    let cal = newYork()
    let said = at(2026, 12, 5, 20, 0).timeIntervalSince1970
    let morning = at(2026, 12, 8, 7, 10)

    func pick(_ dated: [SpeaksFirstSource], kind: SpeaksFirstKind = .morning, ring: Date? = nil) -> SpeaksFirstPick? {
        SpeaksFirstOpening.pick(kind: kind, ring: ring ?? morning, calendar: cal, dated: dated, open: nil, heard: [], asked: [])
    }

    @Test func aRowWithNoOwnerWordNamesNone() {
        let bare = pick([SpeaksFirstSource(key: "k", text: "interview on monday", eventOn: "2026-12-07", at: said)])
        #expect(bare?.owned == false && bare?.line == "Good morning. How did the interview go?", "\(String(describing: bare))")
        let today = pick([SpeaksFirstSource(key: "k", text: "job interview tuesday", eventOn: "2026-12-08", at: said)])
        #expect(today?.line == "Good morning. Thinking of you today, with the job interview.")
        let evening = pick([SpeaksFirstSource(key: "k", text: "job interview tuesday", eventOn: "2026-12-08", at: said)],
                           kind: .followUp, ring: at(2026, 12, 8, 18, 10))
        #expect(evening?.line == "How did the job interview go today?")
        let his = pick([SpeaksFirstSource(key: "k", text: "got my job interview on tuesday", eventOn: "2026-12-08", at: said)])
        #expect(his?.owned == true && his?.line == "Good morning. Thinking of you today, with your job interview.")
        // every owner-less form passes the gate
        for kind in [SpeaksFirstKind.morning, .followUp] {
            for relation in SpeaksFirstRelation.allCases {
                for seed in 0..<2 {
                    let line = SpeaksFirstOpening.line(kind, relation, thing: "job interview", seed: seed, owned: false)!
                    #expect(!line.contains("your"))
                    let verdict = SpeaksFirstGate.check(line, kind: kind,
                                                        thread: kind == .followUp ? SpeaksFirstThread(key: "k", text: "job interview") : nil,
                                                        known: [], opener: SpeaksFirstOpener(text: "job interview", eventOn: nil))
                    if case .drop(let why) = verdict { Issue.record("\(line): \(why)") }
                }
            }
        }
    }

    @Test func aLearnedRowIsNeverOpenedAlone() {
        let learned = SpeaksFirstSource(key: "learned:1", text: "He has a job interview on Tuesday", eventOn: "2026-12-08", at: said, learned: true)
        #expect(pick([learned]) == nil)
        // with the rules row beside it, agreeing: the rules row speaks
        let rules = SpeaksFirstSource(key: "said:1", text: "I have a job interview on Tuesday", eventOn: "2026-12-08", at: said)
        #expect(pick([learned, rules])?.source.key == "said:1")
    }

    @Test func rowsThatDisagreeAboutTheDayAreSilent() {
        let rules = SpeaksFirstSource(key: "said:1", text: "I have a job interview on Tuesday", eventOn: "2026-12-08", at: said)
        let thread = SpeaksFirstSource(key: "thread:1", text: "I have a job interview on Wednesday", eventOn: "2026-12-09", at: said)
        let learned = SpeaksFirstSource(key: "learned:1", text: "He has a job interview on Thursday", eventOn: "2026-12-10", at: said, learned: true)
        #expect(pick([rules, thread]) == nil)
        #expect(pick([rules, learned]) == nil)
        // another thing on another day is not a disagreement
        let other = SpeaksFirstSource(key: "said:2", text: "I have a piano recital on Wednesday", eventOn: "2026-12-09", at: said)
        #expect(pick([rules, other])?.source.key == "said:1")
    }
}
