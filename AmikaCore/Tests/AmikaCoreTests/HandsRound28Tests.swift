import Foundation
import Testing
@testable import AmikaCore

// Round 28 (blind round 28 on ac02d49e). 1: "a / an" before the noun in a cancel order is as "my", never a name.
// 2: "one of my <kind>s" is one they do not say: she asks which. 3: more ways to select (superlatives, "every one",
// "both" with two names, a name with a day, "one" between a time and a day), and an answer shaped as a selection that
// does not parse gets the one re-ask. 4: a name after "named" / "called" never cut short, a leading article not part
// of it. The lines here are mine (made up); `fresh` in HandsRound28SetTests was written by a subagent.
private let tz = TimeZone(identifier: "America/New_York")!
private let tue = HandsClock(now: Date(timeIntervalSince1970: 1_796_148_300), timeZone: tz)  // 2026-12-01 13:05, a Tuesday


private func booking(_ r: HandsReply?) -> HandsBooking? {
    for a in r?.actions ?? [] { if case .book(let b) = a { return b } }
    return nil
}

private func cancelled(_ r: HandsReply?) -> [String] {
    var ids: [String] = []
    for action in r?.actions ?? [] { if case .cancel(let b) = action { ids += b.map(\.id) } }
    ids += r?.confirms.map(\.id) ?? []  // round 30b (33-6): more than one is named in her confirm, not cancelled yet
    return ids
}

private func alarm(_ id: String, _ daysAhead: Int, _ hour: Int, _ minute: Int = 0, name: String? = nil) -> HandsBooking {
    HandsBooking(id: id, kind: .alarm, fireAt: tue.wall(daysAhead: daysAhead, hour: hour, minute: minute)!.timeIntervalSince1970,
                 text: name ?? "Alarm", name: name)
}

/// A timer they set for `lasts` minutes, with `left` minutes to go.
private func timer(_ id: String, left: Int, lasts: Int, name: String? = nil) -> HandsBooking {
    HandsBooking(id: id, kind: .timer, fireAt: tue.now.timeIntervalSince1970 + Double(left * 60), text: "Your timer is done.", name: name,
                 lasts: Double(lasts * 60))
}

/// One turn the way the app takes it (PhoneHands.line).
private struct App {
    var slot = HandsSlot()
    var ledger = HandsLedger()
    var now = tue.now
    init(_ items: [HandsBooking] = []) { for b in items { ledger.add(b, now: tue.now) } }

    mutating func say(_ said: String, after: TimeInterval = 6) -> HandsReply? {
        now = now.addingTimeInterval(after)
        slot.began()
        guard let (intent, text, among) = slot.turn(said, now: now) else { return nil }
        let clock = HandsClock(now: now, timeZone: tz)
        guard let reply = Hands.reply(to: text, intent: intent, clock: clock, ledger: ledger, id: "n\(Int(now.timeIntervalSince1970))", among: among) else {
            slot.forget(keep: true)  // PhoneHands: not flagged
            return nil
        }
        for action in reply.actions {
            if case .cancel(let b) = action { ledger.remove(ids: Set(b.map(\.id))) }
            if case .book(let b) = action { ledger.add(b, now: now) }
        }
        if let kind = reply.asksWhich { slot.askedWhich(kind, among: reply.listed, now: now) }
        return reply
    }
}


private let alarms = [alarm("g", 1, 6, name: "gym"), alarm("n", 1, 7, 30), alarm("w", 2, 6, name: "work")]
// Listed soonest first, so in this order: pasta, the 25 minute one, tea.
private let timers = [timer("p", left: 1, lasts: 12, name: "pasta"), timer("q", left: 3, lasts: 25), timer("t", left: 4, lasts: 5, name: "tea")]

/// She asks which (all three listed, in ledger order), then they answer.
private func answer(_ items: [HandsBooking], _ said: String) -> (HandsReply?, App) {
    var app = App(items)
    let kind = items[0].kind
    let ask = app.say("cancel my \(kind.rawValue)")
    #expect(ask?.asksWhich == kind, "\(ask?.text ?? "nil")")
    let r = app.say(said)
    return (r, app)
}


@Suite("Hands round 28: the article is \"my\", one of my <kind>s, more selections, the re-ask, names never cut")
struct HandsRound28Tests {
    @Test func theArticleIsMyNeverAName() {
        for line in ["cancel a timer", "please delete an alarm for me", "could you get rid of a timer", "stop a timer please"] {
            let items = line.contains("alarm") ? alarms : timers
            var app = App(items)
            let r = app.say(line)
            #expect(r?.asksWhich == items[0].kind && cancelled(r).isEmpty, "\(line): \(r?.text ?? "nil")")
            #expect(r?.text.contains("no a ") == false && r?.text.contains("no an ") == false)
            #expect(app.slot.asked?.among.count == 3, "\(line)")
        }
        // With only one, the order parses whole and acts on it (D-434).
        var one = App([timers[2]])
        #expect(cancelled(one.say("cancel a timer")) == ["t"])
    }

    @Test func oneOfMyKindsAsksWhich() {
        for line in ["cancel one of my timers", "can you remove one of the alarms", "turn off one of my alarms please"] {
            let items = line.contains("alarm") ? alarms : timers
            var app = App(items)
            let r = app.say(line)
            #expect(r?.asksWhich == items[0].kind && cancelled(r).isEmpty, "\(line): \(r?.text ?? "nil")")
        }
        // Never all of them, and not with a singular noun.
        var app = App(timers)
        #expect(cancelled(app.say("delete one of my timers")).isEmpty)
        var singular = App(timers)
        #expect(singular.say("delete one of my timer")?.actions.isEmpty != false)
    }

