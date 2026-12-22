import Foundation
import Testing
@testable import AmikaCore

// routines, review-66's re-check: MUST A (an alarm the phone will not cancel is never forgotten), SHOULD 1 (a day off
// never leaves its weekday quiet for good), 2 (a late flag on a change takes back the change only), 3 (a routine with no
// nudge is said), 4 (a yes hours later is asked again), 5 (skipping a step holds its alarm). Made-up routines, fixed days.

@MainActor
final class FakeAlarms {
    var book: RoutineBook
    var set: [String: RoutineAlarmSpec] = [:]
    var notes: [String: RoutineAlarmSpec] = [:]
    var refuseCancel = false, refuseBook = false, noAnswer = false, deleting = false
    var deleteDuring = false
    var room = 1000
    var asked: [String] = []
    var strays: [String] = []
    var n = 0
    let cal = RoutineFixture.cal

    init(_ book: RoutineBook) { self.book = book }

    @discardableResult
    func pass(_ now: Date) async -> [String: RoutineAlarmOutcome] {
        await RoutineAlarmPass.run(read: { self.book }, write: { self.book = $0 }, now: now, calendar: cal, phone: RoutineAlarmPhone(
            schedule: { spec, id in
                if self.deleteDuring { self.deleting = true }
                if self.noAnswer { self.set[id] = spec; return .noAnswer }
                if self.refuseBook { return .refused }
                guard self.set.count < self.room else { return .capped }
                self.set[id] = spec
                return .alarm
            },
            notify: { spec, id in self.notes[id] = spec; return true },
            cancel: { b in
                self.asked.append(b.id)
                if b.way == .notification { self.notes[b.id] = nil; return true }
                if self.refuseCancel, self.set[b.id] != nil { return false }
                self.set[b.id] = nil
                return true
            },
            deleting: { self.deleting }, stray: { self.strays.append($0.id) }, newId: { self.n += 1; return "A\(self.n)" }))
    }

    func say(_ text: String, _ now: Date, turn: String = "t") -> String? {
        RoutineDoor.turn(text, flagged: false, held: false, book: &book, id: "n", now: now, turnId: turn, calendar: cal)
    }
}

@Suite("routines, review-66's re-check: the alarms' pass")
@MainActor
struct RoutineAlarmPassTests {
    let cal = RoutineFixture.cal

    static func gym(_ days: [Int] = [2, 4, 6]) -> Routine {
        var r = Routine(id: "gym", name: "Gym", days: days, steps: [RoutineStep(id: "s1", label: "gym", hour: 6, minute: 30)],
                        source: .told, confirmed: true, createdAt: RoutineFixture.date(), turnId: "told")
        r.alarm = RoutineAlarm(hour: 6, minute: 30, turnId: "yes")
        r.alarmOffered = true
        return r
    }

    func phone(_ days: [Int] = [2, 4, 6]) async -> FakeAlarms {
        var b = RoutineBook()
        b.put(Self.gym(days))
        let p = FakeAlarms(b)
        #expect(await p.pass(RoutineFixture.date(0, 5)) == ["gym": .booked])
        #expect(p.set.count == days.count)
        return p
    }

    // MARK: - MUST A

