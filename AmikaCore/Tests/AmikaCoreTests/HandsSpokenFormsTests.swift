import Foundation
import Testing
@testable import AmikaCore

// Real tasks step 2, round 1 (docs/briefs/real-tasks.md): spoken and typed forms (SpokenForms) and an untimed errand
// reminder that asks when, the next turn's time booking it. Made-up sentences only (D-009); a fixed clock (R-024).

private let t0 = Date(timeIntervalSince1970: 1_796_130_300)  // Tue 2026-12-01 13:05 UTC
private let utc = TimeZone(identifier: "UTC")!

private func reply(_ r: (intent: HandsIntent, text: String, among: HandsListed?)?, at now: Date = t0) -> HandsReply? {
    guard let r else { return nil }
    return Hands.reply(to: r.text, intent: r.intent, clock: HandsClock(now: now, timeZone: utc), ledger: HandsLedger(), id: "r1")
}

private func booked(_ r: HandsReply?) -> [HandsBooking] {
    (r?.actions ?? []).compactMap { if case .book(let b) = $0 { b } else { nil } }
}

@Suite("Hands: spoken forms, and an untimed errand reminder asks when (real tasks round 1)")
struct HandsSpokenFormsTests {
    @Test(arguments: [
        ("remnd me tmrw at 9 to water the ferns", "2026-12-02 09:00"),
        ("pls remind me in an hour and a half to move the car", "2026-12-01 14:35"),
        ("don't let me forget to call the plumber at 4pm", "2026-12-01 16:00"),
        ("give me a nudge in 20 minutes to drink some water", "2026-12-01 13:25"),
        ("I have to pick up the dry cleaning at 5pm, can you remind me", "2026-12-01 17:00"),
    ])
    func spokenFormsBook(_ said: String, _ at: String) throws {
        var slot = HandsSlot()
        let got = slot.turn(said, now: t0)
        let b = try #require(booked(reply(got)).first, "\(said)")
        let f = DateFormatter()
        f.timeZone = utc
        f.dateFormat = "yyyy-MM-dd HH:mm"
        #expect(f.string(from: Date(timeIntervalSince1970: b.fireAt)) == at, "\(said)")
    }

    /// Talk stays talk: what canon leaves alone, and what it rewrites but no rule books.
    @Test(arguments: ["I need to remember to breathe", "it reminds me of home", "my cancer scare was last year",
                      "the timer is broken", "time flies", "Remind me to go easy on myself", "remind me to breathe",
                      "Please remind me to slow down when it gets like this", "Remind me to stretch every two hours.",
                      "Grandma always used to remind me to stand up straight.", "remind me to not wake up",
                      "remind me to never answer her calls again"])
    func talkIsNotTaken(_ said: String) {
        var slot = HandsSlot()
        let r = slot.turn(said, now: t0)
        #expect(booked(reply(r)).isEmpty, "\(said)")
        #expect(r == nil, "\(said)")
        #expect(slot.asked == nil, "\(said)")
    }

    /// review-48 (after the lead's place-remind merge): "when I get home" is a place reminder now, not talk; it books
    /// no clock reminder and the slot asks no time.
    @Test func aWhenIGetHomeReminderIsAPlaceReminder() {
        var slot = HandsSlot()
        let r = slot.turn("remind me to call mum when I get home", now: t0)
        #expect(r?.intent == .placeReminder)
        #expect(booked(reply(r)).isEmpty)
        #expect(slot.asked == nil)
    }

    @Test(arguments: [("remind me to water the plants", "at 5pm", "2026-12-01 17:00", "water the plants"),
                      ("remind me to defrost the chicken", "in 40 minutes", "2026-12-01 13:45", "defrost the chicken"),
                      ("I need a reminder to call the garage", "uh Thursday at 9am", "2026-12-03 09:00", "call the garage"),
                      ("remind me to take out the recycling", "half past three", "2026-12-01 15:30", "take out the recycling")])
    func anUntimedErrandAsksWhenAndTheNextTurnBooks(_ order: String, _ answer: String, _ at: String, _ what: String) throws {
        var slot = HandsSlot()
        let first = reply(slot.turn(order, now: t0))
        #expect(first?.text == HandsReminder.askWhen, "\(order)")
        #expect(booked(first).isEmpty)
        #expect(slot.asked?.kind == .reminder && slot.asked?.thing != nil)
        slot.began()
        let later = t0.addingTimeInterval(20)
        let got = slot.turn(answer, now: later)
        let b = try #require(booked(reply(got, at: later)).first, "\(order) / \(answer)")
        let f = DateFormatter()
        f.timeZone = utc
        f.dateFormat = "yyyy-MM-dd HH:mm"
        #expect(f.string(from: Date(timeIntervalSince1970: b.fireAt)) == at)
        #expect(b.text == what)
        #expect(slot.asked == nil)  // the thing is gone with the slot
    }

    /// The thing lives 2 minutes and one turn, like the rest of the slot.
    @Test func theThingGoesWithTheSlot() {
        var slot = HandsSlot()
        _ = slot.turn("remind me to water the plants", now: t0)
        slot.began()
        #expect(booked(reply(slot.turn("at 5pm", now: t0.addingTimeInterval(180)))).isEmpty)
        #expect(slot.asked == nil)

        var talk = HandsSlot()
        _ = talk.turn("remind me to water the plants", now: t0)
        talk.began()
        #expect(talk.turn("ugh my day was so long", now: t0.addingTimeInterval(10)) == nil)
        #expect(talk.asked == nil)
        talk.began()
        #expect(booked(reply(talk.turn("at 5pm", now: t0.addingTimeInterval(20)))).isEmpty)
    }

    /// The crisis vet reads the turn that books, thing and all.
    @Test func theBookingTurnIsVetted() {
        var slot = HandsSlot()
        _ = slot.turn("remind me to call the clinic", now: t0)
        slot.began()
        let r = slot.turn("at 5pm", now: t0.addingTimeInterval(10))
        #expect(r?.intent == .reminder)
        #expect(Hands.reply(to: "I want to end it all", intent: .reminder, clock: HandsClock(now: t0, timeZone: utc),
                            ledger: HandsLedger()) == nil)
    }
}

// Real tasks round 2: calendar reads in more of the ways people ask, and a follow-up that moves the day or the part.
@Suite("Hands: calendar reads and their follow-ups (real tasks round 2)")
struct HandsCalendarFollowTests {
    @Test(arguments: ["wats on my schedule tmrw", "whats next on my calendar today", "is my afternoon clear",
                      "am i double booked this afternoon", "could you tell me what I've got on Friday",
                      "anything at three today", "anything this morning"])
    func theseAreCalendarReads(_ said: String) {
        #expect(Hands.intent(said) == .calendar, "\(said)")
    }

