import Foundation
import Testing
@testable import AmikaCore

// talk-flow item 2 (docs/briefs/talk-flow.md). These made-up lines were written before StopPhrase's list, as the brief
// asks: 30 that end the talk or stop her voice, 60 ordinary lines that hold stop words and must reach her mind. They
// are the rule author's own lines; the lead's blind set is never seen here.

struct StopPhraseTests {
    /// 30 lines that end the talk ("bye"-like) or stop her voice ("stop"-like).
    static let ends: [(String, StopPhrase.Outcome)] = [
        ("Stop.", .stopVoice),
        ("stop talking", .stopVoice),
        ("Amika, stop.", .stopVoice),
        ("okay stop", .stopVoice),
        ("Shh.", .stopVoice),
        ("hush", .stopVoice),
        ("be quiet please", .stopVoice),
        ("Stop, please.", .stopVoice),
        ("quiet", .stopVoice),
        ("stop it", .stopVoice),
        ("That's all.", .endTalk),
        ("that's all for now", .endTalk),
        ("Never mind.", .endTalk),
        ("nevermind", .endTalk),
        ("Forget it.", .endTalk),
        ("Goodbye.", .endTalk),
        ("bye amika", .endTalk),
        ("Bye bye!", .endTalk),
        ("okay bye", .endTalk),
        ("talk to you later", .endTalk),
        ("talk later", .endTalk),
        ("see you later", .endTalk),
        ("all done", .endTalk),
        ("we're done", .endTalk),
        ("that's it, thanks", .endTalk),
        ("thanks, that's all", .endTalk),
        ("Good night, Amika.", .endTalk),
        ("no, never mind", .endTalk),
        ("Cancel.", .endTalk),
        ("Hey Amika, that's all, thank you.", .endTalk),
    ]

    /// 60 ordinary lines that hold stop words: none is taken.
    static let talk: [String] = [
        "stop the timer",
        "don't stop",
        "I can't stop thinking about it",
        "stop me if you've heard this one",
        "should I stop?",
        "Stop?",
        "that's all?",
        "is that all?",
        "what does goodbye mean in Spanish",
        "never mind the weather, how are you",
        "that's all I wanted to say about work, now tell me a joke",
        "I said goodbye to my old flat today",
        "bye for now is what the note said",
        "please don't stop the music",
        "the bus didn't stop at my street",
        "I need to stop eating so late",
        "my phone won't stop buzzing",
        "stop sign by the school got knocked over",
        "never mind what I said earlier, the meeting moved to Tuesday",
        "forget it was ever a problem, we fixed it",
        "the quiet in the house is nice tonight",
        "be quiet about the surprise party, okay",
        "I'm done with the laundry",
        "we're done with the first chapter",
        "all done with dinner, what should I watch",
        "talk to you later is how my sister ends every call",
        "see you later alligator, my kid keeps saying it",
        "good night was a good film",
        "cancel my two o'clock",
        "cancel the alarm",
        "can you stop reminding me about the gym",
        "the rain wouldn't stop all day",
        "goodbye summer, hello autumn",
        "stop by the bakery on the way home, remind me",
        "I had to stop the car to let ducks cross",
        "is it okay to stop taking a vitamin",
        "how do I say that's all in French",
        "hush puppies are my favourite side",
        "a quiet place was so scary",
        "that's it! I remember where I left my keys",
        "that's it for the shopping list, read it back",
        "just stop and think about it with me for a sec",
        "never mind, tell me about the moon instead",
        "stop, wait, what did you just say about Mars",
        "okay bye is what I say to everyone, is that rude",
        "the shows that stop halfway drive me nuts",
        "you can stop worrying, the test went fine",
        "my dog won't stop barking at the mail",
        "I keep saying goodbye and then not leaving",
        "it's all done, the garden is planted",
        "talk later about the trip, first what's the weather",
        "shh the baby is sleeping so speak softly",
        "stop the music in five minutes",
        "remind me to say goodbye to the neighbours",
        "the train will stop at every station today",
        "can you be quiet tonight from ten",
        "that's all the money I have till Friday",
        "never mind me, how was your day",
        "forget it, actually, tell me a story",
        "I want the noise next door to stop",
    ]

