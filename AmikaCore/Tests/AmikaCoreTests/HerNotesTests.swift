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

    @Test func sheSaidSheWouldInHerReply() {
        let found = HerNotes.promised("That sounds hard. I'll ask you tomorrow how the talk with Kesh went. Rest now.", at: wed, calendar: cal)
        #expect(found.count == 1 && found[0].about == "how the talk with Kesh went" && found[0].at == at(2027, 3, 4, 10))
        let later = HerNotes.promised("Let's come back to the trip plan later.", at: wed, calendar: cal)
        #expect(later.first?.about == "the trip plan" && later.first?.at == at(2027, 3, 3, 23))
        #expect(HerNotes.promised("I'll ask you about it.", at: wed, calendar: cal).isEmpty)  // no time named
        #expect(HerNotes.promised("Sure, here's a recipe.", at: wed, calendar: cal).isEmpty)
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
        #expect(HerNotes.line(promised) == "I said I'd come back to this: the move.")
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

    @Test func aNoteIsCountedInTheDaysTwoAndHeldInCare() {
        let item = ProactiveItem.herNote(note("a", at(2027, 3, 4, 10)), at: at(2027, 3, 4, 10))
        #expect(item.kind == .herNote && item.kind.counted && item.kind.heldInCare && !item.recurring)
        let gate = ProactiveGate(quiet: QuietHours(), calendar: cal)
        let v = gate.check(item, ledger: ProactiveLedger(), now: wed, careEpisode: true)
        if case .skip(.careEpisode) = v.decision {} else { Issue.record("not held in care: \(v)") }
    }

    @Test func theBookRoundTrips() throws {
        var book = NotesBook()
        _ = book.add(note("a", at(2027, 3, 4, 10)))
        #expect(try JSONDecoder().decode(NotesBook.self, from: JSONEncoder().encode(book)) == book)
    }
}
