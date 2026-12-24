import Foundation
import Testing
@testable import AmikaCore

// Round 18, the rest (fable-review-app blind round 18, by class): a wake-up said another way ("get me up", "a
// wake-up at", "waking me"); a name after the time or the duration ("an alarm for 5:45pm for choir", "a twenty
// minute bread timer"); cancel by a two-word name or one with an apostrophe; cancel by a day and a part of the day.
// A name never reaches the lock screen. Made-up lines written for this file.

private let tz = TimeZone(identifier: "America/New_York")!
private let tue = HandsClock(now: Date(timeIntervalSince1970: 1_796_148_300), timeZone: tz)  // 2026-12-01 13:05, a Tuesday

private func reply(_ text: String, ledger: HandsLedger = HandsLedger()) -> HandsReply? {
    guard let intent = Hands.intent(text) else { return nil }
    return Hands.reply(to: text, intent: intent, clock: tue, ledger: ledger, id: "r18")
}

private func booked(_ r: HandsReply?) -> HandsBooking? {
    (r?.actions ?? []).compactMap { if case .book(let b) = $0 { b } else { nil } }.first
}

private func cancelled(_ r: HandsReply?) -> [String] {
    var ids: [String] = []
    for action in r?.actions ?? [] { if case .cancel(let b) = action { ids += b.map(\.id) } }
    return ids
}

private func at(_ days: Int, _ hour: Int, _ minute: Int = 0) -> TimeInterval {
    tue.wall(daysAhead: days, hour: hour, minute: minute)!.timeIntervalSince1970
}

