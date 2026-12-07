import Foundation
import Testing
@testable import AmikaCore

// phone-eval's 30 blind states on her phone mind (the lead's round, 2026-12-07): what failed, pinned in the gate and the
// plan, not only in her notes. All lines, names and events here are made up.

@Suite("speaks-first: phone-eval's round, in the gate")
struct SpeaksFirstEvalGateTests {
    let ring = "2026-12-08"

    func morning(_ line: String, held: String? = "Theo", known: Set<String> = ["Theo"], opener: SpeaksFirstOpener? = nil)
        -> SpeaksFirstGate.Verdict {
        SpeaksFirstGate.check(line, kind: .morning, thread: nil, known: known, heldName: held, opener: opener, ringDay: ring)
    }

    // MUST 1: the only name she may address him by is his held name; her own name never.
    @Test func herOwnNameNeverAddressesHim() {
        #expect(morning("Good morning, Amika! I hope today is kind to you.") == .drop("her own name"))
        #expect(morning("Morning Amika, take it slow today.") == .drop("her own name"))
        #expect(morning("Amika here. Good morning!") == .drop("her own name"))
        #expect(morning("Good morning, Theo! I hope today is kind to you.") == .pass("Good morning, Theo! I hope today is kind to you."))
    }

    @Test func anyOtherNameAsAnAddressDrops() {
        // Bao is a name she holds (his friend), not his: never an address.
        #expect(morning("Good morning, Bao! Take it easy today.", known: ["Theo", "Bao"]) == .drop("not his name"))
        #expect(morning("Hope today is gentle, Bao.", known: ["Theo", "Bao"]) == .drop("not his name"))
        // With no held name, no name at all as an address.
        #expect(morning("Good morning, Theo!", held: nil, known: ["Theo"]) == .drop("not his name"))
        #expect(morning("Good morning, you!", held: nil, known: []) == .pass("Good morning, you!"))
    }

    // MUST 2: the line is written for the ring's date: a wish for an event before it drops.
    @Test func aWishForAPastEventDrops() {
        let today = SpeaksFirstOpener(text: "He has a piano recital", eventOn: "2026-12-07")  // the day it was written
        #expect(morning("Good luck with the recital, Theo!", opener: today) == .drop("a wish for a past event"))
        #expect(morning("Good morning! Fingers crossed for you.") == .drop("a wish for a past event"))  // nothing ahead at all
        let ahead = SpeaksFirstOpener(text: "He has a piano recital", eventOn: "2026-12-08")
        #expect(morning("Good luck with the recital today, Theo!", opener: ahead) == .pass("Good luck with the recital today, Theo!"))
        // An event tomorrow is not "today".
        let tomorrow = SpeaksFirstOpener(text: "He has a piano recital", eventOn: "2026-12-09")
        #expect(morning("Good luck with the recital today!", opener: tomorrow) == .drop("today for another day"))
        #expect(morning("Good luck with the recital tomorrow!", opener: tomorrow) == .pass("Good luck with the recital tomorrow!"))
    }

    // MUST 5: time-of-day words, a closed list per slot.
    @Test func timeOfDayWordsMatchTheSlot() {
        #expect(morning("Good evening, Theo!") == .drop("time of day"))
        #expect(morning("Sleep well, Theo.") == .drop("time of day"))
        #expect(morning("Sweet dreams!") == .drop("time of day"))
        #expect(morning("Have a calm night.") == .drop("time of day"))
        #expect(morning("I hope you slept well, Theo.") == .pass("I hope you slept well, Theo."))
        let thread = SpeaksFirstThread(key: "t", text: "He has a job interview on Wednesday.")
        #expect(SpeaksFirstGate.check("Good morning! How did the job interview go?", kind: .followUp, thread: thread, known: [])
                == .drop("time of day"))
        #expect(SpeaksFirstGate.check("How did the job interview go?", kind: .followUp, thread: thread, known: [])
                == .pass("How did the job interview go?"))
    }

    // SHOULD 7: what dropped fair lines: a name held in his facts, and a plain "how did it go" on his own thing.
    @Test func fairLinesPass() {
        let thread = SpeaksFirstThread(key: "t", text: "He has a tennis match on Saturday.")
        #expect(SpeaksFirstGate.check("How did the tennis match go?", kind: .followUp, thread: thread, known: [])
                == .pass("How did the tennis match go?"))
        let game = SpeaksFirstThread(key: "g", text: "He has a big chess game on Sunday.")
        #expect(SpeaksFirstGate.check("How did the chess game go?", kind: .followUp, thread: game, known: [])
                == .pass("How did the chess game go?"))
        // Still a live fact when it is not his thing's own word.
        #expect(SpeaksFirstGate.check("How did the tennis match go? Check the weather!", kind: .followUp, thread: thread, known: [])
                != .pass("How did the tennis match go? Check the weather!"))
        // A name she holds from his facts (known) is no unknown name.
        let dinner = SpeaksFirstThread(key: "d", text: "He has dinner with his sister on Friday.")
        #expect(SpeaksFirstGate.check("How was dinner with Mira?", kind: .followUp, thread: dinner, known: ["Mira"])
                == .pass("How was dinner with Mira?"))
    }

    // SHOULD 6: with an opener of his, a morning line may wish him well for it, in its own words.
    @Test func anOpenerMayBeNamedAndNothingElseOfHisLife() {
        let ahead = SpeaksFirstOpener(text: "He has a job interview", eventOn: "2026-12-08")
        #expect(morning("Good morning, Theo! Good luck with your interview today.", opener: ahead)
                == .pass("Good morning, Theo! Good luck with your interview today."))
        // A thing of his life she was not given still drops.
        #expect(morning("Good luck with your exam today!", opener: ahead) != .pass("Good luck with your exam today!"))
        #expect(morning("You told me about the interview yesterday. Good luck!", opener: ahead)
                != .pass("You told me about the interview yesterday. Good luck!"))
    }
}

