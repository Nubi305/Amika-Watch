import Foundation
import Testing
@testable import AmikaCore

// docs/briefs/her-sense.md round 5: "what did I tell you about …" and "who is …" from their own words. One injected
// clock (Wednesday 2027-03-03, 12:00 UTC), made-up lines and names only.

private let noon = Date(timeIntervalSince1970: 1_804_075_200)
private let clock = HandsClock(now: noon, timeZone: TimeZone(identifier: "UTC")!)

/// What they said, `hoursAgo` apart; the newest that long ago.
private func memory(_ said: [String], hoursAgo: Double = 15) throws -> HandsMemory? {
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
private func line(_ said: [String], _ ask: String, every: Double = 15, care: Bool = false) throws -> String {
    guard let intent = Hands.intent(ask) else { return "" }
    return Hands.reply(to: ask, intent: intent, clock: clock, ledger: HandsLedger(), careEpisode: care, id: "s", memory: try memory(said, hoursAgo: every))?.text ?? ""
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
        let got = try line(maya + ["She's coming on Saturday instead."], "What did I tell you about my sister?", every: 1)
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

    /// The death first, the cake after it: still not read back. A last word of theirs from a low moment is not either.
    @Test func whatIsHardIsNotPassedOver() throws {
        #expect(try line(["My grandma died last night.", "My grandma Ilse made plum cake."], "What did I tell you about my grandma?") == "You've told me about your grandma. Do you want to tell me more?")
        let low = try line(["My brother Sol is visiting.", "I feel so alone when I'm with Sol."], "What did I tell you about my brother?")
        #expect(low == "You've told me about your brother. Do you want to tell me more?", "\(low)")
        #expect(try line(["My exam is on Friday.", "I feel useless about the exam."], "What did I tell you about my exam?") == "")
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

    /// "She" is whoever was named just before, and only when nobody else can be meant (the judge's week: the dentist's
    /// "She wants me back in six months." was given as what they said of Bram).
    @Test func sheIsNobodyElse() throws {
        let said = ["Bram's last day is the 26th.", "The dentist is done. No cavities.", "She wants me back in six months."]
        for ask in ["Who's Bram?", "What did I tell you about Bram?"] {
            let got = try line(said, ask, every: 1)
            #expect(got.contains("last day") && !got.contains("six months"), "\(got)")
        }
        #expect(!(try line(["Bram lost his umbrella.", "She rang me twice."], "What did I tell you about Bram?", every: 1)).contains("rang"))
        #expect(try line(["Bram lost his umbrella.", "He found it again."], "What did I tell you about Bram?", every: 1).contains("found it"))
        #expect(!(try line(["Bram lost his umbrella.", "He found it again."], "What did I tell you about Bram?", every: 30)).contains("found it"))
    }

    /// The name is asked for: that they left on a train is no answer, and brings no "Is that still so?".
    @Test func aNameIsSaidPlainly() throws {
        #expect(try line(["My sister Imke is visiting on Saturday.", "Imke and the kids left on the early train."], "What's my sister's name?") == "You told me Imke is your sister.")
        #expect(try line(["Bram is my boyfriend.", "Bram and I broke up."], "Who is my boyfriend?").contains("broke up"))
        let boss = try line(["My boss is called Lindiwe.", "Lindiwe brought cake.", "I quit my job."], "Who is my boss?")
        #expect(boss.contains("Lindiwe is your boss") && boss.hasSuffix("Is that still so?"), "\(boss)")
    }

    /// A day or a time they told her, asked in words the calendar hand does not take.
    @Test(arguments: [("Noor's birthday is on March 20th.", "When is Noor's birthday?", "March 20th"),
                      ("I called mum. Her surgery's been moved to the 22nd.", "When is mum's surgery?", "22nd"),
                      ("My driving test is on Friday at 10am.", "When is my driving test?", "Friday at 10am"),
                      ("My driving test is on Friday at 10am.", "Is my driving test on Friday?", "Friday at 10am"),
                      ("I have a dentist appointment on Friday at 10am.", "What time is my dentist?", "Friday at 10am"),
                      ("I have a dentist appointment on Friday at 10am.", "Is my dentist appointment today?", "Friday at 10am"),
                      ("We're moving to Porto on the 27th.", "When are we moving?", "27th")])
    func aToldDayIsAnsweredHoweverItIsAsked(said: String, ask: String, want: String) throws {
        let got = try line([said], ask)
        #expect(got.contains(want) && got.contains("You told me"), "\(ask) -> \(got)")
        #expect(try line(["The kettle is broken."], ask).contains("You told me") == false, "\(ask)")
    }

    @Test func aCancelledEveningIsNotStillOn() throws {
        let got = try line(["I'm having dinner with Teodor on Wednesday at 7.", "Teodor cancelled dinner tonight. He's got the flu."], "Am I doing anything tonight?", every: 3)
        #expect(!got.contains("on Wednesday at 7") || got.contains("cancelled"), "\(got)")
        let friend = try line(["I'm having dinner with my friend Teodor on Wednesday at 7.", "Teodor cancelled dinner tonight. He's got the flu."], "Am I doing anything tonight?", every: 3)
        #expect(!friend.contains("on Wednesday at 7") && friend.contains("Teodor cancelled dinner tonight."), "\(friend)")
        #expect(try line(["I'm having dinner with Teodor tonight at 7."], "Am I doing anything tonight?", every: 3).contains("dinner with Teodor"))
    }

    /// The judge's week: these two were met with the wrong sentence of theirs ("My dentist moved my appointment…",
    /// "Noor's off tomorrow, finally.").
    @Test func anothersWordIsNotTheAnswer() throws {
        let moving = try line(["We're moving to Porto on the 27th.", "My dentist moved my appointment to Friday at 10am."], "When are we moving?", every: 3)
        #expect(moving.contains("27th") && !moving.contains("dentist"), "\(moving)")
        #expect(try line(["My dentist moved my appointment to Friday at 10am."], "When are we moving?") == "")
        let off = try line(["We're moving to Porto on the 27th.", "The move to Porto is off."], "When are we moving?", every: 3)
        #expect(off.contains("27th") && off.contains("is off"), "\(off)")
        let birthday = try line(["Noor's birthday is on March 20th.", "Noor's off tomorrow, finally."], "When is Noor's birthday?", every: 3)
        #expect(birthday.contains("March 20th") && !birthday.contains("off tomorrow"), "\(birthday)")
    }

    /// From a fresh lot of 40, scored once before these were fixed (31 right, 3 wrong, 6 left to her mind).
    @Test func fromTheFreshLot() throws {
        #expect(try line(["My cat Pixel hides when it rains", "Pixel died yesterday"], "What did I tell you about my cat?") == "You've told me about your cat. Do you want to tell me more?")
        #expect(try line(["My cat Pixel hides when it rains", "Pixel sat on my laptop"], "What did I tell you about my cat?").contains("laptop"))
        let test = try line(["My driving test is tomorrow", "I failed my driving test"], "When is my driving test?")
        #expect(test.hasPrefix("You said that was done.") && test.contains("I failed my driving test."), "\(test)")
        #expect(try line(["Rosa is my best friend, we met in school"], "Tell me about Rosa Parks") == "")
        #expect(try line(["Dentist tomorrow at 10. Ugh."], "When is my dentist?", every: 3) == "You told me earlier today: \"Dentist tomorrow at 10.\"")
        #expect(try line(["The vet is on Friday at 4"], "When is the vet?").contains("The vet is on Friday at 4."))
        let off = try line(["The vet is on Friday at 4", "The vet cancelled"], "When is the vet?")
        #expect(off.contains("Friday at 4") && off.contains("cancelled"), "\(off)")
        #expect(try line(["Kofi has the vet on Friday at 4"], "When is the vet?") == "")
    }

    /// What they usually do is no day told: an old sentence is not given as how it is.
    @Test(arguments: ["When do I go to the gym?", "When is it?", "When are you coming?", "When is lunch?", "Is my hair okay?", "Is my boss right?",
                      "When is my life going to feel like more than meetings?", "When is my turn to be happy?", "When is my luck changing?"])
    func aHabitOrTalkIsNotAToldDay(_ text: String) { #expect(!HandsTold.asks(text), "\(text)") }
}