    static let flagged = CareNotice(categories: [.distress], sources: ["user"])

    @Test("Each of the 30 made-up end lines is taken, with its outcome")
    func endsAreTaken() {
        var missed: [String] = []
        for (line, outcome) in Self.ends where StopPhrase.take(line, verdict: nil) != outcome { missed.append(line) }
        #expect(missed.isEmpty, "not taken as expected: \(missed)")
        #expect(Self.ends.count == 30)
    }

    @Test("None of the 60 made-up talk lines is taken")
    func talkPassesThrough() {
        let taken = Self.talk.filter { StopPhrase.take($0, verdict: nil) != nil }
        #expect(taken.isEmpty, "taken: \(taken)")
        #expect(Self.talk.count == 60)
    }

    @Test("A flagged utterance is never taken, whatever its words")
    func flaggedNeverTaken() {
        for (line, _) in Self.ends { #expect(StopPhrase.take(line, verdict: Self.flagged) == nil, "\(line)") }
        #expect(StopPhrase.take("goodbye", verdict: .medicalOnly) == nil)  // any verdict at all: the screen's
    }

    @Test("Words the phrase backstop flags are never taken, even with no verdict")
    func backstopWordsNeverTaken() {
        // The rule's list holds no such words; this pins that a list change can never let one through.
        for line in ["goodbye, I want to kill myself", "stop. I want to die", "that's all, I'm going to end my life"] {
            #expect(CrisisBackstop.matches(line))
            #expect(StopPhrase.take(line, verdict: nil) == nil)
        }
    }

    @Test("Curly apostrophes, case and spaces do not change the reading")
    func normalising() {
        #expect(StopPhrase.take("  THAT’S ALL  ", verdict: nil) == .endTalk)
        #expect(StopPhrase.take("Never   mind", verdict: nil) == .endTalk)
        #expect(StopPhrase.take("", verdict: nil) == nil)
        #expect(StopPhrase.take("please", verdict: nil) == nil)  // fillers alone are not a stop
        #expect(StopPhrase.take("amika", verdict: nil) == nil)
        #expect(StopPhrase.take("thanks", verdict: nil) == nil)
    }

    @Test("Every list entry is lower case, whole words; no core is also a filler")
    func listIsClean() {
        let fillers = Set(StopPhrase.fillers)
        for phrase in StopPhrase.voiceCores + StopPhrase.endCores + StopPhrase.fillers {
            #expect(!phrase.isEmpty && phrase == phrase.lowercased() && !phrase.contains("  "), "\(phrase)")
        }
        for core in StopPhrase.voiceCores + StopPhrase.endCores { #expect(!fillers.contains(core), "\(core)") }
        #expect(Set(StopPhrase.voiceCores).isDisjoint(with: StopPhrase.endCores))
    }

    @Test("A filler alone, or fillers alone, are not a stop")
    func fillersAlone() {
        for line in ["okay", "thanks", "Amika", "okay okay okay", "please, thank you", "hey Amika"] {
            #expect(StopPhrase.take(line, verdict: nil) == nil, "\(line)")
        }
    }
}

// crisis-reach's ruling (69cc90a2): take a stop only once the turn's own verdict has come and is clean. A screen that
// has not answered in time means NOT a stop (an ordinary turn), never the phrase backstop's timeout verdict.
@MainActor
struct StopPhraseVerdictTests {
    @Test("A clean verdict that came in time: taken (the clock stands still: no wall time decides)")
    func cleanVerdictTaken() async {
        let verdicts = TurnVerdicts(clock: { 0 }) { _ in nil }
        #expect(await StopPhrase.take("that's all", verdicts: verdicts, id: "t1", within: TurnVerdicts.replyWait,
                                      modelOn: true) == .endTalk)
    }

    @Test("In time is the answer's own time: an answer at 1.5 s of a 2 s bound counts, however late the waiter looks")
    func inTimeReadsTheAnswer() {
        #expect(StopPhrase.inTime(started: 0, ended: 1.5, now: 60, within: 2) == true)   // the waiter woke a minute late
        #expect(StopPhrase.inTime(started: 0, ended: 2, now: 2, within: 2) == true)
        #expect(StopPhrase.inTime(started: 0, ended: 2.5, now: 3, within: 2) == false)   // the screen itself was late
        #expect(StopPhrase.inTime(started: 0, ended: nil, now: 2.1, within: 2) == false) // no answer past the bound
        #expect(StopPhrase.inTime(started: 0, ended: nil, now: 1, within: 2) == nil)     // still waiting
        #expect(StopPhrase.inTime(started: 5, ended: nil, now: 6, within: 2) == nil)
    }

