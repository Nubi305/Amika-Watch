import Foundation
import Testing
@testable import AmikaCore

// Fixed clocks only (R-024); every topic is made up (D-009).
@Suite("her own notes: to raise later, apart from their reminders, through the gate")
struct HerNotesTests {
    let ny = TimeZone(identifier: "America/New_York")!
    var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = ny; return c }
    func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }
    // 2027-03-03 is a Wednesday
    var wed: Date { at(2027, 3, 3, 20, 0) }

    @Test func theyAskHerToBringSomethingUp() throws {
        let a = try #require(HerNotes.asked("ask me tomorrow how the interview at Pell went", at: wed, calendar: cal))
        #expect(a.about == "how the interview at Pell went" && a.at == at(2027, 3, 4, 10))
        let b = try #require(HerNotes.asked("Can you check in with me about the move tonight?", at: at(2027, 3, 3, 9), calendar: cal))
        #expect(b.about == "the move" && b.at == at(2027, 3, 3, 19))
        let c = try #require(HerNotes.asked("bring up the garden budget on Friday", at: wed, calendar: cal))
        #expect(c.about == "the garden budget" && c.at == at(2027, 3, 5, 10))
        #expect(HerNotes.asked("ask me in two hours about the oven", at: wed, calendar: cal)?.at == at(2027, 3, 3, 22))
    }

    @Test func theirOwnRemindersAndQuestionsAreNotHerNotes() {
        #expect(HerNotes.asked("remind me tomorrow to call Ode", at: wed, calendar: cal) == nil)
        #expect(HerNotes.asked("ask me something", at: wed, calendar: cal) == nil)  // no time
        #expect(HerNotes.asked("what did you ask me yesterday?", at: wed, calendar: cal) == nil)
        #expect(HerNotes.asked("ask me tomorrow", at: wed, calendar: cal) == nil)  // nothing to raise
        #expect(HerNotes.asked("check in with me tonight", at: at(2027, 3, 3, 21), calendar: cal) == nil)  // past 19:00 and nothing named
    }

    // review-53: her promises are memory-time's (one list, one source of truth); her notes only book them
    /// A promise the test knows is booked (to ask or check in, with a time).
    func promise(turnId: String, n: Int, text: String, saidAt: Date, askedFor: Bool, calendar: Calendar) -> HerNote {
        guard let p = HerNotes.fromPromise(turnId: turnId, n: n, text: text, saidAt: saidAt, askedFor: askedFor,
                                           calendar: calendar) else {
            Issue.record("not booked: \(text)")
            return HerNote(id: "none", about: text, raiseAt: saidAt, source: .promised, madeAt: saidAt, turnId: turnId)
        }
        return p
    }

    @Test func herPromiseIsRaisedAtTheTimeItNamesNeverSoonerThanHalfADay() {
        let p = promise(turnId: "t9", n: 0, text: "I'll ask you tomorrow evening how the talk with Kesh went.",
                        saidAt: wed, askedFor: false, calendar: cal)
        #expect(p.source == .promised && p.turnId == "t9" && p.promiseN == 0 && p.raiseAt == at(2027, 3, 4, 19))
        let soon = promise(turnId: "t9", n: 1, text: "I'll check in later.", saidAt: wed, askedFor: false, calendar: cal)
        #expect(soon.raiseAt == wed.addingTimeInterval(MemoryRules.promiseAfter))  // "later" is 3 h: half a day first
        // her sentence without its time words: it rings on the day she meant, where "tomorrow" would be wrong
        #expect(HerNotes.line(p) == "Coming back to what I said: I'll ask you how the talk with Kesh went.")
        let friday = promise(turnId: "t9", n: 2, text: "I'm going to follow up with you on Friday about the lease.",
                             saidAt: wed, askedFor: false, calendar: cal)
        #expect(HerNotes.line(friday) == "Coming back to what I said: I'm going to follow up with you about the lease.")
    }

    // review-53 MUST 1: from a notification she can only ask; what she would do herself is never booked
    @Test func onlyAPromiseToAskOrCheckInThatNamesATimeIsBooked() {
        for booked in ["I'll ask you how the exam went tomorrow.", "I'll check in tomorrow evening.",
                       "I'm going to follow up with you on Friday about the lease.", "I'll remind you to call Ode tomorrow."] {
            #expect(HerNotes.fromPromise(turnId: "t", n: 0, text: booked, saidAt: wed, askedFor: false, calendar: cal) != nil,
                    "\(booked)")
        }
        for never in ["I'll look into that for you.", "I'll let you know if I hear anything.", "Let me find out.",
                      "I'll look into bridges tomorrow.", "I'll ask you how it went.", "I'll check in with you."] {
            #expect(HerNotes.fromPromise(turnId: "t", n: 0, text: never, saidAt: wed, askedFor: false, calendar: cal) == nil,
                    "\(never)")
        }
    }

    @Test func promisesFollowTheStoreAndAreNotListedAsHerNotes() {
        var book = NotesBook()
        _ = book.add(note("a", at(2027, 3, 4, 10)))
        let p = promise(turnId: "t9", n: 0, text: "I'll ask you tomorrow how it went.", saidAt: wed, askedFor: false, calendar: cal)
        #expect(book.syncPromises([p]).isEmpty)
        #expect(book.asked.map(\.id) == ["a"] && book.notes.count == 2)  // the memory screen lists only "a" here
        for n in book.plan(now: at(2027, 3, 4, 8)).book { book.booked(n, at: n.raiseAt) }
        #expect(book.booked.count == 2)
        // a promise that left the store (Forget, a flag, words of crisis) is withdrawn
        let gone = book.syncPromises([])
        #expect(gone == [NotesBook.identifier(p)] && book.notes.map(\.id) == ["a"])
        // one that rang comes back in `rang` (the phone marks it raised in the store)
        _ = book.syncPromises([p])
        for n in book.plan(now: at(2027, 3, 4, 9)).book { book.booked(n, at: n.raiseAt) }
        let after = book.plan(now: at(2027, 3, 5, 9))
        #expect(after.rang.map(\.note.id).sorted() == ["a", p.id].sorted())
        #expect(after.rang.first { $0.note.id == p.id }?.at == p.raiseAt)
    }

    @Test func theStoreGivesEveryOpenPromiseToBookAndNoneAfterWordsOfCrisis() throws {
        let noon = MemoryStoreForgetTests.noon
        let clock = MemoryStoreForgetTests.Clock(noon)
        let store = try MemoryStoreForgetTests.store(clock)
        try store.addTurn(turnId: "t1", userText: "Big shift tomorrow.", replyText: "I'll check in after your shift.",
                          replyRaw: "I'll check in after your shift.", at: noon)
        try store.addTurn(turnId: "t2", userText: "Exam on Friday.", replyText: "I'll ask you how the exam went.",
                          replyRaw: "I'll ask you how the exam went.", at: noon + 60)
        #expect(try store.openPromises().map(\.turnId) == ["t1", "t2"])  // booked ahead, before half a day is up
        try store.markPromise(turnId: "t1", n: 0, state: "raised")
        #expect(try store.openPromises().map(\.turnId) == ["t2"])
        try store.markFlagged(turnId: "t3")
        try store.addTurn(turnId: "t3", userText: "I can't do this anymore.", replyText: "I'm here.", replyRaw: "I'm here.",
                          at: noon + 120)
        #expect(try store.openPromises().isEmpty)
        #expect(try store.userText(turnId: "t2") == "Exam on Friday." && store.userText(turnId: "none") == nil)
    }

    @Test func timesAreReadAgainstTheMessagesOwnTime() {
        #expect(HerNotes.time("tomorrow evening", at: wed, calendar: cal) == at(2027, 3, 4, 19))
        #expect(HerNotes.time("next week", at: wed, calendar: cal) == at(2027, 3, 10, 10))
        #expect(HerNotes.time("Wednesday", at: wed, calendar: cal) == at(2027, 3, 10, 10))  // said on one: the next
        #expect(HerNotes.time("tonight", at: at(2027, 3, 3, 22), calendar: cal) == nil)  // already past
        #expect(HerNotes.time("in 3 days", at: wed, calendar: cal) == at(2027, 3, 6, 10))
    }

    @Test func herLinesAreFixedWords() {
        let asked = HerNote(id: "n1", about: "the move", raiseAt: at(2027, 3, 4, 10), source: .asked, madeAt: wed, turnId: "t1")
        #expect(HerNotes.line(asked) == "You asked me to bring this up: the move.")
        #expect(HerNotes.askedLine(asked, calendar: cal, now: wed) == "Okay. I'll bring it up tomorrow at 10:00 AM: the move.")
        var promised = asked
        promised.source = .promised
        #expect(HerNotes.line(promised) == "Coming back to what I said: the move")
        promised.raiseAt = at(2027, 3, 5, 10)
        #expect(HerNotes.askedLine(promised, calendar: cal, now: wed).contains("on Friday at 10:00 AM"))
    }

    func note(_ id: String, _ raise: Date, turn: String? = "t1") -> HerNote {
        HerNote(id: id, about: "topic \(id)", raiseAt: raise, source: .asked, madeAt: wed, turnId: turn)
    }

    @Test func eachNoteIsRaisedOnceThenGoes() {
        var book = NotesBook()
        _ = book.add(note("a", at(2027, 3, 4, 10)))
        var pass = book.plan(now: wed)
        #expect(pass.book.map(\.id) == ["a"])
        book.booked(pass.book[0], at: pass.book[0].raiseAt)
        pass = book.plan(now: at(2027, 3, 4, 9))
        #expect(pass.book.isEmpty && book.notes.count == 1)
        pass = book.plan(now: at(2027, 3, 4, 11))
        #expect(pass.book.isEmpty && book.notes.isEmpty && book.booked.isEmpty)
    }

    @Test func aNoteHeldTooLongIsLetGo() {
        var book = NotesBook()
        _ = book.add(note("a", at(2027, 3, 4, 10)))
        let pass = book.plan(now: at(2027, 3, 4, 10) + Double(HerNotes.keepDays + 1) * 86400)
        #expect(pass.book.isEmpty && book.notes.isEmpty)
    }

    @Test func forgetCareAndALateFlag() {
        var book = NotesBook()
        _ = book.add(note("a", at(2027, 3, 4, 10), turn: "flagged"))
        _ = book.add(note("b", at(2027, 3, 4, 11)))
        for n in book.plan(now: wed).book { book.booked(n, at: n.raiseAt) }
        let held = book.inCare(now: wed)
        #expect(held == ["amika-note-a", "amika-note-b"] && book.notes.count == 2)
        for n in book.plan(now: wed).book { book.booked(n, at: n.raiseAt) }
        let dropped = book.dropTurn("flagged")
        #expect(dropped == ["amika-note-a"] && book.notes.map(\.id) == ["b"])
        let forgot = book.forget("b")
        #expect(forgot == ["amika-note-b"] && book.notes.isEmpty)
    }

    @Test func theSameNoteIsKeptOnceAndTwentyIsTheMost() {
        var book = NotesBook()
        let first = book.add(note("a", at(2027, 3, 4, 10)))
        var again = note("z", at(2027, 3, 5, 10))
        again.about = "Topic a"
        let second = book.add(again)
        #expect(first?.id == "a" && second?.id == "a" && book.notes.count == 1)
        for i in 1..<HerNotes.maxNotes { _ = book.add(note("n\(i)", at(2027, 3, 4, 10))) }
        let full = book.add(note("over", at(2027, 3, 4, 10)))
        #expect(full == nil && book.notes.count == HerNotes.maxNotes)
    }

    // review-53 (D-66001, D-27803): asked for by the person is theirs, not counted; inferred by her alone is counted.
    // Both are held in care.
    @Test func aPromiseTheyAskedForIsTheirsNotCounted() {
        let asked = note("a", at(2027, 3, 4, 10))  // "ask me tomorrow how the move went"
        let askedItem = ProactiveItem.herNote(asked, at: at(2027, 3, 4, 10))
        #expect(asked.theirs && askedItem.kind == .herNoteAsked && !askedItem.kind.counted && askedItem.kind.heldInCare)
        let remind = promise(turnId: "t9", n: 0, text: "I'll remind you to call Ode tomorrow.", saidAt: wed,
                                          askedFor: HerNotes.askedFor(userText: "Can you remind me to call Ode tomorrow?"),
                                          calendar: cal)
        let remindItem = ProactiveItem.herNote(remind, at: remind.raiseAt)
        #expect(remind.theirs && remindItem.kind == .herNoteAsked && !remindItem.kind.counted)
    }

    @Test func aPromiseOnlySheInferredIsCountedInTheDaysTwo() {
        let inferred = promise(turnId: "t8", n: 0, text: "I'll ask you how the exam went tomorrow.", saidAt: wed,
                                            askedFor: HerNotes.askedFor(userText: "Exam on Friday, I'm nervous."),
                                            calendar: cal)
        let item = ProactiveItem.herNote(inferred, at: inferred.raiseAt)
        #expect(!inferred.theirs && item.kind == .herNote && item.kind.counted && item.kind.heldInCare && !item.recurring)
    }

    @Test func theOriginIsReadFromTheirOwnWords() {
        for asked in ["remind me to water the ferns tomorrow", "Can you check in with me after the exam tomorrow?",
                      "ask me tomorrow how it went", "please follow up with me on the budget next week", "Exam on Friday. Could you remind me to rest on Thursday?",
                      "Amika, bring it up on Friday"] {
            #expect(HerNotes.askedFor(userText: asked), "\(asked)")
        }
        // review-53 MUST 2: a negation or an aside is no request aimed at her
        for inferred in ["Exam on Friday.", "I had a rough day", "my sister reminds me of mom", "", nil,
                         "Ugh, don't remind me about the exam.", "I have to make sure I sleep before the trip.",
                         "Don't ask me about the exam", "She said to remind me later", "nobody checks in with me",
                         // review-53 fourth check: a request to her that asks nothing for later
                         "Remind me what we said about the recipe?", "Ask me anything, I'm bored.",
                         "Remind me what we said about the recipe? I'll cook tomorrow."] as [String?] {
            #expect(!HerNotes.askedFor(userText: inferred), "\(inferred ?? "nil")")
        }
    }

    @Test func aNegatedRequestOrAnAsideLeavesHerPromiseCounted() {
        for (words, reply) in [("Ugh, don't remind me about the exam.", "I'll ask you how the exam went tomorrow."),
                               ("I have to make sure I sleep before the trip.", "I'll check in tomorrow about the trip."),
                               ("Remind me what we said about the recipe?", "I'll ask you how the recipe turned out tomorrow."),
                               ("Ask me anything, I'm bored.", "I'll ask you how the hike went tomorrow.")] {
            let p = promise(turnId: "t", n: 0, text: reply, saidAt: wed, askedFor: HerNotes.askedFor(userText: words), calendar: cal)
            let item = ProactiveItem.herNote(p, at: p.raiseAt)
            #expect(!p.theirs && item.kind == .herNote && item.kind.counted, "\(words)")
        }
        // a request to her about later stays theirs, not counted
        let shift = promise(turnId: "t", n: 0, text: "I'll check in tomorrow after your shift.", saidAt: wed,
                            askedFor: HerNotes.askedFor(userText: "Can you check in with me after the shift tomorrow?"), calendar: cal)
        let item = ProactiveItem.herNote(shift, at: shift.raiseAt)
        #expect(shift.theirs && item.kind == .herNoteAsked && !item.kind.counted)
    }

    /// The day's budget spent (D-27809: the person's setting, default 4; it was 2 when this test was written), hers
    /// waits and theirs still rings: spent at the gate's own budget, so the rule holds at any setting.
    @Test func withTheDaysBudgetSpentTheirsStillRingsAndHersWaits() {
        let gate = ProactiveGate(quiet: QuietHours(), calendar: cal)
        #expect(gate.budget == ProactiveGate.dailyBudget)
        var ledger = ProactiveLedger()
        let noon = at(2027, 3, 4, 12)
        for i in 0..<gate.budget {
            let spent = promise(turnId: "s\(i)", n: 0, text: "I'll ask you about the garden \(i) tomorrow.", saidAt: wed,
                                             askedFor: false, calendar: cal)
            let when = at(2027, 3, 4, 10).addingTimeInterval(TimeInterval(i * 600))
            ledger.record(ProactiveItem.herNote(spent, at: when), now: when)
        }
        let theirs = ProactiveItem.herNote(promise(turnId: "r1", n: 0, text: "I'll remind you about the vet tomorrow.",
                                                                saidAt: wed, askedFor: true, calendar: cal), at: noon)
        if case .pass = gate.check(theirs, ledger: ledger, now: noon, careEpisode: false).decision {} else {
            Issue.record("theirs was held by the budget")
        }
        let hers = ProactiveItem.herNote(promise(turnId: "r2", n: 0, text: "I'll ask you about the trip tomorrow.",
                                                              saidAt: wed, askedFor: false, calendar: cal), at: noon)
        if case .pass = gate.check(hers, ledger: ledger, now: noon, careEpisode: false).decision {
            Issue.record("hers passed with the day's budget spent")
        }
        let care = gate.check(theirs, ledger: ProactiveLedger(), now: noon, careEpisode: true)
        if case .skip(.careEpisode) = care.decision {} else { Issue.record("theirs not held in care: \(care)") }
    }

    @Test func aTurnTheyAskedInLeavesOneNoteNotAPromiseToo() {
        var book = NotesBook()
        _ = book.add(note("a", at(2027, 3, 4, 10), turn: "t5"))
        let echo = promise(turnId: "t5", n: 0, text: "Okay. I'll ask you tomorrow about the move.",
                                        saidAt: wed, askedFor: true, calendar: cal)
        _ = book.syncPromises([echo])
        #expect(book.notes.map(\.id) == ["a"])
    }

    @Test func theBookRoundTrips() throws {
        var book = NotesBook()
        _ = book.add(note("a", at(2027, 3, 4, 10)))
        #expect(try JSONDecoder().decode(NotesBook.self, from: JSONEncoder().encode(book)) == book)
    }
}