    @Test func aStopThePhoneRefusesIsKeptSaidAndTriedAgain() async {
        let p = await phone(), now = RoutineFixture.date(0, 18), before = p.book
        p.refuseCancel = true
        let said = p.say("stop the 6:30 alarms", now)
        await p.pass(now)
        #expect(p.set.count == 3 && p.book.leaving.count == 3 && p.book.alarmsBooked.isEmpty)
        #expect(p.book.said(said ?? "", before: before)
            == "Your iPhone wouldn't let me cancel the 6:30 alarm yet, so it may still ring. I'll try again each time you open Amika.")
        // asked again, she does not say it is stopped, nor leave it to her hands
        #expect(p.say("stop the 6:30 alarms", now) == RoutineAlarms.stillSetLine(p.book.leaving))
        // another line of hers later says nothing of it
        #expect(p.book.said("No routine today.", before: p.book) == "No routine today.")
        #expect(RoutineAlarms.stillSetNote(p.book.leaving) != nil)
        // kept in the file too, and the next pass that can cancels them
        p.book = try! JSONDecoder().decode(RoutineBook.self, from: JSONEncoder().encode(p.book))
        p.refuseCancel = false
        await p.pass(RoutineFixture.date(1, 9))
        #expect(p.set.isEmpty && p.book.leaving.isEmpty && RoutineAlarms.stillSetNote(p.book.leaving) == nil)
    }

    @Test func aStopThePhoneTakesIsSaidAsItIs() async {
        let p = await phone(), now = RoutineFixture.date(0, 18), before = p.book
        let said = p.say("stop the 6:30 alarms", now)
        await p.pass(now)
        #expect(p.set.isEmpty && p.book.said(said ?? "", before: before) == "Okay. I stopped the 6:30 alarms.")
    }

    @Test func oneStillSetAndWantedAgainIsNotBookedTwice() async {
        let p = await phone(), now = RoutineFixture.date(0, 18)
        p.refuseCancel = true
        p.book.pause("gym", true)
        await p.pass(now)
        p.book.pause("gym", false)
        await p.pass(now)
        #expect(p.set.count == 3 && p.book.alarmsBooked.count == 3 && p.book.leaving.isEmpty)
    }

    @Test func noAnswerIsNeverCountedAsSet() async {
        var b = RoutineBook()
        b.put(Self.gym())
        let p = FakeAlarms(b)
        p.noAnswer = true
        p.refuseCancel = true
        #expect(await p.pass(RoutineFixture.date(0, 5)) == ["gym": .refused])
        #expect(p.book.alarmsBooked.isEmpty && p.book.alarmTrouble == ["gym"])
        (p.noAnswer, p.refuseCancel) = (false, false)
        #expect(await p.pass(RoutineFixture.date(0, 5)) == ["gym": .booked])
        #expect(p.set.count == 3 && p.book.leaving.isEmpty && Set(p.set.keys) == Set(p.book.alarmsBooked.map(\.id)))
    }

    @Test func deleteAllKeepsOnlyTheIdsOfWhatThePhoneKept() async throws {
        let p = await phone()
        let kept = p.book.alarmsBooked
        p.book = RoutineBook()
        p.book.keepAfterDeleteAll(kept)
        p.book.keepAfterDeleteAll(kept)
        #expect(p.book.leaving.count == 3)
        let file = String(decoding: try JSONEncoder().encode(p.book), as: UTF8.self)
        #expect(!file.contains("gym") && !file.contains("30"))
        #expect(!(RoutineAlarms.stillSetNote(p.book.leaving) ?? "").contains("12am"))
        await p.pass(RoutineFixture.date(0, 9))
        #expect(p.set.isEmpty && p.book.leaving.isEmpty)
    }

    @Test func aBookFromAFileNeverLosesWhatRingsHere() async {
        let p = await phone()  // three alarms ring here
        let here = Set(p.set.keys)
        var file = RoutineBook()
        file.put(Self.gym([2, 7]))
        file.alarmBooked(RoutineAlarmSpec(routineId: "gym", weekday: 7, hour: 6, minute: 30), id: "other-phone", way: .alarm)
        p.book = p.book.replaced(by: file)
        await p.pass(RoutineFixture.date(0, 5))
        #expect(Set(p.set.values.map(\.weekday)) == [2, 7] && p.set.count == 2)  // Monday's kept as it was, Saturday's booked here
        #expect(here.intersection(p.set.keys).count == 1)
        #expect(p.book.leaving.isEmpty)
    }

    @Test func oneBookedAsDeleteAllBeganIsCancelledOrKeptToCancel() async {
        for refuse in [false, true] {
            var b = RoutineBook()
            b.put(Self.gym())
            let p = FakeAlarms(b)
            (p.deleteDuring, p.refuseCancel) = (true, refuse)
            await p.pass(RoutineFixture.date(0, 5))
            #expect(p.n == 1 && p.strays == (refuse ? ["A1"] : []) && p.set.count == (refuse ? 1 : 0))
        }
    }

    // MARK: - SHOULD 1

    @Test func aDayOffWithTheAppNeverOpenedAgainRingsForWeeksAndSaysWhichIsTheLast() async {
        let p = await phone(), now = RoutineFixture.date(1, 18)
        _ = p.say("I'm off tomorrow", now)
        await p.pass(now)
        let wednesdays = p.set.values.filter { $0.weekday == 4 }.compactMap(\.once).sorted()
        #expect(wednesdays == ["2027-03-10", "2027-03-17", "2027-03-24", "2027-03-31"])
        #expect(p.notes.values.map(\.once) == ["2027-03-31"])
        #expect(!p.book.alarmIsNotification("gym"))  // the word with the last one is no alarm
        // opened a week later: weekly again, nothing else left
        await p.pass(RoutineFixture.date(9, 12))
        #expect(p.set.values.filter { $0.weekday == 4 }.map(\.once) == [nil] && p.notes.isEmpty && p.set.count == 3)
    }

    @Test func aRefusedWeeklyBookingLeavesTheStandInsRinging() async {
        let p = await phone(), now = RoutineFixture.date(1, 18)
        _ = p.say("I'm off tomorrow", now)
        await p.pass(now)
        p.refuseBook = true
        #expect(await p.pass(RoutineFixture.date(2, 12)) == ["gym": .refused])
        #expect(p.set.values.filter { $0.weekday == 4 }.count == 4 && p.book.alarmTrouble == ["gym"])
    }

    @Test func noRoomForTheWeeklyOneTakesAStandInsPlace() async {
        let p = await phone(), now = RoutineFixture.date(1, 18)
        _ = p.say("I'm off tomorrow", now)
        await p.pass(now)
        p.room = p.set.count
        #expect(await p.pass(RoutineFixture.date(2, 12)) == ["gym": .booked])
        #expect(p.set.values.filter { $0.weekday == 4 }.map(\.once) == [nil] && p.notes.isEmpty)
    }

    // MARK: - SHOULD 2

    @Test func aLateFlagOnAChangeTakesBackTheChangeOnly() async {
        for flagged in ["ask", "keep"] {
            let p = await phone(), now = RoutineFixture.date(0, 18)
            _ = p.say("I'm switching the gym to Tuesday and Thursday evenings at 7", now, turn: "ask")
            _ = p.say("yes", now, turn: "keep")
            await p.pass(now)
            #expect(p.book.routines[0].days == [3, 5] && p.set.isEmpty)
            #expect(p.book.dropTurn(flagged).isEmpty)
            await p.pass(now)
            #expect(p.book.routines[0].days == [2, 4, 6] && p.book.routines[0].start?.hour == 6)
            #expect(p.set.count == 3, "its alarm rings again")
        }
        let p = await phone(), now = RoutineFixture.date(0, 18)
        _ = p.say("I'm switching the gym to Tuesday and Thursday evenings at 7", now, turn: "ask")
        _ = p.say("yes", now, turn: "keep")
        #expect(p.book.dropTurn("told") == ["gym"], "told on the flagged turn: all of it goes")
    }

    @Test func anAlarmApprovedOnAFlaggedTurnDoesNotComeBackWithTheOldTimes() async {
        let p = await phone(), now = RoutineFixture.date(0, 18)
        _ = p.say("I'm switching the gym to Tuesday and Thursday evenings at 7", now, turn: "ask")
        _ = p.say("yes", now, turn: "keep")
        _ = p.book.dropTurn("yes")
        #expect(p.book.routines[0].days == [3, 5])
        _ = p.book.dropTurn("ask")
        #expect(p.book.routines[0].days == [2, 4, 6] && p.book.routines[0].alarm == nil)
    }

    @Test func oneThingLetGoOnAFlaggedYesComesBack() async {
        let p = await phone(Routines.everyDay)
        for day in 0..<3 { _ = p.say("skip the gym today", RoutineFixture.date(day, 5)) }
        #expect(p.say("yes", RoutineFixture.date(2, 5), turn: "bye") == "Okay. I let gym go." && p.book.routines.isEmpty)
        #expect(p.book.dropTurn("bye").isEmpty && p.book.routines.map(\.id) == ["gym"])
        // days later there is nothing left of it to bring back
        for day in 0..<3 { _ = p.say("skip the gym today", RoutineFixture.date(day, 5)) }
        _ = p.say("yes", RoutineFixture.date(2, 5), turn: "bye2")
        await p.pass(RoutineFixture.date(5, 5))
        _ = p.book.dropTurn("bye2")
        #expect(p.book.routines.isEmpty)
    }

    // MARK: - SHOULD 3, 4 and 5

    @Test func aRoutineWithNoNudgeIsSaidWhenItIsKept() {
        let quiet = QuietHours()  // 23:00 to 7:00
        func keep(_ told: String) -> String {
            var b = RoutineBook()
            _ = RoutineDoor.turn(told, flagged: false, held: false, book: &b, id: "g", now: RoutineFixture.date(0, 9), turnId: "t", calendar: cal, quiet: quiet)
            return RoutineDoor.turn("yes", flagged: false, held: false, book: &b, id: "g", now: RoutineFixture.date(0, 9), turnId: "t", calendar: cal, quiet: quiet) ?? ""
        }
        #expect(keep("I go to the gym on Mondays at 6:30") == "Kept. Gym on Mondays at 6:30. A nudge before it would fall in your quiet hours, "
            + "so I won't send one. Want me to set a 6:30 alarm on Mondays?")
        #expect(!keep("I go to the gym on Mondays at 6pm").contains("nudge"))
        #expect(keep("weekdays I'm up at 8, then shower").contains("too soon after the start for a nudge"))
        #expect(!keep("weekdays I'm up at 8, shower, then run at 9").contains("nudge"))
        #expect(RoutineNext.noNudgeLine(Self.gym(), quiet: quiet, calendar: cal) == nil)  // its alarm rings
    }

    @Test func aYesHoursLaterIsAskedAgain() {
        var b = RoutineBook()
        func say(_ t: String, _ hour: Int, _ minute: Int = 0) -> String? {
            RoutineDoor.turn(t, flagged: false, held: false, book: &b, id: "g", now: RoutineFixture.date(0, hour, minute), turnId: "t", calendar: cal)
        }
        let asked = say("I go to the gym on Mondays at 6pm", 9)
        #expect(say("yes", 12) == asked && b.routines.isEmpty)
        #expect(say("yes", 12, 5)?.hasPrefix("Kept. Gym on Mondays at 6pm.") == true && b.routines.count == 1)
        let changed = say("I moved the gym to 7pm", 13)
        #expect(changed == "Gym on Mondays at 7pm instead of at 6pm. Keep it?")
        #expect(say("yes", 17) == changed && b.routines[0].start?.hour == 18)
    }

    @Test func skippingItTomorrowHoldsItsAlarm() async {
        let p = await phone(), now = RoutineFixture.date(1, 18)  // Tuesday: gym on Wednesday
        #expect(RoutineDoor.cancels("skipping the gym tomorrow", book: p.book, now: now, calendar: cal))
        #expect(p.say("skipping the gym tomorrow", now) == "Okay, no gym tomorrow. Its alarm skips it too.")
        await p.pass(now)
        #expect(!p.set.values.contains { $0.weekday == 4 && $0.once == nil })
        #expect(p.say("skipping the gym tomorrow", RoutineFixture.date(0, 18)) == "Gym isn't on tomorrow anyway.")  // Monday
    }

    /// The gym is one step of a morning, and the alarm rings for it: skipping it holds the alarm. Skipping the run does not.
    @Test func skippingTheStepTheAlarmRingsForHoldsIt() async {
        var b = RoutineBook()
        var r = Routine(id: "m", name: "Morning routine", days: Routines.weekdays,
                        steps: [RoutineStep(id: "s1", label: "gym", hour: 6, minute: 30), RoutineStep(id: "s2", label: "shower")],
                        source: .told, confirmed: true, createdAt: RoutineFixture.date(), turnId: "t")
        r.alarm = RoutineAlarm(hour: 6, minute: 30, turnId: "y")
        b.put(r)
        let p = FakeAlarms(b), now = RoutineFixture.date(1, 18)
        await p.pass(now)
        #expect(p.say("skipping the shower tomorrow", now) == "Okay, no shower tomorrow.")
        await p.pass(now)
        #expect(p.set.values.filter { $0.once == nil }.count == 5)
        #expect(p.say("skipping the gym tomorrow", now) == "Okay, no gym tomorrow. Its alarm skips it too.")
        await p.pass(now)
        #expect(p.set.values.filter { $0.once == nil }.map(\.weekday).sorted() == [2, 3, 5, 6])
    }
}

