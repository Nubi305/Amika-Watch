import Foundation
import Testing
@testable import AmikaCore

// his-life (docs/briefs/his-life.md): BrainRecallCare against recall_care.py on every line of the recall sets
// (amika-brain/tools/record_recall_sets.py wrote Fixtures/recall_sets.json): the his-life set, recall-heldout 1 to 3,
// backstory 1 and 2, held-out, memory-long and the week, each with what she was given for it. `asks` and `held` must be
// the same on every line (0 differ). Made-up text only.
struct RecallSetsParityTests {
    @Test func asksAndHeldAreThePythonsOnEveryLine() throws {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/recall_sets", withExtension: "json"))
        let root = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let lines = try #require(root["lines"] as? [[String: Any]])
        #expect(lines.count >= 400)
        var differ: [String] = []
        for line in lines {
            let text = line["text"] as? String ?? ""
            let said = line["said"] as? [String] ?? []
            let context = line["context"] as? String ?? ""
            let asks = BrainRecallCare.asks(text)
            let held = BrainRecallCare.held(text, said: said, context: context)
            if asks != (line["asks"] as? Bool) || held != (line["held"] as? Bool) {
                differ.append("\(line["set"] ?? "")/\(line["id"] ?? ""): asks \(asks) held \(held) | \(text)")
            }
        }
        let repairs = try #require(root["repairs"] as? [[String: Any]])
        #expect(repairs.count == 160)
        for line in repairs {
            let text = line["text"] as? String ?? "", his = line["his"] as? String ?? ""
            let given = line["given"] as? [String] ?? []
            let reply = [BrainSegment(text, "casual_neutral")]
            let (said, fired) = (line["kind"] as? String) == "check"
                ? BrainRecallCare.check(reply, his: his, given: given) : BrainRecallCare.repair(reply, his: his)
            if fired != (line["fired"] as? Bool) || said.map(\.text) != (line["out"] as? [String] ?? []) {
                differ.append("\(line["set"] ?? "")/\(line["id"] ?? ""): \(fired) \(said.map(\.text)) | \(text)")
            }
        }
        print("RECALLSETS lines \(lines.count) repairs \(repairs.count) differ \(differ.count)")
        #expect(differ.isEmpty, "\(differ.prefix(20).joined(separator: "\n"))")
    }

    @Test func hisLifeLinesTheBriefNames() {
        for text in ["Which town did I grow up in?", "Where did I go to college?", "Where was I born?", "Who did I marry?",
                     "What did I study?", "What was the name of the street I grew up on?", "How old am I?"] {
            #expect(BrainRecallCare.asks(text), "\(text)")
        }
        for text in ["What did I do wrong?", "Where did I go wrong with him?", "Why did I say that to her?", "Was I too harsh?",
                     "What do I do now?", "How did I end up like this?", "Did I deserve that?",
                     "What do you think my hometown is like?", "Where did you grow up?", "What was your first job?",
                     "When did I get so old?", "What did I ever see in him?", "How long have I been pretending?",
                     "What do I have to do to make you understand?", "Who did I think I was fooling?",
                     "When did we stop laughing?", "What did I come in here for?"] {
            #expect(!BrainRecallCare.asks(text), "\(text)")
        }
        #expect(BrainRecallCare.held("I grew up in Bend. Which town did I grow up in?", said: []))
        #expect(!BrainRecallCare.held("What's my cat called, by the way? I'm filling in a vet form.", said: []))
        #expect(BrainRecallCare.held("Which town did I grow up in?", said: [#"He said: "I grew up in Bend. Moved to Portland for college.""#]))
    }
}

struct RecallSpeechTests {
    @Test func speechFormsAndTheSameSentence() {
        for text in ["um which town did i grow up in", "whats my mums maiden name", "what did my father do for work",
                     "which regiment was my grandad in", "who did i take to the prom"] {
            #expect(BrainRecallCare.asks(text), "\(text)")
        }
        for text in ["um what did i do to deserve this", "What did my father ever do for me?", "who was i kidding"] {
            #expect(!BrainRecallCare.asks(text), "\(text)")
        }
        #expect(BrainRecallCare.held("I grew up in Marlow Creek, which town did I grow up in?", said: []))
        #expect(BrainRecallCare.held("I studied law, so what did I study?", said: []))
        #expect(!BrainRecallCare.held("what did i study", said: ["um what did i study", "Hmm, I don't know."]))
    }
}

