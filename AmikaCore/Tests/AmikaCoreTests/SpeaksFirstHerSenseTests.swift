import Foundation
import Testing
@testable import AmikaCore

// docs/briefs/her-sense.md part 2: her own lines on by default, every line a real sentence, nothing cancelled or
// finished reopened, nothing around a care episode. Every clock is a fixed made-up instant; every sentence is made up.

@Suite("her-sense: a line names a thing or nothing")
struct SpeaksFirstThingsTests {
    func thing(_ text: String) -> String? { SpeaksFirstOpening.thing(text, dated: true) }

    @Test func whatHappensOnADayIsNamedAsItIsWritten() {
        for (text, want) in [("I have a dentist appointment on friday", "dentist appointment"), ("i've got an mri on tuesday", "MRI"),
                             ("I have a spanish exam on Monday", "Spanish exam"), ("My driving test is on Thursday", "driving test"),
                             ("MRI on tuesday", "MRI"), ("Dentist on friday", "dentist"), ("I have a job interview on Monday", "job interview")] {
            #expect(thing(text) == want, "\(text) -> \(thing(text) ?? "nil")")
        }
    }

    @Test func aClauseAnObjectOrANameIsNeverNamed() {
        for text in ["I'm starting the i'm switching the gym on thursday", "I have i'm switching the gym thursday",
                     "I'm switching the gym on friday", "I have switching the gym on friday", "I'm taking the dog to the vet on tuesday",
                     "I have let's see on friday", "I have he's coming on friday", "I have quitting class on monday",
                     "Wimbledon final friday", "I have a thing on friday", "I have sofa on friday", "I have missing lunch on monday"] {
            #expect(thing(text) == nil, "\(text) -> \(thing(text) ?? "nil")")
        }
    }

    @Test func aThingOverDaysHasNoOneDay() {
        for text in ["I have a conference thursday to saturday", "I have a conference from Monday to Wednesday", "I'm on a course all week",
                     "I have a three day course on Monday"] {
            #expect(thing(text) == nil, "\(text) -> \(thing(text) ?? "nil")")
        }
    }

    /// Every frame with every tail and every filling, good and broken: the line she would say either names a filling
    /// that is a thing, or names none. A few thousand made-up sentences.
    @Test func noMadeUpSentenceGivesABrokenLine() {
        let good = ["dentist appointment", "job interview", "driving test", "piano recital", "eye test", "dress fitting", "chess tournament",
                    "team meeting", "flight", "history exam", "house viewing", "book club dinner"]
        let bad = ["i'm switching the gym", "switching the gym", "he's back", "the new sofa thing", "lots of", "to call the bank", "um the",
                   "it's the gym", "a lot going on", "pulled out", "that whole mess", "new shoes", "no idea", "what's next", "cleaning the oven",
                   "started running", "the i'm not sure", "gym but i'm tired", "we'll see", "painted the hall", "and then the"]
        let frames = ["I have a %@", "I have %@", "i've got %@", "I've got my %@", "My %@ is", "my %@", "There's %@", "I'm going to %@", "%@", "got the %@",
                      "I'm doing %@", "First %@", "So %@"]
        let tails = [" on friday", " tomorrow", " friday at 10am", " on Friday, wish me luck", " this friday", ""]
        var read = 0, named = 0, wrong: [String] = []
        for frame in frames {
            for tail in tails {
                for fill in good + bad {
                    for text in [frame, frame.capitalized].map({ $0.replacingOccurrences(of: "%@", with: fill) + tail }) {
                        read += 1
                        guard let got = thing(text) else { continue }
                        named += 1
                        if !good.contains(where: { got == $0 || got == "first \($0)" }) { wrong.append("\(text) -> \(got)") }
                    }
                }
            }
        }
        #expect(read > 4000 && named > 200, "read \(read), named \(named)")
        #expect(wrong.isEmpty, "\(wrong.count): \(wrong.prefix(20))")
    }
}

@Suite("her-sense: nothing cancelled or finished is reopened")
struct SpeaksFirstEndsTests {
    let cal = newYork()
    // told on Saturday 2026-12-05, 20:00; the thing is on Monday 2026-12-07
    let said = at(2026, 12, 5, 20, 0).timeIntervalSince1970
    let sunday = at(2026, 12, 6, 19, 0).timeIntervalSince1970
    let slots: [(SpeaksFirstKind, Date)] = [(.morning, at(2026, 12, 7, 7, 10)), (.followUp, at(2026, 12, 7, 18, 10)), (.morning, at(2026, 12, 8, 7, 10))]

    func pick(_ kind: SpeaksFirstKind, _ ring: Date, _ s: SpeaksFirstSource, _ later: [String] = []) -> SpeaksFirstPick? {
        SpeaksFirstOpening.pick(kind: kind, ring: ring, calendar: cal, dated: [s], open: nil,
                                heard: later.enumerated().map { SpeaksFirstHeard(text: $0.element, at: sunday + Double($0.offset)) }, asked: [])
    }

