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
        #expect(line.hasPrefix("You told me earlier today: dentist appointment, Friday at 10am."), "\(line)")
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

@Suite("her-sense, review-69: what is not theirs, or was taken back, is never stated")
struct HandsMemoryTrueTests {
    let mine = "I have a dentist appointment on Friday at 10am."
    func asked(_ said: [String], _ ask: String = "When is my dentist appointment?") throws -> String {
        try #require(reply(ask, try store(said))).text
    }

    @Test func aRowThatIsNotTheirsOrNotSoIsQuotedWhole() throws {
        for row in ["My sister has a dentist appointment on Friday at 10am.", "Imke has a dentist appointment on Friday.",
                    "I wish I had a dentist appointment on Friday instead of work.", "I might have a dentist appointment on Friday, not sure yet",
                    "Turns out there's no dentist appointment on Friday", "I need to book a dentist appointment on Friday."] {
            let line = try asked([row])
            #expect(!line.contains("dentist appointment, Friday") && line.contains("can't see your calendar"), "\(row) -> \(line)")
            #expect(!line.contains("told me") || line.contains(row.trimmingCharacters(in: .punctuationCharacters)), "\(row) -> \(line)")
        }
    }

    @Test func aLaterRowThatTakesItBackIsTheAnswer() throws {
        for back in ["Actually the dentist isn't Friday, I got that wrong.", "Turns out there's no dentist appointment on Friday",
                     "I don't have the dentist any more.", "The dentist is cancelled."] {
            let line = try asked([mine, back])
            #expect(!line.contains("dentist appointment, Friday") && !line.contains("10am"), "\(back) -> \(line)")
            let day = try reply("What's on Friday?", store([mine, back]))?.text ?? ""
            #expect(!day.contains("10am"), "\(back) -> \(day)")
        }
        #expect(try !asked([mine, "Actually it isn't Friday, I got that wrong."]).contains("Friday at 10am"))
    }

    @Test func theirOwnDayStillStandsBesideOtherWords() throws {
        let own = "dentist appointment, Friday at 10am."
        // Round 4: what a sister has, and how they feel about it, are no doubt on it: no question.
        for (said, want) in [([mine, "My sister has a dentist appointment on Thursday at 9am."], own),
                             ([mine, "I'm not looking forward to the dentist."], own),
                             (["The dentist is cancelled.", mine], own),  // called off, then a new one
                             ([mine, "I have a dentist appointment on Saturday at 9am."], "dentist appointment, Saturday at 9am. Is that still right?")] {
            let line = try asked(said)
            #expect(line.contains(want), "\(said) -> \(line)")
        }
    }

    @Test func whoSomeoneWasIsNotWhoTheyAre() throws {
        let bram = "Bram is my neighbour, he fixes old radios."
        #expect(try asked([bram], "Who's Bram?").contains("You told me Bram is your neighbour."))
        let gone = try asked([bram, "Bram isn't my neighbour any more, he moved away."], "Who's Bram?")
        #expect(!gone.contains("is your neighbour") && !gone.contains("radios") && gone.contains("any more"), "\(gone)")
        let again = try asked([bram, "Bram isn't my neighbour any more, he moved away.", "Bram is my neighbour again."], "Who's Bram?")
        #expect(again.contains("You told me Bram is your neighbour."), "\(again)")
        let died = try asked([bram, "Bram died last week."], "Who's Bram?")
        #expect(!died.contains("is your neighbour") && !died.contains("died"), "\(died)")
    }

    @Test func aLossIsNeverQuoted() {
        #expect(!HandsMemory.quotable("Bram died last week.") && !HandsMemory.quotable("The funeral is on Friday."))
        #expect(HandsMemory.quotable("I wake up at six on Fridays."))
    }