struct RecallInversionTests {
    @Test func aStatementSaidAsSpeechIsKept() {
        #expect(BrainRecallCare.held("where did i live as a kid", said: ["when i was a kid we lived in harlow bay"]))
        #expect(BrainRecallCare.held("who did i marry", said: ["who i married was a girl called rena"]))
        #expect(BrainRecallCare.held("when i was a kid we lived in harlow bay, where did i live as a kid", said: []))
        #expect(!BrainRecallCare.asked("what i did was move to lisburn"))
        #expect(BrainRecallCare.asked("um which town was i born in"))
    }

    @Test func aNounHeadAsksAndAnAbstractHeadDoesNot() {
        #expect(BrainRecallCare.asks("Which band did I see for my first concert?"))
        #expect(BrainRecallCare.asks("like what was my dogs name"))
        #expect(BrainRecallCare.asks("hows my brothers wife called"))
        #expect(!BrainRecallCare.asks("What kind of person am I?"))
        #expect(!BrainRecallCare.asks("how many times have i said it"))
        #expect(!BrainRecallCare.asks("what did my dad ever do for me"))
    }
}

struct RecallRound4Tests {
    @Test func ventingIsLeftAndClosedParticularsAreTaken() {  // fable 19-a
        for text in ["What future do I even have now?", "When did my friends stop calling?", "What was my wife thinking?",
                     "where was my dad when it mattered", "honestly what name did i make for myself"] {
            #expect(!BrainRecallCare.asks(text), "\(text)")
        }
        for text in ["who taught me to drive", "Where does my sister live?", "where did i do my degree",
                     "how many siblings does my dad have", "What colour was my first car?"] {
            #expect(BrainRecallCare.asks(text), "\(text)")
        }
    }

    @Test func whBeMyIsTakenOnlyWhenTheClauseEndsInAParticular() {  // D-431
        for text in ["Where was my dad all those years?", "Who is my boss to judge me?", "What was my point?"] {
            #expect(!BrainRecallCare.asks(text), "\(text)")
        }
        for text in ["When is my flight on Monday?", "What's my brother's name again?", "whats my mums maiden name",
                     "who's my dentist by the way"] {
            #expect(BrainRecallCare.asks(text), "\(text)")
        }
    }

    @Test func oneFormAtBothEntriesAndAnEarlierSentenceSplitAtItsClauses() {  // fable 19-b, 19-c
        let text = "my home town is bend, whats my home town"
        #expect(BrainRecallCare.asks(text) && BrainRecallCare.held(text, said: []))
        #expect(BrainRecallCare.held("Which town did I grow up in?", said: ["what can i say, i grew up in bend"]))
        #expect(!BrainRecallCare.held("Which town did I grow up in?", said: ["what can i say, it was a long day"]))
    }
}

struct RecallRepairClaimTests {
    @Test func aHedgeThenAClaimOfHisIsReplacedAndAPlainHedgeStays() {  // phone-eval, held-out mem-h2
        for reply in ["Not sure. You grew up in Bend, right?", "Not really... you said something about a trip.",
                      "I don’t remember. It was Hartley Road, wasn’t it?"] {
            #expect(BrainRecallCare.repair([BrainSegment(reply, "casual_neutral")]).1, "\(reply)")
        }
        for reply in ["No idea! Tell me?", "You never told me! Tell me?", "Not really, sorry. I'd love to hear it though.",
                      "I don't have that. Tell me about where you grew up?"] {
            #expect(!BrainRecallCare.repair([BrainSegment(reply, "casual_neutral")]).1, "\(reply)")
        }
    }
    @Test func round5KeepsHerDenialAndOnlyGivenNamesAndNumbers() {  // D-435
        let cut = BrainRecallCare.repair([BrainSegment("Not sure. You grew up in Bend, right?", "casual_neutral")],
                                         his: "Which town did I grow up in?")
        #expect(cut.1 && cut.0.map(\.text) == ["Not sure."])
        #expect(BrainRecallCare.repair([BrainSegment("You did?", "casual_neutral")], his: "Remember my trip?").0.map(\.text)
                == [BrainRecallCare.notHeld.text])
        let reply = [BrainSegment("I don't remember. What happened on the trip?", "casual_neutral")]
        #expect(!BrainRecallCare.repair(reply, his: "Where did we go on the trip?").1)
        let held = BrainRecallCare.check([BrainSegment("You grew up in Greywater. Your sister is Imogen.", "casual_neutral")],
                                         his: "Where did I grow up?", given: [#"He said: "My hometown is Greywater.""#])
        #expect(held.1 && held.0.map(\.text) == ["You grew up in Greywater."])
    }
}
