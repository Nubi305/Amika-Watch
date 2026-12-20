import Foundation
import Testing
@testable import AmikaCore

// Fixed clocks only (R-024); every name and date is made up (D-009).
@Suite("birthdays and our dates: read from what they say, marked once a year")
struct BirthdaysTests {
    let ny = TimeZone(identifier: "America/New_York")!
    var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = ny; return c }
    func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }
    func contact(_ who: String, _ m: Int, _ d: Int) -> DateToRemember {
        DateToRemember(key: "contact-\(who)", who: who, kind: .birthday, month: m, day: d, source: .contacts)
    }
    func heard(_ words: String, _ when: Date, turn: String = "t1") -> [DateToRemember] {
        Birthdays.heard(words, turnId: turn, at: when, calendar: cal)
    }

    @Test func aWrittenDateIsReadWithWhoseItIs() throws {
        let sent = at(2027, 1, 10, 20, 0)
        let mom = try #require(heard("My mom's birthday is March 3rd.", sent).first)
        #expect(mom.who == "your mom" && mom.kind == .birthday && mom.month == 3 && mom.day == 3)
        #expect(mom.source == .told && mom.toldAt == sent && mom.turnId == "t1")
        #expect(mom.words == "My mom's birthday is March 3rd.")
        #expect(heard("Kesh's birthday is on the 14th of July", sent).first?.who == "Kesh")
        #expect(heard("Kesh's birthday is on the 14th of July", sent).first?.month == 7)
        let mine = try #require(heard("my birthday is Sept 9", sent).first)
        #expect(mine.who == "" && mine.month == 9 && mine.day == 9 && mine.key == "told-birthday-you")
        #expect(heard("our anniversary is June 12!", sent).first?.kind == .anniversary)
    }

    @Test func todayAndTomorrowAreReadAgainstTheMessagesOwnTime() throws {
        // said late on Mar 2 (New York), read days later: tomorrow is still Mar 3
        let sent = at(2027, 3, 2, 23, 30)
        let d = try #require(heard("Tomorrow is Pell's birthday", sent).first)
        #expect(d.month == 3 && d.day == 3 && d.who == "Pell")
        #expect(heard("today is my birthday", sent).first.map { [$0.month, $0.day] } == [3, 2])
        #expect(heard("yesterday was Pell's bday", at(2027, 3, 1, 9)).first.map { [$0.month, $0.day] } == [2, 28])
    }

    @Test func notEveryBirthdayMentionIsTheDate() {
        let sent = at(2027, 1, 10, 9)
        #expect(heard("When is Mom's birthday?", sent).isEmpty)
        #expect(heard("Sam's birthday party is on Saturday March 6", sent).isEmpty)
        #expect(heard("I need a gift for Sam's birthday on May 2", sent).isEmpty)
        #expect(heard("the birthday is May 3", sent).isEmpty)  // whose, unsaid
        #expect(heard("dentist on March 3", sent).isEmpty)
        #expect(heard("Sam's birthday is February 30", sent).isEmpty)
        #expect(heard("Sam's birthday is soon", sent).isEmpty)
    }

    @Test func twoDatesInOneMessageAreBothKept() {
        let found = heard("Mom's birthday is April 9. Dad's birthday is October 1.", at(2027, 1, 10, 9))
        #expect(found.map(\.who) == ["Mom", "Dad"])
    }

    @Test func someoneElsesDayRingsTheDayBeforeTheirOwnOnTheDay() throws {
        let now = at(2027, 4, 5, 22)
        let sam = try #require(Birthdays.plan([contact("Sam", 4, 9)], now: now, calendar: cal).first)
        #expect(sam.fireAt == at(2027, 4, 8, 10) && sam.text == "Tomorrow is Sam's birthday.")
        #expect(sam.identifier == Birthdays.identifier("contact-Sam", year: 2027))
        let mine = DateToRemember(key: "told-birthday-you", who: "", kind: .birthday, month: 4, day: 9, source: .told)
        let own = try #require(Birthdays.plan([mine], now: now, calendar: cal).first)
        #expect(own.fireAt == at(2027, 4, 9, 10) && own.text == "Happy birthday!")
        #expect(Birthdays.plan([contact("Sam", 5, 20)], now: now, calendar: cal).isEmpty)  // past the week
    }

    @Test func ourFirstDayIsMarkedFromItsFirstAnniversary() throws {
        let first = Birthdays.firstTalk(at: at(2026, 4, 9, 21), calendar: cal)
        #expect(first.year == 2026 && first.month == 4 && first.day == 9 && first.source == .ours)
        #expect(Birthdays.plan([first], now: at(2026, 4, 9, 22), calendar: cal).isEmpty)  // nothing to mark this year
        let one = try #require(Birthdays.plan([first], now: at(2027, 4, 5), calendar: cal).first)
        #expect(one.text == "A year ago today, we first talked." && one.fireAt == at(2027, 4, 9, 10))
        #expect(Birthdays.line(first, year: 2029) == "3 years ago today, we first talked.")
    }

    @Test func theLeapDayIsMarkedOnTheTwentyEighthInOtherYears() throws {
        let leap = contact("Ode", 2, 29)
        let n = try #require(Birthdays.plan([leap], now: at(2027, 2, 24), calendar: cal).first)
        #expect(n.on == at(2027, 2, 28) && n.fireAt == at(2027, 2, 27, 10))
    }

    @Test func whatTheySaidWinsOverTheirContactsForTheSamePerson() {
        let told = DateToRemember(key: "told-birthday-sam", who: "Sam", kind: .birthday, month: 4, day: 9, source: .told)
        let nudges = Birthdays.plan([contact("Sam", 4, 9), told], now: at(2027, 4, 5), calendar: cal)
        #expect(nudges.map(\.identifier) == [Birthdays.identifier("told-birthday-sam", year: 2027)])
    }

    @Test func eachDateIsMarkedOnceAYear() {
        var book = DatesBook()
        let sam = contact("Sam", 4, 9)
        var pass = book.plan(contacts: [sam], now: at(2027, 4, 5), calendar: cal)
        #expect(pass.book.count == 1 && pass.withdraw.isEmpty)
        book.booked(pass.book[0], at: pass.book[0].fireAt)
        pass = book.plan(contacts: [sam], now: at(2027, 4, 6), calendar: cal)
        #expect(pass.book.isEmpty)  // already booked
        pass = book.plan(contacts: [sam], now: at(2027, 4, 8, 11), calendar: cal)
        #expect(pass.book.isEmpty && book.marked == [Birthdays.identifier("contact-Sam", year: 2027)] && book.booked.isEmpty)
        // next year it comes round again
        let nextYear = book.plan(contacts: [sam], now: at(2028, 4, 3), calendar: cal)
        #expect(nextYear.book.count == 1)
    }

    @Test func aSkipIsMarkedForTheYear() {
        var book = DatesBook()
        let pass = book.plan(contacts: [contact("Sam", 4, 9)], now: at(2027, 4, 5), calendar: cal)
        book.skipped(pass.book[0])
        let again = book.plan(contacts: [contact("Sam", 4, 9)], now: at(2027, 4, 6), calendar: cal)
        #expect(again.book.isEmpty)
    }

    @Test func aNewerTellingReplacesTheOldAndWithdrawsItsLine() {
        var book = DatesBook()
        book.told(heard("Mom's birthday is April 9", at(2027, 1, 2)))
        let pass = book.plan(contacts: [], now: at(2027, 4, 4), calendar: cal)
        book.booked(pass.book[0], at: pass.book[0].fireAt)
        let changed = book.told(heard("actually Mom's birthday is April 10", at(2027, 4, 4, 9), turn: "t2"))
        #expect(changed)
        #expect(book.dates.count == 1 && book.dates[0].day == 10 && book.dates[0].turnId == "t2")
        let again = book.plan(contacts: [], now: at(2027, 4, 4, 10), calendar: cal)
        // same key and year, so the same id: the old line is withdrawn and booked again at the new day's time
        #expect(again.withdraw == [Birthdays.identifier("told-birthday-mom", year: 2027)])
        #expect(again.book.map(\.fireAt) == [at(2027, 4, 9, 10)])
    }

    @Test func forgetTakesItOffTheListAndKeepsAContactGone() {
        var book = DatesBook()
        book.told(heard("Mom's birthday is April 9", at(2027, 1, 2)))
        let sam = contact("Sam", 4, 9)
        let pass = book.plan(contacts: [sam], now: at(2027, 4, 4), calendar: cal)
        for n in pass.book { book.booked(n, at: n.fireAt) }
        #expect(book.shown(contacts: [sam], now: at(2027, 4, 4), calendar: cal).count == 2)
        let goneSam = book.forget("contact-Sam")
        #expect(goneSam == [Birthdays.identifier("contact-Sam", year: 2027)])
        #expect(book.shown(contacts: [sam], now: at(2027, 4, 4), calendar: cal).map(\.who) == ["Mom"])
        let later = book.plan(contacts: [sam], now: at(2027, 4, 5), calendar: cal)
        #expect(later.book.isEmpty)
        let goneMom = book.forget("told-birthday-mom")
        #expect(goneMom == [Birthdays.identifier("told-birthday-mom", year: 2027)])
        #expect(book.forgotten == [Birthdays.hashed("contact-Sam")])  // a told date is simply gone; telling it again brings it back
    }

    @Test func ourFirstDayIsSetOnceAndStaysForgotten() {
        var book = DatesBook()
        let first = book.told([Birthdays.firstTalk(at: at(2026, 4, 9), calendar: cal)])
        let second = book.told([Birthdays.firstTalk(at: at(2026, 5, 1), calendar: cal)])
        #expect(first && !second)
        #expect(book.dates[0].month == 4)
        _ = book.forget(Birthdays.firstTalkKey)
        let third = book.told([Birthdays.firstTalk(at: at(2026, 6, 1), calendar: cal)])
        #expect(!third)
        #expect(book.dates.isEmpty)
    }

    @Test func aLateCrisisFlagDropsWhatThatTurnToldAndItsLines() {
        var book = DatesBook()
        book.told(heard("Mom's birthday is April 9", at(2027, 4, 1), turn: "flagged"))
        book.told(heard("Dad's birthday is April 8", at(2027, 4, 1), turn: "clear"))
        let pass = book.plan(contacts: [], now: at(2027, 4, 4), calendar: cal)
        for n in pass.book { book.booked(n, at: n.fireAt) }
        let dropped = book.dropTurn("flagged")
        #expect(dropped == [Birthdays.identifier("told-birthday-mom", year: 2027)])
        #expect(book.dates.map(\.who) == ["Dad"])
        let none = book.dropTurn("nothing")
        #expect(none.isEmpty)
    }

    @Test func careWithdrawsWhatIsBookedAndAPassAfterItBooksAgain() {
        var book = DatesBook()
        let sam = contact("Sam", 4, 9)
        let pass = book.plan(contacts: [sam], now: at(2027, 4, 4), calendar: cal)
        book.booked(pass.book[0], at: pass.book[0].fireAt)
        let held = book.inCare(now: at(2027, 4, 5))
        #expect(held == [Birthdays.identifier("contact-Sam", year: 2027)])
        let after = book.plan(contacts: [sam], now: at(2027, 4, 6), calendar: cal)
        #expect(after.book.count == 1)
    }

    // review-53 MUST 2: "Tomorrow is Pell's birthday." never rings on the birthday itself
    @Test func aDayBeforeLineIsHeldNoLaterThanTheDayItself() throws {
        let pell = try #require(Birthdays.plan([contact("Pell", 4, 9)], now: at(2027, 4, 5), calendar: cal).first)
        #expect(pell.dayBefore && pell.latest(calendar: cal) == at(2027, 4, 9))
        let mine = DateToRemember(key: "told-birthday-you", who: "", kind: .birthday, month: 4, day: 9, source: .told)
        let own = try #require(Birthdays.plan([mine], now: at(2027, 4, 5), calendar: cal).first)
        #expect(!own.dayBefore && own.latest(calendar: cal) == at(2027, 4, 10))
    }

    @Test func aDayBeforeLineThatNeverRangBecomesTheDaysOwnLine() throws {
        var book = DatesBook()
        let pell = contact("Pell", 4, 9)
        let first = book.plan(contacts: [pell], now: at(2027, 4, 5), calendar: cal)
        #expect(first.book.count == 1)  // the gate held it (the day's 2 spent): not booked
        let onTheDay = book.plan(contacts: [pell], now: at(2027, 4, 8, 11), calendar: cal)
        let today = try #require(onTheDay.book.first)
        #expect(today.text == "Today is Pell's birthday." && today.fireAt == at(2027, 4, 9, 10) && !today.dayBefore)
        #expect(today.identifier == first.book[0].identifier)  // the same id: never both
        // a day-before line the gate skipped is dropped for the year
        var skipped = DatesBook()
        let s1 = skipped.plan(contacts: [pell], now: at(2027, 4, 5), calendar: cal)
        skipped.skipped(s1.book[0])
        let s2 = skipped.plan(contacts: [pell], now: at(2027, 4, 8, 11), calendar: cal)
        #expect(s2.book.isEmpty)
        // after the day's 10 o'clock, nothing more this year
        var late = DatesBook()
        let afterTen = late.plan(contacts: [pell], now: at(2027, 4, 9, 11), calendar: cal)
        #expect(afterTen.book.isEmpty)
    }

    // review-53 MUST 3: Forget leaves no name on the phone (what rang, the gate's record, what they forgot)
    @Test func forgetLeavesNoNameBehind() throws {
        var book = DatesBook()
        book.told(heard("Pell's birthday is April 9", at(2027, 1, 2)))
        let pell = contact("Pell", 6, 1)
        let pass = book.plan(contacts: [pell], now: at(2027, 4, 4), calendar: cal)
        let nudge = try #require(pass.book.first)
        let item = ProactiveItem.birthday(nudge)
        #expect(!item.id.lowercased().contains("pell") && !item.topic.lowercased().contains("pell"))
        var ledger = ProactiveLedger()
        ledger.record(item, now: at(2027, 4, 4))
        book.booked(nudge, at: nudge.fireAt)
        _ = book.plan(contacts: [pell], now: at(2027, 4, 8, 11), calendar: cal)  // it rang: marked
        #expect(book.marked.count == 1)
        _ = book.forget("told-birthday-pell")
        _ = book.forget("contact-Pell")
        let kept = String(decoding: try JSONEncoder().encode(book), as: UTF8.self).lowercased()
        let gate = String(decoding: try JSONEncoder().encode(ledger), as: UTF8.self).lowercased()
        #expect(!kept.contains("pell") && !gate.contains("pell"))
        #expect(book.shown(contacts: [pell], now: at(2027, 4, 8), calendar: cal).isEmpty)  // still forgotten
    }

    @Test func aDateIsCountedInTheDaysTwo() {
        let pass = Birthdays.plan([contact("Sam", 4, 9)], now: at(2027, 4, 5), calendar: cal)
        let item = ProactiveItem.birthday(pass[0])
        #expect(item.kind == .birthday && item.kind.counted && item.kind.heldInCare && !item.recurring)
    }

    @Test func theBookRoundTrips() throws {
        var book = DatesBook()
        book.told(heard("Mom's birthday is April 9", at(2027, 1, 2)))
        let data = try JSONEncoder().encode(book)
        #expect(try JSONDecoder().decode(DatesBook.self, from: data) == book)
    }
}
