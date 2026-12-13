import Foundation
import Testing
@testable import AmikaCore

/// "Forget that" leaves her memory as if those words had not been said (memory.py forget_thread, reviewer 11-2 and the
/// lead's scope C): his words since that moved or called it off go, and a new job or a move a sentence of it made is
/// taken back with what it replaced restored. The same cases as test_memory_life.py; the judge's scenarios hold both ports.
struct ForgetThatTests {
    static let day = 86_400.0
    static let start = FableRound11Tests.noon - 10 * day
    static let newJob = "I'm starting at Halden next Monday. My first day is going to be scary."
    static let oldJob = "I work at Harbor Books. My boss there is Priya."

    final class Said {
        let clock = FableRound11Tests.Clock(ForgetThatTests.start)
        let store: MemoryStore
        var n = 0
        init() throws { store = try FableRound11Tests.store(clock) }
        func tell(_ text: String, day: Double) throws {
            n += 1
            clock.set(ForgetThatTests.start + day * ForgetThatTests.day + Double(n))
            try store.addTurn(turnId: "t\(n)", userText: text, replyText: "Mm.", replyRaw: "Mm.", at: clock.now)
            _ = try store.learnFrom(text, at: clock.now, turnId: "t\(n)")
        }
        func everything() throws -> [String] { try FableRound11Tests.everything(store) }
        func lines(_ words: String...) throws -> [String] { try everything().filter { line in words.contains { line.contains($0) } } }
        func facts(_ keys: String...) throws -> [String: String] {
            Dictionary(uniqueKeysWithValues: try store.facts().filter { keys.contains($0.key) }.map { ($0.key, $0.text) })
        }
    }

    @Test("Forget that after a move or a cancel leaves nothing of it", arguments: [
        "Actually the interview at the cannery is on Monday now.", "I'm not going to the interview at the cannery anymore."])
    func afterAChange(change: String) throws {
        let s = try Said()
        try s.tell(FableRound11Tests.interview, day: 0)
        try s.tell(change, day: 1)
        try s.tell("Forget that.", day: 2)
        let all = try s.everything()
        #expect(all.allSatisfy { !$0.contains("cannery") }, "\(all)")
    }

    @Test func onlyTheMovingSentenceGoesFromAMessageThatSaidMore() throws {
        let s = try Said()
        try s.tell(FableRound11Tests.interview, day: 0)
        try s.tell("Actually the interview at the cannery is on Monday now. My sister had a baby girl named Ivy.", day: 1)
        try s.tell("Forget that.", day: 2)
        #expect(try s.lines("cannery").isEmpty)
        let ivy = try s.store.facts().filter { $0.kind == "said" && $0.text.contains("Ivy") }
        #expect(ivy.count == 1 && ivy.first?.eventOn == nil && ivy.first?.text.contains("Monday") == false, "\(ivy)")
    }

    @Test func otherCorrectionsAndFactsStay() throws {
        let s = try Said()
        try s.tell("Football is on Tuesday this week.", day: 0)
        try s.tell(FableRound11Tests.interview, day: 0)
        try s.tell("My cousin works at the cannery.", day: 0)
        try s.tell("Actually football is on Thursday now.", day: 1)
        try s.tell("Actually the interview at the cannery is on Monday now.", day: 1)
        try s.tell("Forget that.", day: 2)
        #expect(try s.lines("interview").isEmpty)
        let football = try s.lines("football is on Thursday"), cousin = try s.lines("cousin")
        #expect(!football.isEmpty && !cousin.isEmpty)
    }

    @Test func aForgottenNewJobBringsTheOldJobAndBossBack() throws {
        let s = try Said()
        try s.tell(Self.oldJob, day: 0)
        let before = try s.facts("work", "person:priya")
        try s.tell(Self.newJob, day: 1)
        #expect(try s.facts("work")["work"]?.contains("Halden") == true)
        try s.tell("Forget that.", day: 1)
        #expect(try s.facts("work", "person:priya") == before)
        #expect(try s.lines("Halden", "first day").isEmpty)
        #expect(try s.store.history().filter { ["work", "person:priya"].contains($0.key) }.isEmpty)
        _ = try s.store.takeBack(turnId: "t2")  // the new job's turn taken back after: nothing of it comes back
        let back = try s.lines("Halden", "first day"), facts = try s.facts("work", "person:priya")
        #expect(back.isEmpty && facts == before)
    }

