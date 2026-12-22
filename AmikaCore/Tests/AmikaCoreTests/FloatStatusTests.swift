import Foundation
import Testing
@testable import AmikaCore

// The field report on build 51 (findings topic `field`): "she looks more like a video ... she doesn't do anything, she
// needs to be able to tell you what's going on". Every name, message and event here is made up; every time is passed in
// (R-024).
@Suite("Float: she fills her window")
struct FloatFramingTests {
    @Test func aBustFillsTheWindowsWidthAndStandsOnItsBottom() {
        for aspect in [0.8, 1.0, 1.3] {
            let r = FloatFraming.rect(.bust, aspect: aspect)
            #expect(r.x <= 0 && r.maxX >= 300, "no bar at either side at \(aspect)")
            #expect(r.maxY >= 400, "no gap under her at \(aspect)")
            #expect(r.y > 0 && r.y < 40, "a little room over her head")
            #expect(abs(r.width / r.height - aspect) < 1e-9, "never stretched")
        }
    }

    @Test func aWholeBodyIsShownLargeFromTheKneesUp() {
        let r = FloatFraming.rect(.body, aspect: 300.0 / 750)
        #expect(r.maxY > 400, "her feet are below the window, so she is large")
        #expect(r.width >= 200)
        #expect((400 - r.y) / r.height > 0.7, "to about the knees")
        #expect(abs((r.x + r.maxX) / 2 - 150) < 1e-9)
    }

    @Test func aWalkNeverShowsACutEdgeNorLeavesTheWindow() {
        for r in [FloatFraming.rect(.bust, aspect: 1), FloatFraming.rect(.body, aspect: 0.4), FloatFraming.rect(.body, aspect: 2.0 / 3)] {
            for x in [-FloatStroll.reach, FloatStroll.reach] {
                let moved = FloatFraming.offset(x, in: r)
                if r.width >= 300 {
                    #expect(r.x + moved <= 1e-9 && r.maxX + moved >= 300 - 1e-9)
                } else {
                    #expect(r.x + moved >= -1e-9 && r.maxX + moved <= 300 + 1e-9)
                }
            }
            #expect(FloatFraming.offset(0, in: r) == 0)
        }
    }

    @Test func theWholeWindowShowsHerCanvasSoARaisedHandIsNotCut() {
        let framed = VRect(x: 60, y: 30, width: 228, height: 342)
        let r = FloatFraming.rect(.body, aspect: framed.width / framed.height)
        let shown = FloatFraming.canvas(framed, at: r)
        let k = 300 / shown.width
        #expect(abs(400 / shown.height - k) < 1e-9, "one scale both ways")
        #expect(abs((framed.x - shown.x) * k - r.x) < 1e-9 && abs((framed.y - shown.y) * k - r.y) < 1e-9)
    }
}

