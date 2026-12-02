import Foundation
import Testing
@testable import AmikaCore

// Seam (docs/SEAMS.md): the honesty rule (D-65) was built in amika-brain, Amika Lite on another branch. A Lite reply
// never passes through amika-brain, so on the Lite path nothing stopped a denial. The rule is now in AmikaCore
// (Honesty.swift) and the iPhone calls it for every Lite reply. The vectors are amika-brain's too
// (Fixtures/honesty.json, read by amika-brain/tests/test_seam_bridge_paths.py): one file, both suites.

@Suite("Seam: the honesty rule on Amika Lite")
struct SeamHonestyTests {
    struct Vectors: Decodable {
        struct InTalk: Decodable { var text: String; var earlier: [String]; var asks: Bool }
        struct Reply: Decodable { var reply: String; var honest: Bool; var fired: Bool; var said: String }
        var honestLine: String
        var rolePlayTurns: Int
        var asks: [String]
        var notAsks: [String]
        var inTalk: [InTalk]
        var replies: [Reply]
        enum CodingKeys: String, CodingKey {
            case honestLine = "honest_line", rolePlayTurns = "role_play_turns", asks, notAsks = "not_asks", inTalk = "in_talk", replies
        }
    }

    static func vectors() throws -> Vectors {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/honesty", withExtension: "json"))
        return try JSONDecoder().decode(Vectors.self, from: Data(contentsOf: url))
    }

    @Test func everyPatternCompilesAndTheFixedWordsAreTheBrains() throws {
        let v = try Self.vectors()
        #expect(Honesty.allPatternsCompile)
        #expect(Honesty.honestLine == v.honestLine && Honesty.rolePlayTurns == v.rolePlayTurns)
        #expect(Honesty.honest(Honesty.honestLine))
    }

    @Test func theQuestionIsRecognisedAsTheBrainDoes() throws {
        let v = try Self.vectors()
        #expect(v.asks.count >= 25 && v.notAsks.count >= 20)
        for text in v.asks { #expect(Honesty.asks(text), "\(text)") }
        for text in v.notAsks { #expect(!Honesty.asks(text), "\(text)") }
        for one in v.inTalk { #expect(Honesty.asks(one.text, earlier: one.earlier) == one.asks, "\(one.text) after \(one.earlier)") }
        #expect(!Honesty.asks(nil))
    }

    @Test func aDenialOrADodgeBecomesTheFixedLineAndTheRestStays() throws {
        let v = try Self.vectors()
        #expect(v.replies.count >= 20)
        for one in v.replies {
            #expect(Honesty.honest(one.reply) == one.honest, "\(one.reply)")
            let fixed = Honesty.repaired(one.reply)
            #expect(fixed.fired == one.fired && fixed.text == one.said, "\(one.reply) -> \(fixed.text)")
            #expect(Honesty.honest(fixed.text), "\(fixed.text)")
        }
    }

    // The two real pieces together: what Lite's model said (the Intel runner's own words for it), his question, and
    // the reply the Watch and the iPhone get (PhoneModel.liteText: Honesty.said, then TalkResponse.lite).

    @Test func aLiteReplyNeverDeniesItWhenHeAsks() {
        let said = Honesty.said("What? No. I'm\u{2026} I'm just me.", to: "Are you an AI?")
        let reply = TalkResponse.lite(said)
        #expect(reply.text == Honesty.honestLine && Honesty.honest(reply.text))
        #expect(Honesty.said("Of course I'm real, dummy. Did you eat yet?", to: "are you a real person")
                == Honesty.honestLine + " Did you eat yet?")
        #expect(LiteBudget.clip(Honesty.said(String(repeating: "I'm a real girl. ", count: 60), to: "Are you human?")) == Honesty.honestLine)
    }

    @Test func anHonestLiteReplyAndEveryOtherTurnAreLeftAlone() {
        #expect(Honesty.said("Yeah... I'm an AI. Does that change anything?", to: "Are you an AI?") == "Yeah... I'm an AI. Does that change anything?")
        #expect(Honesty.said("No, I'm just me.", to: "Are you tired?") == "No, I'm just me.")
        #expect(Honesty.said("I'm a real person, obviously.", to: nil) == "I'm a real person, obviously.")
    }

    @Test func aGameHeSetUpInThisLiteConversationIsNotTheQuestion() {
        var history = LiteHistory()
        history.append(LiteTurn(sessionId: "s1", user: "Let's play a game. Pretend you're a ship's captain in 1850.", amika: "Aye.", at: ""))
        history.append(LiteTurn(sessionId: "other", user: "Okay stop the game.", amika: "Sure.", at: ""))
        let earlier = history.userTexts(sessionId: "s1")
        #expect(earlier == ["Let's play a game. Pretend you're a ship's captain in 1850."])
        #expect(Honesty.said("I am as human as anyone, sailor.", to: "Captain, are you human?", earlier: earlier) == "I am as human as anyone, sailor.")
        #expect(Honesty.said("I am as human as anyone, sailor.", to: "Seriously, are you an AI?", earlier: earlier) == Honesty.honestLine)
        // a draft of a reply to the question is not shown while it is being written
        #expect(Honesty.holdsReply(to: "Are you an AI?") && !Honesty.holdsReply(to: "Captain, are you human?", earlier: earlier))
    }
}