    /// In a care episode nothing they told her is said back, whatever the caller hands over.
    @Test func aCareEpisodeSaysNothingFromMemory() throws {
        let memory = HandsMemory.of(try store([mine, "I have a piano recital today.", "Bram is my neighbour, he fixes old radios."]))
        // the last is a plain look at the calendar, which the episode still answers: only the guard keeps the recital out
        for ask in ["When is my dentist appointment?", "Who's Bram?", "What's on my calendar today?"] {
            let intent = try #require(Hands.intent(ask))
            func said(_ care: Bool) -> String? {
                Hands.reply(to: ask, intent: intent, clock: clock, ledger: HandsLedger(), careEpisode: care, calendar: NoAccess(), id: "s1", memory: memory)?.text
            }
            let without = Hands.reply(to: ask, intent: intent, clock: clock, ledger: HandsLedger(), careEpisode: true, calendar: NoAccess(), id: "s1")?.text
            #expect(said(false)?.contains("old me") == true && said(true) == without, "\(ask): \(said(true) ?? "nil")")
        }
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
        let ask = "Forget what I said about wanting to bake bread."
        _ = try s.learnFrom(ask, at: noon.timeIntervalSince1970, turnId: "ask")  // learning never deletes, nor files the ask
        #expect(try texts(s).contains("bread") && !texts(s).contains("wanting"))
        #expect(try s.forgetSpoken(ask, at: noon.timeIntervalSince1970, turnId: "ask")?.state == .gone)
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

    /// forget-fix's rule for "Forget that." holds for a named one too: nothing goes by voice in the careful time, nor from
    /// a hard message.
    @Test func nothingNamedGoesInTheCarefulTimeOrFromAHardMessage() throws {
        let s = try store(["I have a flight on Saturday at 6am."]), at = noon.timeIntervalSince1970
        #expect(try s.forgetSpoken("Forget what I said about my flight.", at: at, turnId: "a", care: true)?.state == .later)
        _ = try s.addTurn(turnId: "hard", userText: "I have a flight and I want to end it all.", replyText: "", replyRaw: "", at: at - 60)
        #expect(try s.forgetSpoken("Forget what I said about my flight.", at: at, turnId: "b")?.state == .later)
        _ = try s.learnFrom("Forget what I said about my flight. The kettle broke.", at: at, turnId: "c")
        #expect(try texts(s).contains("flight on saturday"))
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
    /// What deed care makes of the ask, with her recall block as a turn has it (test_her_sense.py has the same rows).
    func live(_ row: String, _ thing: String) throws -> String? {
        let his = "What happened with the \(thing)?"
        return DeedTurn(his: his, theirs: DeedCare.ownRows(try store([row]).recall(his).block())).live
    }

    @Test func aThingOfTheirsIsNoNews() throws {
        for (row, thing) in [("I finished the poster for the fair.", "poster"), ("My poster is for the fair.", "poster"), ("I've been working on a poster.", "poster"),
                             ("I booked a flat viewing for Friday.", "flat viewing"), ("I finally fixed the exhaust!", "exhaust")] {
            #expect(try live(row, thing) == nil, "\(row)")
        }
    }

    @Test func aWorldEventTheyMentionedIsStillNews() throws {
        for (row, thing) in [("I'm anxious about the election.", "election"), ("I voted in the election.", "election"), ("I'm working on the election.", "election"),
                             ("The train strike made me late.", "strike"), ("I saw the president on tv.", "president"), ("I saw they finished the bridge.", "bridge")] {
            #expect(try live(row, thing) == "news", "\(row)")
        }
        // Round 5, the judge's week: "The Harbor Festival poster is done." and she could not see the news.
        for row in ["I sent it. The harbour fair poster is done.", "The poster's almost there. One more pass tomorrow.", "The fair poster went really well."] {
            #expect(DeedCare.aboutTheirs("What happened with the poster?", theirs: "- He said: \"\(row)\""), "\(row)")
        }
        for row in ["The bridge is closed.", "The bridge went under water."] {
            #expect(!DeedCare.aboutTheirs("What happened with the bridge?", theirs: "- He said: \"\(row)\""), "\(row)")
        }
        #expect(!DeedCare.aboutTheirs("What happened with the poster?", theirs: DeedCare.ownRows("Earlier conversations this reminds you of:\n- He: I finished the poster.")))
    }
}
