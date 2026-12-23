import Foundation
import Testing
@testable import AmikaCore

// speaks-first, round 6 (the lead, after phone-eval's hand-judged round 5): the thing comes only from the row that
// carries the day (a), a sentence with no dated event of theirs is never a thing (b), a number or an ordinal alone is
// never the thing (c). The sets below are a stranger's made-up rows (another agent wrote them, not the code's author):
// tuned checks, never the reported numbers (D-450). Every clock is a fixed made-up instant.

@Suite("speaks-first round 6: a stranger's sets")
struct SpeaksFirstRound6Tests {
    let cal = newYork()

    /// (c) Ordinal-led events: named whole as said, or by their day, or not at all: never a fragment.
    @Test func ordinalLedEventsAreNeverAFragment() {
        let rows: [(String, String?)] = [
            ("my second interview on monday", "second interview"),
            ("third session tomorrow", "third session"),
            ("final exam friday", "final exam"),
            ("my first one is wednesday", nil),
            ("the second of my two exams thursday", "second exam"),
            ("last chemo round on tuesday", "last chemo round"),
            ("my next physio appointment is thursday", "next physio appointment"),
            ("first day at the new job monday", "first day at the new job"),
            ("my second is on monday", nil),
            ("first one tomorrow", nil),
            ("the last of them friday", nil),
            ("final fitting for the dress saturday", "final fitting for the dress"),
            ("fourth driving lesson tonight", "fourth driving lesson"),
            ("next one is on thursday i think", nil),
            ("my last shift before the holidays sunday", "last shift before the holidays"),
            ("second round interview wednesday", "second round interview"),
            ("first counselling session tomorrow morning", "first counselling session"),
            ("final presentation on friday eek", "final presentation"),
            ("the third one is tuesday", nil),
            ("my second dose of the vaccine monday", "second dose of the vaccine"),
        ]
        #expect(rows.count == 20)
        for (row, whole) in rows {
            guard let read = SpeaksFirstOpening.reading(row, dated: true), !read.thing.isEmpty else { continue }
            #expect(read.thing == whole, "fragment: \(row) -> \(read.thing)")
            #expect(!read.thing.split(separator: " ").allSatisfy { SpeaksFirstOpening.ordinals.contains(String($0)) })
        }
    }

    /// (a) A later word about the event, dated the same day, adds no thing and replaces none: both slots.
    @Test func aFeelingSaidLaterIsNeverTheThing() {
        let pairs: [(String, String, String)] = [
            ("job interview on thursday", "still dreading it tbh", "job interview"),
            ("got my driving test on tuesday", "so nervous about tuesday", "driving test"),
            ("concert saturday night", "kinda excited now", "concert"),
            ("dentist appointment friday", "ugh not looking forward to it", "dentist appointment"),
            ("presentation at work tomorrow", "cant stop thinking about it", "presentation"),
            ("my surgery is on monday", "honestly terrified lol", "surgery"),
            ("exam on wednesday", "feeling better about it after studying", "exam"),
            ("first date tonight", "ok kinda nervous ngl", "first date"),
            ("have a performance review thursday", "trying not to stress about it", "performance review"),
            ("blood test tomorrow morning", "hate needles so much", "blood test"),
            ("moving day is saturday", "so ready for it honestly", "moving day"),
            ("recital on sunday", "butterflies already lol", "recital"),
            ("meeting with my landlord friday", "not sure how its gonna go", "meeting with my landlord"),
            ("got a job fair tomorrow", "eh whatever itll be fine", "job fair"),
            ("my therapy appointment is tuesday", "glad i booked it tbh", "therapy appointment"),
            ("swim meet on saturday", "pumped for it", "swim meet"),
            ("court hearing monday", "feeling sick just thinking about it", "court hearing"),
            ("vet appointment for the cat wednesday", "hope shes ok", "vet appointment"),
            ("have my thesis defense on thursday", "lowkey freaking out", "thesis defense"),
            ("team dinner tonight", "meh not really feeling it", "team dinner"),
        ]
        #expect(pairs.count == 20)
        let said = at(2026, 12, 4, 20, 0).timeIntervalSince1970
        for (event, later, _) in pairs {
            let first = SpeaksFirstSource(key: "event", text: event, eventOn: "2026-12-07", at: said)
            let after = SpeaksFirstSource(key: "later", text: later, eventOn: "2026-12-07", at: said + 3600)
            for (kind, ring) in [(SpeaksFirstKind.morning, at(2026, 12, 7, 7, 10)), (.morning, at(2026, 12, 8, 7, 10)),
                                 (.followUp, at(2026, 12, 8, 18, 10))] {
                let pick = SpeaksFirstOpening.pick(kind: kind, ring: ring, calendar: cal, dated: [after, first], open: nil, heard: [], asked: [])
                #expect(pick == nil || pick?.source.key == "event", "\(later) -> \(pick?.line ?? "")")
            }
            // Alone, the later word is no thing either.
            #expect(SpeaksFirstOpening.reading(later, dated: true) == nil, "\(later)")
        }
    }

    /// (b) Sentences with a time or day in them that are not an event of theirs: no line at all.
    @Test func aSentenceWithNoEventOfTheirsIsNeverAThing() {
        let rows = [
            "no pings before nine",
            "dont message me after 10 tonight",
            "quiet hours from 11",
            "usually up at 7",
            "shop closes at 6 on sunday",
            "the gym opens at 5 on weekdays",
            "tomorrow is another day",
            "maybe next week",
            "busy till friday",
            "can you remind me less on weekends",
            "turn off reminders after 9pm",
            "my sister works nights on tuesdays",
            "i normally go to bed around midnight",
            "the bus doesnt run after 11",
            "dont check in on sundays pls",
            "library is closed monday",
            "weekends are always chaos lol",
            "might be free sometime thursday idk",
            "the app buzzed at 3am last night",
            "school holidays start next month for the kids",
        ]
        #expect(rows.count == 20)
        for row in rows {
            #expect(SpeaksFirstOpening.reading(row, dated: true) == nil, "\(row)")
        }
    }

