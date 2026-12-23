import Foundation
import Testing
@testable import AmikaCore

// ask-right step 5, the lead's messages of 2026-12-23 17:50 and 18:00: a bare hour that lands in the night is asked
// about; two timers asked are two set, or she asks; a follow-on ask is kept; plain asks the outside judge saw taken
// as talk. Made-up lines (D-009), fixed clocks (R-024), UTC.

private let utc = TimeZone(identifier: "UTC")!
private let tue1305 = Date(timeIntervalSince1970: 1_796_130_300)  // Tue 2026-12-01 13:05 UTC
/// Morning, afternoon, evening and night clocks of the same Tuesday (and the small hours of Wednesday).
private let clocks: [(String, Date)] = [("08:00", tue1305.addingTimeInterval(-18_300)), ("13:05", tue1305), ("19:40", tue1305.addingTimeInterval(23_700)),
                                         ("23:30", tue1305.addingTimeInterval(37_500)), ("02:00", tue1305.addingTimeInterval(46_500))]
private func clock(_ now: Date) -> HandsClock { HandsClock(now: now, timeZone: utc) }
private func reply(_ said: String, at now: Date = tue1305, ledger: HandsLedger = HandsLedger()) -> HandsReply? {
    Hands.intent(said).flatMap { Hands.reply(to: said, intent: $0, clock: clock(now), ledger: ledger, lists: HandsListSnapshot(), id: "t") }
}
private func hour(_ b: HandsBooking) -> Int { Calendar.current.dateComponents(in: utc, from: Date(timeIntervalSince1970: b.fireAt)).hour ?? -1 }
private func books(_ r: HandsReply?) -> [HandsBooking] {
    (r?.actions ?? []).compactMap { if case .book(let b) = $0 { return b } else { return nil } }
}
/// Turns through the slot, as the phone runs them, ten seconds apart; the bookings made are kept for the next turn.
private func run(_ turns: [String], at start: Date = tue1305) -> [(intent: HandsIntent?, reply: HandsReply?)] {
    var slot = HandsSlot()
    var ledger = HandsLedger()
    var now = start
    var out: [(HandsIntent?, HandsReply?)] = []
    for (i, said) in turns.enumerated() {
        let t = slot.turn(said, now: now, timeZone: utc)
        let r = t.flatMap { Hands.reply(to: $0.text, intent: $0.intent, clock: clock(now), ledger: ledger, lists: HandsListSnapshot(), id: "id\(i)") }
        ledger = HandsLedger(items: ledger.items + books(r))
        out.append((t?.intent, r))
        now = now.addingTimeInterval(10)
    }
    return out
}

@Suite("Hands: a bare hour in the night is asked about (ask-right step 5)")
struct HandsBareHourTests {
    /// Every bare hour 1 to 12, said at morning, afternoon, evening and night clocks: a reminder is never set in
    /// the night (midnight to before 7) on a guess. She asks which half, and sets nothing.
    @Test func aReminderIsNeverSetInTheNightFromABareHour() {
        var asked = 0, set = 0
        for (name, now) in clocks {
            for h in 1...12 {
                for said in ["remind me to call mom at \(h)", "remind me at \(h) to call mom", "remind me at \(h):30 to stretch"] {
                    let r = reply(said, at: now)
                    if let b = books(r).first {
                        #expect(hour(b) >= HandsSaidTimes.nightEnds, "\(said) at \(name): set for \(hour(b))")
                        set += 1
                    } else {
                        let shown = said.contains(":30") ? "\(h):30" : "\(h)"
                        #expect(r?.text == HandsSaidTimes.halfQuestion(shown) && r?.actions.isEmpty == true, "\(said) at \(name): \(r?.text ?? "nil")")
                        asked += 1
                    }
                }
            }
        }
        // both happen: the evening's "at 6" is asked about, the afternoon's is 6pm
        #expect(asked > 20 && set > 20, "asked \(asked), set \(set)")
        #expect(reply("remind me to call mom at 6", at: clocks[2].1)?.text == "6 in the morning or 6 in the evening?")
        #expect(books(reply("remind me to call mom at 6", at: tue1305)).first.map(hour) == 18)
    }

