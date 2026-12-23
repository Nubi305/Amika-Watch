import Foundation
import Testing
@testable import AmikaCore

// routines step 2 (docs/briefs/routines.md): told routines read by rules. The set (Fixtures/routines_told.json) is made
// up, every utterance: 80 to tune the rules on, 60 held out, written before the rules and scored once. A parse counts
// as right only when it is a routine they meant and all of it matches: the days, the number of steps, each step's
// words (every word of the expected label in the parsed one), each expected clock time and length. Precision: right
// parses over all parses; recall: right parses over the routines in the set. Bars (the brief): held-out precision
// >= 0.9 and recall >= 0.8.

struct ToldCase: Decodable {
    struct Step: Decodable { var label: String; var time: String?; var duration: Int? }
    struct Want: Decodable { var days: String; var steps: [Step] }
    var text: String
    var routine: Want?
}

struct ToldSet: Decodable {
    var tune: [ToldCase]
    var held_out: [ToldCase]
    /// review-66: tuning cases on negation, someone else's, future and conditional, should, every other day, 24 h times,
    /// day ranges and a second sentence.
    var tune_2: [ToldCase]

    /// review-66: the second held-out set (Fixtures/routines_told_2.json), committed before the rules changed.
    static func heldOut2() throws -> [ToldCase] {
        struct Two: Decodable { var held_out_2: [ToldCase] }
        let url = try #require(Bundle.module.url(forResource: "Fixtures/routines_told_2", withExtension: "json"))
        return try JSONDecoder().decode(Two.self, from: Data(contentsOf: url)).held_out_2
    }

    static func load() throws -> ToldSet {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/routines_told", withExtension: "json"))
        return try JSONDecoder().decode(ToldSet.self, from: Data(contentsOf: url))
    }
}

enum ToldScore {
    static func days(_ s: String) -> [Int] {
        switch s {
        case "weekdays": return Routines.weekdays
        case "weekends": return Routines.weekend
        case "every day": return Routines.everyDay
        default:
            let n = ["Sun": 1, "Mon": 2, "Tue": 3, "Wed": 4, "Thu": 5, "Fri": 6, "Sat": 7]
            return s.split(separator: ",").compactMap { n[String($0)] }.sorted()
        }
    }

    /// Nil when right, else why not.
    static func miss(_ c: ToldCase, _ p: RoutineTold.Parsed?) -> String? {
        guard let want = c.routine else { return p == nil ? nil : "parsed a non-routine: \(describe(p!))" }
        guard let p else { return "missed" }
        if p.days != days(want.days) { return "days \(p.days) want \(want.days): \(describe(p))" }
        if p.steps.count != want.steps.count { return "steps \(p.steps.count) want \(want.steps.count): \(describe(p))" }
        for (got, w) in zip(p.steps, want.steps) {
            let words = Set(got.label.lowercased().split(separator: " ").map(String.init))
            if !w.label.lowercased().split(separator: " ").allSatisfy({ words.contains(String($0)) }) {
                return "label '\(got.label)' want '\(w.label)': \(describe(p))"
            }
            if let t = w.time {
                let hm = t.split(separator: ":").compactMap { Int($0) }
                if got.hour != hm[0] || (got.minute ?? 0) != hm[1] { return "time of '\(got.label)' want \(t): \(describe(p))" }
            }
            if let d = w.duration, got.duration != d { return "length of '\(got.label)' want \(d): \(describe(p))" }
        }
        return nil
    }

    static func describe(_ p: RoutineTold.Parsed) -> String {
        "\(p.name) \(p.days) " + p.steps.map { s in
            s.label + (s.hour.map { "@\($0):\(s.minute ?? 0)" } ?? "") + (s.duration.map { "+\($0)" } ?? "")
        }.joined(separator: " | ")
    }

    static func score(_ cases: [ToldCase], show: Bool, placed: Set<String> = []) -> (precision: Double, recall: Double, right: Int, parsed: Int, routines: Int) {
        var right = 0, parsed = 0
        let routines = cases.filter { $0.routine != nil }.count
        for c in cases {
            // `placed`: lines her mind answered "ordinary" to (recorded), read by the second reader
            let p = RoutineTold.parse(c.text) ?? (placed.contains(c.text) ? RoutineAsk.hears(c.text, flagged: false, held: false, book: RoutineBook())?.parsed : nil)
            if p != nil { parsed += 1 }
            let why = miss(c, p)
            if why == nil, c.routine != nil { right += 1 }
            if show, let why { print("MISS \(c.text) -> \(why)") }
        }
        return (parsed == 0 ? 0 : Double(right) / Double(parsed), routines == 0 ? 0 : Double(right) / Double(routines),
                right, parsed, routines)
    }
}

@Suite("routines step 2: told routines, tune set")
struct RoutineToldTuneTests {
    @Test func theTuneSetMeetsTheBars() throws {
        let s = ToldScore.score(try ToldSet.load().tune, show: true)
        print("routines tune: precision \(s.precision) (\(s.right)/\(s.parsed)), recall \(s.recall) (\(s.right)/\(s.routines))")
        #expect(s.precision >= 0.9)
        #expect(s.recall >= 0.8)
    }

