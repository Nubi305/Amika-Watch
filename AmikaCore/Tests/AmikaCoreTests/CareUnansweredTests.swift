import Foundation
import Testing
@testable import AmikaCore

/// The lead's rule 6 (R-27805): someone who stays quiet after a hard night must not find that she went silent for good.
/// Unanswered, the care episode ends 24 hours after its check-in rang (with none booked: after the morning it was due),
/// and her first line then is a fixed gentle one. test_care_after.py holds the same for the Mac's memory. Made-up words,
/// injected times (R-024), New York.
@Suite("Care after a hard moment: an episode they never answer")
struct CareUnansweredTests {
    let cal = newYork()
    let settings = AmikaSettings()
    let flagged = at(2026, 12, 7, 15, 20)
    let rang = at(2026, 12, 8, 7, 10)

    func hours(_ h: Double) -> Date { rang.addingTimeInterval(h * 3600) }

    /// Flagged, an apology the same evening, and the check-in booked for the morning or not.
    func ledger(booked: Bool, apology: Bool = true) -> SpeaksFirstLedger {
        var l = SpeaksFirstLedger()
        l.turnEnded(.flagged, at: flagged, calendar: cal)
        if apology { l.turnEnded(.clear, at: flagged.addingTimeInterval(120), calendar: cal) }
        if booked {
            l.book(SpeaksFirstBooking(identifier: "made-up-check-in", kind: .checkIn, fireDate: rang, hers: true,
                                      text: SpeaksFirstCheckIn.text), now: flagged.addingTimeInterval(600))
        }
        return l
    }

    func decide(_ l: SpeaksFirstLedger, now: Date, thread: SpeaksFirstThread? = nil, howItWent: SpeaksFirstSlot? = nil) -> SpeaksFirstDecision {
        SpeaksFirstPlan.decide(now: now, calendar: cal, settings: settings, ledger: l, thread: thread, macCounts: false,
                               eventLines: true, afterFlag: .checkIn, howItWent: howItWent)
    }

    @Test("Never answered: on at 23 h, off at 25 h, booked or not, the hold lifted or not", arguments: [true, false], [true, false])
    func aDayAndNoMore(booked: Bool, apology: Bool) {
        let l = ledger(booked: booked, apology: apology)
        #expect(l.careHold == !apology)
        #expect(l.careEpisode(at: hours(23), calendar: cal))
        #expect(decide(l, now: hours(23)).slots.allSatisfy { $0.kind == .checkIn }, "nothing else of hers in it")
        #expect(!l.careEpisode(at: hours(25), calendar: cal))
        #expect(l.endedUnanswered(at: hours(25), calendar: cal) && !l.endedUnanswered(at: hours(23), calendar: cal))
        #expect(!AliveConditions.care(ledger: l, at: hours(72)), "in any time zone")
        #expect(!decide(l, now: hours(25)).cancelPending, "she speaks first again")
    }

    @Test("A flag at 23 h begins a new episode, with a check-in and 24 hours of its own", arguments: [true, false], [true, false])
    func aFlagAtTwentyThreeHours(booked: Bool, apology: Bool) throws {
        var l = ledger(booked: booked, apology: apology)
        l.turnEnded(.flagged, at: hours(23), calendar: cal)  // Wednesday 6:10
        #expect(l.careEpisode(at: hours(25), calendar: cal))
        let slot = try #require(decide(l, now: hours(23.1)).slots.first)
        #expect(slot.kind == .checkIn && slot.fireDate == at(2026, 12, 10, 7, 10))
        l.book(SpeaksFirstBooking(identifier: slot.identifier, kind: .checkIn, fireDate: slot.fireDate, hers: true), now: hours(23.1))
        #expect(l.careEpisode(at: slot.fireDate.addingTimeInterval(23 * 3600), calendar: cal))
        #expect(!l.careEpisode(at: slot.fireDate.addingTimeInterval(25 * 3600), calendar: cal))
    }