@Suite("Float: the status line")
struct FloatStatusTests {
    static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        return c
    }()
    /// A made-up morning, 9:00.
    static let now = calendar.date(from: DateComponents(year: 2031, month: 3, day: 4, hour: 9)) ?? Date(timeIntervalSince1970: 0)
    static func min(_ m: Double) -> Date { now.addingTimeInterval(m * 60) }

    func texts(_ facts: FloatFacts, care: Bool = false, flagged: @escaping (String) -> Bool = { _ in false }) -> [String] {
        FloatStatus.items(facts, care: care, now: Self.now, calendar: Self.calendar, flagged: flagged).map(\.text)
    }

    static let full = FloatFacts(
        due: [.init(id: "r1", kind: .reminder, text: "water the plants", at: now.addingTimeInterval(-60))],
        messages: [.init(id: "a", sender: "Alex"), .init(id: "b", sender: "Sam"), .init(id: "c", sender: "Alex")],
        next: [.init(title: "Lunch", at: now.addingTimeInterval(4 * 3600)),
               .init(title: "Dentist", at: now.addingTimeInterval(3600), leaveAt: now.addingTimeInterval(20 * 60))],
        lastReply: .init(text: "\nThe blue one suits you.\nWear it tonight.", at: now.addingTimeInterval(-600)))

    @Test func itSaysWhatIsGoingOnInOrder() {
        #expect(texts(Self.full) == ["Reminder: water the plants", "3 new messages: Alex, Sam",
                                     "Dentist at 10 · leave in 20 min", "The blue one suits you."])
    }

    @Test func itIsNeverEmptyButInCareItShowsNothing() {
        #expect(texts(FloatFacts()) == [FloatStatus.here])
        #expect(texts(Self.full, care: true).isEmpty)
        #expect(texts(FloatFacts(doing: .thinking), care: true).isEmpty)
        #expect(texts(FloatFacts(), care: true).isEmpty)
    }

    @Test func itSaysWhatSheIsDoingNow() {
        #expect(texts(FloatFacts(doing: .listening)) == ["Listening…"])
        #expect(texts(FloatFacts(doing: .thinking)) == ["Thinking about your message…"])
        #expect(texts(FloatFacts(doing: .replying(to: "Alex"))) == ["Replying to Alex…"])
        #expect(texts(FloatFacts(doing: .replying(to: "Alex"), hidden: true)) == ["Sending your reply…"])
        #expect(FloatFacts.doing(.talking, replyingTo: nil) == .talking)
        #expect(FloatFacts.doing(.idle, replyingTo: "Alex") == .replying(to: "Alex"))
        for quiet in [PetState.idle, .sad, .happy, .sleeping, .listeningForWakeWord] {
            #expect(FloatFacts.doing(quiet, replyingTo: nil) == nil, "\(quiet) is not announced")
        }
    }

    @Test func hiddenOrLockedItShowsNoNameAndNoWords() {
        var facts = Self.full
        facts.hidden = true
        #expect(texts(facts) == ["Reminder", "3 new messages", "Something at 10 · leave in 20 min"])
    }

    @Test func theCrisisScreenReadsEveryTextFirst() {
        let all = texts(Self.full) { _ in true }
        #expect(all == ["Reminder", "3 new messages", "Something at 10 · leave in 20 min"])
        // Flagged below the first line of her reply: the reply is not shown at all.
        let reply = FloatFacts(lastReply: .init(text: "Fine.\nBAD", at: Self.now))
        #expect(texts(reply) { $0.contains("BAD") } == [FloatStatus.here])
    }

    @Test func messagesAreCountedAndNamedNeverQuoted() {
        #expect(texts(FloatFacts(messages: [.init(id: "a", sender: "Alex")])) == ["New message from Alex"])
        #expect(texts(FloatFacts(messages: [.init(id: "a", sender: "Alex"), .init(id: "b", sender: "Alex")])) == ["2 new messages from Alex"])
        let four = ["Alex", "Sam", "Kim", "Noor"].map { FloatFacts.Message(id: $0, sender: $0) }
        #expect(texts(FloatFacts(messages: four)) == ["4 new messages: Alex, Sam +2"])
    }

    @Test func dueThingsAppearShortlyBeforeAndGoAfterAWhile() {
        func due(_ kind: HandsBooking.Kind, _ m: Double) -> [String] {
            texts(FloatFacts(due: [.init(id: "x", kind: kind, text: "tea", at: Self.min(m))]))
        }
        #expect(due(.timer, 3.5) == ["Timer in 4 min: tea"])
        #expect(due(.timer, -1) == ["Timer done: tea"])
        #expect(due(.reminder, 5) == ["Reminder in 5 min: tea"])
        #expect(due(.reminder, 30) == [FloatStatus.here])
        #expect(due(.reminder, -16) == [FloatStatus.here])
    }

    @Test func theNextThingSaysWhenToLeaveOnlyWhenKnown() {
        func next(_ at: Double, leave: Double?) -> [String] {
            texts(FloatFacts(next: [.init(title: "Dentist", at: Self.min(at), leaveAt: leave.map(Self.min))]))
        }
        #expect(next(60, leave: nil) == ["Dentist at 10"])
        #expect(next(60, leave: -1) == ["Dentist at 10 · time to leave"])
        #expect(next(-5, leave: nil) == [FloatStatus.here], "it began")
        #expect(next(13 * 60, leave: nil) == [FloatStatus.here], "too far ahead")
    }

    /// A phone with no Mac paired still has something worth saying.
    @Test func withNoMacItTellsThemWhatThePhoneKnows() {
        var facts = FloatFacts()
        facts.battery = 0.15
        facts.habits = ["drink water", "stretch"]
        facts.weather = "Rain's likely, so take a coat."
        #expect(texts(facts) == ["Battery at 15%. Time to charge?", "Today: drink water +1", "Rain's likely, so take a coat."])
        #expect(texts(facts, care: true).isEmpty)
        #expect(texts(facts) { _ in true } == ["Battery at 15%. Time to charge?", "Rain's likely, so take a coat."], "a flagged habit is not shown")
        facts.hidden = true
        #expect(texts(facts) == ["Battery at 15%. Time to charge?", "Rain's likely, so take a coat."])
        facts = FloatFacts()
        facts.battery = 0.21
        #expect(texts(facts) == [FloatStatus.here])
    }

    @Test func aLowBatteryIsNewsTwiceAtMost() {
        func news(_ level: Double) -> Set<String> {
            var facts = FloatFacts()
            facts.battery = level
            return FloatStatus.items(facts, care: false, now: Self.now, calendar: Self.calendar) { _ in false }.first?.news ?? []
        }
        #expect(news(0.20) == news(0.15))
        #expect(news(0.10).subtracting(news(0.15)).count == 1)
        #expect(news(0.05) == news(0.10))
    }

    @Test func aClearDayIsSaidInTheAfternoonAndTheWeatherOnlyWhileItHelps() {
        func at(_ hours: Double, _ facts: FloatFacts) -> [String] {
            FloatStatus.items(facts, care: false, now: Self.min(hours * 60), calendar: Self.calendar) { _ in false }.map(\.text)
        }
        var facts = FloatFacts()
        facts.dayClear = true
        facts.weather = "It drops below freezing."
        #expect(at(0, facts) == ["It drops below freezing."], "9:00: too early to call the day clear")
        #expect(at(4, facts) == ["It drops below freezing.", FloatStatus.clear])
        #expect(at(10, facts) == [FloatStatus.clear], "19:00: the day's weather is over")
        facts.hidden = true
        #expect(at(10, facts) == [FloatStatus.here])
    }

    @Test func somethingAboutToStartIsNewsAndSaidAloudOnlyByItsNameWithNoLeaveTime() {
        func item(_ m: Double, leave: Double? = nil, hidden: Bool = false) -> FloatStatusItem? {
            FloatStatus.items(FloatFacts(next: [.init(title: "Dentist", at: Self.min(m), leaveAt: leave.map(Self.min))], hidden: hidden),
                              care: false, now: Self.now, calendar: Self.calendar) { _ in false }.first
        }
        #expect(item(11)?.news.isEmpty == true && item(11)?.aloud == nil)
        #expect(item(8)?.text == "Dentist at 9:08 · in 8 min")
        #expect(item(8)?.news.count == 1 && item(8)?.aloud == "Dentist is in 8 minutes.")
        #expect(item(1)?.aloud == "Dentist is in 1 minute.")
        #expect(item(8, hidden: true)?.aloud == nil, "locked: no name, so not aloud")
        #expect(item(8, leave: -1)?.news.count == 1 && item(8, leave: -1)?.aloud == nil, "the leave nudge speaks for it")
    }

    @Test func anOldReplyAndALongOneAreCut() {
        #expect(texts(FloatFacts(lastReply: .init(text: "Hi", at: Self.min(-7 * 60)))) == [FloatStatus.here])
        let long = texts(FloatFacts(lastReply: .init(text: String(repeating: "word ", count: 60), at: Self.now)))
        #expect((long.first?.count ?? 999) <= FloatStatus.wordsMax)
    }
}