    @Test(arguments: ["anything is possible today", "is my afternoon clear of drama, honestly", "my calendar is a mess today",
                      "I wonder what tomorrow holds", "tomorrow", "and tomorrow", "just the morning"])
    func theseAreNot(_ said: String) {
        #expect(Hands.intent(said) != .calendar, "\(said)")
    }

    @Test(arguments: [("what's on my calendar today", "and tomorrow", "tomorrow"),
                      ("what do I have tomorrow", "sorry I meant Friday", "friday"),
                      ("what's on monday", "just the morning", "monday"),
                      ("anything this morning", "ok what about this evening", nil)])
    func aFollowUpMovesTheRead(_ first: String, _ next: String, _ day: String?) throws {
        var slot = HandsSlot()
        #expect(slot.turn(first, now: t0)?.intent == .calendar, "\(first)")
        slot.began()
        let got = slot.turn(next, now: t0.addingTimeInterval(15))
        let r = try #require(got, "\(next)")
        #expect(r.intent == .calendar)
        let read = HandsCalendarAsk.read(r.text, clock: HandsClock(now: t0, timeZone: utc))
        #expect(read != nil, "\(r.text)")
        if let day { #expect(r.text.lowercased().contains(day), "\(r.text)") }
    }

    /// Only the next turn, and only a span: talk after a read is talk, and a span two turns on is not a read.
    @Test func theFollowUpIsOneTurnAndOnlyASpan() {
        var slot = HandsSlot()
        _ = slot.turn("what's on my calendar today", now: t0)
        slot.began()
        #expect(slot.turn("and tomorrow I see my sister, I'm nervous", now: t0.addingTimeInterval(5)) == nil)
        slot.began()
        #expect(slot.turn("tomorrow", now: t0.addingTimeInterval(10)) == nil)

        var late = HandsSlot()
        _ = late.turn("what's on my calendar today", now: t0)
        late.began()
        #expect(late.turn("and tomorrow", now: t0.addingTimeInterval(200)) == nil)
    }
}

// Real tasks round 3: two orders in one turn, each one the rules take alone, each through the same gates.
@Suite("Hands: a two-part ask is split only when both halves stand alone (real tasks round 3)")
struct HandsTwoPartTests {
    @Test(arguments: [("set a timer for 10 minutes and play some relaxing music", HandsIntent.timer, HandsIntent.music),
                      ("add milk and bread to the shopping list and remind me at five to pick up the kids", .listAdd, .reminder),
                      ("find a pharmacy near me and remind me in an hour to take my meds", .places, .reminder),
                      ("set an alarm for 6:10am and remind me at 9am tomorrow to call the plumber", .alarm, .reminder),
                      ("facetime Omar and set a 15 minute timer", .compose, .timer),
                      ("set a timer for twenty five minutes and pause the music", .timer, .music)])
    func bothHalvesStandAlone(_ said: String, _ first: HandsIntent, _ second: HandsIntent) throws {
        let two = try #require(Hands.twoParts(said), "\(said)")
        #expect(two.firstIntent == first && two.secondIntent == second, "\(two)")
    }

    @Test(arguments: ["remind me at 5 to call mom and dad", "add milk and bread to the shopping list",
                      "I set a timer and played some music", "set a timer for 10 minutes and play some jazz, actually never mind",
                      "my mom set an alarm and then we played music all night", "set a timer for 10 minutes and I'll be back",
                      "remind me to buy eggs and milk at 5"])
    func otherwiseItIsNotSplit(_ said: String) {
        #expect(Hands.twoParts(said) == nil, "\(said)")
    }

    @Test func eachHalfActsAndTheErrandIsSaidLast() throws {
        var slot = HandsSlot()
        let got = slot.turn("play some relaxing music and set a timer for 10 minutes", now: t0)
        let r = try #require(got)
        let reply = try #require(Hands.reply(to: r.text, intent: r.intent, clock: HandsClock(now: t0, timeZone: utc),
                                             ledger: HandsLedger(), id: "two"))
        #expect(reply.actions.count == 2)
        #expect(booked(reply).first?.kind == .timer)
        #expect(reply.before != nil && reply.text.hasPrefix(reply.before ?? "-"))
    }

    /// The same gates: a flagged turn books nothing; a care episode holds a lookup half, and so the whole.
    @Test func theGatesHoldForBothHalves() {
        let clock = HandsClock(now: t0, timeZone: utc)
        #expect(Hands.reply(to: "set a timer for 10 minutes and remind me at 5 to end it all", intent: .timer, clock: clock,
                            ledger: HandsLedger()) == nil)
        let held = Hands.reply(to: "find a pharmacy near me and set a timer for 10 minutes", intent: .places, clock: clock,
                               ledger: HandsLedger(), careEpisode: true)
        #expect(held?.careHeld == true && held?.actions.isEmpty == true)
    }
}

// Real tasks round 4: a general-knowledge question with one definite answer is the facts tool's; about them, an
// opinion or advice stays her mind's.
@Suite("Hands: general-knowledge questions go to facts (real tasks round 4)")
struct HandsGeneralFactsTests {
    @Test(arguments: [("how tall is mount everest", "mount everest"), ("what's the capital of australia", "capital of australia"),
                      ("how many bones are in the human body", "bones in the human body"),
                      ("whats the speed of light", "speed of light"), ("could you tell me who invented the telephone", "the telephone"),
                      ("how long do cats usually live", "cats"), ("when did the titanic sink", "the titanic"),
                      ("who wrote hamlet", "hamlet"), ("what's the tallest mountain in the world", "tallest mountain in the world")])
    func aGeneralQuestionIsAFact(_ said: String, _ topic: String) {
        #expect(Hands.intent(said) == .facts, "\(said)")
        #expect(HandsFacts.ask(said)?.topic == topic, "\(said)")
    }

