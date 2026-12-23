import Foundation
import Testing
@testable import AmikaCore

// The one proactive gate (research idea #4). Every clock is fixed; the default quiet hours are 23:00-07:00. All text is
// made up.

private func zone(_ id: String) -> Calendar {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: id)!
    return c
}

@Suite("proactive gate: one gate for everything she says first")
struct ProactiveGateTests {
    let ny = newYork()

    func gate(_ cal: Calendar, budget: Int = ProactiveGate.dailyBudget) -> ProactiveGate {
        ProactiveGate(quiet: QuietHours(), calendar: cal, budget: budget)
    }

    func item(_ id: String, _ kind: ProactiveKind = .morning, at: Date, topic: String? = nil, text: String? = nil,
              recurring: Bool = false, need: ProactiveNeed = .normal) -> ProactiveItem {
        ProactiveItem(id: id, kind: kind, topic: topic ?? id, text: text ?? "made-up line \(id)", at: at, recurring: recurring, need: need)
    }

    // MARK: the quiet window

    @Test func theWindowIsStartInclusiveEndExclusiveOvernight() {
        let g = gate(ny)
        let now = at(2027, 3, 1, 12, 0, ny)
        #expect(g.check(item("a", at: at(2027, 3, 1, 22, 59, ny)), ledger: .init(), now: now, careEpisode: false).passes)
        #expect(g.check(item("a", at: at(2027, 3, 1, 23, 0, ny)), ledger: .init(), now: now, careEpisode: false).reason == .quietHours)
        #expect(g.check(item("a", at: at(2027, 3, 2, 3, 0, ny)), ledger: .init(), now: now, careEpisode: false).reason == .quietHours)
        #expect(g.check(item("a", at: at(2027, 3, 2, 7, 0, ny)), ledger: .init(), now: now, careEpisode: false).passes)
    }