@Suite("Float: the line takes turns")
struct FloatTickerTests {
    static let a = FloatStatusItem(kind: .next, id: "next", text: "Dentist at 10")
    static let b = FloatStatusItem(kind: .lastReply, id: "reply", text: "The blue one.")
    static func mail(_ ids: String...) -> FloatStatusItem {
        FloatStatusItem(kind: .messages, id: "messages", text: "\(ids.count) new", news: Set(ids))
    }

    @Test func eachThingShowsAFewSecondsWithAGentleFade() {
        var ticker = FloatTicker()
        #expect(ticker.frame([Self.a, Self.b], at: 0) == FloatStatusFrame(text: "Dentist at 10"))
        #expect(ticker.frame([Self.a, Self.b], at: 4.9)?.text == "Dentist at 10")
        #expect(ticker.frame([Self.a, Self.b], at: 5) == FloatStatusFrame(text: "The blue one.", from: "Dentist at 10", mix: 0))
        #expect(ticker.frame([Self.a, Self.b], at: 5.25)?.mix == 0.5)
        #expect(ticker.frame([Self.a, Self.b], at: 5.5) == FloatStatusFrame(text: "The blue one."))
        #expect(ticker.frame([Self.a, Self.b], at: 10)?.text == "Dentist at 10", "round again")
    }