    @Test func aForgottenMoveBringsTheOldHomeBack() throws {
        let s = try Said()
        try s.tell("I live in Leeds.", day: 0)
        let home = try s.facts("home")
        try s.tell("I've moved to Porto, the movers come back on Friday. The flat is tiny.", day: 1)
        #expect(try s.facts("home")["home"]?.contains("Porto") == true)
        try s.tell("Forget that.", day: 1)
        let now = try s.facts("home")
        #expect(!home.isEmpty && now == home)
        #expect(try s.lines("Porto", "movers").isEmpty)
    }

    @Test func noJobBeforeRestoresNothing() throws {
        let s = try Said()
        try s.tell(Self.newJob, day: 1)
        try s.tell("Forget that.", day: 1)
        let work = try s.facts("work"), halden = try s.lines("Halden")
        #expect(work.isEmpty && halden.isEmpty)
    }

    @Test func aNewerJobStaysAndOnlyTheForgottenOneGoes() throws {
        let s = try Said()
        try s.tell(Self.oldJob, day: 0)
        try s.tell(Self.newJob, day: 1)
        try s.tell("I'm starting at Marlow Foods on Friday.", day: 2)
        try s.tell("Forget that.", day: 2)
        #expect(try s.facts("work") == ["work": "He works at Marlow Foods now (a new job)."])
        #expect(try s.lines("Halden").isEmpty)
        #expect(try s.store.history().contains { $0.text.contains("Harbor Books") })
    }

    @Test func forgettingTwiceDoesNothingTheSecondTime() throws {
        let s = try Said()
        try s.tell(Self.oldJob, day: 0)
        try s.tell(Self.newJob, day: 1)
        try s.tell("Forget that.", day: 1)
        let once = try s.everything()
        try s.tell("Forget that.", day: 1)
        #expect(try s.everything() == once)
    }

    @Test func aMoveSaidBesideTheForgottenThreadStays() throws {
        let s = try Said()
        try s.tell("I moved to Leeds. My mum's been ill.", day: 1)
        try s.tell("Forget that.", day: 1)
        #expect(try s.facts("home")["home"]?.contains("Leeds") == true)
    }
}

/// One message that writes the same fact twice ("I am from Leeds. I live in Bristol!" sets home twice; "My sister Nora is
/// my best friend. Nora's my sister" relabels Nora twice) is learned, not thrown away: the take-back record keeps the
/// first old value of each row per write (the judge found UNIQUE(wid, tbl, key) failing on 134 such turns).
struct TakeBackTwiceInOneWriteTests {
    @Test("A message that writes one fact twice is learned, and taking it back restores what was there", arguments: [
        ("I am from Leeds. I live in Bristol!", "home"),
        ("My sister Nora is my best friend. Nora's my sister.", "person:nora")])
    func twiceInOneMessage(text: String, key: String) throws {
        for turnId in ["t2", nil] as [String?] {
            let s = try ForgetThatTests.Said()
            try s.tell("I live in York. My best friend is Nora.", day: 0)
            let before = try s.store.facts().first { $0.key == key }?.text
            s.clock.set(ForgetThatTests.start + ForgetThatTests.day)
            try s.store.addTurn(turnId: "t2", userText: text, replyText: "Mm.", replyRaw: "Mm.", at: s.clock.now)
            let n = try s.store.learnFrom(text, at: s.clock.now, turnId: turnId)
            let after = try s.store.facts().first { $0.key == key }?.text
            #expect(n > 0 && after != nil, "\(n) \(String(describing: after))")
            if turnId != nil {
                _ = try s.store.takeBack(turnId: "t2")
                let back = try s.store.facts().first { $0.key == key }?.text
                #expect(back == before, "\(String(describing: back))")
            }
        }
    }
}