    /// With the half said, in any of its words, she sets it as said, the night included.
    @Test func aHalfSaidIsTaken() {
        let eve = clocks[2].1
        for (said, want) in [("remind me to call mom at 6am", 6), ("remind me to call mom at 6 in the morning", 6), ("remind me at 5 a.m. to stretch", 5),
                             ("remind me to call mom at 9pm", 21), ("remind me tomorrow morning at 6 to call mom", 6)] {
            #expect(books(reply(said, at: eve)).first.map(hour) == want, "\(said): \(reply(said, at: eve)?.text ?? "nil")")
        }
        // a count or a length is no clock: nothing to ask about
        #expect(HandsSaidTimes.bareHour("remind me to order pizza for 6 people at 9pm") == nil)
        #expect(HandsSaidTimes.bareHour("remind me in 6 hours to stretch") == nil)
        #expect(HandsSaidTimes.bareHour("remind me to call mom at 6")?.hour == 6)
        #expect(HandsSaidTimes.bareHour("remind me to call mom at six")?.hour == 6)
        #expect(HandsSaidTimes.bareHour("remind me to call mom at 6 tonight") == nil)
    }

    /// An alarm for a bare hour in the night is the morning: set, and her line says the time with "am".
    @Test func anAlarmForABareHourIsSetAndItsTimeSaid() {
        for (name, now) in clocks {
            for h in 1...12 {
                for said in ["set an alarm for \(h)", "wake me at \(h)"] {
                    let r = reply(said, at: now)
                    #expect(r?.text.contains(" in the morning or ") != true, "\(said) at \(name)")
                    guard let b = books(r).first else { continue }
                    let shown = hour(b) < 12 ? "am" : "pm"
                    #expect(r?.text.contains("\(hour(b) % 12 == 0 ? 12 : hour(b) % 12)\(shown)") == true || r?.text.contains(":") == true, "\(said) at \(name): \(r?.text ?? "nil")")
                }
            }
        }
        let seven = reply("set an alarm for 7", at: clocks[2].1)
        #expect(books(seven).first.map(hour) == 7 && seven?.text.contains("7am") == true)
    }

    /// A calendar add never adds on a guess: with a bare hour she asks first, the time said, or asks which half.
    @Test func aCalendarAddWithABareHourAsksFirst() {
        for (name, now) in clocks {
            for h in 1...12 {
                let said = "add dentist to my calendar friday at \(h)"
                let r = reply(said, at: now)
                #expect(r != nil && r?.actions.isEmpty == true, "\(said) at \(name)")
                let text = r?.text.lowercased() ?? ""
                #expect(text.contains("am") || text.contains("pm") || text.contains("morning or evening") || text.contains("noon"), "\(said) at \(name): \(text)")
            }
        }
    }

    /// Their next turn is the half: the reminder is set as they meant it. Anything else is not an answer.
    @Test func theNextTurnSaysWhichHalf() {
        let eve = clocks[2].1
        for (answer, want) in [("am, early one", 6), ("evening", 18), ("in the evening", 18), ("6pm", 18), ("pm", 18), ("in the morning", 6), ("morning please", 6), ("6 am", 6), ("I meant evening", 18)] {
            let got = run(["remind me to call mom at 6", answer], at: eve)
            #expect(got[0].reply?.text == "6 in the morning or 6 in the evening?")
            let b = books(got[1].reply).first
            #expect(b.map(hour) == want && b?.text == "call mom", "\(answer): \(got[1].reply?.text ?? "nil")")
        }
        let noon = run(["remind me at 12 to eat", "noon"], at: eve)
        #expect(noon[0].reply?.text == "12 noon or 12 midnight?" && books(noon[1].reply).first.map(hour) == 12)
        // another hour, talk, or the half for an hour already set: no reminder comes of it
        for other in ["7pm", "evening plans are off anyway", "morning sickness is the worst", "never mind", "noon"] {
            let got = run(["remind me to call mom at 6", other], at: eve)
            #expect(books(got[1].reply).isEmpty, "\(other)")
        }
        let set = run(["remind me to call mom at 6", "evening"], at: tue1305)
        #expect(books(set[0].reply).first.map(hour) == 18 && books(set[1].reply).isEmpty)
        // too late is no answer
        var slot = HandsSlot()
        _ = slot.turn("remind me to call mom at 6", now: eve, timeZone: utc)
        #expect(slot.turn("evening", now: eve.addingTimeInterval(400), timeZone: utc)?.intent != .reminder)
    }
}

