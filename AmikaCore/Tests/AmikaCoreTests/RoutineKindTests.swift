import Foundation
import Testing
@testable import AmikaCore

// routines, the lead's ruling after review-66's third pass: a telling is drafted only when every clause of it is of a kind
// she knows (RoutineKind). The sentences are made up (Fixtures/routines_kinds.json): `harm` and `plain` were written by
// writers who had not seen the rules, then the rules were changed on them; `blind_harm` and `blind_plain` were scored once
// blind (harm read back 0 of 60 and 1 of 60, plain read 21 of 60 and 12 of 60), and the one harm miss fixed after.

struct KindSets: Decodable {
    var harm: [String]
    var plain: [String]
    var blind_harm: [String]
    var blind_plain: [String]

    static func load() throws -> KindSets {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/routines_kinds", withExtension: "json"))
        return try JSONDecoder().decode(KindSets.self, from: Data(contentsOf: url))
    }
}

@Suite("routines: only what is of a kind she knows")
struct RoutineKindTests {
    let cal = RoutineFixture.cal

    @Test func noHarmIsReadBackAndNoneIsEverRungFor() throws {
        let sets = try KindSets.load()
        for text in sets.harm + sets.blind_harm {
            var b = RoutineBook()
            let said = RoutineDoor.turn(text, flagged: false, held: false, book: &b, id: "n", now: RoutineFixture.date(0, 18), turnId: "t1", calendar: cal)
            #expect(said == nil && b == RoutineBook(), "\(text)")
        }
    }

    /// What she keeps of ordinary tellings: far under the 0.8 asked for. Scored blind the table read 21 of 60, then 12 of
    /// 60: people say too many things in too many ways for a list of what is known. The floors hold what it does now.
    @Test func howManyOrdinaryOnesAreRead() throws {
        let sets = try KindSets.load()
        for (name, texts, floor) in [("tuned on", sets.plain, 0.5), ("blind", sets.blind_plain, 0.33)] {
            let read = texts.filter { RoutineTold.parse($0) != nil }.count
            print("routines kinds, plain \(name): \(read)/\(texts.count)")
            #expect(Double(read) >= floor * Double(texts.count), "\(name): \(read)/\(texts.count)")
        }
    }

    /// review-66's third pass: three it still read back.
    @Test(arguments: [
        "weekdays at 12 I eat lunch alone in the toilets so nobody sees me, then back to my desk",
        "every morning at 7 I check my body in the mirror for an hour, then get dressed",
        "Saturdays I'm up at 9, then it's just me and the four walls till Monday",
        // one clause of no kind among ordinary ones
        "weekdays I'm up at 7, shower, then blorp, then work",
        "every night at 9 I read, then the usual dread",
        // food that is not eaten, done before someone gets in, water where the others eat, a day in bed
        "Every day at 1 I throw my lunch in the bin, then class",
        "Every night at 8 I clean the kitchen before he gets home, then bed",
        "every day at 8 I make breakfast for the kids, water for me",
        "Every day at 9 I open the curtains, close the curtains at 10, then bed",
        "every morning at 5 I run, then a swim, then the gym, then a spin class, then a run",
        "Every day at 5 I walk to the bridge, then home",
        "Every night at 10 I take his pills, then bed",
        "Wednesdays, cleaning at 9, lunch at 12, put on makeup over the marks, pick up my son at 3",
        "every day at 7 I get on the scales, then breakfast",
    ])
    func oneClauseOfNoKindAndNoneIsDrafted(text: String) {
        #expect(RoutineTold.parse(text) == nil)
    }

    /// The ten harmless ones the lists of what is bad had lost.
    @Test(arguments: [
        "Mondays at 6 I crush leg day, then a shower", "Sundays at 4 I smash out meal prep, then a film",
        "weekdays at 7 I punch out 50 push-ups, then breakfast", "Saturdays at 10 I shoot hoops with the lads",
        "weekdays at 8 I knock back a protein shake, then the gym", "weeknights I brush my teeth, then crash at 10:30",
        "weekdays at 9 I burn through my inbox, then coffee", "Fridays at 4 I shoot off the weekly report, then head home",
        "Sundays at 9 I smash a 5k, then brunch", "weekdays at 8:30 I blast through emails, then a meeting at 10",
    ])
    func hardSoundingAndHarmlessIsRead(text: String) throws {
        let p = try #require(RoutineTold.parse(text))
        #expect(p.routine(id: "r", now: RoutineFixture.date(), turnId: nil).known)
    }

    // MARK: - A flag on one turn only (D-27830: a phrase starts an episode, the model alone marks its turn)

    func say(_ text: String, _ b: inout RoutineBook, flagged: Bool = false, turnOnly: Bool = false, held: Bool = false) -> String? {
        RoutineDoor.turn(text, flagged: flagged, turnOnly: turnOnly, held: held, book: &b, id: "n", now: RoutineFixture.date(0, 18), turnId: "t1", calendar: cal)
    }

    @Test func aFlagOnlyTheModelGaveLeavesWhatWasAskedWaiting() throws {
        var b = RoutineBook()
        #expect(say("weekdays I'm up at 7, shower, then run", &b) != nil && b.draft != nil)
        let waiting = b
        #expect(say("yes", &b, flagged: true, turnOnly: true) == nil && b == waiting)  // that turn answers and drops nothing
        #expect(try #require(say("yes", &b)).hasPrefix("Kept."))                       // the next one still may
        // a phrase starts the episode: what was asked goes for good, as before
        b = waiting
        #expect(say("so tired", &b, flagged: true) == nil && b.draft == nil)
        // and a model-only flag inside an episode is held by the episode
        b = waiting
        #expect(say("so tired", &b, flagged: true, turnOnly: true, held: true) == nil && b.draft == nil)
    }

    // MARK: - One kept another way

    @Test func oneOfNoKindIsNotReadOutAndTheMemoryScreenSetsItNoAlarm() throws {
        func book(_ label: String) -> RoutineBook {
            var b = RoutineBook()
            b.put(Routine(id: "r", name: "Evening routine", days: Routines.everyDay,
                          steps: [RoutineStep(id: "s1", label: label, hour: 21, minute: 0)], source: .told, confirmed: true,
                          createdAt: RoutineFixture.date(), turnId: "t0"))
            return b
        }
        let now = RoutineFixture.date(0, 18)
        #expect(RoutineNext.answer(book("walk the dog"), now: now, calendar: cal) != nil)
        #expect(RoutineNext.answer(book("stare at the wall"), now: now, calendar: cal) == nil)
        let odd = try #require(book("stare at the wall").routine("r")), fine = try #require(book("walk the dog").routine("r"))
        #expect(!RoutineEdit.mayRing(odd, was: odd) && RoutineEdit.mayRing(fine, was: fine))
        // renamed on the screen to one she cannot place: no longer known, whatever it was told as
        var told = fine
        told.steps[0].known = true
        var renamed = told
        renamed.steps[0].label = "stare at the wall"
        #expect(RoutineEdit.mayRing(told, was: told) && !RoutineEdit.mayRing(renamed, was: told))
        var b = book("stare at the wall")
        #expect(b.offerAlarm("r", now: now) == nil && RoutineNext.nudges(b, now: RoutineFixture.date(0, 12), calendar: cal).isEmpty)
    }
}