    @Test func superlativesWhenOneWins() {
        #expect(cancelled(answer(timers, "the longest one").0) == ["q"])
        #expect(cancelled(answer(timers, "shortest timer").0) == ["t"])
        #expect(cancelled(answer(timers, "the soonest").0) == ["p"])
        // Round 30: by the hour and by the day both pick the same one: it is that one.
        let agree = [alarm("e", 1, 5, name: "flight"), alarm("m", 2, 6, name: "gym"), alarm("l", 3, 9, name: "work")]
        #expect(cancelled(answer(agree, "the earliest one").0) == ["e"])
        #expect(cancelled(answer(agree, "the latest").0) == ["l"])
        // They differ (gym tomorrow 6am vs work Thursday 6am tie by the hour; 7:30 tomorrow is the latest hour, Thursday
        // 6am the last to ring): asked again, nothing cancelled.
        for said in ["the earliest one", "the latest"] {
            let (r, _) = answer(alarms, said)
            #expect(cancelled(r).isEmpty && r?.asksWhich == .alarm, "\(said): \(r?.text ?? "nil")")
        }
        // Not a timer's: asked again, nothing cancelled.
        let (r, _) = answer(timers, "the earliest one")
        #expect(cancelled(r).isEmpty && r?.asksWhich == .timer, "\(r?.text ?? "nil")")
        // A tie: asked again.
        let tie = [alarm("a", 1, 6, name: "swim"), alarm("b", 1, 6, name: "yoga"), alarm("c", 2, 8)]
        let (t, _) = answer(tie, "the earliest")
        #expect(cancelled(t).isEmpty && t?.asksWhich == .alarm, "\(t?.text ?? "nil")")
    }

    @Test func everyOneAndBothWithTwoNames() {
        for all in ["every one", "the whole lot", "all of em", "every single one of them".replacingOccurrences(of: " of them", with: "")] {
            #expect(Set(cancelled(answer(timers, all).0)) == ["p", "q", "t"], "\(all)")
        }
        #expect(Set(cancelled(answer(timers, "pasta and tea, both").0)) == ["p", "t"])
        #expect(Set(cancelled(answer(alarms, "both the gym and the work one").0)) == ["g", "w"])
        // "both" with one name is not two.
        #expect(cancelled(answer(timers, "both the pasta").0).isEmpty)
    }

    @Test func aNameWithADayOrATimeWithADay() {
        #expect(cancelled(answer(alarms, "the gym one tomorrow").0) == ["g"])
        #expect(cancelled(answer(alarms, "gym on wednesday").0) == ["g"])
        #expect(cancelled(answer(alarms, "the 6am one tomorrow").0) == ["g"])
        // A name with a day it is not on: nothing.
        #expect(cancelled(answer(alarms, "the gym one on thursday").0).isEmpty)
        #expect(cancelled(answer(alarms, "the pasta one then").0).isEmpty)
        #expect(cancelled(answer(timers, "the pasta one then").0) == ["p"])
    }

    @Test func aSelectionShapeThatDoesNotParseIsAskedAgainOnce() {
        for said in ["the noodle one", "the 25 one", "that one"] {
            var app = App(timers)
            _ = app.say("cancel my timer")
            let r = app.say(said)
            #expect(r?.asksWhich == .timer && cancelled(r).isEmpty, "\(said): \(r?.text ?? "nil")")
        }
        // Talk is still her mind's, with nothing cancelled.
        var app = App(timers)
        _ = app.say("cancel my timer")
        #expect(app.say("the kitchen smells amazing right now") == nil)
    }

    @Test func aNameIsNeverCutShort() {
        func set(_ line: String) -> HandsBooking? {
            var app = App()
            return booking(app.say(line))
        }
        #expect(set("set an alarm named the evening bin run for 8pm")?.name == "evening bin run")
        #expect(set("set a timer called a slow cooker check for 30 minutes")?.name == "slow cooker check")
        #expect(set("set a timer named the egg for 9 minutes")?.name == "egg")
        // Too long to keep whole: no name, never a cut one; the time still right.
        let long = set("set an alarm named the big blue recycling bin day for 7am")
        #expect(long?.name == nil && long != nil)
        #expect(set("a timer called rice for 15 minutes")?.name == "rice")
    }
}

@Suite("Hands round 28: a weekday as a name")
struct HandsRound28WeekdayNameTests {
    @Test func aWeekdayBeforeTheNounNamesItOnlyWithAnotherDay() {
        func set(_ line: String) -> HandsBooking? {
            var app = App()
            return booking(app.say(line))
        }
        let named = set("set a friday alarm for thursday at 8am")
        #expect(named?.name == "friday")
        #expect(tue.hourMinute(Date(timeIntervalSince1970: named?.fireAt ?? 0)) == (8, 0))
        #expect(HandsRound26Tests.day(Date(timeIntervalSince1970: named?.fireAt ?? 0)) == "in 2 days")
        #expect(HandsNames.weekdayName.search("a friday alarm for thursday") != nil)
        // One weekday is the day, never a name.
        #expect(set("set a thursday alarm at 8am")?.name == nil)
        #expect(set("set an alarm for thursday at 8am")?.name == nil)
    }
}