@Suite("routines, review-66's re-check: an unmatched change")
struct RoutineWhichTests {
    let cal = RoutineFixture.cal

    static func book() -> RoutineBook {
        var b = RoutineBook()
        for (name, day, hour) in [("Call my aunt", 1, 17), ("Piano", 7, 10)] {
            b.put(Routine(id: name, name: name, days: [day], steps: [RoutineStep(id: "s1", label: name.lowercased(), hour: hour, minute: 0)],
                          source: .told, confirmed: true, createdAt: RoutineFixture.date(), turnId: "t0"))
        }
        return b
    }

    func say(_ text: String, _ b: inout RoutineBook, minute: Int = 0) -> String? {
        RoutineDoor.turn(text, flagged: false, held: false, book: &b, id: "n", now: RoutineFixture.date(0, 18, minute), turnId: "t1", calendar: cal)
    }

    @Test func theSameThingInOtherWordsIsTheSameThing() {
        var b = Self.book()
        #expect(say("the call to my aunt is on Saturdays at 5pm now", &b)
            == "Call your aunt on Saturdays at 5pm instead of Sundays. Keep it?")
        _ = say("yes", &b)
        #expect(b.routines.count == 2 && b.routines[0].days == [7])
    }

    @Test func oneSheCannotNameIsAskedAndNeverKept() {
        for text in ["pottery is on Tuesdays at 7 now", "pottery has moved to Tuesdays at 7", "I'm moving pottery to Tuesdays at 7",
                     "I phone my aunt on Tuesdays at 7 now"] {
            var b = Self.book()
            #expect(say(text, &b) == "Which one changed: call your aunt or piano?", "\(text)")
            #expect(b.draft == nil && b.routines.count == 2)
            #expect(say("the piano", &b, minute: 1)?.hasPrefix("Piano on Tuesdays at 7") == true, "\(text)")
        }
        var b = Self.book()
        _ = say("pottery is on Tuesdays at 7pm now", &b)
        #expect(say("never mind", &b) == nil && b.which == nil && say("the piano", &b) == nil)
        _ = say("pottery is on Tuesdays at 7pm now", &b)
        #expect(say("the piano", &b, minute: 30) == nil)  // too late to be the answer
        _ = b.remove("Piano")
        #expect(say("pottery is on Tuesdays at 7pm now", &b) == "Do you mean call your aunt?")
        #expect(say("yes", &b)?.hasPrefix("Call your aunt on Tuesdays at 7pm") == true)
        var none = RoutineBook()
        #expect(say("pottery is on Tuesdays at 7pm now", &none) == nil && none.draft == nil)
    }
}