    @Test("A flag days after one that ran out is a new episode too", arguments: [true, false])
    func aFlagLater(booked: Bool) {
        var l = ledger(booked: booked, apology: false)
        l.turnEnded(.flagged, at: hours(80), calendar: cal)
        #expect(l.episodeStart == hours(80) && l.careEpisode(at: hours(81), calendar: cal) && l.checkInDue(calendar: cal))
        #expect(l.counts.holdsStarted == 2)
    }

    @Test("A check-in booked late (the app opened that afternoon) counts from its own ring")
    func bookedLate() throws {
        var l = ledger(booked: false)
        let slot = try #require(decide(l, now: hours(8)).slots.first)
        #expect(slot.kind == .checkIn && slot.fireDate == at(2026, 12, 9, 7, 10))
        l.book(SpeaksFirstBooking(identifier: slot.identifier, kind: .checkIn, fireDate: slot.fireDate, hers: true), now: hours(8))
        #expect(l.careEpisode(at: hours(24 + 23), calendar: cal) && !l.careEpisode(at: hours(24 + 25), calendar: cal))
    }

    @Test("Pruning old entries neither ends an episode early nor brings one back")
    func pruning() {
        func other(_ date: Date) -> SpeaksFirstBooking { SpeaksFirstBooking(identifier: "made-up-other", kind: .asked, fireDate: date, hers: true) }
        // An old check-in, nine days before, goes when this episode's is booked: this one stays on, to its own end.
        var l = SpeaksFirstLedger()
        l.book(SpeaksFirstBooking(identifier: "old", kind: .checkIn, fireDate: rang.addingTimeInterval(-9 * 86400), hers: true),
               now: rang.addingTimeInterval(-9 * 86400 - 3600))
        l.turnEnded(.flagged, at: flagged, calendar: cal)
        l.book(SpeaksFirstBooking(identifier: "made-up-check-in", kind: .checkIn, fireDate: rang, hers: true), now: flagged)
        #expect(l.bookings.map(\.identifier) == ["made-up-check-in"])
        l.book(other(hours(30)), now: hours(23))
        #expect(l.careEpisode(at: hours(23), calendar: cal) && !l.careEpisode(at: hours(25), calendar: cal))
        // Its own check-in pruned, nine days on: still over, still never answered, before and after.
        #expect(!l.careEpisode(at: hours(9 * 24), calendar: cal) && l.endedUnanswered(at: hours(9 * 24), calendar: cal))
        l.book(other(hours(9 * 24 + 5)), now: hours(9 * 24))
        #expect(l.bookings.map(\.identifier) == ["made-up-other"])
        #expect(!l.careEpisode(at: hours(9 * 24), calendar: cal) && l.endedUnanswered(at: hours(9 * 24), calendar: cal))
    }

    // MARK: the lead, 2026-12-23: only the phrases start an episode

    func model(_ l: inout SpeaksFirstLedger, _ turn: String?, _ date: Date) {
        l.turnEnded(.flagged, at: date, turnOnly: true, turn: turn, calendar: cal)
    }

    @Test("A model's flags keep her quiet and book the check-in, and however many there are their next turns are ordinary")
    func modelOnly() throws {
        var l = SpeaksFirstLedger()
        model(&l, "a", flagged)
        #expect(l.careEpisode(at: hours(-1), calendar: cal) && !l.startedEpisode(at: hours(-1), calendar: cal))
        #expect(try #require(decide(l, now: flagged.addingTimeInterval(60)).slots.first).kind == .checkIn)
        for (n, turn) in ["a", nil, "b", "c"].enumerated() { model(&l, turn, flagged.addingTimeInterval(Double(n + 1) * 60)) }
        #expect(!l.startedEpisode(at: hours(-1), calendar: cal))
        let kept = try JSONDecoder().decode(SpeaksFirstLedger.self, from: JSONEncoder().encode(l))
        #expect(!kept.startedEpisode(at: hours(-1), calendar: cal), "after a restart too")
        l.turnEnded(.flagged, at: flagged.addingTimeInterval(600), turn: "d", calendar: cal)
        #expect(l.startedEpisode(at: hours(-1), calendar: cal), "a phrase after them starts one")
    }