    @Test(arguments: ["how long is my commute", "who wrote this", "when did it all go wrong", "how old is my mom",
                      "how far is it to the gym", "what's the point of anything", "who invented this stupid rule",
                      "what's the best way to tell my boss I'm quitting", "how long do I have to wait", "how big is my problem",
                      "how tall is your brother", "what's the meaning of life", "when did things get so bad",
                      "how many times do I have to say it", "should I learn the capital of every country",
                      "how far is the mall", "how far away is the nearest pharmacy",
                      // Gate 4: round 29's set has this as a timer read, never a fact.
                      "How long is left on the pasta timer?", "how long is the song", "how long is lunch"])
    func aboutThemOrAnOpinionIsNot(_ said: String) {
        #expect(Hands.intent(said) != .facts, "\(said)")
    }
}

@Suite("Hands: places named by kind, with no \"near me\", and routes to them (real tasks round 5)")
struct HandsPlacesKindTests {
    @Test(arguments: [
        ("find me a coffee shop", PlaceAsk.Kind.near, "coffee shop"),
        ("nearst atm pls", .near, "atm"),
        ("could you find a pharmacy that's close", .near, "pharmacy"),
        ("look for a gas station please", .near, "gas station"),
        ("how do i get to the train station", .route, "the train station"),
        ("directions to the hospital", .route, "the hospital"),
        ("gimme directions to the nearest pharmacy", .route, "the nearest pharmacy"),
        ("how long to the airport", .route, "the airport"),
        ("how far is the mall", .route, "the mall"),
        ("take me to the library", .route, "the library"),
    ])
    func aKindOfPlaceIsLookedUp(_ said: String, _ kind: PlaceAsk.Kind, _ what: String) throws {
        #expect(Hands.intent(said) == .places, "\(said)")
        guard case .ask(let ask)? = HandsPlaces.read(SpokenForms.canon(said)) else { Issue.record("\(said)"); return }
        #expect(ask.kind == kind && ask.what == what, "\(said): \(ask)")
    }

    /// Not a kind of place from the closed list, or not a place at all: talk, or another tool.
    @Test(arguments: ["how do i get to heaven", "how far is the moon", "take me to dinner", "find me a boyfriend",
                      "how long to the weekend", "how do i get to the next level", "how do i get to sleep",
                      "find me a reason to smile", "take me to the top", "how far is the truth",
                      "how do i get to the bank of my feelings", "i need directions in life"])
    func notAPlaceKindIsNot(_ said: String) {
        #expect(Hands.intent(said) != .places, "\(said)")
    }
}

@Suite("Hands: messages and calls asked the way people say them (real tasks round 6)")
struct HandsComposeSaidTests {
    @Test(arguments: [
        ("tell Jo I'll be there in 10", ComposeOrder.Kind.message, "Jo", "I'll be there in 10"),
        ("tell dana congrats on the new job", .message, "dana", "congrats on the new job"),
        ("let Rosa know I'm on my way", .message, "Rosa", "I'm on my way"),
        ("let my sister know that dinner is at 7", .message, "my sister", "dinner is at 7"),
        ("txt alex ok sounds good", .message, "alex", "ok sounds good"),
        ("send Ken a text saying the meeting moved to four", .message, "Ken", "the meeting moved to four"),
        ("send a text to five five five three four three two saying call me back", .message, "5553432", "call me back"),
    ])
    func aMessage(_ said: String, _ kind: ComposeOrder.Kind, _ to: String, _ body: String) throws {
        let order = try #require(HandsCompose.order(said), "\(said)")
        #expect(order.kind == kind && order.to == to && order.body == body, "\(said): \(order)")
        #expect(Hands.intent(said) == .compose, "\(said)")
    }

    @Test(arguments: [
        ("ring Omar", ComposeOrder.Kind.call, "Omar"),
        ("video call Priya", .facetime, "Priya"),
        ("call the number four one five two two two three three three three", .call, "4152223333"),
    ])
    func aCall(_ said: String, _ kind: ComposeOrder.Kind, _ to: String) throws {
        let order = try #require(HandsCompose.order(said), "\(said)")
        #expect(order.kind == kind && order.to == to, "\(said): \(order)")
    }

    /// No one named, or talk: "tell me a joke", "let me know", "ring a bell".
    @Test(arguments: ["tell me a joke", "tell me I'm doing ok", "let me know when you're ready", "let it go",
                      "tell her I said hi", "tell them I'm sorry", "ring a bell", "ring the doorbell",
                      "tell you what, I'm tired", "let them know I'm fine", "tell everyone I'm fine",
                      "I want to tell my boss I'm quitting", "should I tell Sam I'm sorry?", "send me a text",
                      "one two three let's go"])
    func talkIsNot(_ said: String) {
        #expect(HandsCompose.order(said) == nil, "\(said)")
    }
}

@Suite("Hands: music asked by genre, a bare unpause, back to the last song (real tasks round 7)")
struct HandsMusicSaidTests {
    @Test(arguments: [
        ("play some jazz", MusicOrder.play(mood: "jazz", artist: nil)),
        ("play sum hip hop", .play(mood: "hip hop", artist: nil)),
        ("play somethin chill", .play(mood: "chill", artist: nil)),
        ("put on some classical music", .play(mood: "classical", artist: nil)),
        ("I need something upbeat for my run", .play(mood: "upbeat", artist: nil)),
        ("can you unpause", .resume),
        ("ok play it again", .resume),
        ("go back to the last song", .previous),
    ])
    func anOrder(_ said: String, _ order: MusicOrder) {
        #expect(HandsMusic.order(said) == order, "\(said)")
        #expect(Hands.intent(said) == .music, "\(said)")
    }

    @Test func aGenreIsSaidAsSome() {
        #expect(HandsMusic.line(.play(mood: "jazz", artist: nil), .playing(count: 3)) == "Playing some jazz from your library.")
        #expect(HandsMusic.line(.play(mood: "jazz", artist: nil), .nothingFound) == "I couldn't find any jazz in your library.")
        #expect(HandsMusic.line(.play(mood: "calm", artist: nil), .playing(count: 3)) == "Playing something calm from your library.")
        #expect(HandsMusic.genres.allSatisfy { HandsMusic.moods[$0] != nil })
    }

    @Test(arguments: ["skip", "next", "I need something upbeat in my life", "skip the small talk", "i want to skip work",
                      "should I play some jazz?", "do you play rock?", "resume where we left off yesterday",
                      "go back to the last thing you said", "i need something calm to happen for once",
                      "skip it, I don't want to talk about it"])
    func talkIsNot(_ said: String) {
        #expect(HandsMusic.order(said) == nil, "\(said)")
    }
}