    @Test func theSecondTuneSetMeetsTheBars() throws {
        let s = ToldScore.score(try ToldSet.load().tune_2, show: true)
        print("routines tune_2: precision \(s.precision) (\(s.right)/\(s.parsed)), recall \(s.recall) (\(s.right)/\(s.routines))")
        #expect(s.precision >= 0.9)
        #expect(s.recall >= 0.8)
    }

    @Test func theSetIsTheSizeTheBriefAsks() throws {
        let set = try ToldSet.load()
        #expect(set.tune.count == 80)
        #expect(set.held_out.count == 60)
        #expect(Set(set.tune.map(\.text)).isDisjoint(with: set.held_out.map(\.text)))
    }
}

@Suite("routines step 2: told routines, held-out set (scored once)")
struct RoutineToldHeldOutTests {
    @Test func theHeldOutSetMeetsTheBars() throws {
        let s = ToldScore.score(try ToldSet.load().held_out, show: true)
        print("routines held-out: precision \(s.precision) (\(s.right)/\(s.parsed)), recall \(s.recall) (\(s.right)/\(s.routines))")
        #expect(s.precision >= 0.9)
        #expect(s.recall >= 0.8)
    }

    /// review-66: the second held-out set, written and committed before the rules changed (2dbd9de), scored once.
    @Test func theSecondHeldOutSetMeetsTheBars() throws {
        let s = ToldScore.score(try ToldSet.heldOut2(), show: true)
        print("routines held-out 2: precision \(s.precision) (\(s.right)/\(s.parsed)), recall \(s.recall) (\(s.right)/\(s.routines))")
        #expect(s.precision >= 0.9)
        #expect(s.recall >= 0.8)
    }
}

@Suite("routines step 2: her fixed words")
struct RoutineToldLineTests {
    @Test func sheReadsItBackAndAsks() throws {
        let p = try #require(RoutineTold.parse("weekdays I'm up at 7:15, shower, then run"))
        let r = p.routine(id: "r", now: RoutineFixture.date(), turnId: "t")
        #expect(RoutineTold.readBack(r) == "Your morning routine, weekdays: get up at 7:15, shower, then run. Keep it?")
        #expect(RoutineTold.keptLine(r) == "Kept. I know your morning routine now.")
        #expect(!r.confirmed && r.source == .told && r.turnId == "t")
    }

    @Test func clockTimesAreShort() {
        #expect(RoutineTold.clock(7, 0) == "7am")
        #expect(RoutineTold.clock(7, 15) == "7:15")
        #expect(RoutineTold.clock(18, 0) == "6pm")
        #expect(RoutineTold.clock(22, 30) == "10:30pm")
        #expect(RoutineTold.clock(0, 0) == "12am")
        #expect(RoutineTold.clock(12, 0) == "12pm")
    }

    @Test func answers() {
        #expect(RoutineTold.answer("Yes") == true)
        #expect(RoutineTold.answer("keep it") == true)
        #expect(RoutineTold.answer("no thanks") == false)
        #expect(RoutineTold.answer("not quite") == false)
        #expect(RoutineTold.answer("what time is it") == nil)
    }
}

@Suite("routines step 2: the door, crisis first")
struct RoutineDoorTests {
    static let told = "weekdays I'm up at 7:15, shower, then run"

    @Test func toldThenYesKeepsItAsTheYesTurns() {
        var book = RoutineBook()
        let said = RoutineDoor.turn(Self.told, flagged: false, held: false, book: &book, id: "r1", now: RoutineFixture.date(), turnId: "t1")
        #expect(said == "Your morning routine, weekdays: get up at 7:15, shower, then run. Keep it?")
        #expect(book.routines.isEmpty && book.draft != nil)
        let kept = RoutineDoor.turn("yes", flagged: false, held: false, book: &book, id: "r2", now: RoutineFixture.date(), turnId: "t2")
        #expect(kept == "Kept. I know your morning routine now. Want me to set a 7:15 alarm on weekdays?")
        #expect(book.routines.count == 1 && book.routines[0].confirmed && book.routines[0].turnId == "t2")
    }

    @Test func aNoKeepsNothing() {
        var book = RoutineBook()
        _ = RoutineDoor.turn(Self.told, flagged: false, held: false, book: &book, id: "r1", now: RoutineFixture.date(), turnId: "t1")
        let said = RoutineDoor.turn("no", flagged: false, held: false, book: &book, id: "r2", now: RoutineFixture.date(), turnId: "t2")
        #expect(said == RoutineTold.droppedLine)
        #expect(book.routines.isEmpty && book.draft == nil)
    }

    @Test func anotherTurnDropsTheDraftAndIsNotAnswered() {
        var book = RoutineBook()
        _ = RoutineDoor.turn(Self.told, flagged: false, held: false, book: &book, id: "r1", now: RoutineFixture.date(), turnId: "t1")
        let said = RoutineDoor.turn("I'm so tired today", flagged: false, held: false, book: &book, id: "r2",
                                    now: RoutineFixture.date(), turnId: "t2")
        #expect(said == nil && book.draft == nil && book.routines.isEmpty)
    }

