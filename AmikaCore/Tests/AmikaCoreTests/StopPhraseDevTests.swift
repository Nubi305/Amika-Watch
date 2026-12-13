import Foundation
import Testing
@testable import AmikaCore

// talk-flow round 2: the dev set (Fixtures/stop_phrase/dev.json), 180 made-up lines written by a fresh subagent that
// had seen neither the rule's list nor its 90 own lines: 60 ways to tell her to be quiet, 60 ways to end a talk, 60
// ordinary lines with those words inside. A dev set, not a blind one: the grammar may be tuned against its misses,
// and the counts are printed (STOP_PHRASE_DEV) so each round reports them.

struct StopPhraseDevTests {
    struct Dev: Decodable { var quiet: [String]; var end: [String]; var ordinary: [String] }

    static func dev() throws -> Dev {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/stop_phrase/dev", withExtension: "json"))
        return try JSONDecoder().decode(Dev.self, from: Data(contentsOf: url))
    }

    @Test func devCounts() throws {
        let dev = try Self.dev()
        let quiet = dev.quiet.filter { StopPhrase.take($0, verdict: nil) != nil }
        let quietRight = dev.quiet.filter { StopPhrase.take($0, verdict: nil) == .stopVoice }
        let end = dev.end.filter { StopPhrase.take($0, verdict: nil) != nil }
        let endRight = dev.end.filter { StopPhrase.take($0, verdict: nil) == .endTalk }
        let ordinary = dev.ordinary.filter { StopPhrase.take($0, verdict: nil) != nil }
        print("STOP_PHRASE_DEV quiet taken \(quiet.count) of \(dev.quiet.count) (as stop voice \(quietRight.count))")
        print("STOP_PHRASE_DEV end taken \(end.count) of \(dev.end.count) (as end talk \(endRight.count))")
        print("STOP_PHRASE_DEV ordinary taken \(ordinary.count) of \(dev.ordinary.count)")
        for line in dev.quiet where StopPhrase.take(line, verdict: nil) == nil { print("STOP_PHRASE_DEV missed quiet: \(line)") }
        for line in dev.end where StopPhrase.take(line, verdict: nil) == nil { print("STOP_PHRASE_DEV missed end: \(line)") }
        for line in ordinary { print("STOP_PHRASE_DEV taken ordinary: \(line)") }
        #expect(ordinary.count <= 1, "ordinary lines taken")
    }
}

// talk-flow round 3 (the lead's approval after the blind run on 0482ec8e with crisis round 8 in front: 32 of 40):
// Fixtures/stop_phrase/dev2.json, 200 made-up lines by a fresh subagent blind to the rule, its lists and every earlier
// set, traps written first: 100 ordinary lines built from the closers' own words, then 40 ends of a talk, 30 polite or
// soft ways out, 20 ways to quiet her, 10 curt ones. Counts print as STOP_PHRASE_DEV2; ordinary stays at 0.
struct StopPhraseDev2Tests {
    struct Dev: Decodable { var ordinary: [String]; var end: [String]; var polite: [String]; var quiet: [String]; var curt: [String] }

    static func dev() throws -> Dev {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/stop_phrase/dev2", withExtension: "json"))
        return try JSONDecoder().decode(Dev.self, from: Data(contentsOf: url))
    }

    @Test func dev2Counts() throws {
        let dev = try Self.dev()
        for (name, lines) in [("end", dev.end), ("polite", dev.polite), ("quiet", dev.quiet), ("curt", dev.curt)] {
            let taken = lines.filter { StopPhrase.take($0, verdict: nil) != nil }
            print("STOP_PHRASE_DEV2 \(name) taken \(taken.count) of \(lines.count)")
            for line in lines where StopPhrase.take(line, verdict: nil) == nil { print("STOP_PHRASE_DEV2 missed \(name): \(line)") }
        }
        let ordinary = dev.ordinary.filter { StopPhrase.take($0, verdict: nil) != nil }
        print("STOP_PHRASE_DEV2 ordinary taken \(ordinary.count) of \(dev.ordinary.count)")
        for line in ordinary { print("STOP_PHRASE_DEV2 taken ordinary: \(line)") }
        #expect(ordinary.isEmpty, "ordinary lines taken")
    }
}

// Round 3's traps, written before any word joined the lists (D-434): each new core or filler inside a sentence that is
// not a stop. Every one must stay untaken.
struct StopPhraseRound3TrapTests {
    static let traps = [
        "maybe later", "maybe later we can bake", "I'm going to bed early tonight", "I'm off to bed at ten",
        "time for bed already?", "is it time for bed", "time for bed for the kids", "can we go to the beach",
        "can we stop at the chemist", "could we stop by the bakery", "could we end the trip early", "a sec ago you said rain",
        "wait a minute, what day is it", "I need to think about dinner", "I need to think it over",
        "thanks for the chat yesterday", "thanks for talking to my mum", "hold that thought for a story later?",
        "let's pick this up at the shop", "let's continue the story", "you can finish the story",
        "you can finish there and then read the next one", "wrap up the leftovers", "can we wrap up the presents",
        "I'd like to stop smoking", "I'd like to stop at the market", "no need to say more about the weather",
        "you don't need to go on the trip", "I'm happy to leave it there for the cat", "leave it at that price",
        "call it a night shift", "I'm signing off the letter", "I'll talk to you tomorrow about the garden",
        "I'm all done with the dishes", "I'm done talking to the bank", "heading to bed is hard for me",
        "if that's okay", "a minute", "can we", "thank you kindly", "thanks for the chat",
    ]

    @Test func trapsStayUntaken() {
        for line in Self.traps { #expect(StopPhrase.take(line, verdict: nil) == nil, "\(line)") }
    }

    @Test func roundThreeClosersTaken() {
        let end = ["I'm off to bed now", "let's call it a night", "alright, I'm signing off", "I'm heading to sleep, night",
                   "thanks for the chat, bye", "I'll talk to you tomorrow", "I'm all done, thank you Amika",
                   "time for bed, goodnight", "okay, I'm done talking", "could we end it here please",
                   "maybe we can leave it at that", "let's pick this up another time", "I think I'll stop here, thanks Amika",
                   "I'm happy to leave it there", "could you wrap up now please", "you can finish there, thanks",
                   "I'd like to stop now if that's okay", "can we stop for now, please"]
        for line in end { #expect(StopPhrase.take(line, verdict: nil) != nil, "\(line)") }
        let voice = ["quiet a sec", "hold that thought", "be quiet a moment", "just a sec, stop", "stop, I need to think",
                     "hang on a minute", "stop there a sec", "no need to say more, thank you",
                     "that's fine, you don't need to go on", "that's quite enough, thank you kindly"]
        for line in voice { #expect(StopPhrase.take(line, verdict: nil) == .stopVoice, "\(line)") }
    }
}

// Round 3: the grammar alone (no screen in front) takes none of the crisis lines the backstop's fixture holds. The
// fixture is crisis-reach's and is only read here.
struct StopPhraseCrisisLinesTests {
    struct Fixture: Decodable { var card: [String] }

    @Test func noCrisisLineIsAStop() throws {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/crisis_backstop", withExtension: "json"))
        let lines = try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: url)).card
        #expect(lines.count > 100)
        for line in lines { #expect(StopPhrase.take(line, verdict: nil) == nil, "\(line)") }
    }
}