    @Test func aOneShotWaitsAndARecurringOneIsSkipped() {
        let g = gate(ny)
        let now = at(2027, 3, 1, 12, 0, ny)
        let late = at(2027, 3, 1, 23, 30, ny)
        #expect(g.check(item("a", at: late), ledger: .init(), now: now, careEpisode: false).decision
                == .wait(until: at(2027, 3, 2, 7, 0, ny), reason: .quietHours))
        #expect(g.check(item("a", .recap, at: late, recurring: true), ledger: .init(), now: now, careEpisode: false).decision
                == .skip(.quietHours))
    }

    @Test func theWindowEndHoldsAcrossBothClockChanges() {
        // New York: clocks go forward 2027-03-14 02:00 and back 2027-11-07 02:00. The window ends 07:00 local either way.
        let g = gate(ny)
        let spring = g.check(item("a", at: at(2027, 3, 13, 23, 30, ny)), ledger: .init(), now: at(2027, 3, 13, 12, 0, ny), careEpisode: false)
        #expect(spring.decision == .wait(until: at(2027, 3, 14, 7, 0, ny), reason: .quietHours))
        let fall = g.check(item("a", at: at(2027, 11, 6, 23, 30, ny)), ledger: .init(), now: at(2027, 11, 6, 12, 0, ny), careEpisode: false)
        #expect(fall.decision == .wait(until: at(2027, 11, 7, 7, 0, ny), reason: .quietHours))
        // 7.5 h of wall clock, but 6.5 h and 8.5 h of real time: the gate reads the wall clock
        if case .wait(let s, _) = spring.decision { #expect(s.timeIntervalSince(at(2027, 3, 13, 23, 30, ny)) == 6.5 * 3600) }
        if case .wait(let f, _) = fall.decision { #expect(f.timeIntervalSince(at(2027, 11, 6, 23, 30, ny)) == 8.5 * 3600) }
    }

    @Test func aWindowThatEndsInTheSkippedHourEndsAtTheNextRealMinute() {
        var g = gate(ny)
        g.quiet = QuietHours(start: ClockTime(hour: 23, minute: 0), end: ClockTime(hour: 2, minute: 30))
        let v = g.check(item("a", at: at(2027, 3, 14, 1, 0, ny)), ledger: .init(), now: at(2027, 3, 13, 12, 0, ny), careEpisode: false)
        guard case .wait(let until, .quietHours) = v.decision else { Issue.record("not held: \(v)"); return }
        #expect(until > at(2027, 3, 14, 1, 0, ny))
        #expect(!g.quiet.contains(until, calendar: ny))
        #expect(until.timeIntervalSince(at(2027, 3, 14, 1, 0, ny)) <= 3600)
    }

    // MARK: the budget, by the local day

    @Test func theBudgetIsCountedByTheLocalDayNotUTC() {
        // Omi counted by UTC: a Los Angeles evening spans two UTC days, so its budget let lines through twice. Here an
        // evening of tries in Los Angeles (UTC-8) passes 2 and holds the rest.
        let la = zone("America/Los_Angeles")
        let g = gate(la)
        var ledger = ProactiveLedger()
        var passed = 0
        for (i, hour) in [8, 12, 15, 16, 17, 18, 19, 20, 21, 22].enumerated() {
            let try_ = item("t\(i)", .followUp, at: at(2027, 5, 4, hour, 0, la), topic: "topic\(i)")
            let v = g.check(try_, ledger: ledger, now: at(2027, 5, 4, 7, 0, la), careEpisode: false)
            if v.passes { passed += 1; ledger.record(try_, now: at(2027, 5, 4, 7, 0, la)) } else { #expect(v.reason == .budget) }
        }
        #expect(passed == 2)
        // the UTC day changed at 16:00 Los Angeles; counting by UTC would have let a third through then
        let utc = zone("UTC")
        #expect(HourlyMute.dayKey(at(2027, 5, 4, 15, 0, la), calendar: utc) != HourlyMute.dayKey(at(2027, 5, 4, 17, 0, la), calendar: utc))
        // the next local morning has room again
        #expect(g.check(item("n", .followUp, at: at(2027, 5, 5, 9, 0, la), topic: "next"), ledger: ledger, now: at(2027, 5, 4, 7, 0, la),
                        careEpisode: false).passes)
    }

    @Test func overBudgetAOneShotWaitsForTheNextDay() {
        let g = gate(ny, budget: 1)
        var ledger = ProactiveLedger()
        ledger.record(item("m", at: at(2027, 3, 1, 8, 0, ny)), now: at(2027, 3, 1, 7, 0, ny))
        let v = g.check(item("f", .followUp, at: at(2027, 3, 1, 18, 10, ny)), ledger: ledger, now: at(2027, 3, 1, 12, 0, ny), careEpisode: false)
        #expect(v.decision == .wait(until: at(2027, 3, 2, 0, 0, ny), reason: .budget))
    }

    @Test func aLeaveNudgeIsNotCountedButIsQuiet() {
        let g = gate(ny, budget: 1)
        var ledger = ProactiveLedger()
        ledger.record(item("m", at: at(2027, 3, 1, 8, 0, ny)), now: at(2027, 3, 1, 7, 0, ny))
        let leave = item("l", .leave, at: at(2027, 3, 1, 14, 50, ny), need: .timely)
        #expect(g.check(leave, ledger: ledger, now: at(2027, 3, 1, 12, 0, ny), careEpisode: false).decision
                == .pass(at: at(2027, 3, 1, 14, 50, ny), interruption: .timeSensitive, voice: true))
        let night = item("l2", .leave, at: at(2027, 3, 1, 23, 40, ny), need: .timely)
        #expect(g.check(night, ledger: ledger, now: at(2027, 3, 1, 12, 0, ny), careEpisode: false).reason == .quietHours)
        // Review 52, MUST 2: in a care episode a leave nudge is held (an extra, D-65701); outside it, it passes (above)
        #expect(g.check(leave, ledger: ledger, now: at(2027, 3, 1, 12, 0, ny), careEpisode: true).reason == .careEpisode)
    }

    // MARK: the day's room (awake-2)

    /// The lead, 2026-12-23: a made-up day carried 8 of her lines, 4 counted and 4 not. A line they asked for (a
    /// habit's check-in, a leave nudge) is never held by the budget, and it takes room in its day.
    @Test func whatTheyAskedForTakesRoomFromHerOwnLines() {
        let g = gate(ny, budget: 4)
        var ledger = ProactiveLedger()
        let now = at(2027, 3, 1, 7, 30, ny)
        for (i, hour) in [9, 12, 15].enumerated() {
            ledger.record(item("h\(i)", .habit, at: at(2027, 3, 1, hour, 0, ny), need: .normal), now: now)
        }
        // three asked-for lines today: one counted line still passes, a second is held for the day
        let first = item("n1", .herNote, at: at(2027, 3, 1, 10, 0, ny))
        #expect(g.check(first, ledger: ledger, now: now, careEpisode: false).passes)
        ledger.record(first, now: now)
        #expect(g.check(item("n2", .followUp, at: at(2027, 3, 1, 18, 0, ny)), ledger: ledger, now: now, careEpisode: false).reason == .budget)
        // the day after has its own room
        #expect(g.check(item("n2", .followUp, at: at(2027, 3, 2, 18, 0, ny)), ledger: ledger, now: now, careEpisode: false).passes)
        // what they asked for is never held by it, however full the day
        #expect(g.check(item("h9", .habit, at: at(2027, 3, 1, 20, 0, ny)), ledger: ledger, now: now, careEpisode: false).passes)
        let leave = item("l9", .leave, at: at(2027, 3, 1, 16, 0, ny), need: .timely)
        #expect(g.check(leave, ledger: ledger, now: now, careEpisode: false).passes)
        // the check-in takes no place from another line (R-2200)
        var care = ProactiveLedger()
        for i in 0..<3 { care.record(item("m\(i)", .herNote, at: at(2027, 3, 1, 9 + i, 0, ny)), now: now) }
        care.record(item("c", .checkIn, at: at(2027, 3, 1, 8, 0, ny)), now: now)
        #expect(g.check(item("m3", .followUp, at: at(2027, 3, 1, 18, 0, ny)), ledger: care, now: now, careEpisode: false).passes)
        #expect(!ProactiveKind.checkIn.takesRoom && ProactiveKind.habit.takesRoom && ProactiveKind.leave.takesRoom)
    }

    @Test func herOwnLinesStillToRingGiveWayToOneTheyAskedFor() {
        let g = gate(ny, budget: 4)
        var ledger = ProactiveLedger()
        let booked = at(2027, 3, 1, 7, 30, ny)
        // four of her own for today: one has rung by 13:00, three are still to ring
        for (i, hour) in [9, 14, 17, 19].enumerated() {
            ledger.record(item("n\(i)", [.herNote, .followUp, .birthday, .howItWent][i], at: at(2027, 3, 1, hour, 0, ny)), now: booked)
        }
        let now = at(2027, 3, 1, 13, 0, ny)
        let leave = item("l1", .leave, at: at(2027, 3, 1, 15, 0, ny), need: .timely)
        let verdict = g.check(leave, ledger: ledger, now: now, careEpisode: false)
        #expect(verdict.passes && verdict.replaces == ["n3"], "the latest of hers still to ring gives way: \(verdict.replaces)")
        // one that has rung cannot be taken back: with all four rung, nothing gives way and the nudge still rings
        let late = g.check(item("l2", .leave, at: at(2027, 3, 1, 21, 0, ny), need: .timely), ledger: ledger,
                           now: at(2027, 3, 1, 20, 0, ny), careEpisode: false)
        #expect(late.passes && late.replaces.isEmpty)
        // under the budget nothing gives way
        var light = ProactiveLedger()
        light.record(item("n0", .herNote, at: at(2027, 3, 1, 14, 0, ny)), now: booked)
        #expect(g.check(leave, ledger: light, now: now, careEpisode: false).replaces.isEmpty)
        // a line of another day never gives way
        var other = ledger
        other.record(item("t1", .herNote, at: at(2027, 3, 2, 9, 0, ny)), now: booked)
        #expect(g.check(leave, ledger: other, now: now, careEpisode: false).replaces == ["n3"])
    }

    // MARK: repeats

    /// awake-2: a weekly event keeps its title and its hour, so its leave nudge says the same words each week. It
    /// repeats by design, as a habit's check-in does: last week's ring does not make this week's a duplicate
    /// (the traffic a little heavier, it rings a few minutes earlier: inside the week's repeat window).
    @Test func aWeeklyEventsLeaveNudgeIsNotADuplicateOfLastWeeks() {
        let g = gate(ny)
        var ledger = ProactiveLedger()
        let words = "Leave in 10 to be at \"made-up choir\" by 6."
        ledger.record(item("l1", .leave, at: at(2027, 3, 1, 17, 20, ny), topic: "choir", text: words, need: .timely),
                      now: at(2027, 3, 1, 16, 0, ny))
        let next = item("l2", .leave, at: at(2027, 3, 8, 17, 15, ny), topic: "choir", text: words, need: .timely)
        #expect(g.check(next, ledger: ledger, now: at(2027, 3, 8, 16, 0, ny), careEpisode: false).passes)
        #expect(ProactiveKind.leave.repeatsByDesign && !ProactiveKind.leave.counted)
        // the guard still bites for a kind that does not repeat by design
        let note = item("n2", .howItWent, at: at(2027, 3, 8, 17, 15, ny), topic: "choir", text: words)
        #expect(g.check(note, ledger: ledger, now: at(2027, 3, 8, 16, 0, ny), careEpisode: false).decision == .skip(.duplicate))
    }

    @Test func theSameWordsAreNeverSaidTwice() {
        let g = gate(ny)
        var ledger = ProactiveLedger()
        ledger.record(item("a", at: at(2027, 3, 1, 8, 0, ny), text: "Did you get milk?"), now: at(2027, 3, 1, 7, 0, ny))
        let again = item("b", .howItWent, at: at(2027, 3, 3, 18, 10, ny), topic: "other", text: "did you get MILK")
        #expect(g.check(again, ledger: ledger, now: at(2027, 3, 3, 12, 0, ny), careEpisode: false).decision == .skip(.duplicate))
        #expect(g.check(item("c", at: at(2027, 3, 3, 18, 10, ny), topic: "other", text: "Did you get bread?"), ledger: ledger,
                        now: at(2027, 3, 3, 12, 0, ny), careEpisode: false).passes)
    }

    @Test func aTopicCoolsDown() {
        let g = gate(ny, budget: 9)
        var ledger = ProactiveLedger()
        ledger.record(item("a", at: at(2027, 3, 1, 9, 0, ny), topic: "remind:b1"), now: at(2027, 3, 1, 8, 0, ny))
        let soon = item("b", .followUp, at: at(2027, 3, 1, 11, 0, ny), topic: "remind:b1")
        #expect(g.check(soon, ledger: ledger, now: at(2027, 3, 1, 10, 0, ny), careEpisode: false).decision
                == .wait(until: at(2027, 3, 1, 13, 0, ny), reason: .cooldown))
        #expect(g.check(item("c", at: at(2027, 3, 1, 13, 0, ny), topic: "remind:b1"), ledger: ledger, now: at(2027, 3, 1, 10, 0, ny),
                        careEpisode: false).passes)
    }

    // MARK: care, snooze, presence, replacing, the level

    @Test func aCareEpisodeHoldsHerLinesButNeverTheCheckIn() {
        let g = gate(ny)
        let now = at(2027, 3, 1, 12, 0, ny)
        #expect(g.check(item("a", at: at(2027, 3, 1, 18, 0, ny)), ledger: .init(), now: now, careEpisode: true).decision == .skip(.careEpisode))
        // R-2200: the check-in passes in the episode, in quiet hours, snoozed and over budget
        var ledger = ProactiveLedger()
        ledger.snoozedUntil = at(2027, 3, 2, 12, 0, ny)
        for h in [8, 9, 10] { ledger.record(item("x\(h)", at: at(2027, 3, 2, h, 0, ny)), now: now) }
        let checkIn = item("c", .checkIn, at: at(2027, 3, 2, 7, 10, ny), text: SpeaksFirstCheckIn.text)
        #expect(g.check(checkIn, ledger: ledger, now: now, careEpisode: true).passes)
        #expect(g.check(item("c2", .checkIn, at: at(2027, 3, 1, 23, 30, ny)), ledger: ledger, now: now, careEpisode: true).passes)
    }

    @Test func aSnoozeHoldsUntilItEnds() {
        let g = gate(ny)
        var ledger = ProactiveLedger()
        let now = at(2027, 3, 1, 12, 0, ny)
        ledger.snoozedUntil = g.snoozeEnd(.until9, now: now)
        #expect(ledger.snoozedUntil == at(2027, 3, 2, 9, 0, ny))
        #expect(g.check(item("a", at: at(2027, 3, 1, 18, 0, ny)), ledger: ledger, now: now, careEpisode: false).decision
                == .wait(until: at(2027, 3, 2, 9, 0, ny), reason: .snoozed))
        #expect(g.check(item("r", .recap, at: at(2027, 3, 1, 18, 0, ny), recurring: true), ledger: ledger, now: now, careEpisode: false).decision
                == .skip(.snoozed))
        #expect(g.snoozeEnd(.hours4, now: now) == at(2027, 3, 1, 16, 0, ny))
    }

    @Test func aCallOrCarPlayKeepsTheCardAndSilencesHerVoice() {
        let g = gate(ny)
        let now = at(2027, 3, 1, 12, 0, ny)
        let v = g.check(item("a", at: at(2027, 3, 1, 12, 5, ny)), ledger: .init(), now: now, careEpisode: false,
                        presence: ProactivePresence(onCall: true))
        #expect(v.decision == .pass(at: at(2027, 3, 1, 12, 5, ny), interruption: .active, voice: false))
        let car = g.check(item("a", at: at(2027, 3, 1, 12, 5, ny)), ledger: .init(), now: now, careEpisode: false,
                          presence: ProactivePresence(carPlay: true))
        #expect(car.decision == .pass(at: at(2027, 3, 1, 12, 5, ny), interruption: .active, voice: false))
    }

    @Test func aNewLineReplacesAnUnreadOneOfItsKind() {
        let g = gate(ny, budget: 9)
        var ledger = ProactiveLedger()
        let now = at(2027, 3, 1, 12, 0, ny)
        ledger.record(item("r1", .recap, at: at(2027, 3, 1, 9, 0, ny), topic: "recap1"), now: now)
        ledger.record(item("m1", .morning, at: at(2027, 3, 1, 8, 0, ny), topic: "morning1"), now: now)
        let next = item("r2", .recap, at: at(2027, 3, 1, 20, 0, ny), topic: "recap2")
        #expect(g.check(next, ledger: ledger, now: now, careEpisode: false).replaces == ["r1"])
        ledger.read(["r1"])
        #expect(g.check(next, ledger: ledger, now: now, careEpisode: false).replaces.isEmpty)
    }

    @Test func theLevelFollowsNeed() {
        #expect(ProactiveNeed.low.interruption == .passive)
        #expect(ProactiveNeed.normal.interruption == .active)
        #expect(ProactiveNeed.timely.interruption == .timeSensitive)
    }

    @Test func holdsAreCountedByReasonWithNoWords() throws {
        var ledger = ProactiveLedger()
        ledger.held(.quietHours); ledger.held(.quietHours); ledger.held(.budget)
        #expect(ledger.holds == ["quiet_hours": 2, "budget": 1])
        let data = try JSONEncoder().encode(ledger)
        #expect(try JSONDecoder().decode(ProactiveLedger.self, from: data) == ledger)
    }

    // MARK: what passes it

    @Test func speaksFirstLinesAndLeaveNudgesMapToTheirKinds() {
        let ring = at(2027, 3, 1, 18, 10, ny)
        let follow = SpeaksFirstSlot(kind: .followUp, fireDate: ring, identifier: "amika-first-follow_up-x",
                                     thread: SpeaksFirstThread(key: "t1", text: "made-up thing"))
        #expect(ProactiveItem.speaksFirst(follow, text: "How did it go?") ==
                ProactiveItem(id: "amika-first-follow_up-x", kind: .followUp, topic: "t1", text: "How did it go?", at: ring))
        let ask = SpeaksFirstSlot(kind: .asked, fireDate: ring, identifier: HowItWent.identifier("b1"),
                                  thread: SpeaksFirstThread(key: "remind:b1", text: "buy milk"), fixed: "Did you get milk?")
        #expect(ProactiveItem.speaksFirst(ask, text: "Did you get milk?").kind == .howItWent)
        let theirs = SpeaksFirstSlot(kind: .asked, fireDate: ring, identifier: "amika-first-asked-a1", thread: nil)
        #expect(ProactiveItem.speaksFirst(theirs, text: "x").kind == .asked)
        let check = SpeaksFirstSlot(kind: .checkIn, fireDate: ring, identifier: "c", thread: nil)
        #expect(ProactiveItem.speaksFirst(check, text: SpeaksFirstCheckIn.text).kind == .checkIn)
        let morning = SpeaksFirstSlot(kind: .morning, fireDate: ring, identifier: "m", thread: nil)
        #expect(ProactiveItem.speaksFirst(morning, text: "x").topic == "morning")
        let nudge = LeaveNudge(key: "k1", title: "the made-up dentist", address: "1 Made Up St", start: ring,
                               fireAt: ring.addingTimeInterval(-1800), rechecked: false)
        let leave = ProactiveItem.leave(nudge, text: "Leave in 10.")
        #expect(leave.kind == .leave && leave.need == .timely && leave.at == nudge.fireAt && leave.id == nudge.identifier)
    }

    // MARK: review-67

    @Test("One greeting a morning: a visit holds the line; a line that rang holds the visit; one still to ring gives way")
    func oneGreeting() {
        let g = gate(ny, budget: 1), now = at(2027, 3, 1, 6, 0, ny), eight = at(2027, 3, 1, 8, 0, ny)
        let line = item("m", at: eight), visit = item("v", .visit, at: eight, topic: "visit")
        func with(_ kept: ProactiveItem) -> ProactiveLedger { var l = ProactiveLedger(); l.record(kept, now: now); return l }
        #expect(gate(ny).check(line, ledger: with(visit), now: now, careEpisode: false).decision == .skip(.greeted))
        #expect(g.check(visit, ledger: with(line), now: now, careEpisode: false).passes)  // and it takes the line's place in the budget
        #expect(gate(ny).check(visit, ledger: with(item("m", at: at(2027, 3, 1, 5, 30, ny))), now: now, careEpisode: false).decision == .skip(.greeted))
        #expect(g.check(visit, ledger: with(item("f", .followUp, at: at(2027, 3, 1, 9, 0, ny))), now: now, careEpisode: false).reason == .budget)
        // another day's, or an afternoon visit, is no greeting of this morning's
        #expect(gate(ny).check(line, ledger: with(item("v", .visit, at: at(2027, 3, 2, 8, 0, ny))), now: now, careEpisode: false).passes)
        #expect(gate(ny).check(line, ledger: with(item("v", .visit, at: at(2027, 3, 1, 15, 0, ny))), now: now, careEpisode: false).passes)
    }

    @Test("The bedtime wind-down rings as quiet hours start and uses none of the day; care and a snooze hold it")
    func bedtime() {
        let now = at(2027, 3, 1, 12, 0, ny), eleven = at(2027, 3, 1, 23, 0, ny)
        let night = item("b", .bedtime, at: eleven, recurring: true)
        var ledger = ProactiveLedger()
        for i in 0..<ProactiveGate.dailyBudget { ledger.record(item("x\(i)", .followUp, at: at(2027, 3, 1, 9 + i, 0, ny)), now: now) }
        ledger.record(item("yesterday", .bedtime, at: at(2027, 2, 28, 23, 0, ny), text: "made-up line b"), now: now)
        #expect(gate(ny).check(night, ledger: ledger, now: now, careEpisode: false).passes)
        #expect(!ProactiveKind.bedtime.counted)
        #expect(gate(ny).check(night, ledger: ledger, now: now, careEpisode: true).reason == .careEpisode)
        ledger.snoozedUntil = at(2027, 3, 2, 9, 0, ny)
        #expect(gate(ny).check(night, ledger: ledger, now: now, careEpisode: false).decision == .skip(.snoozed))
    }
}