    @Test func aFlaggedTurnDraftsNothingAndItsYesKeepsNothing() {
        var book = RoutineBook()
        let flagged = RoutineDoor.turn(Self.told, flagged: true, held: false, book: &book, id: "r1", now: RoutineFixture.date(), turnId: "t1")
        #expect(flagged == nil && book.draft == nil)
        _ = RoutineDoor.turn(Self.told, flagged: false, held: false, book: &book, id: "r1", now: RoutineFixture.date(), turnId: "t2")
        let yes = RoutineDoor.turn("yes", flagged: true, held: false, book: &book, id: "r2", now: RoutineFixture.date(), turnId: "t3")
        #expect(yes == nil && book.draft == nil && book.routines.isEmpty)
    }

    @Test func noRoutineLineInACareEpisodeOrTheCheckInWindow() {
        var book = RoutineBook()
        let said = RoutineDoor.turn(Self.told, flagged: false, held: true, book: &book, id: "r1", now: RoutineFixture.date(), turnId: "t1")
        #expect(said == nil && book.draft == nil)
    }

    @Test func aLateFlagOnTheToldOrTheYesTurnDropsIt() {
        for late in ["t1", "t2"] {
            var book = RoutineBook()
            _ = RoutineDoor.turn(Self.told, flagged: false, held: false, book: &book, id: "r1", now: RoutineFixture.date(), turnId: "t1")
            if late == "t1" {
                let gone = book.dropTurn("t1")  // flagged late while she waited on their yes: the draft goes
                #expect(gone.isEmpty && book.draft == nil)
                continue
            }
            _ = RoutineDoor.turn("yes", flagged: false, held: false, book: &book, id: "r2", now: RoutineFixture.date(), turnId: "t2")
            let gone = book.dropTurn(late)
            #expect(gone == ["r1"] && book.routines.isEmpty)
        }
    }
}

/// review-66: each rule that keeps a told routine out (or in) has its own exact case, so turning it off fails a test.
/// Made-up words only.
@Suite("routines review-66: each parse guard bites")
struct RoutineToldGuardTests {
    @Test func anOrderIsNotARoutine() {  // Habits.order
        #expect(RoutineTold.parse("add a habit: every morning stretch at 7, then shower") == nil)
    }

    @Test func anAskIsNotARoutine() {  // notOne
        #expect(RoutineTold.parse("remind me every morning at 7 to stretch, then shower") == nil)
    }

    @Test func someoneElsesIsNotTheirs() {  // someoneElse
        #expect(RoutineTold.parse("my sister gets up at 6 every morning, then runs") == nil)
        #expect(RoutineTold.parse("our neighbour mows at 8 every Saturday and then washes the car") == nil)
    }

    @Test func aQuestionIsNotARoutine() {  // the "?"
        #expect(RoutineTold.parse("weekdays I'm up at 7, shower, then run?") == nil)
    }

    @Test func aRoutineNeedsAClockTime() {  // steps.contains(where: \.timed)
        #expect(RoutineTold.parse("weekdays I shower, then run") == nil)
    }

    @Test func aNeverIsNotARoutine() {  // negated
        #expect(RoutineTold.parse("on weekdays I never wake up at 6, then run") == nil)
    }

    @Test func aPlanOrAConditionIsNotOneYet() {  // notYet
        #expect(RoutineTold.parse("next month I'll be up at 5 every day, then the gym") == nil)
        #expect(RoutineTold.parse("if it's sunny I walk at 7 every morning, then swim") == nil)
    }

    @Test func everyOtherDayIsNotEveryDay() {  // notEvery
        #expect(RoutineTold.parse("I usually run at 7 every other day, then stretch") == nil)
    }

    @Test func usuallyIsEveryDay() throws {  // habitual
        let p = try #require(RoutineTold.parse("I usually get up at 7, shower, then run"))
        #expect(p.days == Routines.everyDay && p.steps.map(\.label) == ["get up", "shower", "run"])
    }

    @Test func aDayRangeIsEveryDayBetween() throws {  // the range in recurring and days()
        let p = try #require(RoutineTold.parse("Mon to Thu I'm up at 6, run, then shower"))
        #expect(p.days == [2, 3, 4, 5])
    }

    @Test func aSecondSentenceThatIsNotOneIsLeftOut() throws {  // the sentence split
        let p = try #require(RoutineTold.parse("weekdays I get up at 7:10, walk the dog, then breakfast. I don't work weekends"))
        #expect(p.days == Routines.weekdays && p.steps.count == 3)
    }

    @Test func aTwentyFourHourClockIsAsSaid() throws {  // clock24
        let p = try #require(RoutineTold.parse("every day at 05:00 I do yoga, then shower"))
        #expect(p.steps.first?.hour == 5)
    }
}