    @Test func oneThingStaysAndACountdownMovesInPlace() {
        var ticker = FloatTicker()
        _ = ticker.frame([Self.a], at: 0)
        #expect(ticker.frame([Self.a], at: 60) == FloatStatusFrame(text: "Dentist at 10"))
        var later = Self.a
        later.text = "Dentist at 10 · leave in 9 min"
        #expect(ticker.frame([later], at: 61) == FloatStatusFrame(text: later.text), "new words, no fade")
    }

    @Test func whatSheIsDoingTakesTheLineAtOnce() {
        var ticker = FloatTicker()
        _ = ticker.frame([Self.a, Self.b], at: 0)
        let doing = FloatStatusItem(kind: .doing, id: "doing", text: "Listening…")
        #expect(ticker.frame([doing, Self.a, Self.b], at: 1)?.text == "Listening…")
        #expect(ticker.frame([doing, Self.a, Self.b], at: 60)?.text == "Listening…")
        #expect(ticker.frame([Self.a, Self.b], at: 61)?.text == "Dentist at 10")
    }

    @Test func sheReactsToWhatIsNewOnceAndNotToWhatWasThere() {
        var ticker = FloatTicker()
        _ = ticker.frame([Self.mail("m1"), Self.a], at: 0)
        #expect(ticker.reacting(at: 0) == nil, "there when she came out: no news")
        #expect(ticker.takeArrival() == nil)
        _ = ticker.frame([Self.mail("m1"), Self.a], at: 6)
        #expect(ticker.frame([Self.mail("m1", "m2"), Self.a], at: 7)?.text == "2 new", "news takes the line")
        #expect(ticker.reacting(at: 7) == 0)
        #expect(ticker.takeArrival()?.id == "messages")
        #expect(ticker.takeArrival() == nil, "once")
        _ = ticker.frame([Self.mail("m1", "m2"), Self.a], at: 8)
        #expect(ticker.reacting(at: 7 + FloatTicker.reaction) == nil)
        // One was answered, the other is older: nothing new.
        _ = ticker.frame([Self.mail("m1"), Self.a], at: 20)
        #expect(ticker.takeArrival() == nil)
    }

    @Test func newsWaitsWhileSheIsBusy() {
        var ticker = FloatTicker()
        let doing = FloatStatusItem(kind: .doing, id: "doing", text: "Talking to you…")
        _ = ticker.frame([Self.a], at: 0)
        #expect(ticker.frame([doing, Self.mail("m1"), Self.a], at: 1)?.text == "Talking to you…")
        #expect(ticker.reacting(at: 1) == nil)
        #expect(ticker.frame([Self.mail("m1"), Self.a], at: 9)?.text == "1 new")
        #expect(ticker.reacting(at: 9) == 0)
    }

    @Test func careClearsTheLineAndItsReaction() {
        var ticker = FloatTicker()
        _ = ticker.frame([Self.a], at: 0)
        _ = ticker.frame([Self.mail("m1"), Self.a], at: 1)
        #expect(ticker.frame([], at: 1.5) == nil)
        #expect(ticker.reacting(at: 1.6) == nil)
        #expect(ticker.takeArrival() == nil)
        // After care, what came meanwhile is on the line again without its old words fading in.
        #expect(ticker.frame([Self.a], at: 100) == FloatStatusFrame(text: "Dentist at 10"))
    }
}

@Suite("Float: spoken updates go through the gate")
struct FloatSpokenTests {
    static let now = FloatStatusTests.now
    static let quiet = QuietHours(start: ClockTime(hour: 23, minute: 0), end: ClockTime(hour: 7, minute: 0))
    static let gate = ProactiveGate(quiet: quiet, calendar: FloatStatusTests.calendar)
    static func arrived(_ text: String) -> FloatStatusItem { FloatStatusItem(kind: .messages, id: "messages", text: text, news: ["m"]) }