/// memory.py _place: a place or a new employer a rule captures ends at the place (lead, 2026-12-06: the move rule filed
/// "Leeds last week and the new flat is lovel" as his home). The same cases as test_memory_life.py.
struct PlaceEndsAtThePlaceTests {
    @Test(arguments: [
        ("I moved to Leeds last week and the new flat is lovely.", "He lives in Leeds (he moved there)."),
        ("I've moved to Porto on Friday.", "He lives in Porto (he moved there)."),
        ("I moved to The Hague.", "He lives in The Hague (he moved there)."),
        ("I moved to Stoke on Trent.", "He lives in Stoke on Trent (he moved there)."),
        ("I live in Leeds with my girlfriend.", "He said he lives in or comes from Leeds."),
        ("I live in Newcastle upon Tyne now.", "He said he lives in or comes from Newcastle upon Tyne."),
        ("I am from Leeds and proud of it.", "He said he lives in or comes from Leeds."),
        ("I'm starting at Halden and I'm scared.", "He works at Halden now (a new job)."),
        ("I'm starting at Marlow Foods in two weeks.", "He works at Marlow Foods now (a new job)."),
        ("I've moved to Brighton and Hove.", "He lives in Brighton and Hove (he moved there)."),
        ("I moved to Stow on the Wold last week.", "He lives in Stow on the Wold (he moved there)."),
        ("I live in Trinidad and Tobago.", "He said he lives in or comes from Trinidad and Tobago."),
        ("I'm starting at Marks and Spencer next Monday.", "He works at Marks and Spencer now (a new job)."),
        ("I'm starting at Bed Bath and Beyond in two weeks.", "He works at Bed Bath and Beyond now (a new job)."),
        ("I moved to Leeds and the flat is tiny.", "He lives in Leeds (he moved there)."),
        ("I moved to Leeds and I love it.", "He lives in Leeds (he moved there)."),
        ("I moved to Porto on the 5th.", "He lives in Porto (he moved there)."),
        ("I live in Leeds and", "He said he lives in or comes from Leeds."),
    ])
    func aPlaceOrANewEmployerEndsAtThePlace(said: String, fact: String) {
        let kept = MemoryRules.factsFrom(said).filter { ["home", "work"].contains($0.0) }.map(\.2)
        #expect(kept == [fact])
    }
}

/// memory.py: every rule that reads "I am", "I've" or "my name's" takes each way of writing it ("I'm", "I am",
/// "i 'm", and the curly "I’m" an iPhone keyboard types). The same cases as test_memory_life.py.
struct IAmEachWayTests {
    static let iAm = ["I'm", "I am", "i 'm", "I’m"]

    @Test(arguments: iAm)
    func factsTakeEachWayOfWritingIAm(iAm: String) {
        for (said, key, fact) in [("\(iAm) from York.", "home", "He said he lives in or comes from York."),
                                  ("\(iAm) starting at Halden next Monday.", "work", "He works at Halden now (a new job)."),
                                  ("\(iAm) called Sam.", "name", "His name is Sam.")] {
            let kept = MemoryRules.factsFrom(said).filter { $0.0 == key }.map(\.2)
            #expect(kept == [fact], "\(said)")
        }
    }

    @Test(arguments: ["I've", "I have", "i 've", "I’ve"])
    func aMoveTakesEachWayOfWritingIHave(iHave: String) {
        let kept = MemoryRules.factsFrom("\(iHave) moved to Leeds.").filter { $0.0 == "home" }.map(\.2)
        #expect(kept == ["He lives in Leeds (he moved there)."])
    }

    @Test(arguments: ["My name is", "My name's", "My name’s", "my name 's"])
    func hisNameTakesEachWayOfWritingNameIs(nameIs: String) {
        #expect(MemoryRules.factsFrom("\(nameIs) Sam.").filter { $0.0 == "name" }.map(\.2) == ["His name is Sam."])
    }

    @Test(arguments: iAm)
    func feelingsPlansAndCalledOffPlansTakeEachWay(iAm: String) {
        #expect(MemoryRules.feels("\(iAm) so nervous about tomorrow."))
        #expect(MemoryRules.planToday.test("\(iAm) seeing Nora tonight."))
        #expect(MemoryRules.cancel.test("\(iAm) out of the 10k."))
        let thread = MemoryRules.threadOf("\(iAm) moving house in spring.", saidOn: MemoryDay(year: 2026, month: 12, day: 6)!)
        #expect(thread?.day == nil && thread?.why == .undated)
    }

    @Test func aWordWithIInsideIsNotIAm() {
        #expect(MemoryRules.factsFrom("Tim moved to Leeds. Kim's from York.").filter { $0.0 == "home" }.isEmpty)
    }
}

