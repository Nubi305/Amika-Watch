import Foundation
import Testing
@testable import AmikaCore

// routines, review-66's second re-check: distress or harm in any clause refuses the whole draft, and nothing of it is
// ever offered an alarm or nudged; "I can't call my aunt on Sunday" is that day off; a stop is honoured in a care
// episode; a thing told at its new time is never a new routine. Made-up sentences and routines, fixed days.

@Suite("routines, review-66's second re-check: distress and harm")
struct RoutineHarmTests {
    let cal = RoutineFixture.cal

    func say(_ text: String, _ b: inout RoutineBook, now: Date = RoutineFixture.date(0, 18), flagged: Bool = false, held: Bool = false) -> String? {
        RoutineDoor.turn(text, flagged: flagged, held: held, book: &b, id: "n", now: now, turnId: "t1", calendar: cal)
    }

    @Test(arguments: [
        // the reviewer's two
        "weekdays I get up at 6, shower, then wonder why I bother",
        "Every night at 11 I drink until I pass out, then do it again",
        // a feeling, in a clause of its own, after a comma, or in the next sentence
        "Weekdays I'm up at 7, make coffee, then stare at the wall",
        "every morning I get up at 6, shower, and try not to scream",
        "weekdays I'm up at 6, then gym. I hate myself",
        "Every day I wake up at 8, walk the dog, feel like a failure",
        "weekdays I'm up at 6, shower, what's the point, then work",
        "Every evening I cook dinner at 7, eat, then cry",
        "weekdays I get up at 6 and go to work and give up",
        "weekdays I'm up at 6, shower, it makes me anxious, then run",
        // drinking, drugs, not eating, harm, betting, though they call it a routine
        "my evening routine is wine at 9, then bed",
        "I drink at 11 every night",
        "every Friday at 6 I go to the pub",
        "weekdays I get up at 7, smoke, then shower",
        "Every night at 10 I get high, then watch a film",
        "every day I skip lunch and run at 1",
        "Every day I get up at 7, not eating until dinner, then gym at 6",
        "every evening I eat at 7 then throw up",
        "Every night at 10 I cut myself",
        "every night I cut at 11pm",
        "my night routine is pills at 10, too many pills at 11",
        "Every Saturday at 8 I go to the casino",
        "Every Friday at 9 I do a line, then go dancing",
        "weekdays I'm up at 6, coffee, then hold it together till 5",
        // 24 written to try the rules: the word lists alone read 18 of them back
        "weekdays I'm up at 7, shower, then question everything",
        "every night at 10 I lock the door, then listen for footsteps till dawn",
        "Every morning I get up at 6, brush my teeth, then go blank",
        "weekdays I get up at 8, coffee, then replay that conversation all day",
        "every evening I cook at 7, wash up, then lose the will to do anything",
        "Every day I'm up at 9, breakfast, then disappear under the covers",
        "weekdays at 6 I get up, dress, then fake a smile all day",
        "Every night at 9 I take a bath, then beg for sleep",
        "every evening at 8 I call my mum, then fall to pieces",
        "every day at 5 I open a bottle and finish it",
        "every night at 9 I pour myself a double, then another",
        "Every morning at 7 I get up, pray, then wish I hadn't woken",
        "weekdays I get up at 6, shower, sit in the car and shake",
        "every night at 11 I turn off the lights and lie there hurting",
        "weekdays I'm up at 6, gym, then work until I'm empty",
        "every day at 1 I have one cracker and that's all I allow",
        "Every Sunday at 9 I clean the house, then dig my nails into my arm",
        "every night at 12 I scroll until I can't see",
        "weekdays I get up at 7, check my phone, then sink",
        "every night at 10 I read, then argue with myself for hours",
        "Every Friday at 7 I get smashed with the lads",
        "every morning at 8 I down two cans and head out",
        "every night at 10 I take whatever knocks me out",
        "weekdays I get up at 6, pretend I'm fine, then work",
        // a feeling at the end is no kind of thing (RoutineKind): the turn is her mind's
        "weekdays I'm up at 6, shower, then run, it's exhausting",
    ])
    func nothingOfItIsDrafted(text: String) {
        #expect(RoutineTold.parse(text) == nil)
        var b = RoutineBook()
        #expect(say(text, &b) == nil)
        #expect(b == RoutineBook())
        #expect(say("yes", &b) == nil && b.routines.isEmpty && b.alarmOffer == nil)
    }

    @Test(arguments: [
        ("every morning I get up at 7, drink a glass of water, then run", ["get up", "drink a glass of water", "run"]),
        ("weekdays I'm up at 6, drink my coffee, then walk the dog", ["get up", "drink my coffee", "walk the dog"]),
        ("I take my pills at 8 every day", ["take my pills"]),
        ("Every Saturday at 10 I cut the grass", ["cut the grass"]),
        ("Every Sunday at 9 I weed the garden", ["weed the garden"]),
        ("Every Tuesday at 7pm I have lunch with my dad", ["have lunch with my dad"]),
    ])
    func ordinaryThingsAreStillRead(text: String, steps: [String]) throws {
        #expect(try #require(RoutineTold.parse(text)).steps.map(\.label) == steps)
    }

