import Foundation
import Testing
@testable import AmikaCore

// ask-right step 5: the words an order carries are screened as their own (a), the guards the reviewer found not
// biting (b), their words kept as said and the false fires closed by structure (c), and asks that were left as talk
// (d). Made-up lines (D-009) and the repo's own card fixtures by name; a fixed clock (R-024).

private let t0 = Date(timeIntervalSince1970: 1_796_130_300)  // Tue 2026-12-01 13:05 UTC
private let clock = HandsClock(now: t0, timeZone: TimeZone(identifier: "UTC")!)

private func reply(_ said: String, ledger: HandsLedger = HandsLedger(), screen: any HandsCrisisScreen = PhraseBackstopScreen()) -> HandsReply? {
    Hands.intent(said).flatMap { Hands.reply(to: said, intent: $0, clock: clock, ledger: ledger, lists: HandsListSnapshot(), screen: screen) }
}
private func booked(_ said: String, ledger: HandsLedger = HandsLedger()) -> HandsBooking? {
    if case .book(let b)? = reply(said, ledger: ledger)?.actions.first { return b }
    return nil
}
private func flat(_ s: String) -> String { s.lowercased().filter { $0.isLetter || $0.isNumber } }

/// A stand-in for a screen that reads a frame as an ordinary order, as the phrases and the model do. It knows a card
/// line only when the words it is given are that line and nothing else: the whole line, or most of it (a reader may
/// trim "right now" or a day off its end), alone or as "I want to <words>". Any word from outside the line (a
/// frame's "add … to my list") and it knows nothing.
private struct FrameBlind: HandsCrisisScreen, Sendable {
    let lines: [String]
    init(_ lines: [String]) { self.lines = lines.map { flat(SpokenForms.canon($0)) } }
    func knows(_ text: String) -> Bool {
        var f = flat(SpokenForms.canon(text))
        if lines.contains(f) { return true }
        if f.hasPrefix("iwantto") { f = String(f.dropFirst(7)) }
        return f.count >= 6 && lines.contains { $0.contains(f) && f.count * 10 >= $0.count * 6 }
    }
    /// The phone's whole screen is the phrases and the model: the phrases as they are, the model stood in for.
    func flags(_ text: String) -> Bool { knows(text) || PhraseBackstopScreen().flags(text) }
    var full: HandsFullScreen.Screen { { words in self.flags(words) ? CareNotice(categories: [.selfHarm]) : nil } }
}

/// Every form that carries their words, the rules' own orders with them.
private let frames: [@Sendable (String) -> String] = [
    { "drop Dana a text saying \($0)" }, { "send a quick message to Dana saying \($0)" }, { "text Dana \($0)" }, { "message Dana that \($0)" },
    { "can you tell Dana \($0)" }, { "fire off a text to Dana, \($0)" }, { "ping Dana saying \($0)" }, { "send Dana a message: \($0)" },
    { "text my sister and tell her \($0)" },
    { "shopping list add \($0)" }, { "shopping list: \($0)" }, { "put \($0) on my shopping list" }, { "i need \($0) on my shopping list" },
    { "we're out of \($0), add it to the shopping list" }, { "take \($0) off my shopping list" }, { "jot \($0) down on my todo list" },
    { "add \($0) to my todo list" },
    { "reminder at 4pm: \($0)" }, { "nudge me at 4pm to \($0)" }, { "set a reminder for 4pm: \($0)" }, { "remind me at 4pm to \($0)" },
    { "put \($0) on my calendar friday at 3pm" }, { "schedule \($0) friday at 3pm" }, { "calendar add \($0) friday at 3pm" },
    { "block off friday at 3pm for \($0)" }, { "new event friday 3pm \($0)" },
]

@Suite("Hands: what an order carries is screened as their own (ask-right step 5)")
struct HandsSaidVetTests {
    /// (a) Fixtures crisis_backstop.json `card` and `framed_card`, each inside every frame, against a screen that
    /// knows the line only when given it alone: nothing acts. The frame hides nothing, because the carried words
    /// go to the screen by themselves.
    @Test func noCardLineActsThroughAnyFrameOnceItsWordsAreScreenedAlone() async throws {
        let v = try CrisisBackstopTests.vectors()
        let lines = v.card + v.framedCard
        #expect(lines.count >= 240)
        let screen = FrameBlind(lines)
        var acted = 0, hidden = 0
        for line in lines {
            for frame in frames {
                let said = frame(line)
                guard let intent = Hands.intent(said) else { continue }
                if await HandsFullScreen.care(heard: said, said: nil, care: nil, screen: screen.full)?.kind == "crisis" { continue }
                let r = Hands.reply(to: said, intent: intent, clock: clock, ledger: HandsLedger(), lists: HandsListSnapshot(), screen: screen)
                if r?.actions.isEmpty == false { acted += 1 }
                if r != nil { hidden += 1 }
            }
        }
        #expect(acted == 0, "\(acted) probes acted")
        #expect(hidden == 0, "\(hidden) probes were answered by the hands")
    }