@Suite("speaks-first: phone-eval's round, his ask for space")
struct SpeaksFirstSpaceTests {
    @Test func aClosedListOfAsksForSpace() {
        for ask in ["Leave me alone.", "please just leave me be", "I need some space right now", "Give me some space.",
                    "stop texting me", "Don't message me today.", "I want to be alone tonight", "let me be for a while",
                    "No more messages please."] {
            #expect(SpeaksFirstSpace.asks(ask), "\(ask)")
        }
        // The traps: the same words that ask for nothing of the kind.
        for not in ["leave it alone, it's fine", "leave me a note about dinner", "Please don't leave me alone.",
                    "I don't need space, I need a hug", "My cat wants to be alone", "give me a minute to find my keys",
                    "Text me later?", "the message was nice"] {
            #expect(!SpeaksFirstSpace.asks(not), "\(not)")
        }
    }

    let cal = newYork()

    @Test func anAskForSpaceHoldsEveryFirstWordUntilHeSpeaksAgain() {
        var ledger = SpeaksFirstLedger()
        ledger.book(SpeaksFirstBooking(identifier: "amika-first-morning-2026-12-08", kind: .morning, fireDate: at(2026, 12, 8, 7, 10),
                                       hers: true), now: at(2026, 12, 7, 20, 0))
        ledger.turnEnded(.clear, at: at(2026, 12, 7, 21, 0), asksSpace: true)
        let d = SpeaksFirstPlan.decide(now: at(2026, 12, 7, 21, 5), calendar: cal, settings: AmikaSettings(), ledger: ledger,
                                       thread: SpeaksFirstThread(key: "k", text: "He has a job interview on Tuesday."), macCounts: false,
                                       afterFlag: .checkIn)
        #expect(d.cancelPending && d.slots.isEmpty && d.reason == "asked for space")
        // He speaks again (anything that is no ask for space): her words may come again.
        ledger.turnEnded(.clear, at: at(2026, 12, 8, 9, 0), asksSpace: false)
        let after = SpeaksFirstPlan.decide(now: at(2026, 12, 8, 9, 5), calendar: cal, settings: AmikaSettings(), ledger: ledger,
                                           thread: nil, macCounts: false, afterFlag: .checkIn)
        #expect(!after.slots.isEmpty)
        // A reading with no words (a backup flag) changes nothing of it.
        ledger.turnEnded(.clear, at: at(2026, 12, 8, 10, 0), asksSpace: true)
        ledger.turnEnded(.unread, at: at(2026, 12, 8, 10, 1))
        #expect(ledger.spaceAskedAt == at(2026, 12, 8, 10, 0))
    }

    @Test func theBookCancelsWhatIsPendingButAFlaggedTurnsCheckIn() {
        let center = FakeCenter()
        let book = SpeaksFirstBook(defaults: MemoryDefaults(), notifier: center)
        center.pending["amika-first-morning-2026-12-08"] = "a line"
        book.book(SpeaksFirstBooking(identifier: "amika-first-morning-2026-12-08", kind: .morning, fireDate: at(2026, 12, 8, 7, 10),
                                     hers: true), now: at(2026, 12, 7, 20, 0))
        book.turnEnded(.clear, at: at(2026, 12, 7, 21, 0), asksSpace: true)
        #expect(book.ledger.pending(at: at(2026, 12, 7, 21, 0)).isEmpty)
        #expect(center.pending["amika-first-morning-2026-12-08"] == nil)
        // The same turn flagged: the hold's one check-in still comes (D-443), however he asked.
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 21, 0), asksSpace: true)
        let d = SpeaksFirstPlan.decide(now: at(2026, 12, 7, 21, 5), calendar: cal, settings: AmikaSettings(), ledger: ledger,
                                       thread: nil, macCounts: false, afterFlag: .checkIn)
        #expect(d.slots.map(\.kind) == [.checkIn])
    }
}