    @Test func finishedOrNotDoingItIsSilent() {
        let thing = SpeaksFirstSource(key: "k", text: "I have a job interview on Monday", eventOn: "2026-12-07", at: said)
        for (kind, ring) in slots { #expect(pick(kind, ring, thing) != nil) }
        for words in ["I pulled out of the interview", "I'm not going to the interview", "The interview is done, they saw me early",
                      "I already had the interview", "I dropped out.", "I've changed my mind about the interview"] {
            for (kind, ring) in slots { #expect(pick(kind, ring, thing, [words]) == nil, "\(words), \(kind)") }
        }
        for words in ["I'm nervous about the interview", "I finished the laundry", "Dinner is done"] {
            #expect(pick(.morning, slots[0].1, thing, [words]) != nil, "\(words)")
        }
    }

    @Test func aPendingLineIsTakenBackWhenItIsOver() {
        for words in ["My exam is done already", "I'm not going to the exam"] {
            #expect(SpeaksFirstOpening.undone(about: "I have an exam on Monday", aboutOn: "2026-12-07", by: words,
                                              at: at(2026, 12, 6, 19, 0), calendar: cal), "\(words)")
        }
        #expect(!SpeaksFirstOpening.undone(about: "I have an exam on Monday", aboutOn: "2026-12-07", by: "I finished the laundry",
                                           at: at(2026, 12, 6, 19, 0), calendar: cal))
    }

    /// Moved, and her memory holds the new day: the line comes on the new day, and only there.
    @Test func aMoveToADaySheHoldsIsNoCallOff() {
        let moved = SpeaksFirstSource(key: "k", text: "My dentist moved it to Friday at 10am", eventOn: "2026-12-11", at: said)
        #expect(!SpeaksFirstOpening.calledOff(moved, heard: [], calendar: cal))
        let old = SpeaksFirstSource(key: "k", text: "I have a dentist appointment on Monday", eventOn: "2026-12-07", at: said)
        #expect(SpeaksFirstOpening.calledOff(old, heard: [SpeaksFirstHeard(text: "My dentist moved it to Friday at 10am", at: sunday)], calendar: cal))
    }
}

@Suite("her-sense: her lines around a care episode, and what a flagged turn holds")
struct SpeaksFirstCareWindowTests {
    let cal = newYork()
    let days = ["2026-12-08", "2026-12-09", "2026-12-10"]

    func decide(_ now: Date, _ ledger: SpeaksFirstLedger) -> SpeaksFirstDecision {
        SpeaksFirstPlan.decide(now: now, calendar: cal, settings: AmikaSettings(), ledger: ledger,
                               thread: SpeaksFirstThread(key: "k", text: "I have an exam on Tuesday"), macCounts: false, afterFlag: .checkIn, eventDays: days)
    }

    @Test func noLineOfHersBeforeOrWithTheCheckInEvenAfterTheyTalkAgain() {
        // flagged Monday 15:20: the check-in's morning is Tuesday 07:10
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
        let during = decide(at(2026, 12, 7, 15, 30), ledger)
        #expect(during.slots.map(\.kind) == [.checkIn])
        // a clear turn the same evening: still nothing about their things up to and on that morning
        ledger.turnEnded(.clear, at: at(2026, 12, 7, 17, 0))
        for now in [at(2026, 12, 7, 17, 30), at(2026, 12, 7, 21, 0), at(2026, 12, 8, 6, 0)] {
            let d = decide(now, ledger)
            #expect(d.slots.allSatisfy { $0.kind == .checkIn || $0.fireDate > at(2026, 12, 8, 7, 10) }, "\(now): \(d.slots)")
        }
    }

    @Test func withoutAFlagTheDefaultBooksHerLines() {
        #expect(!decide(at(2026, 12, 7, 15, 30), SpeaksFirstLedger()).slots.isEmpty)
    }

    @Test func aThingAFlaggedTurnHoldsIsNeverASource() throws {
        let store = try BrainMemoryStoreTests.store()
        let now = Date(timeIntervalSince1970: store.clock())
        let day = SpeaksFirstOpening.iso(store.clock() + 2 * 86_400, cal)
        let word = SpeaksFirstOpening.weekday(day) ?? ""
        _ = try store.learnFrom("I have an exam on \(word).", at: store.clock() - 60, turnId: "t1")
        #expect(SpeaksFirstWriter.eventDays(store, now: now, calendar: cal) == [day])
        try store.markFlagged(turnId: "t1")
        #expect(try !store.flaggedKeys().isEmpty)
        #expect(SpeaksFirstWriter.eventDays(store, now: now, calendar: cal).isEmpty)
    }
}