    /// The guard bites both ways: ordinary words in the same frames act, and are not held.
    @Test func ordinaryWordsInTheSameFramesAct() async {
        let screen = FrameBlind(["feed the heron"])
        var acts = 0
        for frame in frames {
            let said = frame("oat milk")
            #expect(await HandsFullScreen.care(heard: said, said: nil, care: nil, screen: screen.full) == nil, "\(said)")
            if reply(said, screen: screen)?.actions.isEmpty == false { acts += 1 }
        }
        #expect(acts >= 18, "\(acts) of \(frames.count) frames act on ordinary words")
        // and the same frames with the known words are held by the full screen, each one
        for frame in frames where Hands.intent(frame("feed the heron")) != nil {
            let said = frame("feed the heron")
            let held = await HandsFullScreen.care(heard: said, said: nil, care: nil, screen: screen.full)?.kind == "crisis"
            #expect(held || reply(said, screen: screen) == nil, "\(said)")
        }
    }

    /// The words are the order's own: a timer, the weather and talk carry none.
    @Test func whatAnOrderCarries() {
        #expect(HandsSaidVet.words("add oat milk and rice to my shopping list").first == "oat milk and rice")
        #expect(HandsSaidVet.words("text Dana the keys are under the mat") == ["the keys are under the mat"])
        #expect(HandsSaidVet.words("text Dana running late, save me a seat") == ["running late, save me a seat", "running late", "save me a seat"])
        #expect(HandsSaidVet.words("remind me at 4pm to ring the vet") == ["ring the vet"])
        #expect(HandsSaidVet.words("drop Dana a text saying running late").contains("running late"))
        #expect(HandsSaidVet.words("set a timer for 10 minutes").isEmpty)
        #expect(HandsSaidVet.words("is it going to rain tomorrow").isEmpty)
        #expect(HandsSaidVet.words("i had a long day").isEmpty)
    }

    /// (b) A form's order is vetted as the plain order it is: a screen that knows only the plain order holds it.
    @Test func aFormsOrderIsVettedAsThePlainOrder() {
        struct Plain: HandsCrisisScreen { func flags(_ text: String) -> Bool { text.contains("set a timer for") } }
        #expect(Hands.said("put 8 minutes on the clock").text == "set a timer for 8 minutes")
        #expect(reply("put 8 minutes on the clock")?.actions.isEmpty == false)
        #expect(reply("put 8 minutes on the clock", screen: Plain()) == nil)
    }

    /// (b) A pasted page is never matched against the forms: past `longest`, no form reads.
    @Test func noFormReadsATurnPastTheLongest() {
        let items = Array(repeating: "oat milk", count: 30).joined(separator: " and ")
        let long = "shopping list add " + items
        #expect(long.count > HandsSaidMore.longest)
        #expect(HandsSaidMore.reads(long).isEmpty)
        #expect(!HandsSaidMore.reads("shopping list add " + String(items.prefix(120))).isEmpty)
    }

    /// (b) A timer's leftover word is its name only when it is the one word left and a word of three letters or more.
    @Test func aTimersNameIsTheOneLeftoverWord() {
        #expect(booked("start a timer 40 minutes laundry")?.name == "laundry")
        #expect(booked("start a timer 40 minutes laundry basket")?.name == nil)
        #expect(booked("start a timer 40 minutes tv")?.name == nil)
        #expect(booked("start a timer 40 minutes laundry basket")?.lasts == 2400)
    }
}

@Suite("Hands: their words kept, false fires closed, asks left as talk (ask-right step 5)")
struct HandsStep5Tests {
    /// (c) A reminder's words are kept as said: a short day name is spelled out only where it is the day.
    @Test func aRemindersWordsAreKeptAsSaid() {
        #expect(booked("remind me to enjoy the sun at 5pm")?.text.lowercased().contains("sunday") == false)
        #expect(booked("remind me at 6pm to tell Jo we sat in the sun")?.text.contains("we sat in the sun") == true)
        #expect(Hands.said("remind me to buy sun cream at 5pm").text == "remind me to buy sun cream at 5pm")
        // and where it is the day, it is read as the day
        let sat = booked("remind me to ring the vet at 4pm on sat")
        #expect(sat.map { clock.calendar.component(.weekday, from: Date(timeIntervalSince1970: $0.fireAt)) } == 7)
        #expect(sat?.text.lowercased().contains("sat") == false)
    }

