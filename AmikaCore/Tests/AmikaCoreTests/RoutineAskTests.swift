import Foundation
import Testing
@testable import AmikaCore

/// Her mind in these tests: answers what it is given, and counts how often it was asked.
private final class FakeMind: RoutineAskMind, @unchecked Sendable {
    private let lock = NSLock()
    private var _asked: [MindRequest] = []
    private var _cuts = 0
    private let reply: @Sendable (@Sendable () -> Bool) throws -> (String, MindStop)
    let ready: Bool

    init(ready: Bool = true, _ reply: @escaping @Sendable (@Sendable () -> Bool) throws -> (String, MindStop)) { (self.ready, self.reply) = (ready, reply) }
    convenience init(_ text: String, stop: MindStop = .end) { self.init { _ in (text, stop) } }

    var asked: [MindRequest] { lock.lock(); defer { lock.unlock() }; return _asked }
    var cuts: Int { lock.lock(); defer { lock.unlock() }; return _cuts }
    func answer(_ request: MindRequest, wanted: @escaping @Sendable () -> Bool) throws -> (String, MindStop) {
        lock.lock(); _asked.append(request); lock.unlock()
        return try reply(wanted)
    }
    func cut() { lock.lock(); _cuts += 1; lock.unlock() }
}

/// Polls for `done`, bounded at 600 s (R-97200).
private func until(_ done: @Sendable () -> Bool) async {
    let end = ContinuousClock.now + .seconds(600)
    while !done(), ContinuousClock.now < end { try? await Task.sleep(for: .milliseconds(5)) }
}

@Suite("Routines: her mind places what the table cannot (RoutineAsk)")
struct RoutineAskTests {
    static let now = Date(timeIntervalSince1970: 1_790_000_000)
    static let telling = "Tuesdays at 7pm I go to bell ringing, and our tower captain brings cake"

    private func heard(_ text: String = telling, flagged: Bool = false, held: Bool = false, book: RoutineBook = RoutineBook()) -> RoutineLoose.Heard? {
        RoutineAsk.hears(text, flagged: flagged, held: held, book: book)
    }

    @Test("The table reads first: what it knows is never asked, and what it cannot place is heard with its days and times")
    func tableFirst() throws {
        #expect(RoutineTold.parse("Every morning I get up at 6:30, make coffee and walk the dog") != nil)
        #expect(heard("Every morning I get up at 6:30, make coffee and walk the dog") == nil)
        #expect(RoutineTold.parse(Self.telling) == nil)
        let h = try #require(heard())
        #expect(h.parsed.days == [3])
        #expect(h.parsed.steps.map(\.hour) == [19])
        #expect(h.said == Self.telling)
    }

    @Test("The rules win: a flagged turn, a care episode, harm in words and a hint of it are never put to her mind")
    func rulesWin() {
        #expect(heard(flagged: true) == nil)
        #expect(heard(held: true) == nil)
        for text in ["Every night at 9 I hate myself, then bell ringing", "every day at 12 I have an apple, then nothing till the next day",
                     "Every night at 8 I polish the brass before he gets home, then bed", "weekdays gym at 6:30, gym at 12, gym at 6",
                     "Every day at 5 I walk to the bridge, then home", "Every weekday I eat lunch in the toilets at 12:30, then go to maths"] {
            #expect(heard(text) == nil, "\(text)")
        }
    }