@Suite("Hands: two timers, follow-on asks, and plain asks the judge saw lost (ask-right step 5)")
struct HandsStep5JudgeTests {
    /// Two lengths that are not one length are two timers: both set, each with its name and its length. Never their sum.
    @Test func twoTimersAskedAreTwoSetOrSheAsks() {
        let two = books(reply("Start a 3 minute timer for the tea and a 25 minute one for the oven."))
        #expect(two.map(\.lasts) == [180, 1500] && two.map(\.name) == ["tea", "oven"])
        #expect(books(reply("set two timers, 5 minutes and 10 minutes")).map(\.lasts) == [300, 600])
        #expect(books(reply("set a 5 minute timer and a 10 minute timer")).map(\.lasts) == [300, 600])
        // a smaller unit second is still two when words stand between them; names before their lengths
        #expect(books(reply("I'd like a 3 minute timer for the toast and a 45 second one for the milk")).map(\.lasts) == [180, 45])
        let named = books(Hands.intent("pasta timer 9 minutes, sauce timer 20 minutes").flatMap { _ in reply(Hands.said("pasta timer 9 minutes, sauce timer 20 minutes").text) })
        #expect(named.map(\.lasts) == [540, 1200] && named.map(\.name) == ["pasta", "sauce"])
        #expect(Hands.said("timer for 90 seconds and another one for 5 minutes").text == "set a timer for 90 seconds and set a timer for 5 minutes")
        #expect(Hands.intent("90 seconds and then 5 minutes is how long it took") == nil)
        // one length said in parts is one timer
        #expect(books(reply("set a timer for 1 hour and 30 minutes")).map(\.lasts) == [5400])
        #expect(books(reply("set a timer for 2 minutes 30 seconds")).map(\.lasts) == [150])
        #expect(books(reply("set a pasta timer for 12 minutes")).map(\.lasts) == [720])
        // not plainly two: she asks and sets nothing
        for said in ["set a 5 minute timer for 10 minutes of rest", "set a timer for 5 minutes and 10 minutes and 3 minutes",
                     "set a pasta timer for 5 minutes and 10 minutes"] {
            let r = reply(said)
            #expect(r?.text == HandsSaidFix.oneAtATime && r?.actions.isEmpty == true, "\(said): \(r?.text ?? "nil")")
        }
        // words before the first length that are no order's and no timer's name: not plainly two timers
        #expect(HandsSaidFix.twoTimers("the recipe says two timers, 5 minutes and 10 minutes") == nil)
        #expect(HandsSaidFix.twoTimers("set two timers, 5 minutes and 10 minutes") != nil)
        #expect(HandsSaidFix.lengths("set a timer for 1 hour and 30 minutes") == nil)
        #expect(HandsSaidFix.lengths("a 3 minute timer and a 25 minute one")?.count == 2)
    }

