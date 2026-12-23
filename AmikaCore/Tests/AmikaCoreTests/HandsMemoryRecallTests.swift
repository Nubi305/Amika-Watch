import Foundation
import Testing
@testable import AmikaCore

// docs/briefs/her-sense.md round 5: "what did I tell you about …" and "who is …" from their own words. One injected
// clock (Wednesday 2027-03-03, 12:00 UTC), made-up lines and names only.

private let noon = Date(timeIntervalSince1970: 1_804_075_200)
private let clock = HandsClock(now: noon, timeZone: TimeZone(identifier: "UTC")!)

/// What they said, `hoursAgo` apart; the newest that long ago.
private func memory(_ said: [String], hoursAgo: Double = 15, hard: Set<Int> = []) throws -> HandsMemory? {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("amika-recall-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let s = try MemoryStore(path: folder.appendingPathComponent("memory.sqlite3"), clock: { noon.timeIntervalSince1970 }, zone: clock.timeZone)
    for (i, text) in said.enumerated() {
        let at = noon.timeIntervalSince1970 - hoursAgo * 3600 * Double(said.count - i)
        _ = try s.addTurn(turnId: "t\(i)", userText: text, replyText: "Okay.", replyRaw: "Okay.", at: at)
        _ = try s.learnFrom(text, at: at, turnId: "t\(i)")
    }
    return HandsMemory.of(s)
}

/// Her line, or "" when her mind answers.
private func line(_ said: [String], _ ask: String, care: Bool = false) throws -> String {
    guard let intent = Hands.intent(ask) else { return "" }
    return Hands.reply(to: ask, intent: intent, clock: clock, ledger: HandsLedger(), careEpisode: care, id: "s", memory: try memory(said))?.text ?? ""
}

private let maya = ["my sister Maya is visiting on Friday, she loves hiking"]
private let bram = ["Bram is my neighbour, he fixes old radios."]

@Suite("her-sense round 5: what did I tell you about it")
struct HandsMemoryRecallTests {
    /// The real model's line on 2026-12-22 was "That you were planning to bring Maya hiking."; nobody said that.
    @Test(arguments: ["what did I tell you about my sister?", "What did I tell you about Maya?", "what did i say about maya", "What have I told you about my sister?",
                      "Tell me what I said about my sister", "Do you remember what I told you about Maya?", "What do you know about my sister?",
                      "Hey Amika, what do you remember about Maya?", "remind me what I told you about my sister", "Tell me about my sister",
                      "tell me everything I told you about Maya"])
    func theKeptWordsAreSaidWhole(ask: String) throws {
        #expect(try line(maya, ask) == "You told me yesterday: \"my sister Maya is visiting on Friday, she loves hiking.\"", "\(ask)")
    }

    @Test func aLaterWordIsSaidBesideIt() throws {
        let got = try line(maya + ["She's coming on Saturday instead."], "What did I tell you about my sister?")
        #expect(got.contains("visiting on Friday") && got.contains("Saturday instead"), "\(got)")
        #expect(got.range(of: "Friday")!.lowerBound < got.range(of: "Saturday")!.lowerBound)
    }

    @Test func theNewestThreeAreSaidOldestFirst() throws {
        let got = try line(["Bram is my neighbour.", "Bram plays the tuba.", "Bram painted his fence green.", "Bram bought a kayak."], "What did I tell you about Bram?")
        #expect(!got.contains("neighbour") && got.contains("tuba") && got.contains("fence") && got.hasSuffix("\"Bram bought a kayak.\""), "\(got)")
    }

    @Test func aThingOfTheirsIsSaidByItsWords() throws {
        #expect(try line(["I finished the poster for the harbour fair."], "What did I tell you about the poster?").contains("I finished the poster for the harbour fair."))
        #expect(try line(["My allotment got its first beans."], "What do you know about my allotment?").contains("first beans"))
    }

    /// Said in other words, or not said: her mind has the recall block; she claims nothing about it.
    @Test func whatItCannotFindIsHerMinds() throws {
        for ask in ["What did I tell you about my job?", "What did I tell you about the marathon?"] { #expect(try line(bram, ask) == "", "\(ask)") }
    }

    @Test func aPersonTheyNeverNamedIsNotMadeUp() throws {
        #expect(try line(bram, "What did I tell you about my brother?") == "I don't have anything you told me about your brother. Do you want to tell me now?")
        #expect(try line(bram, "What did I tell you about Zara?") == "I don't have anything you told me about Zara. Do you want to tell me now?")
        #expect(try line(bram, "What do you know about my brother?") == "")
    }

    @Test func anothersSisterIsNotTheirs() throws {
        let said = ["Ravi is my friend.", "Ravi's sister got married in Porto."]
        #expect(try line(said, "What did I tell you about my sister?").hasPrefix("I don't have anything"))
        let got = try line(said, "What did I tell you about Ravi's sister?")
        #expect(got.contains("Porto") && !got.contains("Ravi is my friend"), "\(got)")
    }

    @Test func aLossIsNotReadBack() throws {
        let got = try line(["My grandma Ilse makes plum cake.", "My grandma died last night."], "What did I tell you about my grandma?")
        #expect(got == "You've told me about your grandma. Do you want to tell me more?", "\(got)")
    }

    @Test func oneWordForTheSameRelation() throws {
        #expect(try line(["My mum is learning Welsh."], "What did I tell you about my mother?").contains("learning Welsh"))
    }

    @Test(arguments: ["What did I tell you about interrupting me?", "What did I tell you about that?", "What did I tell you?", "Tell me about your day",
                      "What did I say yesterday?", "Forget what I told you about my sister", "What do you know about love?", "What about it?",
                      "I don't care what I told you about my sister", "Tell me about the moon",
                      "About Maya", "About 15 minutes by car to Open the camera, 5.0 miles.", "Can you do my homework?"])
    func talkAndOrdersAreNotAsks(_ text: String) { #expect(!HandsTold.asks(text), "\(text)") }

    @Test func thePublicWorldIsNotAnsweredFromHere() throws {
        #expect(try line(["I'm going to Lisbon in June."], "What do you know about Lisbon?") == "")
    }

    /// In the careful time nothing of theirs is read back, and it is not called a look-up.
    @Test func theCarefulTimeLeavesItToHerMind() throws {
        #expect(try line(maya, "What did I tell you about my sister?", care: true) == "")
    }

    @Test func whoSomeoneIs() throws {
        #expect(try line(bram, "Who's Bram?") == "You told me Bram is your neighbour. You told me yesterday: \"Bram is my neighbour, he fixes old radios.\"")
        for ask in ["Who is my sister?", "What's my sister's name?", "what is my sister called"] {
            let got = try line(["My sister is called Maya."], ask)
            #expect(got.contains("Maya is your sister"), "\(ask) -> \(got)")
        }
        #expect(try line(bram, "Who is my boss?") == "")
    }

    /// A name with no word for what they are: their sentence once, not twice.
    @Test func oneSentenceIsNotSaidTwice() throws {
        for said in ["Odalys lent me her tent.", "I had lunch with Odalys.", "Odalys has two kids."] {
            let got = try line([said], "Who is Odalys?")
            #expect(got.components(separatedBy: said).count == 2, "\(got)")
        }
    }
}