@Suite("routines, review-66's re-check: whose clause it is")
struct RoutineClauseTests {
    /// The sentences review-66 found, and their kind.
    @Test func neverReadAsTheirs() {
        for text in ["I tried getting up at 5 every day and it nearly killed me",
                     "every morning my wife is up at 6, makes coffee, then walks the dog",
                     "weekdays at 9 is our standup, ugh",
                     "the call to my aunt is on Saturdays at 5pm now",
                     "every morning at 6 I swim, or did until my knee went",
                     "I wake up at 3 every night, then read",
                     "every day at 4 I get tired, then coffee",
                     "every weekday I'm up at 6, my wife leaves at 7, then coffee"] {
            #expect(RoutineTold.parse(text) == nil, "\(text)")
        }
    }

    @Test func aRemarkOrSomeoneElseWithNoTimeIsLeftOut() throws {
        for (text, steps) in [("weekdays I'm up at 6, shower, then run, it's exhausting", ["get up", "shower", "run"]),
                              ("weekdays I'm up at 6, my wife makes coffee, then I walk the dog", ["get up", "walk the dog"]),
                              ("At 8 every morning I give my mum a call", ["give my mum a call"]),
                              ("Mondays at noon I have lunch with my dad", ["have lunch with my dad"]),
                              ("every Tuesday I swim at 7am without fail", ["swim"])] {
            #expect(try #require(RoutineTold.parse(text), "\(text)").steps.map(\.label) == steps)
        }
    }

    @Test func everyPatternCompiles() {
        _ = RoutineClause.read("my wife makes coffee")
        _ = RoutineTold.parse("weekdays I'm up at 6, then run")
        #expect(PyRe.failures.isEmpty)
    }
}