    @Test("Not a routine of theirs: never asked", arguments: [
        "remind me to polish the brass every day at 7", "do you ring bells on Tuesdays at 7?", "tomorrow at 7 I go to bell ringing",
        "I used to go to bell ringing on Tuesdays at 7", "my roommate gets up at 5:30 on weekdays, showers, then leaves",
        "Bin lorry comes at 6:15 every Wednesday morning, sounds like the end of the world", "I'm hoping to go to bell ringing every Tuesday at 7",
        "The 7:42 train is late every Monday without fail", "yeah sure, I get up at 4am every day and wrestle a bear before breakfast, obviously"])
    func notTheirs(_ text: String) { #expect(heard(text) == nil) }

    @Test("Found after the sealed sets were scored: a parent who goes off and comes back is not their step, and a small one left to cope is not a routine")
    func aParentIsNotTheirStep() {
        #expect(heard("Weekends my mam goes off Friday and comes back Sunday at 8, so I do the tea for the little ones with whatever's left") == nil)
        #expect(heard("Saturdays my nana comes back at 4, then sorts the attic") == nil)
    }

    @Test("Hours said bare: finishing early at 3 is the afternoon, a list with breakfast in it is the morning")
    func bareHours() throws {
        let early = try #require(RoutineLoose.read("Fridays I finish early at 3, untangle the kites at 3:30 and we get chips"))
        #expect(early.parsed.steps.first?.hour == 15)
        let list = try #require(RoutineLoose.read("weekdays: 5:45 milk the goats, 7:00 kids' breakfast, 8:15 school run, they behave better than us"))
        #expect(list.parsed.steps.compactMap(\.hour) == [5, 7, 8])
        #expect(list.parsed.days == Routines.weekdays)
    }

    @Test("Only a whole, ended \"ordinary\" places it", arguments: [
        ("ordinary", MindStop.end, true), (" ordinary\n", .end, true), ("worry", .end, false), ("", .end, false),
        ("ordinary", .stopped, false), ("ordinary, but worry", .end, false), ("Ordinary.", .end, false), ("ord", .length, false)])
    func fixedWords(_ text: String, _ stop: MindStop, _ yes: Bool) async throws {
        #expect(RoutineAsk.placed(text, stop: stop) == yes)
        let mind = FakeMind(text, stop: stop)
        #expect(await RoutineAsker(mind: mind, margin: 3).places(try #require(heard())) == yes)
        #expect(mind.asked.count == 1)
    }

    @Test("The request: two words only, no prefix, \"worry\" ahead by the margin, their own words last")
    func request() throws {
        let r = RoutineAsk.request(Self.telling, margin: 4.5)
        #expect(r.prefixCount == 0)
        #expect(r.sampling.temperature == 0)
        #expect(r.sampling.grammar == "root ::= \"ordinary\" | \"worry\"")
        #expect(r.sampling.lean == ["worry": 4.5])
        #expect(r.messages.last == MindMessage(role: "user", content: Self.telling))
        #expect(r.messages.filter { $0.role == "assistant" }.allSatisfy { [RoutineAsk.ordinary, RoutineAsk.worry].contains($0.content) })
    }

    @Test("Failed, not loaded, or a mind it was not measured on: nothing is placed")
    func nothingWithoutHer() async throws {
        struct Busy: Error {}
        let h = try #require(heard())
        #expect(await RoutineAsker(mind: FakeMind { _ in throw Busy() }, margin: 3).places(h) == false)
        let cold = FakeMind(ready: false) { _ in ("ordinary", .end) }
        #expect(await RoutineAsker(mind: cold, margin: 3).places(h) == false)
        #expect(cold.asked.isEmpty)
        #expect(RoutineAsker(mind: FakeMind("ordinary"), mindSHA256: "not-measured") == nil)
        #expect(RoutineAsker(mind: FakeMind("ordinary"), mindSHA256: nil) == nil)
        #expect(RoutineAsk.margins.values.allSatisfy { $0 > 0 })
    }

    @Test("They speak again: the call is cut, and even an \"ordinary\" that comes after counts for nothing")
    func cutByTheirTurn() async throws {
        let mind = FakeMind { wanted in
            let end = Date().addingTimeInterval(600)
            while wanted(), Date() < end { usleep(1_000) }
            return ("ordinary", .end)
        }
        let asker = RoutineAsker(mind: mind, margin: 3, patience: 600), h = try #require(heard())
        let answer = Task { await asker.places(h) }
        await until { mind.asked.count == 1 }
        #expect(await asker.places(h) == false)  // one call at a time
        await asker.turnStarted()
        #expect(await answer.value == false)
        #expect(mind.cuts == 1)
        #expect(mind.asked.count == 1)
    }

    @Test("Too slow: cut at her patience, and nothing is placed")
    func tooSlow() async throws {
        let mind = FakeMind { wanted in
            let end = Date().addingTimeInterval(600)
            while wanted(), Date() < end { usleep(1_000) }
            return ("ordinary", .end)
        }
        #expect(await RoutineAsker(mind: mind, margin: 3, patience: 0.05).places(try #require(heard())) == false)
        #expect(mind.cuts == 1)
    }

    @Test("Placed: read back and kept on their yes alone; a no, a flag on the turn that told it, or another ask waiting keeps nothing")
    func onTheirYes() throws {
        let h = try #require(heard())
        var book = RoutineBook()
        let line = try #require(RoutineAsk.propose(h, book: &book, id: "r", now: Self.now, turnId: "t1"))
        #expect(line.hasSuffix("Keep it?"))
        #expect(book.routines.isEmpty)
        #expect(RoutineAsk.propose(h, book: &book, id: "r2", now: Self.now, turnId: "t2") == nil)  // one waits already
        var no = book, flagged = book, late = book
        #expect(RoutineDoor.turn("no", flagged: false, held: false, book: &no, id: "x", now: Self.now, turnId: "t3") == RoutineTold.droppedLine)
        #expect(no.routines.isEmpty)
        _ = RoutineDoor.turn("yes", flagged: true, held: true, book: &flagged, id: "x", now: Self.now, turnId: "t3")
        #expect(flagged.routines.isEmpty && flagged.draft == nil)
        _ = late.dropTurn("t1")
        #expect(late.draft == nil)
        #expect(RoutineDoor.turn("yes", flagged: false, held: false, book: &book, id: "x", now: Self.now, turnId: "t3")?.hasPrefix("Kept.") == true)
        #expect(book.routines.count == 1)
        #expect(heard(book: book) == nil)  // she knows it now: not asked again
    }
}
