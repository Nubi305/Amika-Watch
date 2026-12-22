import Foundation
import Testing
@testable import AmikaCore

// Fixed clocks only (R-024); every habit is made up (D-009).
@Suite("habits: named, checked in on at a fixed time, one tap Done, streaks never scold")
struct HabitsTests {
    let ny = TimeZone(identifier: "America/New_York")!
    var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = ny; return c }
    func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }
    func water(_ book: inout HabitsBook, at now: Date) -> Habit {
        guard case .added(let h) = book.add(Habits.order("new habit: drink water at 9am")!, id: "h1", now: now, turnId: "t1") else {
            fatalError("not added")
        }
        return h
    }

    @Test func aHabitTheyNameIsReadWithItsTime() throws {
        let a = try #require(Habits.order("New habit: drink water at 9am"))
        #expect(a == Habits.Order(name: "drink water", hour: 9, minute: 0, timed: true))
        let b = try #require(Habits.order("help me make a habit of walking 20 minutes every day at 7:30 pm"))
        #expect(b.name == "walking 20 minutes" && b.hour == 19 && b.minute == 30)
        let c = try #require(Habits.order("add a habit: stretch daily"))
        #expect(c == Habits.Order(name: "stretch", hour: Habits.defaultHour, minute: 0, timed: false))
        #expect(Habits.order("start a new habit to read at 21:15")?.hour == 21)
        #expect(Habits.order("Amika, track a habit: floss at 10 pm.")?.name == "floss")
    }

    @Test func notEveryMentionOfAHabitNamesOne() {
        #expect(Habits.order("what habit should I start?") == nil)
        #expect(Habits.order("remind me to drink water at 9am") == nil)
        #expect(Habits.order("my habit of snacking is bad") == nil)
        #expect(Habits.order("new habit: read at 25:00") == nil)
        #expect(Habits.order("new habit: read at 13 pm") == nil)
    }

    @Test func herLinesAreFixedAndNeverNameAMissedDay() {
        let h = Habit(id: "h1", name: "drink water", hour: 9, minute: 0, createdAt: at(2027, 3, 1))
        #expect(Habits.checkIn(h) == "Time for drink water. Tap Done when it's done.")
        #expect(Habits.addedLine(h, timed: true).hasPrefix("Okay. Every day at 9:00 AM I'll check in about drink water."))
        #expect(Habits.time(0, 5) == "12:05 AM" && Habits.time(12, 0) == "12:00 PM" && Habits.time(19, 30) == "7:30 PM")
        for word in ["miss", "forgot", "broke", "failed", "again"] {
            #expect(!Habits.checkIn(h).lowercased().contains(word))
        }
    }

    @Test func checkInsAreBookedForTodayAndTomorrowAtTheirTime() {
        var book = HabitsBook()
        _ = water(&book, at: at(2027, 3, 1, 8))
        let pass = book.plan(now: at(2027, 3, 1, 8), calendar: cal)
        #expect(pass.book.map(\.fireAt) == [at(2027, 3, 1, 9), at(2027, 3, 2, 9)])
        #expect(pass.book.map(\.identifier) == ["amika-habit-h1-2027-03-01", "amika-habit-h1-2027-03-02"])
        #expect(pass.book[0].text == "Time for drink water. Tap Done when it's done.")
        // after 9, today's is past: tomorrow's only
        let later = book.plan(now: at(2027, 3, 1, 10), calendar: cal)
        #expect(later.book.map(\.day) == ["2027-03-02"])
    }

    @Test func doneWithdrawsThatDaysCheckInAndCountsOnce() {
        var book = HabitsBook()
        _ = water(&book, at: at(2027, 3, 1, 7))
        let pass = book.plan(now: at(2027, 3, 1, 7), calendar: cal)
        for n in pass.book { book.booked(n, at: n.fireAt) }
        let gone = book.done("h1", at: at(2027, 3, 1, 8), calendar: cal)
        #expect(gone == ["amika-habit-h1-2027-03-01"])
        let twice = book.done("h1", at: at(2027, 3, 1, 8, 5), calendar: cal)
        #expect(twice.isEmpty && book.habits[0].done == ["2027-03-01"])
        let next = book.plan(now: at(2027, 3, 1, 8, 6), calendar: cal)
        #expect(next.book.isEmpty && next.withdraw.isEmpty)  // tomorrow's is still booked
    }

    @Test func aStreakCountsDaysInARowAndAnOpenTodayDoesNotBreakIt() {
        var h = Habit(id: "h1", name: "walk", hour: 7, minute: 0, createdAt: at(2027, 2, 20),
                      done: ["2027-02-26", "2027-02-27", "2027-02-28"])
        var p = Habits.progress(h, now: at(2027, 3, 1, 6), calendar: cal)
        #expect(p.streak == 3 && !p.doneToday && p.streakText == "3 days in a row")
        h.done.append("2027-03-01")
        p = Habits.progress(h, now: at(2027, 3, 1, 20), calendar: cal)
        #expect(p.streak == 4 && p.doneToday)
        #expect(p.week == [false, false, false, true, true, true, true] && p.weekText == "4 of 7 this week")
    }

    @Test func aMissedDayRestartsTheStreakQuietly() {
        let h = Habit(id: "h1", name: "walk", hour: 7, minute: 0, createdAt: at(2027, 2, 20),
                      done: ["2027-02-26", "2027-02-27"])
        let p = Habits.progress(h, now: at(2027, 3, 1, 9), calendar: cal)
        #expect(p.streak == 0 && p.streakText == "")  // no word about it
        #expect(p.weekCount == 2)
    }

    @Test func theSameNameChangesItsTimeAndEightIsTheMost() {
        var book = HabitsBook()
        _ = water(&book, at: at(2027, 3, 1))
        let again = book.add(Habits.order("new habit: drink water at 10am")!, id: "h2", now: at(2027, 3, 1), turnId: nil)
        #expect(book.habits.count == 1 && book.habits[0].hour == 10)
        if case .added(let h) = again { #expect(h.id == "h1") } else { Issue.record("not retimed") }
        let same = book.add(Habits.order("new habit: Drink water")!, id: "h3", now: at(2027, 3, 1), turnId: nil)
        #expect(same == .already(book.habits[0]))
        for i in 2...Habits.maxHabits {
            _ = book.add(Habits.Order(name: "habit \(i)", hour: 8, minute: 0, timed: true), id: "x\(i)", now: at(2027, 3, 1), turnId: nil)
        }
        let full = book.add(Habits.Order(name: "one more", hour: 8, minute: 0, timed: true), id: "y", now: at(2027, 3, 1), turnId: nil)
        #expect(full == .full && book.habits.count == Habits.maxHabits)
    }

    @Test func removingOrRetimingWithdrawsItsCheckIns() {
        var book = HabitsBook()
        _ = water(&book, at: at(2027, 3, 1, 7))
        for n in book.plan(now: at(2027, 3, 1, 7), calendar: cal).book { book.booked(n, at: n.fireAt) }
        book.retime("h1", hour: 11, minute: 0)
        let moved = book.plan(now: at(2027, 3, 1, 7, 1), calendar: cal)
        #expect(moved.withdraw == ["amika-habit-h1-2027-03-01", "amika-habit-h1-2027-03-02"])
        #expect(moved.book.map(\.fireAt) == [at(2027, 3, 1, 11), at(2027, 3, 2, 11)])
        for n in moved.book { book.booked(n, at: n.fireAt) }
        let gone = book.remove("h1")
        #expect(book.habits.isEmpty && book.booked.isEmpty && gone.count == 2)
    }

    @Test func careAndALateFlagWithdrawWhatIsBooked() {
        var book = HabitsBook()
        _ = water(&book, at: at(2027, 3, 1, 7))
        for n in book.plan(now: at(2027, 3, 1, 7), calendar: cal).book { book.booked(n, at: n.fireAt) }
        let held = book.inCare(now: at(2027, 3, 1, 8))
        #expect(held.count == 2 && book.booked.isEmpty)
        for n in book.plan(now: at(2027, 3, 1, 8), calendar: cal).book { book.booked(n, at: n.fireAt) }
        let dropped = book.dropTurn("t1")
        #expect(dropped.count == 2 && book.habits.isEmpty)
    }

    @Test func aCheckInIsAskedForAndPassesTheGateEveryDay() {
        let h = Habit(id: "h1", name: "walk", hour: 9, minute: 0, createdAt: at(2027, 3, 1))
        let gate = ProactiveGate(quiet: QuietHours(), calendar: cal)
        var ledger = ProactiveLedger()
        var book = HabitsBook()
        _ = book.add(Habits.Order(name: h.name, hour: 9, minute: 0, timed: true), id: "h1", now: at(2027, 3, 1), turnId: nil)
        let pass = book.plan(now: at(2027, 3, 1, 8), calendar: cal)
        for n in pass.book {
            let item = ProactiveItem.habit(n)
            #expect(item.kind == .habit && !item.kind.counted && item.kind.heldInCare)
            let v = gate.check(item, ledger: ledger, now: at(2027, 3, 1, 8), careEpisode: false)
            guard case .pass = v.decision else { Issue.record("held: \(v)"); continue }
            ledger.reserve(item, now: at(2027, 3, 1, 8))
            ledger.commit(item.id)
        }
        // the same words on two days are not a repeat, and neither check-in takes the day's 2
        #expect(ledger.spent(on: at(2027, 3, 1, 12), calendar: cal, now: at(2027, 3, 1, 8)) == 0)
        let inCare = gate.check(.habit(pass.book[0]), ledger: ProactiveLedger(), now: at(2027, 3, 1, 8), careEpisode: true)
        if case .skip(.careEpisode) = inCare.decision {} else { Issue.record("not held in care: \(inCare)") }
    }

    @Test func oneHabitsCheckInNeverReplacesAnothers() {
        let gate = ProactiveGate(quiet: QuietHours(), calendar: cal)
        var ledger = ProactiveLedger()
        let a = HabitNudge(identifier: "amika-habit-a-2027-03-01", habitId: "a", day: "2027-03-01", fireAt: at(2027, 3, 1, 8), text: "Time for walk. Tap Done when it's done.")
        ledger.reserve(.habit(a), now: at(2027, 3, 1, 7))
        ledger.commit(a.identifier)
        let b = HabitNudge(identifier: "amika-habit-b-2027-03-01", habitId: "b", day: "2027-03-01", fireAt: at(2027, 3, 1, 9), text: "Time for read. Tap Done when it's done.")
        let v = gate.check(.habit(b), ledger: ledger, now: at(2027, 3, 1, 9), careEpisode: false)
        #expect(v.replaces.isEmpty)
    }

    @Test func theBookRoundTrips() throws {
        var book = HabitsBook()
        _ = water(&book, at: at(2027, 3, 1))
        _ = book.done("h1", at: at(2027, 3, 1, 10), calendar: cal)
        #expect(try JSONDecoder().decode(HabitsBook.self, from: JSONEncoder().encode(book)) == book)
    }

    @Test func theWatchMessagesTravelAndAnOlderBuildIgnoresThem() {
        let p = HabitProgress(id: "h1", name: "walk", time: "7:00 AM", doneToday: true, streak: 3,
                              week: [false, false, true, false, true, true, true])
        for m in [HabitsMessage.request(id: "r", timestamp: 5), .push(id: "p", timestamp: 6, items: [HabitWristItem(p)]),
                  .done(id: "d", timestamp: 7, habit: "h1")] {
            #expect(WCMessage(dictionary: WCMessage.habits(m).dictionary()) == .habits(m))
        }
        #expect(WCMessage(dictionary: ["type": "habit_done", "id": "d"]) == nil)  // no habit named
        guard case .habits(.push(_, _, let items))? = WCMessage(dictionary: WCMessage.habits(.push(id: "p", timestamp: 6, items: [HabitWristItem(p)])).dictionary()) else {
            Issue.record("no push"); return
        }
        #expect(items.first?.progress == p)
    }

    @Test func doneOnTheNotificationIsRoutedWithoutOpeningTheApp() {
        let info = [HabitNotification.habitKey: "h1"]
        #expect(NotificationRouter.route(category: HabitNotification.category, action: HabitNotification.doneAction, userInfo: info) == .habitDone(habit: "h1"))
        #expect(NotificationRouter.route(category: HabitNotification.category, action: SystemNotificationAction.tap, userInfo: info) == .open(deepLink: "amika://home"))
        #expect(NotificationCatalog.category(HabitNotification.category)?.actions.map(\.opensApp) == [false])
        #expect(ForegroundNotifications.shows(identifier: "amika-habit-h1-2027-03-01", category: HabitNotification.category, thread: ""))
    }
}