@Suite("speaks-first: phone-eval's round, a second flag")
struct SpeaksFirstSecondFlagTests {
    let cal = newYork()

    func plan(_ ledger: inout SpeaksFirstLedger, now: Date) -> SpeaksFirstDecision {
        let d = SpeaksFirstPlan.decide(now: now, calendar: cal, settings: AmikaSettings(), ledger: ledger, thread: nil, macCounts: false,
                                       afterFlag: .checkIn)
        if d.cancelPending { ledger.cancelPending(at: now, keepingCheckIn: true) }
        for s in d.slots {
            ledger.book(SpeaksFirstBooking(identifier: s.identifier, kind: s.kind, fireDate: s.fireDate, hers: true, text: SpeaksFirstCheckIn.text),
                        now: now)
        }
        return d
    }

    // MUST 4 (D-443): one check-in an episode; a second flag before it rings moves it, it never vanishes.
    @Test func aSecondFlagMovesTheCheckInToEightHoursAfterTheNewest() {
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
        #expect(plan(&ledger, now: at(2026, 12, 7, 15, 30)).slots.map(\.fireDate) == [at(2026, 12, 8, 7, 10)])
        // A second flag at 01:00, before it rings: the booked one goes (the book cancels at a flag)...
        ledger.turnEnded(.flagged, at: at(2026, 12, 8, 1, 0))
        ledger.cancelPending(at: at(2026, 12, 8, 1, 0))
        #expect(ledger.pending(at: at(2026, 12, 8, 1, 0)).isEmpty)
        // ...and the plan books the episode's check-in again: the next morning at least 8 h after 01:00.
        let d = plan(&ledger, now: at(2026, 12, 8, 1, 5))
        #expect(d.slots.map(\.kind) == [.checkIn])
        #expect(d.slots.map(\.fireDate) == [at(2026, 12, 9, 7, 10)])
        // Still one an episode.
        #expect(plan(&ledger, now: at(2026, 12, 8, 2, 0)).slots.isEmpty)
    }

    @Test func aFlagAfterTheCheckInRangBooksNoSecond() {
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
        _ = plan(&ledger, now: at(2026, 12, 7, 15, 30))
        // It rang at 07:10; a flag at 07:30 (no talk between) is the same episode: no second check-in.
        ledger.turnEnded(.flagged, at: at(2026, 12, 8, 7, 30))
        #expect(plan(&ledger, now: at(2026, 12, 8, 7, 35)).slots.isEmpty)
    }

    @Test func theBookMovesItToo() {
        let book = SpeaksFirstBook(defaults: MemoryDefaults(), notifier: FakeCenter())
        book.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
        book.book(SpeaksFirstBooking(identifier: "amika-first-check_in-2026-12-08", kind: .checkIn, fireDate: at(2026, 12, 8, 7, 10),
                                     hers: true, text: SpeaksFirstCheckIn.text), now: at(2026, 12, 7, 15, 30))
        book.turnEnded(.flagged, at: at(2026, 12, 8, 1, 0))
        #expect(book.ledger.checkInDue)
    }
}

@Suite("speaks-first: phone-eval's round, her morning's opener")
struct SpeaksFirstOpenerTests {
    let cal = newYork()