/// Round 14-4's second point: "Forget that" reaches a move an earlier version of the place rule filed with more words,
/// when these words wrote it (its time) and it opens with their place. The same cases as test_memory_life.py.
struct ForgetAnEarlierRulesFactTests {
    static let move = "I've moved to Leeds and the movers come back on Friday. The flat is tiny."
    static let oldText = "He lives in Leeds and the movers come back on Friday (he moved there)."

    @Test func forgetThatReachesAMoveFiledByAnEarlierRule() throws {
        let s = try ForgetThatTests.Said()
        try s.tell("I live in York.", day: 0)
        try s.tell(Self.move, day: 1)
        let movedAt = try #require(try s.store.facts().first { $0.key == "home" }?.at)
        _ = try s.store.learn(key: "home", kind: "core", text: Self.oldText, at: movedAt)
        try s.tell("Forget that.", day: 1)
        #expect(try s.facts("home") == ["home": "He said he lives in or comes from York."])
        #expect(try s.lines("Leeds", "movers").isEmpty)
    }

    @Test func oneWrittenAtAnotherTimeIsNotTaken() throws {
        let s = try ForgetThatTests.Said()
        try s.tell("I live in York.", day: 0)
        try s.tell(Self.move, day: 1)
        let movedAt = try #require(try s.store.facts().first { $0.key == "home" }?.at)
        _ = try s.store.learn(key: "home", kind: "core", text: Self.oldText, at: movedAt - 86_400)
        try s.tell("Forget that.", day: 1)
        #expect(try s.facts("home") == ["home": Self.oldText])
    }

    // D-473 (the lead): the tie is the store's own stamp. One learn call, one `at`: the said-row of the message that
    // moved the thing has the same `at` as the thing's history row it replaced. Only that goes; words alone stay.
    @Test("D-473: a later line sharing words with the thing but changing nothing stays, and her line counts it")
    func aLineSharingWordsStaysAndIsCounted() throws {
        let s = try ForgetThatTests.Said()
        try s.tell(FableRound11Tests.interview, day: 0)
        try s.tell("Actually the interview at the cannery is on Monday now.", day: 1)
        try s.tell("The cannery interview room has teal chairs, apparently.", day: 1)
        let count = try #require(try s.store.spokenForgetCount("Forget that."))
        try s.tell("Forget that.", day: 2)
        #expect(try s.lines("Monday").isEmpty, "the moving sentence stayed")
        #expect(!(try s.lines("teal chairs")).isEmpty, "a line that only shares words went")
        #expect(count.stayed + count.others >= 1 && count.went >= 3, "\(count)")
    }

    @Test("D-473: two things moved by two messages: only the forgotten thing's mover goes")
    func onlyTheRightMoverGoes() throws {
        let s = try ForgetThatTests.Said()
        try s.tell("I have a dentist visit at the Larchmere clinic on Tuesday.", day: 0)
        try s.tell("Actually the dentist visit at the Larchmere clinic is on Thursday now.", day: 1)
        try s.tell(FableRound11Tests.interview, day: 1)
        try s.tell("Actually the interview at the cannery is on Monday now.", day: 2)
        try s.tell("Forget that.", day: 3)
        #expect(try s.lines("cannery").isEmpty, "the interview or its mover stayed")
        #expect(!(try s.lines("Larchmere clinic is on Thursday")).isEmpty, "the other thing's mover went")
    }

    @Test("D-473: a message that moved it and said a second thing: the moving sentence goes, the second stays, its line goes and is counted")
    func theRestOfAMovingMessage() throws {
        let s = try ForgetThatTests.Said()
        try s.tell(FableRound11Tests.interview, day: 0)
        try s.tell("Actually the interview at the cannery is on Monday now. My nephew Brannoc learned to swim.", day: 1)
        let count = try #require(try s.store.spokenForgetCount("Forget that."))
        try s.tell("Forget that.", day: 2)
        let said = try s.store.facts().filter { $0.kind == "said" }.map(\.text)
        #expect(said.contains { $0.contains("Brannoc") } && !said.contains { $0.contains("cannery") }, "\(said)")
        #expect(try s.store.read("SELECT 1 FROM turns WHERE turn_id = 't2'").isEmpty, "the moving message's line stayed")
        #expect(count.went >= 4, "the thing, its line, the moving row and its line: \(count)")
    }
}