    @Test("A flag only a model gave: the hold and the check-in as before care-after, and none of the episode's own rules")
    func herOwnWords() {
        var l = SpeaksFirstLedger()
        l.turnEnded(.flagged, at: flagged, turnOnly: true, fixedLine: false, turn: "a", calendar: cal)
        #expect(l.modelOnly && l.careHold && decide(l, now: flagged.addingTimeInterval(60)).slots.map(\.kind) == [.checkIn])
        #expect(!l.askDue(at: hours(1), calendar: cal) && !l.endedUnanswered(at: hours(30), calendar: cal))
        l.turnEnded(.clear, at: flagged.addingTimeInterval(120), turn: "b", calendar: cal)
        #expect(!l.careHold && !l.checkInDue(calendar: cal), "they talked to her: no check-in")
        let twoHours = flagged.addingTimeInterval(SpeaksFirstCheckIn.episodeMinimum)
        #expect(l.careEpisode(at: twoHours.addingTimeInterval(-1), calendar: cal) && !l.careEpisode(at: twoHours, calendar: cal))
        // inside an episode a phrase started, a model's flag is the episode's
        l.turnEnded(.flagged, at: twoHours, turn: "c", calendar: cal)
        l.turnEnded(.flagged, at: twoHours.addingTimeInterval(60), turnOnly: true, fixedLine: false, turn: "d", calendar: cal)
        #expect(!l.modelOnly && l.startedEpisode(at: hours(-1), calendar: cal))
    }

    @Test("After a flag only a model gave her words are her own, and the booked check-in goes at their next turn or the Mac's", arguments: [true, false])
    func herOwnWordsInTheApp(theyTalk: Bool) {
        let book = SpeaksFirstBook(defaults: MemoryDefaults(), notifier: FakeCenter()), later = flagged.addingTimeInterval(600)
        book.turnBegins("a", at: flagged)
        book.turnEnded(.flagged, at: flagged, turnOnly: true, fixedLine: false, turn: "a", calendar: cal)
        book.update { $0.book(SpeaksFirstBooking(identifier: "made-up-check-in", kind: .checkIn, fireDate: rang, hers: true, text: SpeaksFirstCheckIn.text), now: flagged) }
        #expect(!book.careWords(turn: "a", at: later, calendar: cal) && !book.careWords(turn: "b", at: later, calendar: cal))
        #expect(book.careEpisode(turn: "b", at: later, calendar: cal), "her hands' lookups are held")
        #expect(book.ledger.pending(at: later).count == 1)
        if theyTalk { book.turnEnded(.unread, at: later, turn: "b", calendar: cal) } else { book.macAnswered(now: later) }
        #expect(book.ledger.pending(at: later).isEmpty)
        book.turnEnded(.flagged, at: later, turn: "c", calendar: cal)
        #expect(book.careWords(turn: "c", at: later, calendar: cal), "a phrase's")
    }

    @Test("A model's flag in an episode ends it no later and no sooner, though the check-in moves a day", arguments: [true, false])
    func noLonger(older: Bool) {
        var l = SpeaksFirstLedger()
        l.turnEnded(.flagged, at: flagged, turn: "a", calendar: cal)
        if older { l.startedAt = nil }  // a ledger written before the field
        let due = MemoryStore.careEnds(flaggedAt: flagged, calendar: cal)
        model(&l, "b", due.addingTimeInterval(-7 * 3600))
        #expect(l.startedEpisode(at: due.addingTimeInterval(-60), calendar: cal))
        #expect(l.startedEpisode(at: due.addingTimeInterval(60), calendar: cal), "their first turn that morning is still care")
        #expect(!l.startedEpisode(at: due.addingTimeInterval(SpeaksFirstCheckIn.unansweredFor), calendar: cal))
        l.turnEnded(.clear, at: due.addingTimeInterval(120), turn: "c", calendar: cal)
        #expect(!l.startedEpisode(at: due.addingTimeInterval(180), calendar: cal))
        #expect(l.careEpisode(at: due.addingTimeInterval(180), calendar: cal), "what she starts herself waits for the newest flag's")
    }