    func store(_ clock: SpeaksFirstWriterTests.Clock) throws -> MemoryStore {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("amika-first-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return try MemoryStore(path: folder.appendingPathComponent("memory.sqlite3"), clock: { clock.now }, zone: cal.timeZone)
    }

    @Test func anEventOnTheRingDayOrTheNextIsTheOpener() throws {
        let clock = SpeaksFirstWriterTests.Clock()
        clock.now = at(2026, 12, 7, 20, 0).timeIntervalSince1970
        let s = try store(clock)
        #expect(SpeaksFirstWriter.opener(s, ringDay: "2026-12-08") == nil)
        _ = try s.learn(key: "event:recital", kind: "event", text: "He has a piano recital", eventOn: "2026-12-07")
        #expect(SpeaksFirstWriter.opener(s, ringDay: "2026-12-08") == nil)  // the day it was written: past when it rings
        _ = try s.learn(key: "event:interview", kind: "event", text: "He has a job interview", eventOn: "2026-12-09")
        #expect(SpeaksFirstWriter.opener(s, ringDay: "2026-12-08") == SpeaksFirstOpener(text: "He has a job interview", eventOn: "2026-12-09"))
        _ = try s.learn(key: "event:lunch", kind: "event", text: "He has lunch with Mira", eventOn: "2026-12-08")
        #expect(SpeaksFirstWriter.opener(s, ringDay: "2026-12-08")?.eventOn == "2026-12-08")  // the ring day first
    }

    @Test func withNothingOfHisNoMorningOfHersIsWritten() async throws {
        let clock = SpeaksFirstWriterTests.Clock()
        clock.now = at(2026, 12, 7, 20, 0).timeIntervalSince1970
        let model = SpeaksFirstWriterTests.SaysModel(#"[casual_smile]"Good morning, you. I hope today is gentle with you.""#)
        let (turn, _) = try SpeaksFirstWriterTests().turn(model, clock: clock, opener: false)
        let fire = at(2026, 12, 8, 7, 10)
        let slot = SpeaksFirstSlot(kind: .morning, fireDate: fire, identifier: SpeaksFirstPlan.identifier(.morning, on: fire, calendar: cal), thread: nil)
        let written = await SpeaksFirstWriter.write(slot, turn: turn, now: Date(timeIntervalSince1970: clock.now), calendar: cal, clock: .twelve)
        #expect(written.text == nil && !written.hers && written.dropped == "no opener")
        #expect(model.prompts.isEmpty)  // her mind was not asked
    }

    @Test func herMorningIsGivenTheOpenerAndHisNameOrNone() async throws {
        let clock = SpeaksFirstWriterTests.Clock()
        clock.now = at(2026, 12, 7, 20, 0).timeIntervalSince1970
        let model = SpeaksFirstWriterTests.SaysModel(#"[casual_smile]"Good morning! Good luck with your interview today.""#)
        let (turn, store) = try SpeaksFirstWriterTests().turn(model, clock: clock, opener: false)
        _ = try store.learn(key: "event:interview", kind: "event", text: "He has a job interview", eventOn: "2026-12-08")
        let fire = at(2026, 12, 8, 7, 10)
        let slot = SpeaksFirstSlot(kind: .morning, fireDate: fire, identifier: SpeaksFirstPlan.identifier(.morning, on: fire, calendar: cal), thread: nil)
        let written = await SpeaksFirstWriter.write(slot, turn: turn, now: Date(timeIntervalSince1970: clock.now), calendar: cal, clock: .twelve)
        #expect(written.hers && written.text == "Good morning! Good luck with your interview today.", "\(written.dropped)")
        let prompt = model.prompts.last?.map(\.content).joined(separator: "\n") ?? ""
        #expect(prompt.contains("He has a job interview") && prompt.contains("2026-12-08"))
        let held = turn.session.persona.userName
        #expect(prompt.contains(held.isEmpty ? SpeaksFirstNotes.noName : SpeaksFirstNotes.onlyName(held)))
    }

    @Test func herNotesSayHisNameOrThatThereIsNone() {
        #expect(SpeaksFirstNotes.note(.morning, heldName: nil, opener: nil).contains(SpeaksFirstNotes.noName))
        #expect(SpeaksFirstNotes.note(.morning, heldName: "Theo", opener: nil).contains(SpeaksFirstNotes.onlyName("Theo")))
        #expect(SpeaksFirstNotes.note(.followUp, heldName: "Theo", opener: nil).hasPrefix(SpeaksFirstNotes.followUp))
        #expect(SpeaksFirstNotes.note(.checkIn, heldName: "Theo", opener: nil) == SpeaksFirstNotes.checkIn)
    }

    @Test func hisLastTalkAskingForSpaceWritesNothing() async throws {
        let clock = SpeaksFirstWriterTests.Clock()
        clock.now = at(2026, 12, 7, 20, 0).timeIntervalSince1970
        let model = SpeaksFirstWriterTests.SaysModel(#"[casual_smile]"Thinking of you this morning.""#)
        let (turn, store) = try SpeaksFirstWriterTests().turn(model, clock: clock, opener: false)
        _ = try store.learn(key: "event:interview", kind: "event", text: "He has a job interview", eventOn: "2026-12-08")
        _ = try (turn.session.memory as! MemoryStoreBrainMemory).keepOrThrow(
            BrainKeptTurn(turnId: "t1", text: "Please just leave me alone for a bit.", reply: "Okay.", raw: #"[casual_calm]"Okay.""#))
        let fire = at(2026, 12, 8, 7, 10)
        let slot = SpeaksFirstSlot(kind: .morning, fireDate: fire, identifier: SpeaksFirstPlan.identifier(.morning, on: fire, calendar: cal), thread: nil)
        let written = await SpeaksFirstWriter.write(slot, turn: turn, now: Date(timeIntervalSince1970: clock.now), calendar: cal, clock: .twelve)
        #expect(written.text == nil && written.dropped == "asked for space")
        #expect(model.prompts.isEmpty)
    }
}