    /// "And add cat food" after a list add: one more thing for that list, the verb no part of it.
    @Test func aFollowOnAddIsKept() {
        let got = run(["Add oat milk to my shopping list.", "And add cat food."])
        #expect(got[1].intent == .listAdd)
        if case .listAdd(let list, let items)? = got[1].reply?.actions.first { #expect(list == "shopping" && items == ["cat food"]) } else { Issue.record("\(String(describing: got[1].reply))") }
        for talk in ["add it up for me", "and that's it", "and then what"] {
            #expect(run(["Add oat milk to my shopping list.", talk])[1].intent != .listAdd, "\(talk)")
        }
        let colon = run(["grocery list: add lemons", "also stamps"])
        if case .listAdd(_, let items)? = colon[0].reply?.actions.first { #expect(items == ["lemons"]) } else { Issue.record("\(String(describing: colon[0].reply))") }
        if case .listAdd(let list, let items)? = colon[1].reply?.actions.first { #expect(list == "grocery" && items == ["stamps"]) } else { Issue.record("\(String(describing: colon[1].reply))") }
        let moved = run(["Alarm for 6:30", "Actually make it 6:45."])
        #expect(moved[1].reply?.moves == true || moved[1].reply?.actions.count == 2)
    }

    /// Plain asks: a timer said as a list of its parts, a thing not to forget with its when at the end, a timer
    /// named and then cancelled, music for something.
    @Test func plainAsksTheJudgeSawTakenAsTalk() {
        let pasta = books(reply("Timer, twelve minutes, for the pasta.")).first
        #expect(pasta?.lasts == 720 && pasta?.name == "pasta")
        let tin = books(reply("Don't let me forget Noor's lemon cake tin tonight at 8.")).first
        #expect(tin?.text == "Noor's lemon cake tin" && tin.map(hour) == 20)
        // a reminder's when with its hour, a comma or a dash, then the thing
        let ring = books(reply("Set a reminder for 5pm, ring Uncle Dov")).first
        #expect(ring?.text.lowercased() == "ring uncle dov" && ring.map(hour) == 17)
        #expect(books(reply("reminder for 6 am tomorrow - pack gym kit")).first.map(hour) == 6)
        #expect(Hands.intent("reminder for me, life is short") == nil)
        #expect(Hands.intent("reminder at 5pm went off while i was driving") == nil)
        let gone = run(["Set a timer for 40 minutes.", "This timer is too long, cancel it."])
        if case .cancel(let which)? = gone[1].reply?.actions.first { #expect(which.count == 1) } else { Issue.record("\(String(describing: gone[1].reply))") }
        #expect(Hands.intent("Play something to drown out the humming.") == .music)
        // "phone Dana" is the shipped rules' call already; "phone the dentist" is talk, as "call the dentist" is (no such name)
        #expect(Hands.intent("phone Dana") == .compose)
        // look-alikes are talk
        for talk in ["phone is dead", "phone the", "this timer thing is silly", "that alarm scared me, what was it", "play something is what he said to do",
                     "don't let me forget who I am", "timer for the pasta was a good idea"] {
            #expect(Hands.intent(talk) == nil, "\(talk)")
        }
    }

    /// Her line says the thing as they joined it: "to" only when they said "to" (the lead, from the phone: "I'll
    /// remind you at 11:20am to this is a test").
    @Test func herLineJoinsTheThingAsTheyDid() {
        #expect(reply("Remind me in two minutes that this is a test.")?.text == "Okay. I'll remind you at 1:07pm: this is a test.")
        #expect(reply("remind me at 5pm that my mom is waiting")?.text == "Okay. I'll remind you at 5pm: your mom is waiting.")
        #expect(reply("remind me to call my mom at 5pm")?.text == "Okay. I'll remind you at 5pm to call your mom.")
        #expect(reply("remind me about the rent at 5pm")?.text == "Okay. I'll remind you at 5pm about the rent.")
        #expect(reply("Don't let me forget Noor's lemon cake tin tonight at 8.")?.text == "Okay. I'll remind you at 8pm about Noor's lemon cake tin.")
        #expect(reply("Set a reminder for 5pm, ring Uncle Dov")?.text.hasSuffix("to ring Uncle Dov.") == true)
        let noun = reply("remind me the dentist at 3pm")
        if let noun, !noun.actions.isEmpty { #expect(noun.text == "Okay. I'll remind you at 3pm: the dentist.") }
        #expect(HandsSaidTimes.saidBack("Okay. I'll remind you at 3pm to the dentist.", thing: "the dentist", said: "remind me the dentist at 3pm") == "Okay. I'll remind you at 3pm: the dentist.")
        #expect(HandsSaidTimes.saidBack("Okay. I'll remind you at 3pm to see the dentist.", thing: "see the dentist", said: "remind me at 3pm to see the dentist") == "Okay. I'll remind you at 3pm to see the dentist.")
    }

    /// An errand with no time ("remind me to take the bins out"): she asks when, and the next turn's time sets it.
    @Test func anErrandWithNoTimeAsksWhen() {
        let got = run(["Remind me to take the bins out.", "Tonight at 7."])
        #expect(got[0].intent == .reminder && got[0].reply?.actions.isEmpty == true)
        let b = books(got[1].reply).first
        #expect(b?.text == "take the bins out" && b.map(hour) == 19)
        for talk in ["remind me to be kind to myself", "remind me to take my time with this", "remind me to breathe", "remind me to never do that again",
                     "remind me to stay off my phone", "remind me to let it go", "remind me why I bother"] {
            var slot = HandsSlot()
            #expect(slot.turn(talk, now: tue1305, timeZone: utc) == nil, "\(talk)")
        }
    }
}