@Suite("Hands round 18: wake-ups said another way; names after the time; two-word names; a day and a part of it")
struct HandsRound18Tests {
    @Test func patternsCompile() { #expect(HandsNames.allPatternsCompile && HandsNames.wakeOpen.regex != nil)
        #expect(Hands.verbless.regex != nil && Hands.politeOnly.regex != nil) }

    /// A wake-up said another way is a wake-up: the morning when they give no am or pm.
    @Test func wakeUpsSaidAnotherWay() throws {
        let cases: [(String, TimeInterval)] = [
            ("get me up at half past six", at(1, 6, 30)), ("Could you get me up at eight?", at(1, 8)),
            ("I'd like a wake-up at five thirty", at(1, 5, 30)), ("set me a wake-up call for seven", at(1, 7)),
            ("wake-up call at six please", at(1, 6)), ("Waking me up at eight tomorrow.", at(1, 8)),
            ("ok, I need a wake up at 4:45", at(1, 4, 45)), ("give me a wake-up alarm for nine", at(1, 9)),
            ("get me up at 7pm", at(0, 19)),
        ]
        for (said, fireAt) in cases {
            #expect(Hands.intent(said) == .alarm, "\(said)")
            let b = try #require(booked(reply(said)), "\(said)")
            #expect(b.kind == .alarm && b.fireAt == fireAt, "\(said)")
        }
        // Said to repeat: she says she can't and books nothing.
        for said in ["get me up at six every weekday", "wake me at five every morning", "set a wake-up for seven every day",
                     "waking me at six each morning"] {
            let r = reply(said)
            #expect(r?.text == HandsTimer.cannotRepeat && booked(r) == nil, "\(said): \(r?.text ?? "nil")")
        }
        // Talk with the same words.
        for talk in ["Waking me at six is the cat's favourite hobby.", "Getting me up at seven takes three alarms.",
                     "Get me up at five and I'm grumpy all day.", "I need a wake-up call about my drinking.",
                     "The wake-up at six was brutal.", "My wake-up alarm is a song I now hate.", "a wake-up at five sounds awful honestly"] {
            #expect(Hands.intent(talk) == nil, "\(talk)")
        }
    }

    /// The name they give after the time or the duration is kept, as before it.
    @Test func namesAfterTheTimeOrDuration() {
        #expect(booked(reply("set an alarm for 5:45pm for choir"))?.name == "choir")
        #expect(reply("alarm for 5:45pm for choir")?.text == "Okay. Your choir alarm is set for 5:45pm. " + HandsDid.alarmHome)
        #expect(booked(reply("wake me at six for the gym"))?.name == "gym")
        #expect(booked(reply("timer for twelve minutes for the rice"))?.name == "rice")
        #expect(reply("set a timer for 12 minutes for the rice")?.text == "Okay. Your rice timer for 12 minutes starts now.")
        #expect(booked(reply("twenty minute bread timer"))?.name == "bread")
        #expect(booked(reply("start a 5-minute tea timer"))?.name == "tea")
        // Not names: what follows is not one.
        #expect(booked(reply("set an alarm for 7am for tomorrow"))?.name == nil)
        #expect(booked(reply("set a timer for 10 minutes please"))?.name == nil)
        #expect(booked(reply("set a 10 minute timer"))?.name == nil)
        // With no verb, the order is the whole turn: "please" or its own duration may follow, talk may not.
        #expect(Hands.intent("twenty minute bread timer please") == .timer)
        #expect(Hands.intent("a timer for the soup, eight minutes") == .timer)
        for talk in ["Twenty minute bread timer, that's my whole method.", "An alarm for 5:45 for choir sounds nice but I won't go.",
                     "a ten minute timer and then I just give up", "An alarm at six, he says, as if I'd wake up."] {
            #expect(Hands.intent(talk) == nil, "\(talk)")
        }
    }

    /// Cancel by a two-word name or one with an apostrophe, straight or curly.
    @Test func twoWordAndApostropheNames() {
        var l = HandsLedger()
        l.add(HandsBooking(id: "s", kind: .alarm, fireAt: at(1, 17), text: "swim club", name: "swim club"), now: tue.now)
        l.add(HandsBooking(id: "d", kind: .alarm, fireAt: at(2, 9), text: "dad's pills", name: "dad's pills"), now: tue.now)
        l.add(HandsBooking(id: "w", kind: .alarm, fireAt: at(1, 6), text: "Alarm"), now: tue.now)
        for (said, id) in [("cancel the swim club alarm", "s"), ("turn off my swim club alarm please", "s"),
                           ("cancel the dad's pills alarm", "d"), ("Delete the dad\u{2019}s pills alarm.", "d"),
                           ("turn the swim club alarm off", "s")] {
            #expect(Hands.intent(said) == .cancelAlarm, "\(said)")
            #expect(cancelled(reply(said, ledger: l)) == [id], "\(said)")
        }
        // A two-word name that matches none cancels nothing.
        let none = reply("cancel the piano practice alarm", ledger: l)
        #expect(cancelled(none).isEmpty && none?.text.hasPrefix("You have no piano practice alarm.") == true, "\(none?.text ?? "")")
        for talk in ["I cancelled the swim club alarm years ago", "cancel the whole stupid alarm clock industry"] {
            #expect(cancelled(reply(talk, ledger: l)).isEmpty, "\(talk)")
        }
    }

    /// Cancel by a day and a part of it, before or after the noun.
    @Test func aDayAndAPartOfIt() {
        var l = HandsLedger()
        l.add(HandsBooking(id: "fm", kind: .reminder, fireAt: at(3, 8), text: "water the plants"), now: tue.now)
        l.add(HandsBooking(id: "fe", kind: .reminder, fireAt: at(3, 19), text: "call grandma"), now: tue.now)
        l.add(HandsBooking(id: "sm", kind: .alarm, fireAt: at(4, 7), text: "Alarm"), now: tue.now)
        l.add(HandsBooking(id: "sa", kind: .alarm, fireAt: at(4, 15), text: "Alarm"), now: tue.now)
        for (said, id) in [("cancel my friday evening reminder", "fe"), ("delete the reminder on friday morning", "fm"),
                           ("turn off the saturday afternoon alarm", "sa"), ("cancel the alarm on saturday morning", "sm")] {
            #expect(cancelled(reply(said, ledger: l)) == [id], "\(said): \(reply(said, ledger: l)?.text ?? "nil")")
        }
        // None that day and part: nothing.
        #expect(cancelled(reply("cancel my friday afternoon reminder", ledger: l)).isEmpty)
    }
}

/// The hands read every apostrophe mark as ' through the one shared entry (MemoryRules.straight, parity-guard's).
@Suite struct HandsApostropheTests {
    @Test func everyMarkReadsTheSame() {
        var l = HandsLedger()
        l.add(HandsBooking(id: "d", kind: .alarm, fireAt: Date(timeIntervalSince1970: 1_796_148_300 + 86_400).timeIntervalSince1970,
                           text: "dad's pills", name: "dad's pills"), now: Date(timeIntervalSince1970: 1_796_148_300))
        let clock = HandsClock(now: Date(timeIntervalSince1970: 1_796_148_300), timeZone: TimeZone(identifier: "America/New_York")!)
        for mark in MemoryRules.marks {
            let said = "cancel the dad\(Character(mark))s pills alarm"
            #expect(Hands.intent(said) == .cancelAlarm, "\(said)")
            let r = Hands.intent(said).flatMap { Hands.reply(to: said, intent: $0, clock: clock, ledger: l, id: "x") }
            var ids: [String] = []
            for a in r?.actions ?? [] { if case .cancel(let b) = a { ids += b.map(\.id) } }
            #expect(ids == ["d"], "\(said)")
        }
        // No private replace left in the hands' sources.
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        for file in ["Hands", "HandsNames", "HandsReminder", "HandsSlot", "HandsTimer"] {
            let src = (try? String(contentsOf: root.appendingPathComponent("Sources/AmikaCore/\(file).swift"), encoding: .utf8)) ?? ""
            #expect(!src.contains(#"replacingOccurrences(of: "\u{2019}""#), "\(file)")
        }
    }
}