    /// Plain dated events must still be named whole: at least 36 of 40.
    @Test func plainEventsAreStillNamedWhole() {
        let rows: [(String, String)] = [
            ("dentist appointment friday", "dentist appointment"),
            ("got my driving test on tuesday", "driving test"),
            ("have a job interview tomorrow", "job interview"),
            ("doctors appointment on monday", "doctors appointment"),
            ("my piano lesson is wednesday", "piano lesson"),
            ("haircut tomorrow. finally lol", "haircut"),
            ("got a meeting with my manager thursday", "meeting with my manager"),
            ("football practice tonight", "football practice"),
            ("have my eye test on friday", "eye test"),
            ("my flight is on saturday", "flight"),
            ("book club tonight. havent finished it", "book club"),
            ("parent teacher meeting tuesday", "parent teacher meeting"),
            ("got a physio session tomorrow", "physio session"),
            ("my birthday dinner is sunday", "birthday dinner"),
            ("yoga class on wednesday", "yoga class"),
            ("have a phone screen monday", "phone screen"),
            ("car service tomorrow morning", "car service"),
            ("my math test is thursday. wish me luck", "math test"),
            ("got a wedding on saturday", "wedding"),
            ("date night tonight", "date night"),
            ("have an mri on tuesday", "mri"),
            ("my orthodontist appointment is friday", "orthodontist appointment"),
            ("pottery class tomorrow", "pottery class"),
            ("got jury duty monday. ugh", "jury duty"),
            ("band rehearsal on thursday", "band rehearsal"),
            ("have a work trip wednesday", "work trip"),
            ("my checkup is tomorrow", "checkup"),
            ("housewarming party saturday", "housewarming party"),
            ("got an exam tonight", "exam"),
            ("have a tutoring session on sunday", "tutoring session"),
            ("my scan is on monday", "scan"),
            ("chess tournament friday. been practicing", "chess tournament"),
            ("got a hospital appointment tuesday", "hospital appointment"),
            ("open day at the college tomorrow", "open day"),
            ("have my citizenship interview thursday", "citizenship interview"),
            ("my bike race is on sunday", "bike race"),
            ("volunteering shift tonight", "volunteering shift"),
            ("got a bank appointment wednesday", "bank appointment"),
            ("have a group project meeting tomorrow. nobody replies tho", "group project meeting"),
            ("my audition is friday", "audition"),
        ]
        #expect(rows.count == 40)
        var whole = 0
        for (row, thing) in rows {
            let read = SpeaksFirstOpening.reading(row, dated: true)
            if read?.thing == thing { whole += 1 } else if let got = read?.thing, !got.isEmpty {
                Issue.record("cut: \(row) -> \(got)")
            }
        }
        #expect(whole >= 36, "whole \(whole) of 40")
        #expect(whole == 38)  // the two not named are silent: "meeting with my manager" (a relation word), "got jury duty"
    }

    /// The lead's three made-up examples of what phone-eval saw fail in round 5, in both slots.
    @Test func theThreeRoundFiveFailuresInBothSlots() {
        let said = at(2026, 12, 4, 20, 0).timeIntervalSince1970
        let rings: [(SpeaksFirstKind, Date)] = [(.morning, at(2026, 12, 7, 7, 10)), (.followUp, at(2026, 12, 7, 18, 10)),
                                                (.morning, at(2026, 12, 8, 7, 10)), (.followUp, at(2026, 12, 8, 18, 10))]
        func picks(_ rows: [SpeaksFirstSource]) -> [SpeaksFirstPick] {
            rings.compactMap { SpeaksFirstOpening.pick(kind: $0.0, ring: $0.1, calendar: cal, dated: rows, open: nil, heard: [], asked: []) }
        }
        // 1. an ordinal with its noun: never the ordinal alone
        for row in ["my second interview is on monday", "second interview monday", "got my second interview on monday"] {
            for p in picks([SpeaksFirstSource(key: "k", text: row, eventOn: "2026-12-07", at: said)]) {
                #expect(p.thing == "" && !p.line.contains("second"), "\(row) -> \(p.line)")  // review-67: no everyday plan, so its day only
            }
        }
        for row in ["my second is on monday", "second one monday", "the second monday"] {
            for p in picks([SpeaksFirstSource(key: "k", text: row, eventOn: "2026-12-07", at: said)]) {
                #expect(p.thing.isEmpty, "\(row) -> \(p.line)")
            }
        }
        // 2. a feeling said later, dated the same day: her wish and her ask name the event, never the feeling
        let event = SpeaksFirstSource(key: "t", text: "job interview on monday", eventOn: "2026-12-07", at: said)
        let feeling = SpeaksFirstSource(key: "f", text: "still dreading it monday", eventOn: "2026-12-07", at: said + 7200)
        let both = picks([feeling, event])
        #expect(!both.isEmpty && both.allSatisfy { $0.thing == "job interview" })
        #expect(picks([feeling]).isEmpty)
        // 3. a stated quiet window, dated: no event, no line
        #expect(picks([SpeaksFirstSource(key: "q", text: "no pings before nine tomorrow", eventOn: "2026-12-07", at: said)]).isEmpty)
        #expect(picks([SpeaksFirstSource(key: "q", text: "dont message me before 9 on monday", eventOn: "2026-12-07", at: said)]).isEmpty)
    }
}
