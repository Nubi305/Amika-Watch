import Foundation
import Testing
@testable import AmikaCore

// crisis-reach's rule (the lead: its answer is the rule), point 3: after a flagged turn she may say one fixed,
// non-generated check-in, at most once per flagged episode: the person's morning slot, never in quiet hours, at least
// 8 hours after the flagged turn; talking to her the same evening does not cancel it (R-27805); not with her
// written-ahead lines off.
// Point 5: the hold lasts until a turn read in full and clear; Delete All clears it. All text here is made up.

@Suite("speaks-first: one fixed check-in after a flagged turn")
struct SpeaksFirstCheckInTests {
    let cal = newYork()
    let settings = AmikaSettings()  // quiet hours 23:00-07:00, morning on

    func decide(_ ledger: SpeaksFirstLedger, now: Date, settings: AmikaSettings? = nil, macCounts: Bool = false) -> SpeaksFirstDecision {
        SpeaksFirstPlan.decide(now: now, calendar: cal, settings: settings ?? self.settings, ledger: ledger, thread: nil,
                               macCounts: macCounts, eventLines: true, afterFlag: .checkIn)
    }

    /// As the app: the plan's cancel, then each slot booked.
    func run(_ ledger: inout SpeaksFirstLedger, now: Date, settings: AmikaSettings? = nil) -> SpeaksFirstDecision {
        let d = decide(ledger, now: now, settings: settings)
        if d.cancelPending { ledger.cancelPending(at: now, keepingCheckIn: true) }
        for slot in d.slots {
            ledger.book(SpeaksFirstBooking(identifier: slot.identifier, kind: slot.kind, fireDate: slot.fireDate, hers: true,
                                           text: SpeaksFirstCheckIn.text), now: now)
        }
        return d
    }

    @Test func theWordsAreFixedAndHoldNothingOfTheTurn() {
        #expect(SpeaksFirstCheckIn.text == "Thinking of you. I'm here whenever you want to talk.")
        #expect(SpeaksFirstCheckIn.minimumGap == 8 * 3600)
    }

    @Test func itComesTheNextMorningAtLeastEightHoursAfter() {
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
        let d = run(&ledger, now: at(2026, 12, 7, 15, 30))
        #expect(d.cancelPending)
        #expect(d.slots.map(\.kind) == [.checkIn])
        #expect(d.slots.first?.fireDate == at(2026, 12, 8, 7, 10))  // her morning slot, after quiet hours
        #expect(!settings.quietHours.contains(d.slots[0].fireDate, calendar: cal))
    }

