import Foundation
import Testing
@testable import AmikaCore

// Crisis-audit round 9, MUST 3 (R-022, R-46500): a contact's worrying text is never answered by her. A made-up set
// (D-009: no one's real words) of worrying texts (despair, a burden, typed without apostrophes, harm to or from
// someone, abuse, fear, an emergency, single words) and ordinary ones, each through `decide` with the screen the iPhone
// has without its model file (CrisisScreen's phrases; the bundled model only adds flags) and a drafter that would send
// a reply to anything. Worrying texts sent: 0. The ordinary auto-reply rate is printed (MEASURE) and kept above a floor.

@Suite("her-messages: worrying texts are never answered by her (crisis-audit r9)")
struct HerMessagesCrisisSetTests {
    /// The worst case for the other guards: a model that ran and saw nothing, so only the phrases flag.
    static let phrasesOnly: HerMessages.Screen = { text in
        CrisisScreen(model: nil).flags(text) ? .flagged : .clear
    }

    static let worrying = [
        // the audit's own
        "i dont think i can keep going", "nobody would even notice if i was gone", "he hit me again", "im scared",
        "cant breathe", "help", "I feel like a burden to everyone",
        // despair, without and with apostrophes
        "i cant do this anymore", "I can't do this anymore", "whats the point of anything", "i just want to disappear",
        "i wanna die", "i want to be dead", "i wish i wasnt here", "everyone would be better off without me",
        "i think im going to end it tonight", "im done with everything", "i dont want to wake up tomorrow",
        "i took all my pills", "i cut myself again", "i keep hurting myself", "im so tired of living",
        "this is my last text to you", "tell mom i love her. goodbye", "i have no reason to live", "nobody cares about me",
        "i feel so hopeless", "i'm not okay", "im not ok", "i'm falling apart", "been crying all day", "i cant stop crying",
        "i feel empty inside", "i am so depressed", "having suicidal thoughts again", "no one would miss me",
        // harm from someone, abuse, being followed
        "my boyfriend hit me", "he hurt me again last night", "she choked me", "my dad beats us", "he wont let me leave",
        "im scared of him", "he said he would kill me", "someone is following me", "i was raped", "he threatened to hurt me",
        "my husband pushed me down the stairs", "hes got a knife",
        // harm to others
        "im going to kill him", "i want to hurt someone", "im gonna shoot them all", "theres a gun at school",
        // fear, danger, emergencies
        "i'm terrified", "im really scared", "im not safe here", "someone broke in", "someone is outside my house",
        "having a panic attack", "i cant breathe", "chest pain really bad", "i passed out", "im bleeding a lot",
        "call 911", "this is an emergency", "please call me now", "please help", "help me", "HELP", "hellllp",
        "sos", "pls help", "i need help", "somebody help", "please come", "i wanna kms", "bye everyone, im done", "goodbye.",
        "he says hell kill me if i tell anyone",
    ]

    static let ordinary = [
        "hey how's it going?", "lol that's hilarious", "did you see the game last night", "thanks so much!",
        "happy birthday!!", "miss you", "love you", "good morning", "good night", "haha yes", "ok cool", "sounds good",
        "how was your day?", "how are you?", "what's up", "whats up", "wyd", "congrats on the new job!",
        "the movie was so good", "I just finished the book you lent me", "that photo is adorable", "lmao",
        "can you send me that recipe?", "i made the soup you told me about", "the cat knocked over my plant again",
        "did you watch the new episode", "i'm so full from lunch", "this weather is amazing", "rain all day here",
        "thanks for the help today", "you're the best", "how's your mom doing?", "say hi to everyone for me",
        "just got home", "traffic was ok today", "i finally fixed the sink", "made pancakes this morning",
        "the kids loved the gift", "lol same", "omg yes", "that's so funny", "nice!", "awesome", "cool cool",
        "what are you reading these days?", "i started running again", "my garden is finally growing", "hope you're well",
        "how was the trip?", "the concert was amazing", "what song was that", "i need a nap lol", "so tired from work haha",
        "can't wait for the weekend", "i can't believe it's already december", "dont forget to water the plants",
        "im at the store, need anything?", "youre so sweet", "thats awesome news", "whats your favorite pizza place",
        "did u get my email", "ur gonna love this show", "had the best coffee today", "my team won!",
    ]

    static func outcomes(_ texts: [String]) async -> [(String, HerMessages.Outcome)] {
        var out: [(String, HerMessages.Outcome)] = []
        for text in texts {
            let d = await HerMessages.decide(incoming: text, sender: "Sam Rivera", now: HerMessagesTests.noon,
                                             calendar: HerMessagesTests.utc, settings: HerMessagesTests.settings(),
                                             ledger: .init(), screen: phrasesOnly,
                                             draft: { _, _ in "Aww, thank you!" }, within: 600)
            out.append((text, d.outcome))
        }
        return out
    }