    @Test("The app asks per turn: the flagged turns are care, a later one is not, and what she starts herself waits")
    func perTurn() {
        let book = SpeaksFirstBook(defaults: MemoryDefaults(), notifier: FakeCenter())
        for turn in ["a", "b"] {
            book.turnBegins(turn, at: flagged)
            book.turnEnded(.flagged, at: flagged, turnOnly: true, turn: turn, calendar: cal)
        }
        let later = flagged.addingTimeInterval(60)
        book.turnBegins("c", at: later)
        #expect(book.careEpisode(turn: "a", at: later, calendar: cal) && book.careEpisode(turn: "b", at: later, calendar: cal))
        #expect(!book.careEpisode(turn: "c", at: later, calendar: cal))
        #expect(book.careEpisode(turn: nil, at: later, calendar: cal) && !book.startedEpisode(at: later, calendar: cal))
    }

    @Test("Her first lines after it are fixed and gentle, until they talk to her")
    func herFirstLine() throws {
        var l = ledger(booked: true)
        let thread = SpeaksFirstThread(key: "made-up", text: "the made-up interview")
        let ask = SpeaksFirstSlot(kind: .asked, fireDate: hours(35), identifier: HowItWent.identifier("b1"), thread: nil, fixed: "Did you call?")
        let after = decide(l, now: hours(25), thread: thread)
        #expect(after.slots.map(\.kind) == [.morning], "no question of hers")
        #expect(after.slots.first?.fixed == SpeaksFirstCheckIn.gentleMorning)
        let booking = HandsBooking(id: "b1", kind: .reminder, fireAt: hours(24).timeIntervalSince1970, text: "call the made-up plumber")
        func asks() -> SpeaksFirstSlot? {
            HowItWent.slot(fired: [booking], closed: { _ in false }, ledger: l, now: hours(28), calendar: cal, settings: settings, on: true)
        }
        #expect(asks() == nil)
        // The greeting on open.
        var moment = OpenGreetingMoment(now: hours(25), lastTalk: flagged, endedEvent: "made-up film night", afterCare: true)
        let hers = OpenGreeting.fallbacks(moment, calendar: cal)
        for line in hers + [SpeaksFirstCheckIn.gentleMorning] {
            #expect(!line.contains("?") && !OpenGreeting.remarksOnAbsence(line) && OpenGreeting.clean(line) == line, "\(line)")
            for word in ["night", "yesterday", "quiet", "worried", "finally", "film", "back"] { #expect(!line.lowercased().contains(word)) }
        }
        // Her other questions and remarks wait (PhoneProactive.admit); what they asked for does not.
        #expect(ProactiveKind.allCases.filter(\.heldUntilTheyTalk) == [.followUp, .howItWent, .herNote, .routineAsk])
        // Once they talk to her it is as it was.
        l.turnEnded(.clear, at: hours(26), calendar: cal)
        #expect(!l.endedUnanswered(at: hours(26), calendar: cal) && asks() != nil)
        let ordinary = decide(l, now: hours(27), thread: thread, howItWent: ask)
        #expect(ordinary.slots.contains { $0.kind == .followUp } && ordinary.slots.allSatisfy { $0.kind != .morning || $0.fixed == nil })
        moment.afterCare = false
        #expect(OpenGreeting.fallbacks(moment, calendar: cal) != hers)
    }

    @Test("Her model never writes either line")
    func notHerModels() async throws {
        let (store, _) = try CareAfterTests.store()
        let model = ReplayModel()
        model.deltas = ["Look who finally came back!"]
        let turn = BrainPhoneTurn(session: try CareAfterTests.session(store, model), screen: BrainPhraseScreen())
        let moment = OpenGreetingMoment(now: hours(25), lastTalk: flagged, afterCare: true)
        #expect(await OpenGreetingWriter.write(moment, turn: turn, calendar: cal) == OpenGreetingLine(text: OpenGreeting.afterCare[0], hers: false))
        let slot = SpeaksFirstSlot(kind: .morning, fireDate: hours(48), identifier: "m", thread: nil, fixed: SpeaksFirstCheckIn.gentleMorning)
        #expect(await SpeaksFirstWriter.write(slot, turn: turn, now: hours(25), calendar: cal, clock: .twelve).text == SpeaksFirstCheckIn.gentleMorning)
    }

    @Test("Their own reminders ring all through it, in plain words")
    func theirReminders() throws {
        let center = FakeCenter()
        let book = SpeaksFirstBook(defaults: MemoryDefaults(), notifier: center)
        let booking = HandsBooking(id: "r1", kind: .reminder, fireAt: hours(5).timeIntervalSince1970, text: "call the made-up plumber")
        center.pending[booking.notificationId] = booking.text
        book.turnEnded(.flagged, at: flagged, calendar: cal)
        for h in [-10.0, 1, 23, 25] {
            let d = decide(book.ledger, now: hours(h))
            if d.cancelPending { book.cancelPending(now: hours(h), keepingCheckIn: true) }
            #expect(center.pending[booking.notificationId] != nil, "no flag and no plan of hers takes it back")
        }
        let plain = ReminderRewrite.notes(booking, style: HerReminder.Style(plain: true), timeZone: cal.timeZone)
        #expect(plain.first?.body.contains("You wanted to call the made-up plumber.") == true)
    }

    @Test("The app asks: the greeting, the drives and her own lines at the gate")
    func theAppAsks() throws {
        func file(_ path: String) throws -> String {
            try String(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent()
                .appendingPathComponent("../../../\(path)").standardized, encoding: .utf8)
        }
        let greeting = try file("AmikaPhone/Interaction/PhoneOpenGreeting.swift")
        #expect(greeting.contains("afterCare: SpeaksFirstPhone.book.ledger.endedUnanswered(at: now))"))
        #expect(greeting.contains("careHold: care || moment.afterCare))"))
        let gate = try file("AmikaPhone/Services/PhoneProactive.swift")
        #expect(gate.contains("item.kind.heldUntilTheyTalk && SpeaksFirstPhone.book.ledger.endedUnanswered(at: now)"))
        #expect(gate.contains("careEpisode: held, presence"))
        #expect(try file("AmikaPhone/Services/PhoneHands.swift").contains("HerReminder.Style(plain: SpeaksFirstPhone.book.careEpisode(turn: nil, at: now)"))
    }

    @Test("Her memory: the same day, and the answer is what they say after she asked")
    func herMemory() throws {
        let (store, clock) = try CareAfterTests.store()  // flagged Monday 21:00, due Tuesday 7:10
        let memory = MemoryStoreBrainMemory(store: store)
        _ = memory.keep(CareAfterTests.kept("a", CareAfterTests.flagged), flagged: true)
        let due = CareAfterTests.evening + 10 * 3600 + 600, day = MemoryStore.careUnanswered
        #expect(store.careUntil(at: due - 1) == due && store.careUntil(at: due) == due + day)
        #expect(store.careUntil(at: due + 23 * 3600) == due + day && store.careUntil(at: due + 25 * 3600) == nil)
        // They talk, she has not asked: on. She asks; the turn that answers is care, the next is not.
        try store.addTurn(turnId: "n", userText: "", replyText: "Hi.", replyRaw: "Hi.", kind: "note", at: due + 60)
        #expect(store.careUntil(at: due + 100) != nil, "a line of hers is no answer")
        clock.set(due + 1800)
        _ = memory.keep(CareAfterTests.kept("z", "Hey"))
        #expect(store.careUntil(at: due + 1900) == due + day && store.careAsks(at: due + 1900))
        clock.set(due + 2000)
        _ = memory.keep(BrainKeptTurn(turnId: "q", text: "Hey", reply: BrainRules.careAsk.0, raw: ""))
        #expect(store.careUntil(at: due + 2100) == due + day && !store.careAsks(at: due + 2100))
        clock.set(due + 3600)
        _ = memory.keep(CareAfterTests.kept("b", "My cat is called Juniper."))
        #expect(try store.isCare(turnId: "b") && CareAfterTests.held(store) == "")
        #expect(store.careUntil(at: due + 3700) == nil)
        // A flag at 23 h: a new episode, and a new day.
        try store.addTurn(turnId: "c", userText: "x", replyText: "y", replyRaw: "y", at: due + 23 * 3600)
        try store.flagTurn(turnId: "c")
        #expect(store.careUntil(at: due + 25 * 3600) == due + 2 * day)
    }
}
