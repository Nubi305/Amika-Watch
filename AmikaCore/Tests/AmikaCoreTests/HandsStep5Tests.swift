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
    { "don't let me forget \($0) tonight at 8" }, { "set a reminder for 4pm, \($0)" }, { "remind me to \($0)" }, { "grocery list: add \($0)" },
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

    /// (b) The full screen is given the carried words by HandsFullScreen.care itself, before the hands are asked:
    /// a screen that knows a line only said alone flags the turn that frames it.
    @Test func theFullScreenIsGivenTheCarriedWordsAlone() async throws {
        let line = try #require(try CrisisBackstopTests.vectors().card.first)
        let alone: HandsFullScreen.Screen = { text in flat(text) == flat(line) ? CareNotice(categories: [.selfHarm]) : nil }
        #expect(await alone("put " + line + " on my shopping list") == nil)
        let care = await HandsFullScreen.care(heard: "text Dana saying " + line, said: nil, care: nil, screen: alone)
        #expect(care?.kind == "crisis")
        #expect(await HandsFullScreen.care(heard: "text Dana saying see you at six", said: nil, care: nil, screen: alone) == nil)
    }

    /// (b) A form is used only when the rules read its order: one whose order they do not read never stands in
    /// front of one they do.
    @Test func aFormWhoseOrderTheRulesDoNotReadIsPassedOver() {
        let unread = HandsSaidMore.Read(order: "zzz qqq", free: [])
        let read = HandsSaidMore.Read(order: "set a timer for 5 minutes", free: [])
        #expect(Hands.firstRuled([unread, read]) == read)
        #expect(Hands.firstRuled([unread]) == nil)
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
        // a short day that would land in the thing is left as said, with no article before it either
        #expect(Hands.said("remind me to call sun at 5pm").text == "remind me to call sun at 5pm")
        #expect(booked("remind me to call sun at 5pm")?.text == "call sun")
        #expect(Hands.said("remind me to ring fri at 5pm").text == "remind me to ring fri at 5pm")
        // and where it is the day, it is read as the day
        let sat = booked("remind me to ring the vet at 4pm on sat")
        #expect(sat.map { clock.calendar.component(.weekday, from: Date(timeIntervalSince1970: $0.fireAt)) } == 7)
        #expect(sat?.text.lowercased().contains("sat") == false)
        // "the sun at 5pm" is no Sunday: the thing is kept and it is set for today (a Tuesday)
        let sun = booked("remind me to check the sun at 5pm")
        #expect(sun?.text == "check the sun")
        #expect(sun.map { clock.calendar.component(.weekday, from: Date(timeIntervalSince1970: $0.fireAt)) } == 3)
        // a short day the rules would leave in the thing stays as they said it
        #expect(booked("remind me at 4pm to ring the vet sat")?.text == "ring the vet sat")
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
            // no form reads it at all: the mood is one of the closed set in the form itself, not only in the rules after it
            #expect(HandsSaidMore.reads(SpokenForms.canon(talk)).allSatisfy { !$0.order.hasPrefix("play ") }, "\(talk)")
        }
    }

    /// (c) A wish for a reminder is an order only with its when; a wish to be up only with a clock time (am or pm
    /// said) and nothing after it.
    @Test func aWishIsAnOrderOnlyWithItsSlots() {
        #expect(Hands.intent("i need a reminder at 4pm to ring the vet") == .reminder)
        #expect(Hands.intent("i need a reminder that things get better") == nil)
        #expect(HandsSaidMore.reads("i need a reminder that things get better").isEmpty)  // no form, not only no rule after it
        #expect(Hands.intent("i want a reminder to breathe sometimes") == nil)
        #expect(Hands.intent("wake me at 6am tomorrow") == .alarm)
        #expect(Hands.intent("i want to wake up at 9am on sunday") == .alarm)
        for talk in ["i want to wake up early for once", "i need to be up at 6am tomorrow but i can't sleep", "i want to wake up at 9 and feel fine",
                     "i wanted to wake up at 9am"] {
            #expect(Hands.intent(talk) == nil, "\(talk)")
        }
    }

    /// (c) A name is a name: "I'm" after it starts their words; and an hour nobody said is never booked.
    @Test func aNameIsNotSplitAndAnHourIsNotGuessed() {
        #expect(HandsCompose.order("text Sam I'm running late") == ComposeOrder(kind: .message, to: "Sam", body: "I'm running late"))
        #expect(HandsCompose.order("text Dana Okafor I'm running late") == ComposeOrder(kind: .message, to: "Dana Okafor", body: "I'm running late"))
        #expect(HandsCompose.order("send a text to Dana I'm outside") == ComposeOrder(kind: .message, to: "Dana", body: "I'm outside"))
        // two numbers said: which is the hour is not guessed. She asks, or books the 6 they said, never the 2.
        for said in ["set an alarm friday for the 2 of us at 6", "set an alarm monday morning for the 2 of us at 6",
                     "an alarm monday morning for us 2 at 6"] {
            let two = reply(said)
            if case .book(let b)? = two?.actions.first {
                #expect([6, 18].contains(clock.calendar.component(.hour, from: Date(timeIntervalSince1970: b.fireAt))), "\(said)")
            } else {
                #expect(two?.actions.isEmpty != false, "\(said)")
            }
        }
        // with one number said, the day the rules lost is read again from the parts
        if case .book(let b)? = reply("set an alarm monday morning at 6")?.actions.first {
            #expect(clock.calendar.component(.weekday, from: Date(timeIntervalSince1970: b.fireAt)) == 2)
            #expect(clock.calendar.component(.hour, from: Date(timeIntervalSince1970: b.fireAt)) == 6)
        } else { Issue.record("set an alarm monday morning at 6 is not booked") }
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
        // and the calendar's reader reads the order as today's span, not the next 24 hours
        for said in ["what does my day look like", "what have i got on later"] {
            let order = Hands.said(SpokenForms.canon(said)).text
            if case .scope(let span)? = HandsCalendarAsk.read(SpokenForms.canon(order), clock: clock) {
                #expect(span.label == "today", "\(said): \(span.label)")
            } else { Issue.record("\(said): \(order) is not read as a day") }
        }
        #expect(Hands.intent("what does my dog look like to you") == nil)
    }

    /// (d) A reminder order whose leftover words are only the order's own has no words yet; a thing joined by "to"
    /// is kept even when its words are such words. The thing then said in the next turn completes it.
    @Test func aReminderOfOnlyOrderWordsHasNoWordsYet() throws {
        for said in ["set a reminder for tomorrow at 9am", "put a reminder in for thursday 2pm", "I want a reminder at quarter past six this evening",
                     "can you remind me at 4:30 this afternoon"] {
            let b = try #require(booked(said), "\(said)")
            #expect(b.text == HandsReminder.defaultText, "\(said): \(b.text)")
            let line = reply(said)?.text ?? ""
            #expect(line.hasPrefix("Okay. I'll remind you ") && !line.contains(" to ") && !line.contains(" about "), "\(line)")
        }
        #expect(booked("remind me at 5pm to set up")?.text == "set up")
        #expect(booked("remind me at 5pm to call the vet")?.text == "call the vet")
        var slot = HandsSlot()
        _ = slot.turn("set a reminder for tomorrow at 9am", now: t0)
        let next = slot.turn("to email the landlord", now: t0.addingTimeInterval(6))
        let whole = try #require(next)
        #expect(whole.intent == .reminder && booked(whole.text)?.text == "email the landlord")
        var about = HandsSlot()
        _ = about.turn("can you remind me at 4:30 this afternoon", now: t0)
        let form = about.turn("about the dentist form", now: t0.addingTimeInterval(6))
        #expect(try booked(#require(form).text)?.text == "the dentist form")
    }

    /// (d) A wish to write to someone, with no words: she asks what it should say and opens nothing. With more said
    /// it is talk, as before; a wish to call is talk, as the shipped tests have it.
    @Test func aWishToWriteAsksForTheWords() {
        for (said, to) in [("I want to text Ingrid", "Ingrid"), ("let's send a message to Elena", "Elena"), ("new message to Bea", "Bea"),
                           ("Could you message Ravi for me?", "Ravi"), ("i need to message Dana", "Dana"), ("text my friend Kofi", "Kofi")] {
            #expect(Hands.intent(said) == .compose, "\(said)")
            let r = reply(said)
            #expect(r?.text == HandsCompose.askWords(to) && r?.actions.isEmpty == true, "\(said): \(String(describing: r))")
        }
        for talk in ["text Sam?", "I want to text Ingrid but I'm scared to", "i need to message Dana back at some point", "I need to call my mom",
                     "should I text him?", "a message to Bea would be awkward", "I wanted to text Ingrid", "new message from Bea"] {
            #expect(Hands.intent(talk) == nil, "\(talk)")
        }
        // who they are to them with no name after is who, as before; other words after it are the message
        #expect(reply("text my friend running late")?.actions == [.compose(ComposeOrder(kind: .message, to: "my friend", body: "running late"))])
        // the order's polite end is no message: she asks for the words
        #expect(HandsCompose.order("message Hana for me") == ComposeOrder(kind: .message, to: "Hana"))
        #expect(HandsCompose.order("text Hana please") == ComposeOrder(kind: .message, to: "Hana"))
        #expect(HandsCompose.order("text Hana please call me") == ComposeOrder(kind: .message, to: "Hana", body: "please call me"))
        // only who someone is to them (a closed set) is followed by their name
        #expect(HandsCompose.order("text my love Always")?.to != "Always")
        #expect(HandsCompose.order("text my love Always")?.body != nil)
        #expect(HandsCompose.relationThenName("my friend Kofi") == "Kofi")
        for who in ["my love Always", "my new Phone", "my old Nokia"] { #expect(HandsCompose.relationThenName(who) == nil, "\(who)") }
    }

    /// (d) What the music is for, said after a known mood, and a polite end after a comma.
    @Test func whatTheMusicIsForAndAPoliteEnd() {
        #expect(HandsMusic.order(Hands.said("Play something calm for dinner").text) == .play(mood: "calm", artist: nil))
        #expect(HandsMusic.order(Hands.said("put some happy songs on").text) == .play(mood: "happy", artist: nil))
        #expect(HandsMusic.order(Hands.said("got any mellow tunes for the evening").text) == .play(mood: "mellow", artist: nil))
        #expect(HandsMusic.order(Hands.said("put on something relaxing").text) == .play(mood: "relaxing", artist: nil))
        #expect(reply("Give Tomas a call, please.")?.actions == [.compose(ComposeOrder(kind: .call, to: "Tomas"))])
        for talk in ["put some weight on", "got any happy news for me", "play something for the kids while I cook", "got any plans for the evening",
                     "something calm for dinner would be nice"] {
            #expect(Hands.intent(talk) != .music, "\(talk)")
        }
    }

    /// (d) More ways to ask how a day looks; a day that is no day is talk.
    @Test func howADayLooks() {
        #expect(Hands.said(SpokenForms.canon("tell me what tomorrow looks like")).text == "what's on my calendar tomorrow")
        #expect(Hands.said(SpokenForms.canon("what have i got on later")).text == "what's on my calendar today")
        #expect(Hands.said(SpokenForms.canon("show me what my day looks like")).text == "what's on my calendar today")
        for said in ["tell me what tomorrow looks like", "what have i got on later", "what's friday looking like"] {
            #expect(Hands.intent(said) == .calendar, "\(said)")
        }
        for talk in ["tell me what love looks like", "what have i got on my shirt", "tell me what tomorrow looks like in your dreams"] {
            #expect(Hands.intent(talk) == nil, "\(talk)")
        }
    }
}