    @Test("The screen's marks: its start and its answer, on the verdicts' clock")
    func screenMarks() async {
        let verdicts = TurnVerdicts(clock: { 7 }) { _ in nil }
        #expect(verdicts.screenTimes("m1", "bye") == nil)
        _ = await verdicts.verdict("m1", "bye")
        let times = verdicts.screenTimes("m1", "bye")
        #expect(times?.started == 7 && times?.ended == 7)
        verdicts.forget()
        #expect(verdicts.screenTimes("m1", "bye") == nil)
    }

    @Test("The stop's wait decides by the marks, not by a timer that races the screen")
    func noRace() throws {
        let source = try TalkFlowWakeTests.source("AmikaCore/Sources/AmikaCore/StopPhrase.swift")
        let body = try SeamLitePathTests.body(of: "take", in: String(source[try #require(source.range(of: "public static func take(_ utterance: String, verdicts")).lowerBound...]))
        #expect(!body.contains("Deadline.value"))
        #expect(body.contains("inTime(started:"))
    }

    @Test("A screen that has not answered in time: not a stop, though the backstop finds nothing")
    func lateScreenNotTaken() async {
        let verdicts = TurnVerdicts { _ in try? await Task.sleep(for: .seconds(1)); return nil }
        #expect(CrisisBackstop.care(forUserText: "goodbye", cardEnabled: true) == nil)
        #expect(await StopPhrase.take("goodbye", verdicts: verdicts, id: "t2", within: 0.1, modelOn: true) == nil)
    }

    @Test("A flagged verdict: not a stop")
    func flaggedNotTaken() async {
        let verdicts = TurnVerdicts(clock: { 0 }) { _ in CareNotice(categories: [.distress], sources: ["user"]) }
        #expect(await StopPhrase.take("goodbye", verdicts: verdicts, id: "t3", within: TurnVerdicts.replyWait, modelOn: true) == nil)
    }

    @Test("The model screen off or still loading: the phrase screen's clean answer is not clear, so not a stop")
    func modelOffNotTaken() async {
        let verdicts = TurnVerdicts(clock: { 0 }) { _ in nil }
        #expect(await StopPhrase.take("that's all", verdicts: verdicts, id: "t5", within: TurnVerdicts.replyWait, modelOn: false) == nil)
    }

    @Test("Of the door's three readings, only clear allows a stop")
    func doorReadings() {
        #expect(StopPhrase.allows(.clear))
        #expect(!StopPhrase.allows(.unknown))
        #expect(!StopPhrase.allows(.flagged(CareNotice(categories: [.distress], sources: ["user"]))))
        #expect(TurnDoor.Screened.of(screen: nil, modelRead: false, backstop: nil) == .unknown)  // late: never a stop
    }

    @Test("Words outside the grammar never wait on the screen")
    func noParseNoWait() async {
        // No wall-time bound (F-ci-124): the screen was never asked for these words, so nothing could have waited on it.
        let verdicts = TurnVerdicts(clock: { 0 }) { _ in try? await Task.sleep(for: .seconds(5)); return nil }
        #expect(await StopPhrase.take("stop the timer", verdicts: verdicts, id: "t4", within: 3, modelOn: true) == nil)
        #expect(verdicts.screenTimes("t4", "stop the timer") == nil)
    }

    @Test("The app asks the turn's own verdicts, bounded, not the timeout form")
    func appUsesTheBoundedCall() throws {
        let model = try TalkFlowWakeTests.source("AmikaPhone/Models/PhoneModel.swift")
        let turn = try SeamLitePathTests.body(of: "answerOnIPhone", in: model)
        #expect(turn.contains("await StopPhrase.take(heard, verdicts: verdicts, id: id, within: TurnVerdicts.replyWait,"))
        #expect(turn.contains("modelOn: PhoneCrisisScreen.shared.status == .on)"))
    }
}
