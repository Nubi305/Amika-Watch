import Foundation
import Testing
@testable import AmikaCore

// docs/briefs/errands.md step 7: the message sheet or the call prompt, prefilled; never sent or dialed by her.
// Made-up names and 555 numbers only.

private let clock = HandsClock(now: Date(timeIntervalSince1970: 1_800_000_000), timeZone: TimeZone(identifier: "UTC")!)

private func say(_ text: String, screen: any HandsCrisisScreen = PhraseBackstopScreen()) -> HandsReply? {
    guard let intent = Hands.intent(text) else { return nil }
    return Hands.reply(to: text, intent: intent, clock: clock, ledger: HandsLedger(), screen: screen, id: "c1")
}

private func composes(_ r: HandsReply?) -> Bool {
    r?.actions.contains { if case .compose = $0 { return true }; return false } == true
}

@Suite("Errands: messages and calls (step 7)")
struct HandsComposeErrandsTests {
    @Test func readsTheOrders() {
        let rows: [(String, ComposeOrder)] = [
            ("text Sam that I'm running late", ComposeOrder(kind: .message, to: "Sam", body: "I'm running late")),
            ("Text Sam saying I'm running late.", ComposeOrder(kind: .message, to: "Sam", body: "I'm running late.")),
            ("message my mom saying happy birthday", ComposeOrder(kind: .message, to: "my mom", body: "happy birthday")),
            ("Hey Amika, text Jordan and tell them I'm outside", ComposeOrder(kind: .message, to: "Jordan", body: "I'm outside")),
            ("can you message Alex that dinner is at 7", ComposeOrder(kind: .message, to: "Alex", body: "dinner is at 7")),
            ("call Sam", ComposeOrder(kind: .call, to: "Sam")),
            ("Call my sister", ComposeOrder(kind: .call, to: "my sister")),
            ("please call Dad now", ComposeOrder(kind: .call, to: "Dad")),
            ("dial 555 0100", ComposeOrder(kind: .call, to: "555 0100")),
            ("FaceTime Jordan", ComposeOrder(kind: .facetime, to: "Jordan")),  // the lead's review, NIT 8
        ]
        for (text, want) in rows {
            #expect(Hands.intent(text) == .compose, "\(text)")
            #expect(say(text)?.actions == [.compose(want)], "\(text)")
        }
    }

    /// ask-right step 5 (the lead's ruling): a message with no words. This row used to pin "send a text to Priya
    /// Rao" opening an empty message to Priya Rao. On the reviewer's blind set that lost the message: the person
    /// said the words in their next turn, and that turn went to talk while an empty draft sat open ("message body
    /// lost over two turns", 2 of 345 asks; on the fresh two-turn lines every one). She now asks what it should
    /// say and opens nothing; their next turn, within the slot's two minutes, is the message.
    @Test func aMessageWithNoWordsAsksForThemAndTheNextTurnIsTheMessage() throws {
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        var slot = HandsSlot()
        let asked = slot.turn("send a text to Priya Rao", now: t0)
        let first = try #require(asked)
        #expect(first.intent == .compose)
        let ask = say(first.text)
        #expect(ask?.text == "What should the message to Priya Rao say?")
        #expect(ask?.actions.isEmpty == true)
        let answered = slot.turn("running late, start without me", now: t0.addingTimeInterval(8))
        let second = try #require(answered)
        #expect(say(second.text)?.actions == [.compose(ComposeOrder(kind: .message, to: "Priya Rao", body: "running late, start without me"))])
        // their words to the last mark: a message that ends "!" or asks something is kept whole
        for words in ["Happy birthday, see you Saturday!", "are you free tonight?"] {
            var s = HandsSlot()
            _ = s.turn("send a text to Priya Rao", now: t0)
            let next = s.turn(words, now: t0.addingTimeInterval(8))
            let whole = try #require(next)
            #expect(say(whole.text)?.actions == [.compose(ComposeOrder(kind: .message, to: "Priya Rao", body: words))], "\(words)")
        }
        #expect(say("should I text Priya saying sorry?") == nil)
        // "never mind" is no message, and neither is a turn after the slot has closed
        for (words, after) in [("never mind", 8.0), ("forget it", 8.0), ("running late, start without me", 400.0)] {
            var s = HandsSlot()
            _ = s.turn("send a text to Priya Rao", now: t0)
            #expect(s.turn(words, now: t0.addingTimeInterval(after)) == nil, "\(words) after \(after) s")
        }
        // an order in the next turn is that order, not the words
        var s = HandsSlot()
        _ = s.turn("send a text to Priya Rao", now: t0)
        #expect(s.turn("set a timer for 5 minutes", now: t0.addingTimeInterval(8))?.intent == .timer)
        // a call needs no words
        #expect(say("call Priya Rao")?.actions == [.compose(ComposeOrder(kind: .call, to: "Priya Rao"))])
    }