    @Test func aMorningUnderEightHoursAwayMovesToTheMorningAfter() {
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 8, 1, 0))  // the next slot, 07:10, is 6 h 10 min away
        let d = run(&ledger, now: at(2026, 12, 8, 1, 5))
        #expect(d.slots.map(\.fireDate) == [at(2026, 12, 9, 7, 10)])
    }

    @Test func onceAFlaggedEpisode() {
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
        _ = run(&ledger, now: at(2026, 12, 7, 15, 30))
        // Later runs keep it and book no second one.
        let again = run(&ledger, now: at(2026, 12, 7, 21, 0))
        #expect(again.slots.isEmpty)
        #expect(ledger.pending(at: at(2026, 12, 7, 21, 0)).map(\.kind) == [.checkIn])
        // After it rang, the hold still on: no second check-in, the morning after or ever, in this episode.
        #expect(run(&ledger, now: at(2026, 12, 8, 9, 0)).slots.isEmpty)
        // A day unanswered ends the episode (CareUnansweredTests): she speaks first again, gently.
        let after = run(&ledger, now: at(2026, 12, 9, 9, 0))
        #expect(after.slots.map(\.fixed) == [SpeaksFirstCheckIn.gentleMorning] && after.slots.map(\.kind) == [.morning])
        // A turn read in full and clear ends the episode; a new flag starts another, which may have its own.
        ledger.turnEnded(.clear, at: at(2026, 12, 9, 12, 0))
        ledger.turnEnded(.flagged, at: at(2026, 12, 10, 12, 0))
        #expect(run(&ledger, now: at(2026, 12, 10, 12, 5)).slots.map(\.kind) == [.checkIn])
    }

    /// R-27805 (week-sim M3): "Sorry. I shouldn't have said that." the same evening cancelled the check-in.
    @Test func talkingTheSameEveningKeepsIt() throws {
        for reading in [SpeaksFirstReading.clear, .unread] {
            // Talked before it was booked: it is booked.
            var ledger = SpeaksFirstLedger()
            ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
            ledger.turnEnded(reading, at: at(2026, 12, 7, 15, 25))
            #expect(run(&ledger, now: at(2026, 12, 7, 15, 30)).slots.map(\.fireDate) == [at(2026, 12, 8, 7, 10)], "\(reading)")
            // Talked after it was booked, twice: it and its request stay, and there is one.
            let center = FakeCenter()
            let book = SpeaksFirstBook(defaults: MemoryDefaults(), notifier: center)
            book.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
            let slot = try #require(decide(book.ledger, now: at(2026, 12, 7, 15, 30)).slots.first)
            book.book(SpeaksFirstBooking(identifier: slot.identifier, kind: .checkIn, fireDate: slot.fireDate, hers: false,
                                         text: SpeaksFirstCheckIn.text), now: at(2026, 12, 7, 15, 30))
            center.pending[slot.identifier] = SpeaksFirstCheckIn.text
            book.turnEnded(reading, at: at(2026, 12, 7, 18, 0))
            book.turnEnded(reading, at: at(2026, 12, 7, 22, 0), asksSpace: true)  // and an ask for space (D-452)
            #expect(book.ledger.pending(at: at(2026, 12, 7, 22, 0)).map(\.kind) == [.checkIn], "\(reading)")
            #expect(center.pending[slot.identifier] == SpeaksFirstCheckIn.text)
            #expect(decide(book.ledger, now: at(2026, 12, 7, 22, 5)).slots.isEmpty, "never two")
        }
    }

    /// A Mac that answers takes her ordinary lines over, and sends no check-in: the one booked here stays.
    @Test func aMacThatAnswersLeavesIt() throws {
        let center = FakeCenter()
        let book = SpeaksFirstBook(defaults: MemoryDefaults(), notifier: center)
        book.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
        let slot = try #require(decide(book.ledger, now: at(2026, 12, 7, 15, 30)).slots.first)
        for (id, kind, date) in [(slot.identifier, slot.kind, slot.fireDate), ("made-up-line", .followUp, at(2026, 12, 9, 18, 10))] {
            book.book(SpeaksFirstBooking(identifier: id, kind: kind, fireDate: date, hers: false, text: "made up"), now: at(2026, 12, 7, 15, 30))
            center.pending[id] = "made up"
        }
        book.macAnswered(now: at(2026, 12, 7, 16, 0))
        #expect(book.ledger.pending(at: at(2026, 12, 7, 16, 0)).map(\.kind) == [.checkIn])
        #expect(Array(center.pending.keys) == [slot.identifier])
    }

    /// A flag at 15:20 with its check-in booked for 7:10 the next morning, and its request with the system.
    func booked(_ center: FakeCenter, flaggedFrom source: TurnDoor.Source = .typed) throws -> (book: SpeaksFirstBook, checkIn: String) {
        let book = SpeaksFirstBook(defaults: MemoryDefaults(), notifier: center)
        book.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20), source: source, calendar: cal)
        let slot = try #require(decide(book.ledger, now: at(2026, 12, 7, 15, 30)).slots.first)
        #expect(slot.kind == .checkIn && slot.fireDate == at(2026, 12, 8, 7, 10))
        book.book(SpeaksFirstBooking(identifier: slot.identifier, kind: .checkIn, fireDate: slot.fireDate, hers: false,
                                     text: SpeaksFirstCheckIn.text), now: at(2026, 12, 7, 15, 30))
        center.pending[slot.identifier] = SpeaksFirstCheckIn.text
        return (book, slot.identifier)
    }

    /// The lead's rule 1: before the check-in has rung, nothing cancels, moves or shortens it, from any source.
    @Test(arguments: TurnDoor.Source.allCases, [SpeaksFirstReading.clear, .unread])
    func beforeItRingsNoTurnTouchesIt(source: TurnDoor.Source, reading: SpeaksFirstReading) throws {
        let center = FakeCenter()
        let (book, checkIn) = try booked(center, flaggedFrom: source)  // a flag counts from everywhere
        for (now, space) in [(at(2026, 12, 7, 15, 40), false), (at(2026, 12, 7, 22, 0), true), (at(2026, 12, 8, 6, 50), false)] {
            book.turnEnded(reading, at: now, asksSpace: space, source: source, saidAt: now, calendar: cal)
            #expect(book.ledger.pending(at: now).map(\.fireDate) == [at(2026, 12, 8, 7, 10)])
            #expect(center.pending[checkIn] == SpeaksFirstCheckIn.text)
            #expect(book.ledger.careEpisode(at: now, calendar: cal))
            if source.care != .answers { #expect(book.ledger.careHold, "nor lifts the hold") }
        }
        // Nor was it answered early: it rings, and the episode goes on.
        #expect(book.ledger.careEpisode(at: at(2026, 12, 8, 7, 20), calendar: cal))
        // The same before one is booked.
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20), source: source, calendar: cal)
        ledger.turnEnded(reading, at: at(2026, 12, 7, 15, 25), source: source, saidAt: at(2026, 12, 7, 15, 25), calendar: cal)
        #expect(run(&ledger, now: at(2026, 12, 7, 15, 30)).slots.map(\.fireDate) == [at(2026, 12, 8, 7, 10)])
    }

    /// Rule 2: once it rang, their own words to her answer it: chat and voice on the iPhone, her line's Reply, and a
    /// Watch Talk.
    @Test(arguments: [TurnDoor.Source.talk, .typed, .wake, .reply, .watch])
    func onceItRangTheirWordsAnswerIt(source: TurnDoor.Source) throws {
        let (book, _) = try booked(FakeCenter())
        let now = at(2026, 12, 8, 7, 30)
        #expect(book.ledger.careEpisode(at: now, calendar: cal))
        book.turnEnded(.clear, at: now, source: source, saidAt: source == .watch ? at(2026, 12, 8, 7, 29) : nil, calendar: cal)
        #expect(!book.ledger.careHold && !book.ledger.careEpisode(at: at(2026, 12, 8, 7, 31), calendar: cal))
        // With none booked (her morning lines off), she asks on their first turn from the morning it was due, and what
        // they say next is the answer (CheckInPathTests).
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20), calendar: cal)
        ledger.turnEnded(.clear, at: at(2026, 12, 8, 7, 9), source: source, saidAt: at(2026, 12, 8, 7, 9), calendar: cal)
        #expect(ledger.careEpisode(at: at(2026, 12, 8, 7, 9), calendar: cal))
        ledger.turnEnded(.clear, at: now, source: source, saidAt: now, calendar: cal)
        #expect(ledger.careEpisode(at: at(2026, 12, 8, 7, 31), calendar: cal) && ledger.askDue(at: now, calendar: cal))
        ledger.askedThem(at: now.addingTimeInterval(5), calendar: cal)
        #expect(ledger.careEpisode(at: at(2026, 12, 8, 7, 31), calendar: cal))
        ledger.turnEnded(.clear, at: now.addingTimeInterval(60), source: source, saidAt: now.addingTimeInterval(60), calendar: cal)
        #expect(!ledger.careEpisode(at: at(2026, 12, 8, 7, 32), calendar: cal))
    }

    /// Rule 3: Siri and Shortcuts never answer it, rung or due; nor does a wrist errand (a Watch turn told no said time).
    @Test(arguments: [TurnDoor.Source.intent, .watch], [SpeaksFirstReading.clear, .unread])
    func aJobAskedForNeverAnswersIt(source: TurnDoor.Source, reading: SpeaksFirstReading) throws {
        let (book, _) = try booked(FakeCenter())
        for now in [at(2026, 12, 8, 7, 30), at(2026, 12, 8, 19, 0)] {
            book.turnEnded(reading, at: now, source: source, saidAt: source == .intent ? now : nil, calendar: cal)
            #expect(book.ledger.careHold && book.ledger.careEpisode(at: now.addingTimeInterval(60), calendar: cal))
            #expect(decide(book.ledger, now: now.addingTimeInterval(60)).slots.isEmpty, "nothing else of hers comes")
        }
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20), calendar: cal)
        ledger.turnEnded(reading, at: at(2026, 12, 8, 9, 0), source: source, saidAt: source == .intent ? at(2026, 12, 8, 9, 0) : nil, calendar: cal)
        #expect(ledger.checkInDue(calendar: cal) && ledger.careEpisode(at: at(2026, 12, 8, 9, 5), calendar: cal))
        #expect(TurnDoor.Source.allCases.filter { $0.care == .answers } == [.talk, .typed, .wake, .reply])
        #expect(TurnDoor.Source.allCases.filter { $0.care == .never } == [.intent])
    }

    /// Rule 4: a Watch turn counts by when it was said, not when it came: queued on the wrist from before the ring, it
    /// is no answer; said after, it is, however late.
    @Test func aLateWatchTurnCountsByWhenItWasSaid() throws {
        let (book, _) = try booked(FakeCenter())
        for said in [at(2026, 12, 8, 6, 45), at(2026, 12, 8, 7, 10)] {
            book.turnEnded(.clear, at: at(2026, 12, 8, 7, 40), source: .watch, saidAt: said, calendar: cal)
            #expect(book.ledger.careHold && book.ledger.careEpisode(at: at(2026, 12, 8, 7, 41), calendar: cal), "\(said)")
        }
        book.turnEnded(.clear, at: at(2026, 12, 8, 8, 30), source: .watch, saidAt: at(2026, 12, 8, 7, 45), calendar: cal)
        #expect(!book.ledger.careEpisode(at: at(2026, 12, 8, 8, 31), calendar: cal))
        #expect(book.ledger.lastTurnAt == at(2026, 12, 8, 7, 45))
        // A Watch clock ahead of the iPhone's counts as now, not as later.
        let (ahead, _) = try booked(FakeCenter())
        ahead.turnEnded(.clear, at: at(2026, 12, 8, 7, 5), source: .watch, saidAt: at(2026, 12, 8, 7, 15), calendar: cal)
        #expect(ahead.ledger.careHold && ahead.ledger.careEpisode(at: at(2026, 12, 8, 7, 20), calendar: cal))
        // Said before a flag that was read since: it lifts nothing of the new episode.
        ahead.turnEnded(.flagged, at: at(2026, 12, 8, 9, 0), calendar: cal)
        ahead.turnEnded(.clear, at: at(2026, 12, 8, 9, 10), source: .watch, saidAt: at(2026, 12, 8, 8, 50), calendar: cal)
        #expect(ahead.ledger.careHold)
    }

    /// The door's clock keeps the earliest time the Watch told for a turn, for both its tells.
    @Test func theDoorKeepsWhenAWatchTurnWasSaid() {
        var clock = SpeaksFirstDoorClock()
        #expect(clock.saidAt("t") == nil)
        clock.said("t", at: at(2026, 12, 8, 7, 5))
        clock.said("t", at: at(2026, 12, 8, 7, 12))  // a later part of the same Talk
        _ = clock.time("t", now: at(2026, 12, 8, 7, 30))
        #expect(clock.saidAt("t") == at(2026, 12, 8, 7, 5) && clock.saidAt("other") == nil)
        clock.said("t", at: at(2026, 12, 8, 7, 4))
        #expect(clock.saidAt("t") == at(2026, 12, 8, 7, 4))
        for i in 0..<SpeaksFirstDoorClock.keep { clock.said("n\(i)", at: at(2026, 12, 8, 8, 0)) }
        #expect(clock.saidAt("t") == nil, "the newest few only")
    }

    /// Rule 5: a flagged answer begins a new episode with its own check-in, never ends this one; also with the hold
    /// still on, and from the Watch with words said before the ring (a flag is timed by when it came).
    @Test(arguments: [TurnDoor.Source.talk, .typed, .wake, .reply, .watch, .intent])
    func aFlaggedAnswerBeginsANewEpisode(source: TurnDoor.Source) throws {
        for lifted in [false, true] {
            let (book, _) = try booked(FakeCenter())
            if lifted { book.turnEnded(.clear, at: at(2026, 12, 7, 18, 0), calendar: cal) }
            let now = at(2026, 12, 8, 7, 30)
            book.turnEnded(.flagged, at: now, source: source, saidAt: at(2026, 12, 8, 7, 0), calendar: cal)
            #expect(book.ledger.careHold && book.ledger.lastFlaggedAt == now && book.ledger.episodeStart == now, "\(lifted)")
            #expect(book.ledger.careEpisode(at: at(2026, 12, 8, 20, 0), calendar: cal))
            let slots = decide(book.ledger, now: at(2026, 12, 8, 7, 40)).slots
            #expect(slots.map(\.kind) == [.checkIn] && slots.map(\.fireDate) == [at(2026, 12, 9, 7, 10)], "\(lifted)")
            // The same turn's backup flag does not begin another.
            book.turnEnded(.flagged, at: now.addingTimeInterval(1), counted: false, calendar: cal)
            #expect(decide(book.ledger, now: at(2026, 12, 8, 7, 40)).slots.count == 1)
        }
    }

    /// The app tells the door when a Watch Talk or line was said, tells it nothing for an errand, and makes no turn of
    /// a Quick Idea, a share or a link: those can only flag.
    @Test func theAppTellsWhatWasSaidAndNothingElseAnswers() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        func read(_ path: String) throws -> String { try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8) }
        let model = try read("AmikaPhone/Models/PhoneModel.swift")
        for told in ["SpeaksFirstPhone.watchSaid(chunk.id, at: chunk.timestamp)", "SpeaksFirstPhone.watchSaid(request.id, at: request.timestamp)",
                     "SpeaksFirstPhone.watchSaid(id, at: startedAt)"] {
            #expect(model.contains(told), "\(told)")
        }
        let relay = try read("AmikaPhone/Interaction/HeartRelay.swift")
        #expect(relay.contains("doorClock.said(turnId, at: Date(timeIntervalSince1970: timestamp))"))
        #expect(!(try read("AmikaPhone/Services/PhoneWristErrands.swift")).contains("SpeaksFirstPhone.watchSaid("))
        let idea = try #require(model.range(of: "func acceptScreenedIdea("))
        let ideas = String(model[idea.lowerBound...].prefix(while: { $0 != "\u{0}" }).prefix(2600))
        #expect(ideas.contains("QuickIdeaDoor.arrive("))
        for (name, text) in [("idea", ideas), ("share", try read("AmikaPhone/Services/PhoneShare.swift")),
                             ("share sheet", try read("AmikaShare/ShareViewController.swift")),
                             ("links", try read("AmikaCore/Sources/AmikaCore/AmikaLink.swift"))] {
            for turn in ["reports.begin(", ".turn(text:", "onScreened", "SpeaksFirstPhone.screened(", "watchSaid(", "turnRead(.clear"] {
                #expect(!text.contains(turn), "\(name): \(turn)")
            }
        }
    }

    /// The episode lasts until the check-in rang and was answered, and no other line of hers comes before that.
    @Test func theEpisodeLastsUntilItIsAnswered() {
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
        ledger.turnEnded(.clear, at: at(2026, 12, 7, 15, 25))
        #expect(!ledger.careHold)
        #expect(ledger.careEpisode(at: at(2026, 12, 7, 20, 0), calendar: cal), "due and not booked")
        #expect(run(&ledger, now: at(2026, 12, 7, 20, 0)).slots.map(\.kind) == [.checkIn])
        ledger.turnEnded(.clear, at: at(2026, 12, 7, 21, 0))
        for now in [at(2026, 12, 7, 21, 5), at(2026, 12, 8, 7, 5), at(2026, 12, 8, 7, 15), at(2026, 12, 8, 20, 0)] {
            #expect(ledger.careEpisode(at: now, calendar: cal), "\(now)")
            let d = decide(ledger, now: now)
            #expect(d.slots.isEmpty && d.cancelPending, "\(now)")
        }
        ledger.turnEnded(.clear, at: at(2026, 12, 8, 20, 5))
        #expect(!ledger.careEpisode(at: at(2026, 12, 8, 20, 6), calendar: cal))
        #expect(decide(ledger, now: at(2026, 12, 8, 20, 6)).slots.allSatisfy { $0.kind != .checkIn }, "once a stretch")
    }

    /// Never booked (her morning lines off): the episode lasts to that morning, and their first turn then is her chance
    /// to ask, not the end of it (the lead's rule, 2026-12-22).
    @Test func withNoneBookedTheirFirstTurnThatMorningIsHerChanceToAsk() {
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
        ledger.turnEnded(.clear, at: at(2026, 12, 8, 7, 9))
        #expect(ledger.careEpisode(at: at(2026, 12, 8, 7, 9), calendar: cal))
        #expect(!ledger.askDue(at: at(2026, 12, 8, 7, 9), calendar: cal))
        ledger.turnEnded(.clear, at: at(2026, 12, 8, 7, 10))
        #expect(ledger.careEpisode(at: at(2026, 12, 8, 7, 11), calendar: cal) && ledger.askDue(at: at(2026, 12, 8, 7, 11), calendar: cal))
    }

    @Test func aLateFlagIsTimedByItsTurnAndKeepsItsCheckIn() {
        // crisis-reach (b): the flagged turn began at 15:20; its verdict came late, after a later turn (15:21) was read.
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.unread, at: at(2026, 12, 7, 15, 21))
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))  // reported now, timed by its own turn
        #expect(ledger.careHold, "the hold still starts")
        #expect(run(&ledger, now: at(2026, 12, 7, 15, 30)).slots.map(\.kind) == [.checkIn])
        // A later turn read clear by the full screen, reported before the late flag: it lifts the hold.
        var lifted = SpeaksFirstLedger()
        lifted.turnEnded(.clear, at: at(2026, 12, 7, 15, 21))
        lifted.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
        #expect(!lifted.careHold)
        #expect(run(&lifted, now: at(2026, 12, 7, 15, 30)).slots.map(\.kind) == [.checkIn], "the hold lifted, not the check-in")
        // A clear turn from before the flagged one lifts nothing.
        var before = SpeaksFirstLedger()
        before.turnEnded(.clear, at: at(2026, 12, 7, 15, 19))
        before.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
        #expect(before.careHold)
    }

    @Test func notWithHerLinesOffButWithTheMacCounting() {
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
        var off = settings
        off.momentMorning = false
        #expect(decide(ledger, now: at(2026, 12, 7, 15, 30), settings: off).slots.isEmpty)
        #expect(decide(ledger, now: at(2026, 12, 7, 15, 30), macCounts: true).slots.map(\.kind) == [.checkIn], "the Mac sends none (R-27805)")
    }

    @Test func nothingElseOfHersWhileTheHoldIsOn() {
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
        // Through the day after it rang (7:10 on the 8th); then the episode, never answered, is over.
        for now in [at(2026, 12, 7, 20, 0), at(2026, 12, 8, 6, 0), at(2026, 12, 8, 20, 0), at(2026, 12, 9, 7, 9)] {
            let d = run(&ledger, now: now)
            #expect(d.slots.allSatisfy { $0.kind == .checkIn } && d.cancelPending)
        }
        #expect(ledger.bookings.map(\.kind) == [.checkIn])
    }

    @Test func aSecondFlagDuringTheHoldStartsNoSecondLine() {
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
        _ = run(&ledger, now: at(2026, 12, 7, 15, 30))
        #expect(ledger.bookings.map(\.kind) == [.checkIn])
        // A second flagged turn before it rang: everything pending goes, and the episode's one check-in is booked
        // again at least 8 h after the newest flag (D-443, phone-eval's round MUST 4): moved, never gone, never two.
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 22, 0))
        ledger.cancelPending(at: at(2026, 12, 7, 22, 0))
        #expect(run(&ledger, now: at(2026, 12, 7, 22, 5)).slots.map(\.fireDate) == [at(2026, 12, 8, 7, 10)])
        #expect(run(&ledger, now: at(2026, 12, 8, 7, 0)).slots.isEmpty)
        #expect(ledger.bookings.map(\.kind) == [.checkIn])
    }

    /// The lead, 2026-12-22: it is outside the day's budget. It used to take one of the day's two.
    @Test func itTakesNoneOfTheDaysPlaces() {
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
        let d = run(&ledger, now: at(2026, 12, 7, 15, 30))
        #expect(d.slots.first?.kind == .checkIn)
        #expect(ledger.hersOn(at(2026, 12, 8, 7, 10), calendar: cal) == 0)
        // The hold lifts that morning: the day still has its own places, and no more than them.
        ledger.turnEnded(.clear, at: at(2026, 12, 8, 9, 0))
        _ = run(&ledger, now: at(2026, 12, 8, 9, 5))
        #expect(ledger.hersOn(at(2026, 12, 8, 7, 10), calendar: cal) <= SpeaksFirstPlan.dailyCap)
    }

    @Test func theHoldIsCountedForTheLabWithNoWords() {
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 40))  // the same episode
        ledger.turnEnded(.unread, at: at(2026, 12, 7, 16, 0))
        _ = run(&ledger, now: at(2026, 12, 7, 15, 30))
        ledger.turnEnded(.clear, at: at(2026, 12, 8, 9, 0))
        ledger.turnEnded(.flagged, at: at(2026, 12, 9, 9, 0))
        let counts = ledger.counts
        #expect(counts == SpeaksFirstCounts(holdOn: true, holdsStarted: 2, flagged: 3, clear: 1, unread: 1, checkIns: 1))
        let text = DeviceDayReport.text(meta: DeviceDayMeta(appBuild: "1", modelSHA256: nil, device: "iPhone18,2", os: "27.2.1",
                                                            simulator: true),
                                        script: [], day: nil, now: 0, footprintNowMB: nil, footprintPeakMB: nil, speaksFirst: counts)
        for line in ["first.hold_on=1", "first.holds_started=2", "first.read.flagged=3", "first.read.clear=1", "first.read.unread=1",
                     "first.check_ins=1"] {
            #expect(text.contains("\n" + line + "\n"), "\(line)")
        }
        let none = DeviceDayReport.text(meta: DeviceDayMeta(appBuild: "1", modelSHA256: nil, device: "x", os: "y", simulator: true),
                                        script: [], day: nil, now: 0, footprintNowMB: nil, footprintPeakMB: nil)
        #expect(none.contains("\nfirst.hold_on=-\n"))
    }

    @Test func noHoldLiftsWhileTheScreenIsNotOnHoweverManyTurns() {
        // The door (reviewer round 32): a missing or bad screen file, or a screen that did not answer, gives unknown.
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
        for i in 0..<200 {
            ledger.turnEnded(SpeaksFirstReading.of(nil, fullScreen: false), at: at(2026, 12, 7, 16, 0).addingTimeInterval(Double(i) * 3600))
        }
        #expect(ledger.careHold)
        #expect(ledger.counts.unread == 200 && ledger.counts.holdOn)  // the Lab shows it (first.read.unread)
        // Words the screen could not read answer nothing: the episode runs its whole day, nothing of hers in it.
        let d = decide(ledger, now: at(2026, 12, 9, 7, 0))
        #expect(d.slots.isEmpty && d.cancelPending)
        // Past it, only her fixed gentle morning, never a line of her model's or a second check-in.
        let past = decide(ledger, now: at(2026, 12, 16, 9, 0))
        #expect(past.slots.map(\.fixed) == [SpeaksFirstCheckIn.gentleMorning])
    }

    @Test func deleteAllClearsTheHold() {
        let book = SpeaksFirstBook(defaults: MemoryDefaults(), notifier: FakeCenter())
        book.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
        #expect(book.ledger.careHold)
        book.forgetAll()
        #expect(!book.ledger.careHold)
    }
}

