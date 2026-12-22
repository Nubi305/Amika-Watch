import Foundation
import Testing
@testable import AmikaCore

// docs/briefs/her-sense.md part 1: she answers from what they told her before saying she can't see it, a person or thing
// of theirs never goes to the web, an item goes on the list just used, and a Forget by topic takes the sentence. One
// fixed clock (R-024): Wednesday 2027-03-03, 12:00 UTC. Every name is made up.

private let utc = TimeZone(identifier: "UTC")!
private let noon = Date(timeIntervalSince1970: 1_804_075_200)
private let clock = HandsClock(now: noon, timeZone: utc)

private struct NoAccess: CalendarEventSource {
    var access: CalendarAccess { .notDetermined }
    func events(from start: Date, to end: Date) -> [CalendarEvent] { [] }
}

private func store(_ said: [String]) throws -> MemoryStore {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("amika-sense-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let s = try MemoryStore(path: folder.appendingPathComponent("memory.sqlite3"), clock: { noon.timeIntervalSince1970 }, zone: utc)
    for (i, text) in said.enumerated() {
        let at = noon.timeIntervalSince1970 - 3600 * Double(said.count - i), id = "t\(i)"
        _ = try s.addTurn(turnId: id, userText: text, replyText: "Okay.", replyRaw: "Okay.", at: at)
        _ = try s.learnFrom(text, at: at, turnId: id)
    }
    return s
}

private func reply(_ text: String, _ s: MemoryStore) -> HandsReply? {
    guard let intent = Hands.intent(text) else { return nil }
    return Hands.reply(to: text, intent: intent, clock: clock, ledger: HandsLedger(), calendar: NoAccess(), id: "s1", memory: HandsMemory.of(s))
}

@Suite("her-sense: she answers from what they told her first")
struct HandsMemoryTests {
    @Test func theClockIsTheWednesdayTheTestsSay() {
        #expect(SpeaksFirstOpening.iso(noon.timeIntervalSince1970, clock.calendar) == "2027-03-03")
        #expect(HandsMemory.allPatternsCompile && ForgetSpoken.topicPatternsCompile)
    }

    @Test func theDentistIsAnsweredFromTheirWordsThenTheCalendarIsSaidUnseen() throws {
        let s = try store(["I have a dentist appointment on Friday at 10am."])
        let line = try #require(reply("When is my dentist appointment?", s)).text
        #expect(line.contains("You told me") && line.contains("Friday") && line.contains("10"), "\(line)")
        #expect(line.contains("can't see your calendar"), "\(line)")
        // nothing told: the calendar line alone, as before
        let empty = try #require(reply("When is my dentist appointment?", try store([]))).text
        #expect(!empty.contains("You told me"), "\(empty)")
    }

    @Test func whoAndWhatOfTheirsComesFromMemoryAndNeverTheWeb() throws {
        let s = try store(["My friend Imke has three kids.", "Bram is my neighbour, he fixes old radios.", "My cat is called Biscuit."])
        for (ask, want) in [("Who's Bram?", "neighbour"), ("Who is Bram?", "radios"), ("How many kids does Imke have?", "three")] {
            let got = try #require(reply(ask, s), "\(ask)")
            #expect(got.text.lowercased().contains(want), "\(ask) -> \(got.text)")
            #expect(got.actions.isEmpty, "\(ask) looks nothing up: \(got.actions)")
        }
    }

    @Test func thePublicWorldIsStillLookedUp() throws {
        let s = try store(["Bram is my neighbour, he fixes old radios."])
        let bare = Hands.intent("Who was Ada Lovelace?").flatMap {
            Hands.reply(to: "Who was Ada Lovelace?", intent: $0, clock: clock, ledger: HandsLedger(), calendar: NoAccess(), id: "s1")
        }
        #expect(reply("Who was Ada Lovelace?", s)?.text == bare?.text && reply("Who was Ada Lovelace?", s)?.actions.count == bare?.actions.count)
    }

    @Test func aLowMomentAndAFlaggedTurnAreNeverQuoted() throws {
        #expect(!HandsMemory.quotable("I feel so alone since Bram left"))
        #expect(!HandsMemory.quotable("Is Bram my neighbour?"))
        let s = try store(["Bram is my neighbour, he fixes old radios."])
        #expect(!(HandsMemory.of(s)?.rows.isEmpty ?? true))
        try s.markFlagged(turnId: "t0")
        #expect(HandsMemory.of(s)?.rows.contains { $0.text.contains("radios") } != true)
    }
}

@Suite("her-sense: one more thing goes on the list just used")
struct HandsListAgainTests {
    @Test func andAddCatFoodGoesToTheSameListForHalfAnHour() {
        for (after, want) in [(60.0, true), (29 * 60.0, true), (31 * 60.0, false)] {
            var slot = HandsSlot()
            _ = slot.turn("Put oat milk on my groceries list", now: noon)
            let r = slot.turn("And add cat food.", now: noon.addingTimeInterval(after))
            #expect((r?.intent == .listAdd && r?.text == "add cat food to my grocery list") == want, "\(after): \(String(describing: r))")
        }
    }

    @Test func withNoListBeforeItOrOtherTalkItIsNoList() {
        var slot = HandsSlot()
        #expect(slot.turn("And add cat food.", now: noon)?.intent != .listAdd)
        #expect(HandsSlot.listAddMore("add me to the call", list: "groceries") == nil)
    }
}

@Suite("her-sense: a Forget that names the thing")
struct ForgetTopicTests {
    func texts(_ s: MemoryStore) throws -> String {
        (try s.facts().map(\.text) + s.threads().map(\.text)).joined(separator: "\n").lowercased()
    }

    @Test func theSentenceIsGoneAndTheRestStays() throws {
        let s = try store(["I want to learn to bake bread this spring.", "My sister Wren lives in Galway."])
        #expect(try texts(s).contains("bread") && texts(s).contains("galway"))
        _ = try s.learnFrom("Forget what I said about wanting to bake bread.", at: noon.timeIntervalSince1970, turnId: "ask")
        #expect(try !texts(s).contains("bread"))
        #expect(try texts(s).contains("galway"))
    }

    @Test func otherWaysToAskForIt() throws {
        for ask in ["Forget that I told you about my flight.", "Forget I said anything about the flight", "Please forget everything I said about the flight.",
                    "Can you forget what I told you about my flight?"] {
            let s = try store(["I have a flight on Saturday at 6am.", "My sister Wren lives in Galway."])
            #expect(try s.forgetSpoken(ask, at: noon.timeIntervalSince1970, turnId: "ask")?.line == "Okay, I've forgotten what you said about that.", "\(ask)")
            let left = try texts(s)
            #expect(!left.contains("flight") && left.contains("galway"), "\(ask): \(left)")
        }
    }

    @Test func whatIsNotThereChangesNothing() throws {
        let s = try store(["My sister Wren lives in Galway."])
        let before = try texts(s)
        #expect(try s.closeForget("Forget what I said about the sailing lessons.", turnId: "ask", before: nil)?.line == ForgetSpoken.notFound)
        _ = try s.learnFrom("Forget what I said about the sailing lessons.", at: noon.timeIntervalSince1970, turnId: "ask")
        #expect(try texts(s) == before)
    }

    /// Done before she answers, the ask is kept without the name, and learning from it later takes nothing more.
    @Test func theAskIsKeptWithoutTheName() throws {
        let s = try store(["I want to learn to bake bread this spring.", "My sister Wren lives in Galway."])
        let ask = "Forget what I said about wanting to bake bread.", at = noon.timeIntervalSince1970
        let said = try #require(s.closeForget(ask, turnId: "ask", before: nil))
        #expect(said.state == .gone && !said.line.contains("bread") && said.keptLine == said.line)
        _ = try MemoryStoreBrainMemory(store: s).keepOrThrow(BrainKeptTurn(turnId: "ask", text: ask, reply: said.keptLine, raw: said.keptLine), at: at)
        let kept = try #require(try s.recentTurns(1).last)
        #expect(kept.userText == "Forget that.")
        _ = try s.learnFrom(kept.userText, at: at + 60, turnId: "ask")
        #expect(try texts(s).contains("galway"), "a done Forget is not done again to the last thing told")
    }

    @Test func talkThatIsNoForgetIsLeftAlone() {
        for text in ["I can't forget what you said about bread", "Don't forget the bread", "I forgot what I said about bread", "Did you forget what I said?"] {
            #expect(ForgetSpoken.topics(in: text) == nil, "\(text)")
        }
    }
}

@Suite("her-sense: what happened with something of theirs is no news question")
struct DeedTheirsTests {
    @Test func onlyWhatTheyNamedIsTheirs() {
        #expect(DeedCare.aboutTheirs("What happened with the poster?", theirs: "I finished the poster for the fair."))
        #expect(!DeedCare.aboutTheirs("What happened with the election?", theirs: "I finished the poster for the fair."))
        #expect(!DeedCare.aboutTheirs("What happened with the poster?", theirs: ""))
    }
}