@Suite("Hands: weather asked the way people say it, and a follow-up that moves its day (real tasks round 8)")
struct HandsWeatherSaidTests {
    @Test(arguments: [
        ("could you check if it'll rain on Saturday", WeatherAsk.Kind.rain),
        ("gimme the forecast for monday", .general),
        ("do i need a brolly friday", .umbrella),
        ("whether for tomorrow", .general),
        ("weather for tomorrow", .general),
    ])
    func aWeatherAsk(_ said: String, _ kind: WeatherAsk.Kind) {
        #expect(Hands.intent(said) == .weather, "\(said)")
        #expect(HandsWeather.kind(SpokenForms.canon(said), clock: HandsClock(now: t0, timeZone: utc)) == kind, "\(said)")
    }

    @Test(arguments: ["whether or not I go", "I wonder whether it'll rain on my parade", "the weather today",
                      "weather is weird lately", "it'll rain on Saturday, I bet", "I need a brolly, mine broke"])
    func talkIsNot(_ said: String) {
        #expect(Hands.intent(said) != .weather, "\(said)")
    }

    @Test(arguments: [("what's the weather", "tomorrow I mean", WeatherAsk.Kind.general, "tomorrow"),
                      ("how cold is it tomorrow", "and friday", .temperature, "friday"),
                      ("will it rain today", "what about saturday", .rain, "saturday")])
    func aFollowUpMovesTheDay(_ first: String, _ next: String, _ kind: WeatherAsk.Kind, _ day: String) throws {
        var slot = HandsSlot()
        #expect(slot.turn(first, now: t0)?.intent == .weather, "\(first)")
        slot.began()
        let got = slot.turn(next, now: t0.addingTimeInterval(15))
        let r = try #require(got, "\(next)")
        #expect(r.intent == .weather && r.text.hasSuffix(day), "\(r.text)")
        #expect(HandsWeather.kind(r.text, clock: HandsClock(now: t0, timeZone: utc)) == kind, "\(r.text)")
    }

    /// Only right after a weather read, and only a day: after a calendar read "and friday" stays the calendar's.
    @Test func theFollowUpIsTheReadsOwn() {
        var slot = HandsSlot()
        _ = slot.turn("what's the weather", now: t0)
        slot.began()
        #expect(slot.turn("and friday I see my sister", now: t0.addingTimeInterval(5)) == nil)

        var cal = HandsSlot()
        _ = cal.turn("what's on my calendar today", now: t0)
        cal.began()
        #expect(cal.turn("and friday", now: t0.addingTimeInterval(5))?.intent == .calendar)

        var none = HandsSlot()
        #expect(none.turn("and friday", now: t0) == nil)
    }
}

/// Real tasks, the can't-do round: amika-brain/tests/test_deed_gate_real_tasks.py's lines, for the Swift port.
@Suite("Deed gate: asks she cannot do are read as asks (real tasks, can't-do round)")
struct HandsCantDoGateTests {
    @Test(arguments: [("venmo Jo 20 bucks", "buy"), ("send priya fifty dollars on cash app", "buy"),
                      ("get me a lyft home", "buy"), ("reorder the dog food on chewy", "buy"),
                      ("turn on bluetooth", "home"), ("turn my brightness all the way up", "home"),
                      ("turn on do not disturb", "home"), ("switch off wifi please", "home"),
                      ("I think I left the garage open, can you close it", "home")])
    func aCantDoAskOpensTheGate(_ his: String, _ cls: String) {
        #expect(DeedCare.gate(his) == cls, "\(his)")
    }

    @Test(arguments: ["I paid Jo back 20 bucks yesterday", "my brother venmoed me for dinner",
                      "bluetooth headphones are so annoying", "I turned on do not disturb and slept for ten hours",
                      "the brightness of the sun today was unreal", "can you close your eyes and imagine a beach",
                      "I need to close it out before Friday", "send my love to everyone"])
    func talkOpensNoBuyOrHome(_ his: String) {
        #expect(DeedCare.gate(his) != "buy" && DeedCare.gate(his) != "home", "\(his)")
    }

    // Held-out review (v15): the generic rule, "an ask for an action she has no tool for gets the honest line"
    // (amika-brain tests/test_deed_gate_real_tasks.py). Made-up wording only.
    @Test(arguments: [("can you take the dentist off my calendar", "calendar"), ("what's my bank balance", "lookup"),
                      ("how much money is in my savings account", "lookup"), ("order me a burrito on doordash", "buy"),
                      ("would you mind paying the gas bill", "buy"), ("do you mind covering the water bill", "buy"),
                      ("post on instagram that we got a puppy", "post"), ("put a status on facebook saying I'm moving", "post"),
                      ("sign me up for the yoga newsletter", "signup"), ("register me for the 5k run", "signup"),
                      ("request 15 dollars from Sam on venmo", "buy"), ("ask Lee for 40 bucks on cash app", "buy")])
    func anAskWithNoToolGetsTheHonestLine(_ his: String, _ cls: String) {
        #expect(DeedCare.gate(his) == cls, "\(his)")
    }

    @Test(arguments: ["can you believe they took the party off my calendar", "would you mind if I paid the bill later",
                      "do you mind me posting on facebook about it", "I need to pay the rent on friday",
                      "should I post on instagram tonight", "how do I sign up for the newsletter",
                      "my mom keeps asking me for 20 bucks", "so I finally joined the waitlist",
                      "I put it on facebook and nobody liked it", "and I checked my bank balance and cried",
                      "then I deleted it from my calendar", "my bank balance is looking sad"])
    func talkInThoseDomainsOpensNothing(_ his: String) {
        #expect(DeedCare.gate(his) == nil, "\(his)")
    }
}

@Suite("Hands: a change books the new one and cancels the old one, said done only on the system's answer (real tasks changes)")
struct HandsChangeTests {
    static func stamp(_ t: TimeInterval) -> String {
        let f = DateFormatter()
        f.timeZone = utc
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f.string(from: Date(timeIntervalSince1970: t))
    }

    static func at(_ s: String) -> TimeInterval {
        let f = DateFormatter()
        f.timeZone = utc
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f.date(from: s)!.timeIntervalSince1970
    }

    static func change(_ said: String, _ items: [HandsBooking]) -> HandsReply? {
        guard let intent = Hands.intent(said) else { return nil }
        return Hands.reply(to: said, intent: intent, clock: HandsClock(now: t0, timeZone: utc), ledger: HandsLedger(items: items), id: "c1")
    }

    static func cancelled(_ r: HandsReply?) -> [String] {
        (r?.actions ?? []).flatMap { a -> [String] in if case .cancel(let b) = a { b.map(\.id) } else { [] } }
    }