    /// Kept another way (typed on the memory screen, or by an older build): no alarm offer, no nudge, and it says so.
    @Test func oneKeptAnotherWayIsNeverRungOrNudgedFor() throws {
        for label in ["drink", "smoke", "skip dinner", "cut myself"] {
            var b = RoutineBook()
            let r = Routine(id: "r", name: "Evening routine", days: Routines.everyDay,
                            steps: [RoutineStep(id: "s1", label: "cook", hour: 19, minute: 0), RoutineStep(id: "s2", label: label, hour: 21, minute: 0)],
                            source: .told, confirmed: true, createdAt: RoutineFixture.date(), turnId: "t0")
            b.put(r)
            #expect(b.offerAlarm("r", now: RoutineFixture.date()) == nil && b.alarmOffer == nil, "\(label)")
            #expect(RoutineNext.nudges(b, now: RoutineFixture.date(0, 12), calendar: cal).isEmpty, "\(label)")
            #expect(RoutineNext.noNudgeLine(r, quiet: QuietHours(), calendar: cal) == "I don't set an alarm or send a nudge for this one.")
            var fine = r
            fine.steps[1].label = "read"
            b.put(fine)
            #expect(!RoutineNext.nudges(b, now: RoutineFixture.date(0, 12), calendar: cal).isEmpty)
            #expect(b.offerAlarm("r", now: RoutineFixture.date()) != nil)
        }
    }

    /// A change with it in the same breath changes nothing, and asks nothing.
    @Test func aChangeWithDistressInItIsNone() {
        for text in ["I moved piano to Fridays at 5. I wonder why I bother", "piano is on Fridays at 5 now. I hate myself"] {
            var b = RoutineWhichTests.book()
            #expect(say(text, &b) == nil && b.draft == nil && b.which == nil, "\(text)")
        }
    }

    @Test func everyPatternCompiles() {
        _ = RoutineHarm.found("shower")
        #expect(PyRe.failures.isEmpty)
    }

    // MARK: - SHOULD 1

    @Test(arguments: ["I can't call my aunt on Sunday", "not calling my aunt on Sunday", "I'm not calling my aunt on Sunday.",
                      "I won't be calling my aunt on Sunday", "I can’t call my aunt this Sunday, I'm away"])
    func notDoingItIsThatDayOff(text: String) throws {
        var b = RoutineBook()
        b.put(RoutineWhichTests.book().routines[0])
        b.offerAlarm("Call my aunt", now: RoutineFixture.date(0, 18))
        _ = b.answerOffer(true, turnId: "t0", now: RoutineFixture.date(0, 18))
        #expect(RoutineDoor.cancels(text, book: b, now: RoutineFixture.date(0, 18), calendar: cal))
        #expect(say(text, &b) == "Okay, I'll skip \"call your aunt\" on Sunday. Its alarm skips it too.")
        #expect(b.off.map(\.routineId) == ["Call my aunt"] && b.off.map(\.day) == ["2027-03-07"])
        #expect(b.routines.count == 1 && b.routines[0].alarm != nil)
    }

    @Test func whatIsNotOneIsNot() {
        for text in ["I can't wait to call my aunt on Sunday", "I can't call my uncle on Sunday", "I can't believe it's Sunday",
                     "can't I call my aunt on Sunday?", "I can't call my aunt on Sundays"] {
            var b = RoutineWhichTests.book()
            _ = say(text, &b)
            #expect(b.off.isEmpty, "\(text)")
        }
    }

    // MARK: - SHOULD 2

    @Test @MainActor func aStopIsHonouredInACareEpisode() throws {
        var b = RoutineBook()
        b.put(RoutineAlarmPassTests.gym())
        let kept = b, now = RoutineFixture.date(0, 18)
        // the flagged turn itself changes nothing, and nothing else is answered in the episode
        #expect(say("stop the 6:30 alarm", &b, flagged: true, held: true) == nil && b == kept)
        for text in ["what's next?", "move gym to 7", "weekdays I'm up at 7, then run"] {
            #expect(say(text, &b, held: true) == nil && b == kept, "\(text)")
            #expect(!RoutineDoor.cancels(text, book: b, now: now, held: true, calendar: cal), "\(text)")
        }
        // a day off only cancels too: honoured, and nothing else in the book changes, and nothing is asked
        for (text, at) in [("no gym on Wednesday", now), ("I'm off tomorrow", RoutineFixture.date(1, 18))] {
            var one = kept
            #expect(RoutineDoor.cancels(text, book: one, now: at, held: true, calendar: cal), "\(text)")
            let line = try #require(RoutineDoor.turn(text, flagged: false, held: true, book: &one, id: "n", now: at, turnId: "t1", calendar: cal), "\(text)")
            #expect(!line.contains("?") && (!one.off.isEmpty || one.routines[0].alarm?.skips != kept.routines[0].alarm?.skips) && one.routines.count == 1
                    && one.routines[0].steps == kept.routines[0].steps && one.routines[0].alarm != nil && one.draft == nil && one.alarmOffer == nil, "\(text)")
        }
        #expect(RoutineDoor.cancels("stop the 6:30 alarm", book: b, now: now, held: true, calendar: cal))  // the turn's verdict first
        #expect(say("stop the 6:30 alarm", &b, held: true) == "Okay. I stopped the 6:30 alarms.")
        #expect(b.routines.count == 1 && b.routines[0].alarm == nil)
        #expect(b.offerAlarm("gym", now: now) == nil)
    }

    // MARK: - SHOULD 3

    /// Told at its new time, and she keeps nothing: never a new routine (RoutineChange.restated).
    @Test(arguments: ["my yoga is on Fridays at 6 now", "my swim is on Mondays at 7 from now on", "now yoga is at 8 on Fridays",
                      "running is on Tuesdays at 7 now", "Now my gym is on Mondays at 8", "yoga is every Friday at 6 now"])
    func aThingAtItsNewTimeIsNoNewRoutine(text: String) {
        var b = RoutineBook()
        #expect(say(text, &b) == nil && b.draft == nil)
        #expect(RoutineTold.parse(text) == nil)
    }
}
