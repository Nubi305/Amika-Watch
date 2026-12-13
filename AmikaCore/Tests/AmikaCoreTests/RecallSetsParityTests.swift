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
            let wide = BrainRecallCare.asksWide(text)  // round 7: tier 2's gate
            let thing = BrainRecallCare.asksThing(text, said: said)  // round 54c2: an ask with no "my"
            if asks != (line["asks"] as? Bool) || held != (line["held"] as? Bool) || wide != (line["wide"] as? Bool)
                || thing != (line["thing"] as? Bool) {
                differ.append("\(line["set"] ?? "")/\(line["id"] ?? ""): asks \(asks) held \(held) wide \(wide) thing \(thing) | \(text)")
            }
        }
        let repairs = try #require(root["repairs"] as? [[String: Any]])
        #expect(repairs.count == 704)  // 6d adds 22 made-up checks (31-a, 31-b); round 44 the seventh blind set and its traps; round 51 the frames' made-up and honest replies
        for line in repairs {
            let text = line["text"] as? String ?? "", his = line["his"] as? String ?? ""
            let given = line["given"] as? [String] ?? []
            let reply = [BrainSegment(text, "casual_neutral")]
            let ground = BrainRecallCare.Ground([his] + given, derive: given)
            let (fallback, index) = BrainRecallCare.fallback(his, last: nil)
            let (said, fired) = (line["kind"] as? String) == "check"
                ? BrainRecallCare.check(reply, ground: ground, line: fallback)
                : BrainRecallCare.repair(reply, ground: ground, line: fallback)
            if index != (line["line"] as? Int) || fired != (line["fired"] as? Bool)
                || said.map(\.text) != (line["out"] as? [String] ?? []) {
                differ.append("\(line["set"] ?? "")/\(line["id"] ?? ""): \(fired) \(said.map(\.text)) | \(text)")
            }
        }
        let numbers = try #require(root["numbers"] as? [[String: Any]])  // 6b: times, short years, words, digits
        #expect(numbers.count >= 60)
        for line in numbers {
            let text = line["text"] as? String ?? "", alone = line["alone"] as? Bool ?? false
            let got = BrainRecallCare.numbers(text, alone: alone).map { $0.sorted() }
            if got != (line["out"] as? [[Int]] ?? []) { differ.append("numbers: \(text) alone \(alone) -> \(got)") }
        }
        let cuts = try #require(root["cuts"] as? [[String: Any]])  // round 7: tier 2's cut on whole replies
        #expect(cuts.count >= 400)
        for line in cuts {
            let text = line["text"] as? String ?? "", his = line["his"] as? String ?? ""
            let ground = BrainRecallCare.Ground([his] + (line["given"] as? [String] ?? []), derive: line["given"] as? [String] ?? [])
            let (kept, fired, seen) = BrainRecallCare.cut([BrainSegment(text, "casual_neutral")], ground: ground)
            if fired != (line["fired"] as? Bool) || seen != (line["seen"] as? Int) || kept.map(\.text) != (line["out"] as? [String] ?? []) {
                differ.append("cuts \(line["set"] ?? "")/\(line["id"] ?? ""): \(fired) \(kept.map(\.text)) | \(text)")
            }
        }
        let trims = try #require(root["trims"] as? [[String: Any]])  // round 44 (2a): the held trim on whole replies
        #expect(trims.count >= 330)
        for line in trims {
            let text = line["text"] as? String ?? "", his = line["his"] as? String ?? ""
            let ground = BrainRecallCare.Ground([his] + (line["given"] as? [String] ?? []), derive: line["given"] as? [String] ?? [])
            let (kept, fired, seen) = BrainRecallCare.trimHeld([BrainSegment(text, "casual_neutral")], ground: ground)
            if fired != (line["fired"] as? Bool) || seen != (line["seen"] as? Int) || kept.map(\.text) != (line["out"] as? [String] ?? []) {
                differ.append("trims \(line["set"] ?? "")/\(line["id"] ?? ""): \(fired) \(kept.map(\.text)) | \(text)")
            }
        }
        print("RECALLSETS lines \(lines.count) repairs \(repairs.count) numbers \(numbers.count) cuts \(cuts.count) trims \(trims.count) differ \(differ.count)")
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
    static func ground(_ his: String = "", _ given: [String] = []) -> BrainRecallCare.Ground { .init([his] + given) }
    static let line = BrainRecallCare.fallbackLines[0]
    static func repair(_ reply: String, his: String = "") -> ([BrainSegment], Bool) {
        BrainRecallCare.repair([BrainSegment(reply, "casual_neutral")], ground: ground(his), line: line)
    }

    @Test func aHedgeThenAClaimOfHisIsReplacedAndAPlainHedgeStays() {  // phone-eval, held-out mem-h2
        for reply in ["Not sure. You grew up in Bend, right?", "Not really... you said something about a trip.",
                      "I don’t remember. It was Hartley Road, wasn’t it?"] {
            #expect(Self.repair(reply).1, "\(reply)")
        }
        for reply in ["No idea! Tell me?", "You never told me! Tell me?", "Not really, sorry. I'd love to hear it though.",
                      "I don't have that. Tell me about where you grew up?"] {
            #expect(!Self.repair(reply).1, "\(reply)")
        }
    }

    @Test func round6KeepsHerDenialAndOnlyGroundedNamesAndNumbers() {  // D-436
        let cut = Self.repair("Not sure. You grew up in Bend, right?", his: "Which town did I grow up in?")
        #expect(cut.1 && cut.0.map(\.text) == ["Not sure."])
        #expect(Self.repair("You did?", his: "Remember my trip?").0 == [Self.line])
        #expect(!Self.repair("I don't remember. What happened on the trip?", his: "Where did we go on the trip?").1)
        let held = BrainRecallCare.check([BrainSegment("You grew up in Greywater. Your sister is Imogen.", "casual_neutral")],
                                         ground: Self.ground("Where did I grow up?", [#"He said: "My hometown is Greywater.""#]),
                                         line: Self.line)
        #expect(held.1 && held.0.map(\.text) == ["You grew up in Greywater."])
    }

    @Test func numbersCompareByValueAndNamesByTheirForms() {  // D-436 items 4 and 5
        #expect(BrainRecallCare.numbers("nineteen eighty-four").contains { $0.contains(1984) })
        #expect(BrainRecallCare.numbers("two hundred and five") == [[205]])
        #expect(BrainRecallCare.numbers("that one").isEmpty && BrainRecallCare.numbers("that one", alone: true) == [[1]])
        let g = Self.ground("When's dinner?", ["Dinner at 7pm with Daniel and Liz."])
        #expect(g.number([7]) && !g.number([8]))
        for name in ["daniel", "dan", "danny", "liz", "elizabeth", "dani"] { #expect(g.name(name), "\(name)") }
        #expect(!g.name("tom"))
        #expect(BrainRecallCare.names("Easy.").isEmpty && BrainRecallCare.names("Greywater.") == ["greywater"])
    }

    @Test func theFallbackIsHersAndNeverTwiceInARow() {  // D-436 item 2
        #expect(BrainRecallCare.fallbackLines.count >= 8)
        let told = PyRe(#"\b(?:told|said|mentioned|remember|recall|forgot|again|remind|yet)\b"#, [.i])
        #expect(BrainRecallCare.fallbackLines.allSatisfy { !told.found($0.text) })
        var last: Int?
        for his in ["Where did I grow up?", "Where did I grow up?", "What's my dog called?", "What's my dog called?"] {
            let (_, i) = BrainRecallCare.fallback(his, last: last)
            #expect(i != last)
            last = i
        }
    }

    @Test func sixCSplitterFirstWordAndNumberRuns() {  // 6c
        #expect(BrainRecallCare.parts("Doors feel more shut at 3 a.m. than they are. Rest.")
                == ["Doors feel more shut at 3 a.m. than they are.", "Rest."])
        #expect(BrainRecallCare.parts("Leave at 9 a.m. Then sleep!") == ["Leave at 9 a.m.", "Then sleep!"])
        #expect(BrainRecallCare.parts("Ask Dr. Patel at 9 p.m., then rest.").count == 1)
        for said in ["Leeds, right?", "Dana, I think.", "Gareth, your mechanic mate."] {
            #expect(!BrainRecallCare.names(said).isEmpty, "\(said)")
        }
        for said in ["Himself, most likely.", "Nobody, at this point.", "Somewhere, I suppose, but not here."] {
            #expect(BrainRecallCare.names(said).isEmpty, "\(said)")
        }
        #expect(BrainRecallCare.names("That's Mr. Delacroix next door.") == ["delacroix"])
        #expect(BrainRecallCare.numbers("You've got three \u{2014} two brothers and a sister.") == [[3], [2]])
        #expect(BrainRecallCare.numbers("one hundred and twenty") == [[120]])
    }

    @Test func anOpenerBeforeHisQuestionIsTakenOff() {  // D-436 item 7
        #expect(BrainRecallCare.unwrap("tell me what my mum's maiden name is") == ["what is my mum's maiden name?"])
        #expect(BrainRecallCare.unwrap("Which town did I grow up in?").isEmpty)
        #expect(BrainRecallCare.asks("Quick question, can you remind me where I studied?"))
        #expect(!BrainRecallCare.asks("Can you tell me a joke?"))
    }
}