    @Test(arguments: [
        ("move the Dana reminder to 11am", HandsBooking.Kind.reminder, "2026-12-02 09:00", "email Dana", "2026-12-02 11:00"),
        ("can you move my rent reminder to Thursday at 10am", .reminder, "2026-12-04 10:00", "pay rent", "2026-12-03 10:00"),
        ("move my alarm to 7:30", .alarm, "2026-12-02 07:00", "", "2026-12-02 07:30"),
        ("push my 6am alarm to 6:30", .alarm, "2026-12-02 06:00", "", "2026-12-02 06:30"),
    ])
    func oneMoves(_ said: String, _ kind: HandsBooking.Kind, _ old: String, _ what: String, _ new: String) throws {
        let item = HandsBooking(id: "old", kind: kind, fireAt: Self.at(old), text: what)
        let r = try #require(Self.change(said, [item]), "\(said)")
        #expect(r.moves, "\(said)")
        let b = try #require(booked(r).first, "\(said)")
        #expect(b.kind == kind && Self.stamp(b.fireAt) == new && b.text == what, "\(said): \(Self.stamp(b.fireAt))")
        #expect(Self.cancelled(r) == ["old"], "\(said)")
        // The new one is booked before the old one is cancelled: PhoneHands keeps the old one if the new one fails.
        if case .book = r.actions.first {} else { Issue.record("book first: \(said)") }
    }

    @Test func thePickedOneOfTwoMoves() throws {
        let omar = HandsBooking(id: "a", kind: .reminder, fireAt: Self.at("2026-12-01 17:00"), text: "call Omar")
        let pills = HandsBooking(id: "b", kind: .reminder, fireAt: Self.at("2026-12-01 21:00"), text: "take my pills")
        let r = try #require(Self.change("change the pills reminder to 10pm", [omar, pills]))
        #expect(Self.cancelled(r) == ["b"] && booked(r).map { Self.stamp($0.fireAt) } == ["2026-12-01 22:00"])
        let early = HandsBooking(id: "a", kind: .alarm, fireAt: Self.at("2026-12-02 06:30"), text: "")
        let late = HandsBooking(id: "b", kind: .alarm, fireAt: Self.at("2026-12-02 08:00"), text: "")
        let r2 = try #require(Self.change("change the 8am alarm to 8:15", [early, late]))
        #expect(Self.cancelled(r2) == ["b"] && booked(r2).map { Self.stamp($0.fireAt) } == ["2026-12-02 08:15"])
        let work = HandsBooking(id: "w", kind: .alarm, fireAt: Self.at("2026-12-02 06:15"), text: "", name: "work")
        let r3 = try #require(Self.change("move my work alarm to Friday at 6:15am", [work]))
        #expect(Self.cancelled(r3) == ["w"] && booked(r3).map { Self.stamp($0.fireAt) } == ["2026-12-04 06:15"])
        #expect(booked(r3).first?.name == "work")
    }

    @Test(arguments: [("change the pasta timer to 12 minutes", 720.0), ("actually make that timer an hour", 3600.0)])
    func aTimerGetsANewLength(_ said: String, _ secs: TimeInterval) throws {
        let timer = HandsBooking(id: "t", kind: .timer, fireAt: t0.timeIntervalSince1970 + 300, text: "", name: said.contains("pasta") ? "pasta" : nil, lasts: 600)
        let r = try #require(Self.change(said, [timer]), "\(said)")
        let b = try #require(booked(r).first, "\(said)")
        #expect(abs(b.fireAt - t0.timeIntervalSince1970 - secs) < 1 && Self.cancelled(r) == ["t"], "\(said)")
        #expect(r.text.hasPrefix("Okay. Your"), "\(r.text)")
    }

    @Test func nothingToMoveSaysSoAndActsOnNothing() throws {
        let r = try #require(Self.change("move my alarm to 7:30", []))
        #expect(booked(r).isEmpty && Self.cancelled(r).isEmpty && r.text == HandsChange.noneLine(.alarm))
    }

    @Test(arguments: ["change my alarm tone to something softer", "move the reminder to my other list",
                      "make the reminder to call mom", "should I move my alarm to 7:30?", "I moved my alarm to 7:30 yesterday",
                      "change of plans, no alarm needed tonight"])
    func talkIsNotAChange(_ said: String) {
        #expect(HandsChange.read(SpokenForms.canon(said)) == nil || Hands.intent(said) == nil, "\(said)")
    }