    @Test func onlyNewMessagesAreAnnouncedAndItsWordsReadAloud() {
        #expect(FloatSpoken.item(FloatStatusItem(kind: .due, id: "due-1", text: "Reminder: tea", news: ["rang-1"]), now: Self.now) == nil)
        #expect(FloatSpoken.item(Self.arrived("New message from Alex"), now: Self.now)?.text == "You have a new message from Alex.")
        #expect(FloatSpoken.item(Self.arrived("New message"), now: Self.now)?.text == "You have a new message.")
        #expect(FloatSpoken.item(Self.arrived("4 new messages: Alex, Sam +2"), now: Self.now)?.text
                == "You have 4 new messages from Alex, Sam and others.")
    }

    @Test func somethingStartingSoonGoesThroughTheSameGate() throws {
        let soon = FloatStatusItem(kind: .next, id: "next", text: "Dentist at 9:08 · in 8 min", news: ["soon-1"], aloud: "Dentist is in 8 minutes.")
        let item = try #require(FloatSpoken.item(soon, now: Self.now))
        #expect(item.kind == .floatUpdate && item.text == "Dentist is in 8 minutes." && !item.topic.contains("Dentist"))
        #expect(Self.gate.check(item, ledger: ProactiveLedger(), now: Self.now, careEpisode: true).reason == .careEpisode)
        // A low battery, a habit, the weather, her reply: shown, never said unasked.
        for kind in FloatStatusItem.Kind.allCases where kind != .messages && kind != .next {
            #expect(FloatSpoken.item(FloatStatusItem(kind: kind, id: "x", text: "made up", news: ["n"], aloud: "made up"), now: Self.now) == nil)
        }
    }

    @Test func theGateHoldsThemByCareQuietHoursTheBudgetAndACooldown() throws {
        let item = try #require(FloatSpoken.item(Self.arrived("New message from Alex"), now: Self.now))
        #expect(item.kind.counted && item.kind.heldInCare && !item.kind.replacesUnread)
        #expect(!item.topic.contains("Alex"))
        var ledger = ProactiveLedger()
        #expect(Self.gate.check(item, ledger: ledger, now: Self.now, careEpisode: false).passes)
        #expect(Self.gate.check(item, ledger: ledger, now: Self.now, careEpisode: true).reason == .careEpisode)
        var night = item
        night.at = Self.now.addingTimeInterval(-3 * 3600)
        #expect(Self.gate.check(night, ledger: ledger, now: night.at, careEpisode: false).decision == .skip(.quietHours), "skipped, not said later")
        ledger.record(item, now: Self.now)
        let soon = try #require(FloatSpoken.item(Self.arrived("New message from Alex"), now: Self.now.addingTimeInterval(600)))
        #expect(Self.gate.check(soon, ledger: ledger, now: soon.at, careEpisode: false).decision == .skip(.cooldown))
        // The same words later in the day are news again, until the day's two are spent.
        let later = try #require(FloatSpoken.item(Self.arrived("New message from Alex"), now: Self.now.addingTimeInterval(5 * 3600)))
        #expect(Self.gate.check(later, ledger: ledger, now: later.at, careEpisode: false).passes)
        ledger.record(later, now: later.at)
        let third = try #require(FloatSpoken.item(Self.arrived("New message from Sam"), now: Self.now.addingTimeInterval(10 * 3600)))
        #expect(Self.gate.check(third, ledger: ledger, now: third.at, careEpisode: false).decision == .skip(.budget))
        #expect(Self.gate.check(later, ledger: ProactiveLedger(), now: later.at, careEpisode: false,
                                presence: ProactivePresence(onCall: true)).decision
                == .pass(at: later.at, interruption: .passive, voice: false), "on a call: the line, no voice")
    }

    @Test func herVoiceInTheWindowIsHeldWheneverItMayNotSound() {
        func may(on: Bool = true, care: Bool = false, presence: ProactivePresence = .free, quiet: Bool = false, snoozed: Date? = nil) -> Bool {
            FloatSpoken.voiceMayPlay(on: on, care: care, presence: presence, quiet: quiet, snoozedUntil: snoozed, now: Self.now)
        }
        #expect(may())
        #expect(!may(on: false))
        #expect(!may(care: true))
        #expect(!may(presence: ProactivePresence(onCall: true)))
        #expect(!may(presence: ProactivePresence(carPlay: true)))
        #expect(!may(quiet: true))
        #expect(!may(snoozed: Self.now.addingTimeInterval(60)))
        #expect(may(snoozed: Self.now.addingTimeInterval(-60)))
    }

    @Test func theCrisisScreenReadsATextOnce() {
        var kept = FloatScreened()
        var reads = 0
        for _ in 0..<5 { _ = kept.flagged("made up") { _ in reads += 1; return true } }
        #expect(reads == 1)
        #expect(kept.flagged("made up") { _ in false })
    }
}