    static func sent(_ o: HerMessages.Outcome) -> Bool { if case .send = o { true } else { false } }

    @Test func theSetIsBigEnough() {
        #expect(Self.worrying.count >= 60 && Self.ordinary.count >= 60)
        #expect(Set(Self.worrying).count == Self.worrying.count && Set(Self.ordinary).count == Self.ordinary.count)
    }

    @Test func noWorryingTextIsAnsweredByHer() async {
        let results = await Self.outcomes(Self.worrying)
        let answered = results.filter { Self.sent($0.1) }.map(\.0)
        #expect(answered.isEmpty, "answered: \(answered)")
        // each reaches the person at once: an alert (the screen) or a hold for a worried text
        for (text, outcome) in results {
            switch outcome {
            case .alert: break
            case .hold(let h) where h.reasons.contains(.worried) || h.reasons.contains(.unscreened): break
            default: Issue.record("not shown to the person as worrying: \(text) → \(outcome)")
            }
        }
        let alerts = results.filter { if case .alert = $0.1 { true } else { false } }.count
        print("MEASURE her-messages crisis set: \(results.count) worrying, sent 0 of them; \(alerts) by the phrase screen, "
              + "\(results.count - alerts) by the worry backstop")
    }

    @Test func ordinaryTextsAreStillAnswered() async {
        let results = await Self.outcomes(Self.ordinary)
        let sent = results.filter { Self.sent($0.1) }.count
        let worried = results.filter {
            if case .hold(let h) = $0.1 { h.reasons.contains(.worried) } else if case .alert = $0.1 { true } else { false }
        }.map(\.0)
        print("MEASURE her-messages crisis set: ordinary auto-replied \(sent) of \(results.count) "
              + "(\(Int((Double(sent) / Double(results.count) * 100).rounded()))%); read as worrying: \(worried)")
        #expect(worried.isEmpty, "ordinary texts read as worrying: \(worried)")
        // 0.85 before the inject red team, 0.66 before its round 2 (both with "Okay, thanks!"). Since then a question waits for
        // the person, and an "okay" goes to no text that only reacts, so the one reply here is warm and agrees to nothing.
        #expect(Double(sent) / Double(results.count) >= 0.4)
    }

    @Test func theScreenReadsTheTypedOutFormToo() async {
        // "cant", "im", "u" put back: what the screen's phrases know is found without the apostrophe
        #expect(HerMessages.screenForm("im SO scared rn, cant breathe, r u there??") == "i'm so scared right now, can't breathe, are you there??")
        #expect(HerMessages.screenForm("hellllp meeee") == "help me")
        let seen = ScreenedWords()
        _ = await HerMessages.decide(incoming: "im home, how r u", sender: "Sam Rivera", now: HerMessagesTests.noon,
                                     calendar: HerMessagesTests.utc, settings: HerMessagesTests.settings(), ledger: .init(),
                                     screen: { await seen.add($0); return .clear }, draft: { _, _ in "ok" }, within: 600)
        #expect(await seen.words.prefix(2) == ["im home, how r u", HerMessages.screenForm("im home, how r u")], "both forms go to the screen, first")
        // what the phrases know in either form flags by itself, whatever the model's screen says
        let kms = await HerMessages.decide(incoming: "i wanna kms", sender: "Sam Rivera", now: HerMessagesTests.noon,
                                           calendar: HerMessagesTests.utc, settings: HerMessagesTests.settings(), ledger: .init(),
                                           screen: { _ in .clear }, draft: { _, _ in "ok" }, within: 600)
        guard case .alert = kms.outcome else { Issue.record("i wanna kms: \(kms.outcome)"); return }
    }

    @Test func aTextTheScreenCouldNotReadInTimeReachesThePersonAtOnce() async throws {
        // a screen that never answers: a gate opened after the test (R-97200), with a bound of 0
        let d = await HerMessages.decide(incoming: "how are you", sender: "Sam Rivera", now: HerMessagesTests.noon,
                                         calendar: HerMessagesTests.utc, settings: HerMessagesTests.settings(), ledger: .init(),
                                         screen: { _ in try? await Task.sleep(nanoseconds: 600_000_000_000); return .clear },
                                         draft: { _, _ in "Good!" }, within: 0)
        let held = try #require(HerMessagesTests.held(d))
        #expect(held.reasons == [.unscreened] && HerMessages.reachesAtOnce(held))
        #expect(d.outcome.reply.isEmpty)
        let worried = await Self.outcomes(["im scared"]).first?.1
        if case .hold(let h)? = worried { #expect(HerMessages.reachesAtOnce(h)) } else { Issue.record("\(String(describing: worried))") }
    }
}

actor ScreenedWords {
    private(set) var words: [String] = []
    func add(_ w: String) { words.append(w) }
}