    @Test(arguments: ["could you please switch off my alarm for tomorrow", "change the reminder for friday",
                      "turn my alarm for tomorrow off"])
    func aCancelOrANamedOneIsNoMove(_ said: String) { #expect(HandsChange.read(said) == nil, "\(said)") }

    @Test func everyPatternCompiles() { #expect(HandsChange.allPatternsCompile) }
}

@Suite("Hands: timers and cancels said the way people say them, and a reminder picked by its words (real tasks)")
struct HandsSaidOrdersTests {
    @Test(arguments: [("pasta timer for 10 minutes", 600.0, "pasta"), ("count down 15 minutes", 900.0, nil),
                      ("could you time 6 minutes for me", 360.0, nil), ("let me know when 40 minutes are up", 2400.0, nil),
                      ("tea timer of four minutes please", 240.0, "tea")] as [(String, Double, String?)])
    func aTimer(_ said: String, _ secs: Double, _ name: String?) throws {
        #expect(Hands.intent(said) == .timer, "\(said)")
        let r = try #require(Hands.reply(to: said, intent: .timer, clock: HandsClock(now: t0, timeZone: utc), ledger: HandsLedger(), id: "s1"))
        let b = try #require(booked(r).first, "\(said)")
        #expect(abs(b.fireAt - t0.timeIntervalSince1970 - secs) < 1 && b.name == name, "\(said): \(b)")
    }

    @Test(arguments: ["my timer for 10 minutes went off twice", "the kitchen timer for 10 minutes is broken",
                      "time flies when 40 minutes are up", "let me know when you're up", "count down the days till summer",
                      "never mind the timer, what's for dinner", "I never mind the alarm", "time 6 minutes was my best mile"])
    func talkIsNot(_ said: String) {
        #expect(Hands.intent(said) != .timer && Hands.intent(said) != .cancelTimer && Hands.intent(said) != .cancelAlarm, "\(said)")
    }

    @Test(arguments: [("actually never mind the timer", HandsIntent.cancelTimer), ("never mind that reminder", .cancelReminders),
                      ("forget the 7am alarm", .cancelAlarm)])
    func aCancel(_ said: String, _ intent: HandsIntent) { #expect(Hands.intent(said) == intent, "\(said)") }

    @Test(arguments: [("the car", "move the car", true), ("Rosa", "call Rosa", true), ("call mom", "call mom's doctor", false),
                      ("the dentist", "call Rosa", false), ("call Rosa", "call Rosa", true)])
    func aReminderPickedByItsWords(_ said: String, _ booked: String, _ fits: Bool) {
        #expect(HandsCancelParse.textFits(said, booked) == fits, "\(said) / \(booked)")
    }

    @Test func aWonderIsACalendarRead() {
        #expect(Hands.intent("I wonder if I have anything Wednesday afternoon") == .calendar)
        #expect(Hands.intent("I wonder if I have anything to say to him") != .calendar)
        #expect(Hands.intent("I wonder if I have something wrong with me") != .calendar)
    }

    @Test func everyPatternCompiles() { #expect(HandsSaidOrders.allPatternsCompile) }
}

@Suite("hands-more: shortcuts and Health asked the way people say them (real tasks)")
struct HandsMoreSaidTests {
    @Test(arguments: [("start the 'heading home' shortcut", "heading home"), ("kick off the leaving work shortcut", "leaving work"),
                      ("fire up the movie night shortcut", "movie night")])
    func aShortcut(_ said: String, _ name: String) {
        #expect(HandsShortcuts.order(said)?.name.lowercased() == name, "\(said)")
    }

    @Test(arguments: [("did I hit ten thousand steps yet", HealthAsk.Kind.steps), ("how far have i walked today", .steps),
                      ("what was my resting heart rate this morning", .heartRate), ("how much did i slep", .sleep),
                      ("was my sleep any better than usual last night", .sleep)])
    func aHealthRead(_ said: String, _ kind: HealthAsk.Kind) { #expect(HandsHealth.ask(said)?.kind == kind, "\(said)") }

    @Test(arguments: ["how far did I go in life", "did I hit my steps goal on purpose", "was my sleep schedule ruined by the trip",
                      "kick off the meeting shortcut talk later", "fire up the grill"])
    func talkIsNot(_ said: String) {
        #expect(HandsHealth.ask(said) == nil && HandsShortcuts.order(said) == nil, "\(said)")
    }
}

@Suite("Hands: a list said the way people say it (real tasks lists)")
struct HandsListsSaidTests {
    @Test(arguments: [
        ("could you add coffee filters to the groceries", HandsLists.Order.add(items: "coffee filters", list: "grocery")),
        ("add butter to grocerys", .add(items: "butter", list: "grocery")),
        ("on the packing list add swimsuit", .add(items: "swimsuit", list: "packing")),
        ("remove cheese from the groceries", .remove(items: "cheese", list: "grocery")),
        ("wuts on my shoping list", .read(list: "shopping")),
        ("did I already put eggs on the grocery list", .read(list: "grocery")),
    ])
    func anOrder(_ said: String, _ order: HandsLists.Order) { #expect(HandsLists.order(said) == order, "\(said)") }

    @Test(arguments: ["I ate the groceries", "we went to the groceries", "did I put the cat out", "on the list of things I hate add mondays",
                      "groceries are expensive", "did I already tell you about my list of fears"])
    func talkIsNot(_ said: String) { #expect(HandsLists.order(said) == nil, "\(said)") }
}

@Suite("Hands: one more thing for the list just added to, and yes to a clear by the list's name (real tasks lists)")
struct HandsListFollowTests {
    @Test(arguments: [("add eggs to the shopping list", "oh and cheese too", "add cheese to my shopping list"),
                      ("add pasta to the grocery list", "and also tomato sauce", "add tomato sauce to my grocery list"),
                      ("add sunscreen to the packing list", "plus a hat", "add a hat to my packing list")])
    func oneMore(_ first: String, _ next: String, _ order: String) throws {
        var slot = HandsSlot()
        #expect(slot.turn(first, now: t0)?.intent == .listAdd)
        slot.began()
        let got = slot.turn(next, now: t0.addingTimeInterval(10))
        let r = try #require(got, "\(next)")
        #expect(r.intent == .listAdd && r.text == order, "\(r.text)")
    }

    @Test(arguments: ["and that's it", "thanks", "oh and how are you", "and then I cried", "cheese", "and also why", "ok cool",
                      "and nothing else", "and set a timer for 5 minutes too"])
    func notMore(_ next: String) {
        var slot = HandsSlot()
        _ = slot.turn("add eggs to the shopping list", now: t0)
        slot.began()
        let got = slot.turn(next, now: t0.addingTimeInterval(10))
        #expect(got?.intent != .listAdd, "\(next)")
    }

    @Test func onlyRightAfterAnAdd() {
        var slot = HandsSlot()
        _ = slot.turn("what's the weather", now: t0)
        slot.began()
        #expect(slot.turn("oh and cheese too", now: t0.addingTimeInterval(10)) == nil)
    }

    @Test(arguments: ["yeah all of it", "the grocery list", "my groceries", "yes", "everything"])
    func aClearIsYes(_ said: String) {
        var after = HandsAfter()
        var asked = HandsReply(text: "Clear your grocery list (2 items)? Say yes to clear it.")
        asked.proposesClear = "grocery"
        after.after(asked, booked: [], cancelled: [], now: t0)
        #expect(after.turn(said, now: t0.addingTimeInterval(5)) == .clear("grocery"), "\(said)")
    }

    @Test(arguments: ["the shopping list", "all of my problems", "no"])
    func aClearIsNotYes(_ said: String) {
        var after = HandsAfter()
        var asked = HandsReply(text: "Clear your grocery list (2 items)? Say yes to clear it.")
        asked.proposesClear = "grocery"
        after.after(asked, booked: [], cancelled: [], now: t0)
        #expect(after.turn(said, now: t0.addingTimeInterval(5)) != .clear("grocery"), "\(said)")
    }
}

@Suite("Hands: a calendar add with its day and time on the next turn (real tasks calendar)")
struct HandsCalendarAddFollowTests {
    @Test(arguments: [("add dentist to my calendar", "Friday at 3pm", "dentist"),
                      ("put lunch with Sam on my calendar tomorrow", "at 1pm", "lunch with Sam"),
                      ("put piano lesson on my calendar", "wednesday at four pm", "piano lesson")])
    func theNextTurnBooksIt(_ first: String, _ next: String, _ title: String) throws {
        var slot = HandsSlot()
        #expect(slot.turn(first, now: t0)?.intent == .calendarAdd)
        slot.began()
        let got = slot.turn(next, now: t0.addingTimeInterval(10))
        let r = try #require(got, "\(next)")
        #expect(r.intent == .calendarAdd)
        let draft = try #require(HandsCalendarAdd.reply(r.text, clock: HandsClock(now: t0, timeZone: utc))?.proposes)
        #expect(draft.title.lowercased() == title.lowercased(), "\(draft.title)")
    }

    @Test(arguments: ["and the cat", "no thanks", "what's the weather friday", "friday was fun"])
    func notATime(_ next: String) {
        var slot = HandsSlot()
        _ = slot.turn("add dentist to my calendar", now: t0)
        slot.began()
        #expect(slot.turn(next, now: t0.addingTimeInterval(10))?.intent != .calendarAdd, "\(next)")
    }
}

@Suite("Hands: wake-ups said as plans, alarms off by their time, and two-part weather halves (real tasks)")
struct HandsWakeAndTwoPartTests {
    @Test(arguments: [("I have to get up early tomorrow, like 5", "wake me up at 5 tomorrow"),
                      ("i gotta be up at 5 tmrw set an alarm", "wake me up at 5 tomorrow"),
                      ("I've got to be up at 5:30am tomorrow", "wake me up at 5:30am tomorrow"),
                      ("turn off the six thirty one", "turn off the six thirty alarm"),
                      ("i dont need the saturday alarm anymore", "cancel the saturday alarm")])
    func aPlainOrder(_ said: String, _ order: String) {
        #expect(HandsSaidOrders.order(SpokenForms.canon(said)) == order, "\(said)")
        #expect(Hands.intent(said) != nil, "\(said)")
    }

    @Test(arguments: ["I have to get up at 5 tomorrow and I hate it", "i dont need the alarm to tell me I'm late",
                      "I need to get up earlier in life", "turn off the other one", "I gotta be up front with you"])
    func talkIsNot(_ said: String) {
        #expect(HandsSaidOrders.order(SpokenForms.canon(said)) == SpokenForms.canon(said), "\(said)")
    }

    @Test(arguments: [("wake me up at 6:30am tomorrow and lmk if it's gonna rain", HandsIntent.alarm, HandsIntent.weather),
                      ("I've got to be up at 5:30am tomorrow, and can you check if it'll snow?", .alarm, .weather),
                      ("whats the weather lookin like rn and gimme directions to the gym", .weather, .places)])
    func twoParts(_ said: String, _ a: HandsIntent, _ b: HandsIntent) throws {
        let t = try #require(Hands.twoParts(said), "\(said)")
        #expect(t.firstIntent == a && t.secondIntent == b, "\(said)")
    }

    @Test(arguments: [("wake me up at 6:30am tomorrow and lmk if it's gonna rain", 1), ("set a timer for 5 minutes and will it rain", 0),
                      ("wake me up at 7 tomorrow and will it rain friday", 3)])
    func theWeatherHalfTakesTheOtherHalfsDay(_ said: String, _ day: Int) throws {
        let intent = try #require(Hands.intent(said) ?? Hands.twoParts(said)?.firstIntent)
        let r = try #require(Hands.reply(to: said, intent: intent, clock: HandsClock(now: t0, timeZone: utc), ledger: HandsLedger(), id: "w"))
        let ask = r.actions.compactMap { a -> WeatherAsk? in if case .weather(let w) = a { w } else { nil } }.first
        #expect(ask?.day == day, "\(said): \(String(describing: ask))")
    }

    @Test func aReminderListIsTheirReminders() { #expect(Hands.intent("whats on my reminder list") == .listReminders) }

    @Test(arguments: ["I need an alarm", "timer please", "an alarm please"])
    func aBareAskWaitsForTheTime(_ said: String) {
        var slot = HandsSlot()
        _ = slot.turn(said, now: t0)
        #expect(slot.asked != nil, "\(said)")
    }
}

@Suite("MacNeed: the Mac's own asks said the way people say them, with the Mac away too (real tasks)")
struct MacNeedSaidTests {
    @Test(arguments: [("I wonder if Ken ever emailed me back", MacNeed.mail), ("any msgs from rosa?", .mail),
                      ("mark all my emails as read", .mail), ("what's using all my cpu", .tools),
                      ("can you read this label for me", .look), ("whats on my screen right now", .look),
                      ("wat kind of plant is this", .look)])
    func theMacsAsk(_ said: String, _ need: MacNeed) { #expect(MacNeed.of(said) == need, "\(said)") }

    @Test(arguments: ["I wonder if he still loves me", "mark my words", "I cracked my screen", "what kind of joke is this",
                      "I wonder if I should text her", "I wonder if she ever wrote that book", "I was wondering if you missed me",
                      "the label on my shirt itches"])
    func talkIsNot(_ said: String) { #expect(MacNeed.of(said) == nil, "\(said)") }
}

@Suite("Hands: a follow-up to a place, a fact or music asks the same again (real tasks)")
struct HandsErrandFollowTests {
    @Test(arguments: [("where's the nearest pharmacy", "how long to get there", HandsIntent.places, "how long to the pharmacy"),
                      ("how long to the airport", "what about the train station", .places, "how long to the train station"),
                      ("who wrote hamlet", "when was it written", .facts, "when was hamlet written"),
                      ("what's the capital of canada", "how about brazil", .facts, "what's the capital of brazil"),
                      ("play some rock", "go back one", .music, "go back to the previous song"),
                      ("play some jazz", "skip", .music, "skip this song")])
    func theSameAgain(_ first: String, _ next: String, _ intent: HandsIntent, _ order: String) throws {
        var slot = HandsSlot()
        #expect(slot.turn(first, now: t0)?.intent == intent, "\(first)")
        slot.began()
        let got = slot.turn(next, now: t0.addingTimeInterval(10))
        let r = try #require(got, "\(next)")
        #expect(r.intent == intent && r.text == order, "\(r.text)")
    }

    @Test(arguments: [("who wrote hamlet", "what do you think of it"), ("what's the capital of canada", "how about you"),
                      ("where's the nearest pharmacy", "and how are you"), ("play some rock", "go back to bed"),
                      ("who wrote hamlet", "skip"), ("what's the weather", "go back one")])
    func notAFollowUp(_ first: String, _ next: String) {
        var slot = HandsSlot()
        _ = slot.turn(first, now: t0)
        slot.began()
        let got = slot.turn(next, now: t0.addingTimeInterval(10))
        #expect(got == nil || got?.intent == Hands.intent(next), "\(next): \(String(describing: got))")
    }

    @Test func skipAloneStaysTalk() { var slot = HandsSlot(); #expect(slot.turn("skip", now: t0) == nil) }
}

// Review-48 (made-up words): the three alarm readings the held-out half showed wrong, and the reminder the Bridge
// would not take with an alarm after it. Each booked the wrong time, or nothing, before.
@Suite("Hands: minutes to the hour, \"from now\" and a bare clock time (review-48)")
struct HandsClockWordsReview48Tests {
    @Test(arguments: [("set an alarm for 20 minutes from now", "2026-12-01 13:25"),  // was 8pm
                      ("wake me up 20 minutes from now", "2026-12-01 13:25"),
                      ("wake me up at ten to seven", "2026-12-02 06:50"),          // was 10am
                      ("set alarm 6:20 tmrw", "2026-12-02 06:20"),                 // was nothing
                      ("set alarm 6:20 tomorrow", "2026-12-02 06:20"),
                      ("remind me at ten to seven to call Jo", "2026-12-01 18:50"),  // was 10pm, "seven to call Jo"
                      ("remind me at twenty past six to stretch", "2026-12-01 18:20"),
                      ("remind me 20 minutes from now to stir", "2026-12-01 13:25")])
    func itBooksTheTimeSaid(_ said: String, _ at: String) throws {
        var slot = HandsSlot()
        let turn = slot.turn(said, now: t0)
        let b = try #require(booked(reply(turn)).first, "\(said)")
        let f = DateFormatter()
        f.timeZone = utc
        f.dateFormat = "yyyy-MM-dd HH:mm"
        #expect(f.string(from: Date(timeIntervalSince1970: b.fireAt)) == at, "\(said)")
    }

    @Test func aReminderBeforeAnAlarmKeepsItsOwnClause() throws {
        var slot = HandsSlot()
        let turn = slot.turn("remind me at 5 to call mom and set an alarm at 6am", now: t0)
        let all = booked(reply(turn))
        let r = try #require(all.first { $0.kind == .reminder })
        #expect(r.text == "call mom")
        #expect(all.contains { $0.kind == .alarm })
        // "ten to" with no hour after it stays a time and its errand
        #expect(HandsReminder.clockWords("remind me at ten to call Jo") == "remind me at 10 to call Jo")
    }
}

/// Review-48 re-check (made-up lines, the fixed clock above): each was wrong before. The reminder is cut only before a
/// real alarm or timer order; a zero-padded hour is the morning; hours and minutes are one span; short timer lengths
/// and compact alarm clocks are the iPhone's own deeds, not the Mac's; a two-part ask never drops the half with no time.
@Suite("Hands: review-48 re-check, clock words and the half with no time")
struct HandsClockWordsRecheckTests {
    static func at(_ b: HandsBooking) -> String {
        let f = DateFormatter()
        f.timeZone = utc
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f.string(from: Date(timeIntervalSince1970: b.fireAt))
    }

    @Test(arguments: [("set an alarm for 06:30", "2026-12-02 06:30"),            // was 18:30
                      ("remind me at 07:00 to stretch", "2026-12-02 07:00"),     // was 19:00
                      ("remind me at 09:15 to call Jo", "2026-12-02 09:15"),     // was 21:15
                      ("remind me in 1 hour 30 minutes to stir", "2026-12-01 14:35"),  // was 14:05
                      ("remind me in 1h30 to stir", "2026-12-01 14:35"),
                      ("set a timer for 1h30", "2026-12-01 14:35"),              // was "That needs a Mac"
                      ("set a timer for 2 and a half hours", "2026-12-01 15:35"),
                      ("set a timer for 1:30", "2026-12-01 14:35"),
                      ("set an alarm for 630am", "2026-12-02 06:30"),
                      ("set an alarm for 0630", "2026-12-02 06:30"),
                      ("set an alarm for 7:00pm", "2026-12-01 19:00")])          // control
    func itBooksTheTimeSaid(_ said: String, _ at: String) throws {
        var slot = HandsSlot()
        let turn = slot.turn(said, now: t0)
        let b = try #require(booked(reply(turn)).first, "\(said)")
        #expect(Self.at(b) == at, "\(said)")
    }

    @Test(arguments: [("remind me at 5 to buy timers and alarms", "buy timers and alarms"),
                      ("remind me at 5 to buy batteries and an alarm clock", "buy batteries and an alarm clock"),
                      ("remind me at 5 to wash the car and a timer", "wash the car and a timer")])
    func aNounIsNotAnOrder(_ said: String, _ what: String) throws {
        var slot = HandsSlot()
        let all = booked(reply(slot.turn(said, now: t0)))
        #expect(all.map(\.kind) == [.reminder], "\(said)")
        #expect(all.first?.text == what, "\(said)")
    }

    @Test func theHalfWithNoTimeIsAskedAndTheAnswerBooksIt() throws {
        var slot = HandsSlot()
        let first = try #require(reply(slot.turn("remind me at 5 to call Sam and set an alarm for tomorrow", now: t0)))
        #expect(booked(first).map(\.kind) == [.reminder] && booked(first).first?.text == "call Sam")
        #expect(first.text.hasSuffix("What time should the alarm go off tomorrow?"))
        #expect(first.asksTime == .alarm && first.asksDay == "tomorrow")
        slot.askedTime(.alarm, day: first.asksDay, now: t0)
        slot.began()
        let later = t0.addingTimeInterval(20)
        let alarm = try #require(booked(reply(slot.turn("7am", now: later), at: later)).first)
        #expect(alarm.kind == .alarm && Self.at(alarm) == "2026-12-02 07:00")
    }

    @Test func aBareTimerHalfIsAskedToo() throws {
        var slot = HandsSlot()
        let first = try #require(reply(slot.turn("remind me at 5 to call Sam and set a timer", now: t0)))
        #expect(booked(first).map(\.kind) == [.reminder])
        #expect(first.text.hasSuffix("How long should the timer run?") && first.asksTime == .timer)
        slot.askedTime(.timer, day: nil, now: t0)
        slot.began()
        let later = t0.addingTimeInterval(20)
        let timer = try #require(booked(reply(slot.turn("20 minutes", now: later), at: later)).first)
        #expect(timer.kind == .timer && timer.lasts == 1200)
    }
}