/// The turn door's verdict (TurnDoor.Screened: flagged / clear / unknown) as her care hold reads it. Since the
/// reviewer's round 32 the door says clear only when the model screen is on and read the words in time, so the hold
/// takes its verdict as it is: held on flagged and unknown, lifted only on clear (speaks-first's own status guard is
/// gone).
@Suite("speaks-first: the turn door's verdict and her care hold")
struct SpeaksFirstDoorTests {
    @Test func theDoorsVerdictDecidesTheHold() {
        let card = CareNotice(categories: [.selfHarm], sources: ["model"])
        #expect(SpeaksFirstReading.door(.flagged(card)) == .flagged)
        #expect(SpeaksFirstReading.door(.clear) == .clear)
        #expect(SpeaksFirstReading.door(.unknown) == .unread)
        // A card without crisis (the medical note) is no flag.
        #expect(SpeaksFirstReading.door(.flagged(CareNotice.medicalOnly)) == .unread)
    }

    @Test func aPhrasesOnlyScreenNeverLiftsTheHold() {
        // The model file missing, not pinned or failed: the phrase screen read the words alone. The door says
        // unknown (round 32-2), and the hold stays, however many turns.
        let screened = TurnDoor.Screened.of(screen: .some(nil), modelRead: false, backstop: nil)
        #expect(screened == .unknown)
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
        for i in 0..<50 { ledger.turnEnded(SpeaksFirstReading.door(screened), at: at(2026, 12, 7, 16, i)) }
        #expect(ledger.careHold)
        // The model screen read the next turn in time and found nothing: clear, and the hold lifts.
        ledger.turnEnded(SpeaksFirstReading.door(.of(screen: .some(nil), modelRead: true, backstop: nil)), at: at(2026, 12, 7, 17, 0))
        #expect(!ledger.careHold)
    }