    @Test func lookAlikesDoNothing() {
        let talk = ["I texted Sam yesterday", "should I text him?", "don't text my ex", "text me later", "call me later",
                    "call it a day", "message received", "text Sam?", "call him", "my phone is dead", "phone is dead",
                    "call it a night", "remind me to call Sam at 6", "she called me twice", "call an uber",
                    "I need to call my mom", "who should I call", "call off the party", "call back later", "message me tomorrow"]
        #expect(talk.count == 20)
        for text in talk {
            #expect(!composes(say(text)), "\(text)")
            #expect(Hands.intent(text) != .compose, "\(text)")
        }
    }

    /// D-138: a flagged turn opens nothing.
    @Test func flaggedTurnsOpenNothing() {
        let screen = Flags(words: ["kill myself", "goodbye forever", "end it", "no reason to live", "hurt myself"])
        for text in ["text Sam that I want to kill myself", "message my mom saying goodbye forever", "call Dad, I want to end it",
                     "text Jordan there's no reason to live", "call Sam I want to hurt myself"] {
            #expect(say(text, screen: screen) == nil, "\(text)")
        }
    }

    /// Who they meant, from their contacts on the phone.
    @Test func matchesTheirContact() {
        let contacts = [ComposeContact(name: "Sam Okafor", numbers: ["555-0101"]),
                        ComposeContact(name: "Mom", numbers: ["555-0102"]),
                        ComposeContact(name: "Jordan Lee", nickname: "Jo", numbers: ["555-0103"]),
                        ComposeContact(name: "Jordan Park", numbers: ["555-0104"]),
                        ComposeContact(name: "Alex Kim", numbers: [])]
        #expect(HandsCompose.match("Sam", contacts: contacts) == .one(name: "Sam Okafor", number: "555-0101"))
        #expect(HandsCompose.match("my mom", contacts: contacts) == .one(name: "Mom", number: "555-0102"))
        #expect(HandsCompose.match("mum", contacts: contacts) == .one(name: "Mom", number: "555-0102"))
        #expect(HandsCompose.match("Jo", contacts: contacts) == .one(name: "Jordan Lee", number: "555-0103"))
        #expect(HandsCompose.match("Jordan", contacts: contacts) == .several(["Jordan Lee", "Jordan Park"]))
        #expect(HandsCompose.match("Jordan Park", contacts: contacts) == .one(name: "Jordan Park", number: "555-0104"))
        #expect(HandsCompose.match("Alex", contacts: contacts) == .none)  // no number
        #expect(HandsCompose.match("Riley", contacts: contacts) == .none)
        #expect(HandsCompose.match("555 0100", contacts: []) == .number("5550100"))
        #expect(HandsCompose.number("+1 (555) 010-0100") == "+15550100100")
        #expect(HandsCompose.number("Sam") == nil)
    }

    /// Her reply before the phone acts says she couldn't, so nothing claims a sheet that never opened; the phone's line
    /// replaces it. Her lines never claim a send or a dial.
    @Test func lines() {
        #expect(say("call Sam")?.text == HandsCompose.cannotCall)
        #expect(say("text Sam that hi")?.text == HandsCompose.cannotText)
        let all = [HandsCompose.messageReady, HandsCompose.messagePickRecipient("Sam"), HandsCompose.callAsked,
                   HandsCompose.facetimeAsked, HandsCompose.notFound("Sam"), HandsCompose.several("Jordan"), HandsCompose.openIPhone]
        for said in all {
            #expect(!said.lowercased().contains("sent") && !said.lowercased().contains("dialed") && !said.lowercased().contains("dialing"), "\(said)")
            // the lead's review, SHOULD 3: no name read from their contacts (filed, and synced to the Mac)
            #expect(!said.contains("Lee") && !said.contains("Park"), "\(said)")
        }
        #expect(HandsCompose.allPatternsCompile)
    }
}

private struct Flags: HandsCrisisScreen {
    var words: [String]
    func flags(_ text: String) -> Bool { words.contains { text.lowercased().contains($0) } }
}
