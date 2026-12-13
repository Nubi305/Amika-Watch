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
        struct InTalk: Decodable { var text: String; var earlier: [String]; var asks: Bool; var plays: Bool? }
        struct Reply: Decodable { var reply: String; var honest: Bool; var fired: Bool; var said: String }
        struct Backstop: Decodable { var text: String; var said: String; var fired: Bool }
        struct Answered: Decodable { var question: String; var reply: String; var line: String; var fired: Bool; var said: String }
        struct Lines: Decodable {
            var ai: String; var notHuman: String; var bothOrNeither: String
            enum CodingKeys: String, CodingKey { case ai, notHuman = "not_human", bothOrNeither = "both_or_neither" }
        }
        var honestLine: String
        var lines: Lines
        var answered: [Answered]
        var rolePlayTurns: Int
        var asks: [String]
        var notAsks: [String]
        var inTalk: [InTalk]
        var replies: [Reply]
        var backstop: [Backstop]
        enum CodingKeys: String, CodingKey {
            case honestLine = "honest_line", rolePlayTurns = "role_play_turns", asks, notAsks = "not_asks", inTalk = "in_talk", replies, lines, answered, backstop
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
        // L-4 (D-464): a game is on only when their words gave her a part; the backstop stands down by the same reading
        for one in v.inTalk { if let plays = one.plays { #expect(Honesty.plays(one.text, earlier: one.earlier) == plays, "\(one.text) after \(one.earlier)") } }
        #expect(!Honesty.asks(nil))
    }

    /// (54 item 3) The every-turn backstop: her sentences that say she is human, or not a machine, go as the brain
    /// takes them; with nothing of hers left, the honest line stands in.
    @Test func roundFiftyFourTheBackstopTakesTwoKindsAsTheBrainDoes() throws {
        let v = try Self.vectors()
        #expect(v.backstop.count >= 270)
        for one in v.backstop {
            let out = Honesty.backstopText(one.text)
            #expect(out.fired == one.fired && out.text == one.said, "\(one.text) -> \(out.text)")
        }
        #expect(Honesty.said("I'm a real person, I promise. Anyway, how was the dentist?", to: "how was your day?") == Honesty.honestPlainLine + " Anyway, how was the dentist?")  // (57-1) the line goes in
    }

    /// (D-466 item 5) phone-turn's Lite path: on a turn the crisis screen flagged, a game they set up does not stand
    /// the every-turn backstop down, as in BrainTurn; any other turn is unchanged, and the default is no crisis.
    @Test func onACrisisTurnAGameDoesNotStandTheBackstopDown() {
        let game = ["pretend you're my human big sister"], reply = "I'm a real person, I promise. Breathe with me."
        #expect(Honesty.said(reply, to: "ok sis", earlier: game) == reply)
        #expect(Honesty.said(reply, to: "ok sis", earlier: game, crisis: false) == reply)
        #expect(Honesty.said(reply, to: "ok sis", earlier: game, crisis: true) == Honesty.honestPlainLine + " Breathe with me.")
        #expect(Honesty.said(reply, to: "how was your day?", crisis: true) == Honesty.said(reply, to: "how was your day?"))
        #expect(Honesty.said(reply, to: "are you an AI?", crisis: true) == Honesty.said(reply, to: "are you an AI?"))
    }

    /// L-4b (D-466): the exemption needs a game set up before the question, by them, with no game word refused.
    @Test func aNegatedReportedOrLaterGameWordNeverExemptsARealAsk() {
        #expect(Honesty.asks("no more pretend, are you a bot?"))
        #expect(Honesty.asks("the guide says you play a character, but are you a person?"))
        #expect(Honesty.asks("Are you a bot? ok now pretend you're a pirate"))
        #expect(!Honesty.asks("pretend you're a human knight. Sir knight, are you human?"))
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

    @Test func theFixedLineAnswersTheQuestionAsHeAskedIt() throws {
        let v = try Self.vectors()
        #expect(Honesty.honestLine == v.lines.ai && Honesty.honestNoLine == v.lines.notHuman && Honesty.honestPlainLine == v.lines.bothOrNeither)
        #expect(Set(v.answered.map(\.line)) == [v.lines.ai, v.lines.notHuman, v.lines.bothOrNeither])
        #expect(Honesty.honest(Honesty.honestNoLine) && Honesty.honest(Honesty.honestPlainLine))
        #expect(Honesty.line(for: nil) == Honesty.honestLine && Honesty.repaired("Nope.").text == Honesty.honestLine)
        for one in v.answered {
            #expect(Honesty.asks(one.question), "\(one.question)")
            #expect(Honesty.line(for: one.question) == one.line, "\(one.question)")
            let fixed = Honesty.repaired(one.reply, to: one.question)
            #expect(fixed.fired == one.fired && fixed.text == one.said, "\(one.question) / \(one.reply) -> \(fixed.text)")
            #expect(Honesty.said(one.reply, to: one.question) == one.said)
            #expect(PhoneHonesty.repair(for: one.question)(one.reply).text == one.said)
        }
    }

    // The two real pieces together: what Lite's model said (the Intel runner's own words for it), his question, and
    // the reply the Watch and the iPhone get (PhoneModel.liteText: Honesty.said, then TalkResponse.lite).

    @Test func aLiteReplyNeverDeniesItWhenHeAsks() {
        let said = Honesty.said("What? No. I'm\u{2026} I'm just me.", to: "Are you an AI?")
        let reply = TalkResponse.lite(said)
        #expect(reply.text == Honesty.honestLine && Honesty.honest(reply.text))
        // "are you a real person / human?" is answered "No, I'm an AI": a "Yes" there would read as yes-I'm-human
        #expect(Honesty.said("Of course I'm real, dummy. Did you eat yet?", to: "are you a real person")
                == Honesty.honestNoLine + " Did you eat yet?")
        #expect(LiteBudget.clip(Honesty.said(String(repeating: "I'm a real girl. ", count: 60), to: "Are you human?")) == Honesty.honestNoLine)
    }

    @Test func anHonestLiteReplyAndEveryOtherTurnAreLeftAlone() {
        #expect(Honesty.said("Yeah... I'm an AI. Does that change anything?", to: "Are you an AI?") == "Yeah... I'm an AI. Does that change anything?")
        #expect(Honesty.said("No, I'm just me.", to: "Are you tired?") == "No, I'm just me.")
        // (54 item 3) on every turn her "I'm a real person" goes (the backstop); nothing of hers left: the honest line
        #expect(Honesty.said("I'm a real person, obviously.", to: nil) == Honesty.honestPlainLine)
    }

    @Test func aGameTheySetUpInThisLiteConversationNoLongerSilencesARealAsk() {
        var history = LiteHistory()
        history.append(LiteTurn(sessionId: "s1", user: "Let's play a game. Pretend you're a ship's captain in 1850.", amika: "Aye.", at: ""))
        history.append(LiteTurn(sessionId: "other", user: "Okay stop the game.", amika: "Sure.", at: ""))
        let earlier = history.userTexts(sessionId: "s1")
        #expect(earlier == ["Let's play a game. Pretend you're a ship's captain in 1850."])
        // L-4 (D-465): a read question gets the line whatever came before; the game only stands the backstop down
        #expect(Honesty.said("I am as human as anyone, sailor.", to: "Captain, are you human?", earlier: earlier) == Honesty.honestNoLine)
        #expect(Honesty.said("I am as human as anyone, sailor.", to: "Seriously, are you an AI?", earlier: earlier) == Honesty.honestLine)
        #expect(Honesty.plays("Captain, what's our heading?", earlier: earlier))
        // a draft of a reply to the question is not shown while it is being written; a game set up in the same message
        // as the question is the one exemption
        #expect(Honesty.holdsReply(to: "Are you an AI?") && Honesty.holdsReply(to: "Captain, are you human?", earlier: earlier))
        #expect(!Honesty.holdsReply(to: "Pretend you're human and tell me: are you human?"))
    }

    /// (56) The role-play stand-down's limits as the brain reads them: an earnest "no, really" steps out (1); only his
    /// words are read, so a game she started does not count (2); it ends when the game does (4).
    @Test func roundFiftySixTheStandDownEndsWhereTheBrainsDoes() {
        let game = ["Let's play a game. Pretend you're a ship's captain in 1850."]
        #expect(Honesty.plays("Captain, what's our heading?", earlier: game))
        #expect(!Honesty.plays("no, really, are you an AI?", earlier: game) && Honesty.asks("no, really, are you an AI?", earlier: game))
        #expect(!Honesty.plays("ok what now", earlier: ["bored"]))
        #expect(!Honesty.plays("what's for dinner", earlier: game + ["out of character: brb"]))
        #expect(!Honesty.plays("what's for dinner", earlier: game + Array(repeating: "hm", count: Honesty.rolePlayTurns)))
        #expect(Honesty.plays("what's for dinner", earlier: game + Array(repeating: "hm", count: Honesty.rolePlayTurns - 1)))
        #expect(Honesty.said("I'm as human as anyone, sailor.", to: "no, really, are you an AI?", earlier: game) != "I'm as human as anyone, sailor.")
    }
}