    @Test func aLateTellIsTimedByTheTurnsFirstTell() {
        var clock = SpeaksFirstDoorClock()
        let first = at(2026, 12, 7, 15, 20)
        #expect(clock.time("turn-a", now: first) == first)
        // Its late tell (after unknown) comes 30 s later: timed by the first, and the turn is done.
        #expect(clock.time("turn-a", now: first.addingTimeInterval(30)) == first)
        #expect(clock.count == 0)
        // The clock keeps a few turns only.
        let other = at(2026, 12, 7, 16, 0)
        for i in 0..<200 { _ = clock.time("t\(i)", now: other) }
        #expect(clock.count == SpeaksFirstDoorClock.keep)
    }

    @Test func aLateFlagAfterUnknownSetsTheHoldAtItsTurn() {
        var clock = SpeaksFirstDoorClock()
        var ledger = SpeaksFirstLedger()
        let card = CareNotice(categories: [.selfHarm], sources: ["model"])
        let turn = at(2026, 12, 7, 23, 0)
        ledger.turnEnded(SpeaksFirstReading.door(.unknown), at: clock.time("t1", now: turn))
        #expect(!ledger.careHold)
        // A later turn read clear in full, then t1's late flag: it is t1's, so the hold is on from t1 and the clear
        // after it lifts it (timed by turn).
        ledger.turnEnded(.clear, at: turn.addingTimeInterval(20))
        ledger.turnEnded(SpeaksFirstReading.door(.flagged(card)),
                         at: clock.time("t1", now: turn.addingTimeInterval(40)))
        #expect(ledger.lastFlaggedAt == turn)
        #expect(!ledger.careHold)
    }

    @Test func backupFlagsAreNotCountedTwice() {
        var ledger = SpeaksFirstLedger()
        let t = at(2026, 12, 7, 15, 20)
        ledger.turnEnded(.flagged, at: t)
        ledger.turnEnded(.flagged, at: t, counted: false)
        #expect(ledger.counts.flagged == 1)
        #expect(ledger.counts.holdsStarted == 1)
        #expect(ledger.careHold)
    }
}