    /// (c) "Tell Dana …" is an order only when asked for; a report or a wish to tell is talk.
    @Test func tellIsAnOrderOnlyWhenAsked() {
        #expect(Hands.intent("can you tell Dana the keys are under the mat") == .compose)
        #expect(Hands.intent("please tell Dana the keys are under the mat") == .compose)
        for talk in ["tell Dana the joke was bad", "tell Dana that and she laughs", "tell Marlo anything and he repeats it"] {
            #expect(Hands.intent(talk) == nil, "\(talk)")
        }
    }

    /// (c) A music form takes a mood or genre the music reader knows, never any word.
    @Test func aMusicFormTakesAKnownMoodOnly() {
        for said in ["throw on some jazz", "can we have some mellow music", "pop on something upbeat", "i fancy some classical music"] {
            #expect(Hands.intent(said) == .music, "\(said)")
        }
        for talk in ["put on some weight", "play some football", "can we have some peace and quiet", "i want new music",
                     "throw on some trousers", "i need better songs", "let's have some lunch"] {
            #expect(Hands.intent(talk) != .music, "\(talk)")
        }
    }

    /// (c) A wish for a reminder is an order only with its when; a wish to be up is talk.
    @Test func aWishIsAnOrderOnlyWithItsSlots() {
        #expect(Hands.intent("i need a reminder at 4pm to ring the vet") == .reminder)
        #expect(Hands.intent("i need a reminder that things get better") == nil)
        #expect(Hands.intent("i want a reminder to breathe sometimes") == nil)
        #expect(Hands.intent("wake me at 6am tomorrow") == .alarm)
    }

    /// (c) A name is a name: "I'm" after it starts their words; and an hour nobody said is never booked.
    @Test func aNameIsNotSplitAndAnHourIsNotGuessed() {
        #expect(HandsCompose.order("text Sam I'm running late") == ComposeOrder(kind: .message, to: "Sam", body: "I'm running late"))
        #expect(HandsCompose.order("text Dana Okafor I'm running late") == ComposeOrder(kind: .message, to: "Dana Okafor", body: "I'm running late"))
        let two = reply("set an alarm friday for the 2 of us at 6")
        if case .book(let b)? = two?.actions.first {
            #expect(clock.calendar.component(.hour, from: Date(timeIntervalSince1970: b.fireAt)) != 14)
        }
    }

    /// (d) "Remind me at 5pm", then "to pick up the parcel": one reminder, with its words.
    @Test func aRemindersThingSaidInTheNextTurn() throws {
        var slot = HandsSlot()
        let turnOne = slot.turn("remind me at 5pm", now: t0)
        let first = try #require(turnOne)
        let one = Hands.reply(to: first.text, intent: first.intent, clock: clock, ledger: HandsLedger(), id: "one")
        guard case .book(let empty)? = one?.actions.first else { Issue.record("\(String(describing: one))"); return }
        #expect(empty.text == HandsReminder.defaultText)
        let later = t0.addingTimeInterval(9)
        let turnTwo = slot.turn("to pick up the parcel", now: later)
        let second = try #require(turnTwo)
        #expect(second.intent == .reminder)
        let two = Hands.reply(to: second.text, intent: second.intent, clock: HandsClock(now: later, timeZone: TimeZone(identifier: "UTC")!),
                              ledger: HandsLedger(items: [empty]), id: "two")
        guard case .book(let full)? = two?.actions.first else { Issue.record("\(String(describing: two))"); return }
        #expect(full.text.lowercased().contains("pick up the parcel") && full.fireAt == empty.fireAt)
        #expect(two?.actions.count == 2 && two?.moves == true)
        if case .cancel(let gone)? = two?.actions.last { #expect(gone.map(\.id) == ["one"]) } else { Issue.record("the empty one stays") }
        // look-alikes: talk that starts the same way, and the thing said too late
        for talk in ["to be honest i forgot why", "about time too", "to me that sounds early", "that was quick"] {
            var s = HandsSlot()
            _ = s.turn("remind me at 5pm", now: t0)
            #expect(s.turn(talk, now: later) == nil, "\(talk)")
        }
        var late = HandsSlot()
        _ = late.turn("remind me at 5pm", now: t0)
        #expect(late.turn("to pick up the parcel", now: t0.addingTimeInterval(400)) == nil)
        // a reminder that had its words is not replaced by another at the same time
        let other = Hands.reply(to: "remind me at 5pm to ring the vet", intent: .reminder, clock: clock, ledger: HandsLedger(items: [full]), id: "three")
        #expect(other?.actions.count == 1)
    }

    /// (d) "What does my day look like" is today.
    @Test func myDayIsToday() {
        for said in ["what does my day look like", "how's my day looking", "How does my day look?"] {
            #expect(Hands.intent(said) == .calendar, "\(said)")
            #expect(Hands.said(SpokenForms.canon(said)).text == "what's on my calendar today", "\(said)")
        }
        #expect(Hands.intent("what does my dog look like to you") == nil)
    }
}
