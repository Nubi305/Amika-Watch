import Foundation
import Testing
@testable import AmikaCore

// speaks-first, round 5 (the lead): their later words settle a thing (talk turns and the "said" rows of their own words),
// and a thing is named only when it is whole, by a closed test; a part is named by its day. Made-up words only; every
// clock here is a fixed made-up instant.

@Suite("speaks-first round 5: later words settle it")
struct SpeaksFirstLaterWordsTests {
    let cal = newYork()
    let said = at(2026, 12, 5, 20, 0).timeIntervalSince1970
    let thing = SpeaksFirstSource(key: "k", text: "I have a job interview on Monday", eventOn: "2026-12-07",
                                  at: at(2026, 12, 5, 20, 0).timeIntervalSince1970)
    let morningOf = at(2026, 12, 7, 7, 10), eveningOf = at(2026, 12, 7, 18, 10), morningAfter = at(2026, 12, 8, 7, 10)

    func pick(_ kind: SpeaksFirstKind, at ring: Date, heard: [SpeaksFirstHeard] = [], notes: [SpeaksFirstHeard] = []) -> SpeaksFirstPick? {
        SpeaksFirstOpening.pick(kind: kind, ring: ring, calendar: cal, dated: [thing], open: nil, heard: heard, asked: [], notes: notes)
    }

    @Test func aWishGoesWhenAnyLaterWordNamingItCallsItOff() {
        #expect(pick(.morning, at: morningOf)?.line.contains("job interview") == true)
        // Not their first word after it, and before its day: a called-off form with a word of the thing.
        let heard = [SpeaksFirstHeard(text: "Had a long day at work", at: at(2026, 12, 6, 9, 0).timeIntervalSince1970),
                     SpeaksFirstHeard(text: "the interview, they cancelled it", at: at(2026, 12, 6, 12, 0).timeIntervalSince1970)]
        #expect(pick(.morning, at: morningOf, heard: heard) == nil)
        // A called-off form with no word of it, not their first later word, does not take the wish… (up to its day it does)
        let other = [SpeaksFirstHeard(text: "Had a long day at work", at: at(2026, 12, 6, 9, 0).timeIntervalSince1970),
                     SpeaksFirstHeard(text: "the gym class got cancelled, annoying", at: at(2026, 12, 6, 12, 0).timeIntervalSince1970)]
        #expect(pick(.morning, at: morningOf, heard: other) != nil)
    }

    @Test func anAskGoesOnAnyLaterWordNamingItOnOrAfterTheDayOrAnyCalledOffForm() {
        #expect(pick(.morning, at: morningAfter)?.asks == true)
        let named = [SpeaksFirstHeard(text: "Had a long day", at: at(2026, 12, 7, 12, 0).timeIntervalSince1970),
                     SpeaksFirstHeard(text: "ugh that interview", at: at(2026, 12, 7, 17, 0).timeIntervalSince1970)]
        #expect(pick(.morning, at: morningAfter, heard: named) == nil)
        let offAtAll = [SpeaksFirstHeard(text: "Had a long day", at: at(2026, 12, 6, 9, 0).timeIntervalSince1970),
                        SpeaksFirstHeard(text: "the gym class got cancelled, annoying", at: at(2026, 12, 6, 12, 0).timeIntervalSince1970)]
        #expect(pick(.morning, at: morningAfter, heard: offAtAll) == nil)
        #expect(pick(.followUp, at: eveningOf, heard: offAtAll) == nil)
    }

    @Test func hisSaidRowsCountAsHisLaterWords() {
        // A "said" row under another key, on the day, naming it: told.
        let told = [SpeaksFirstHeard(text: "interview done, relieved", at: at(2026, 12, 7, 15, 0).timeIntervalSince1970, key: "f2", said: true)]
        #expect(pick(.morning, at: morningAfter, notes: told) == nil)
        // A "said" row before the day with a called-off form naming it: the wish goes.
        let off = [SpeaksFirstHeard(text: "interview's been postponed", at: at(2026, 12, 6, 10, 0).timeIntervalSince1970, key: "f3", said: true)]
        #expect(pick(.morning, at: morningOf, notes: off) == nil)
        // A learned row, or the source's own key, is not their later word.
        let learned = [SpeaksFirstHeard(text: "interview done", at: at(2026, 12, 7, 15, 0).timeIntervalSince1970, key: "f4", said: false)]
        #expect(pick(.morning, at: morningAfter, notes: learned) != nil)
        let own = [SpeaksFirstHeard(text: "interview done", at: at(2026, 12, 7, 15, 0).timeIntervalSince1970, key: "k", said: true)]
        #expect(pick(.morning, at: morningAfter, notes: own) != nil)
    }

    @Test func aCalledOffFormTakesBackAPendingLine() {
        #expect(SpeaksFirstOpening.undone(about: thing.text, aboutOn: "2026-12-07", by: "the gym class got cancelled",
                                          at: at(2026, 12, 6, 12, 0), calendar: cal))
        #expect(SpeaksFirstOpening.undone(about: thing.text, aboutOn: "2026-12-07", by: "that interview, ugh",
                                          at: at(2026, 12, 7, 18, 0), calendar: cal))
        #expect(!SpeaksFirstOpening.undone(about: thing.text, aboutOn: "2026-12-07", by: "nervous about the interview",
                                           at: at(2026, 12, 6, 12, 0), calendar: cal))
    }

    @Test func theWishAndTheAskOnTwoDaysStay() {
        #expect(pick(.morning, at: morningOf)?.asks == false)
        #expect(pick(.morning, at: morningAfter)?.asks == true)
    }
}

@Suite("speaks-first round 5: a thing is named only whole")
struct SpeaksFirstWholeTests {
    let cal = newYork()

    @Test func theClosedTest() {
        #expect(SpeaksFirstOpening.cut("last day of school") == .whole("last day of school"))
        #expect(SpeaksFirstOpening.cut("opening night of the play") == .whole("opening night of the play"))
        #expect(SpeaksFirstOpening.cut("hospital follow up appointment") == .whole("hospital follow up appointment"))
        #expect(SpeaksFirstOpening.cut("grade 5 piano exam") == .whole("grade 5 piano exam"))
        #expect(SpeaksFirstOpening.cut("big quiz night") == .whole("big quiz night"))
        // An ordinal, a count, a number, "of", a determiner or a bare adjective at the end; "of …" cut short; too long.
        #expect(SpeaksFirstOpening.cut("first") == nil)
        #expect(SpeaksFirstOpening.cut("first of four") == nil)
        #expect(SpeaksFirstOpening.cut("lesson 3") == .partial)
        #expect(SpeaksFirstOpening.cut("final of") == nil)
        #expect(SpeaksFirstOpening.cut("dress rehearsal proper") == .partial)
        #expect(SpeaksFirstOpening.cut("end of my new job") == .partial)
        #expect(SpeaksFirstOpening.cut("last shift before christmas") == .partial)
        #expect(SpeaksFirstOpening.cut("big end of year awards dinner") == .partial)
        // A name, a time, a clause: nothing.
        #expect(SpeaksFirstOpening.cut("Brindle party") == nil)
        #expect(SpeaksFirstOpening.cut("meeting 3pm") == nil)
        #expect(SpeaksFirstOpening.cut("plumber comes round") == nil)
    }

    @Test func aPartIsNamedByItsDay() {
        let said = at(2026, 12, 4, 20, 0).timeIntervalSince1970
        let row = SpeaksFirstSource(key: "k", text: "dress rehearsal proper saturday", eventOn: "2026-12-05", at: said)
        let pick = { (kind: SpeaksFirstKind, ring: Date) in
            SpeaksFirstOpening.pick(kind: kind, ring: ring, calendar: cal, dated: [row], open: nil, heard: [], asked: [])
        }
        #expect(pick(.morning, at(2026, 12, 5, 7, 10))?.line == "Good morning. Thinking of you today.")
        #expect(pick(.followUp, at(2026, 12, 5, 18, 10))?.line == "How did today go?")
        #expect(pick(.morning, at(2026, 12, 6, 7, 10))?.line == "Good morning. How did Saturday go?")
        #expect(pick(.followUp, at(2026, 12, 6, 18, 10))?.line == "How did Saturday go?")
        #expect(SpeaksFirstOpening.cutThing("dress rehearsal proper saturday", dated: true) == nil)
        #expect(SpeaksFirstOpening.line(.followUp, .open, thing: "", seed: 0) == nil)
    }

    @Test func everyNoThingFormPassesTheGate() {
        for kind in [SpeaksFirstKind.morning, .followUp] {
            for relation in [SpeaksFirstRelation.onTheDay, .dayAfter] {
                for seed in 0..<2 {
                    guard let line = SpeaksFirstOpening.line(kind, relation, thing: "", seed: seed, day: "2026-12-05") else {
                        Issue.record("no line"); continue
                    }
                    let verdict = SpeaksFirstGate.check(line, kind: kind,
                                                        thread: kind == .followUp ? SpeaksFirstThread(key: "k", text: "start of my new job tomorrow") : nil,
                                                        known: [], closedMorning: true,
                                                        opener: SpeaksFirstOpener(text: "start of my new job tomorrow", eventOn: "2026-12-05"),
                                                        ringDay: relation == .onTheDay ? "2026-12-05" : "2026-12-06")
                    if case .drop(let why) = verdict { Issue.record("\(line): \(why)") }
                }
            }
        }
    }

    @Test func onlyHerWholeNoThingFormsPassAsSuch() {
        #expect(SpeaksFirstOpening.noThingLine("How did Saturday go?"))
        #expect(SpeaksFirstOpening.noThingLine("How did today go?"))
        #expect(!SpeaksFirstOpening.noThingLine("How did Saturday go with your boss?"))
        #expect(!SpeaksFirstOpening.noThingLine("How did Brindle go?"))
        let thread = SpeaksFirstThread(key: "k", text: "start of my new job saturday")
        if case .pass = SpeaksFirstGate.check("How did the party go?", kind: .followUp, thread: thread, known: []) {
            Issue.record("a thing her memory did not give passed")
        }
    }

    @Test func theWeekdayNeverDependsOnThePhone() {
        #expect(SpeaksFirstOpening.weekday("2026-12-05") == "Saturday")
        #expect(SpeaksFirstOpening.weekday("2026-12-07") == "Monday")
        #expect(SpeaksFirstOpening.weekday("2024-02-29") == "Thursday")
    }

    /// A stranger's 60 made-up dated rows (ordinals, part-of phrases, compounds, event names): no thing is ever cut.
    @Test func theStrangersSixtyRowsAreNeverCut() {
        let rows: [(String, String)] = [
            ("first of four exams on monday", "first of four exams"), ("second interview tomorrow", "second interview"),
            ("final round thursday", "final round"), ("my third session is on wednesday", "third session"),
            ("second driving lesson saturday", "second driving lesson"), ("my first shift at the cafe friday", "first shift"),
            ("my fourth gig with the band on the 9th", "fourth gig"), ("final fitting for the suit on monday", "final fitting"),
            ("second round of auditions tomorrow", "second round of auditions"), ("my first half marathon sunday", "first half marathon"),
            ("third date on friday", "third date"), ("first parents evening as a teacher on the 14th", "first parents evening"),
            ("last day of school friday", "last day of school"), ("end of term party next week", "end of term party"),
            ("start of my new job monday", "start of my new job"), ("first day of uni tomorrow", "first day of uni"),
            ("last week of placement starts monday", "last week of placement"),
            ("opening night of the play saturday", "opening night of the play"),
            ("end of season dinner on the 20th", "end of season dinner"), ("half term break from next week", "half term break"),
            ("closing night of the show sunday", "closing night of the show"),
            ("kickoff of the new project tuesday", "kickoff of the new project"),
            ("start of my holiday on thursday", "start of my holiday"),
            ("last shift before christmas tomorrow", "last shift before christmas"),
            ("parent teacher meeting wednesday", "parent teacher meeting"), ("end of year review on friday", "end of year review"),
            ("hospital follow up appointment monday", "hospital follow up appointment"),
            ("performance review thursday", "performance review"), ("dentist check up tomorrow", "dentist check up"),
            ("flat viewing saturday", "flat viewing"), ("team building day next tuesday", "team building day"),
            ("eye test on the 3rd", "eye test"), ("grade five piano exam friday", "grade five piano exam"),
            ("mortgage meeting at the bank monday", "mortgage meeting"), ("work christmas do on the 18th", "work christmas do"),
            ("phone screen interview tomorrow", "phone screen interview"), ("spring formal next saturday", "spring formal"),
            ("going to the county fair sunday", "county fair"), ("office secret santa friday", "office secret santa"),
            ("the big quiz night thursday", "big quiz night"), ("village fete on saturday", "village fete"),
            ("winter ball tomorrow night", "winter ball"), ("book club tuesday", "book club"),
            ("charity bake sale on the 16th", "charity bake sale"), ("school science fair wednesday", "school science fair"),
            ("pub quiz with work friday", "pub quiz"), ("karaoke night next friday", "karaoke night"),
            ("the annual awards dinner on the 22nd", "annual awards dinner"), ("doing a 10k run sunday", "10k run"),
            ("5 a side final tomorrow", "5 a side final"), ("24 hour charity swim on the 12th", "24 hour charity swim"),
            ("school ski trip overnight on friday", "school ski trip overnight"),
            ("dress rehearsal proper tomorrow", "dress rehearsal proper"), ("physio session again tuesday", "physio session"),
            ("driving test again on friday", "driving test"), ("got my viva on thursday. should be fine", "viva"),
            ("job interview tomorrow. the one in town", "job interview"), ("flu jab monday. quick one", "flu jab"),
            ("my 30th birthday party saturday", "30th birthday party"), ("year 11 prom next friday", "year 11 prom"),
        ]
        #expect(rows.count == 60)
        var named = 0, noThing = 0, silent = 0, unnamed: [String] = []
        for (row, whole) in rows {
            guard let read = SpeaksFirstOpening.cutOut(row, dated: true) else { silent += 1; unnamed.append("silent: \(row)"); continue }
            if read.thing.isEmpty { noThing += 1; unnamed.append("its day: \(row)"); continue }
            #expect(read.thing == whole, "cut: \(row) -> \(read.thing)")
            named += 1
        }
        // Round 6: an ordinal-led thing with a phrase after it is named by its day; a predicate or a thing with no head
        // word is silent. Still none cut. her-sense: one more is silent instead of named by its day; 49 as before.
        #expect(noThing == 5 && silent == 6 && named == 49, "\(unnamed)")
    }

    /// The lead's look-alike check for two of round 5's widenings, on 40 rows a stranger wrote: a number that is a
    /// time, a price, an age or a count, and "night", "evening", "week", "year" as the whole thing or its tail. Bar:
    /// named as a thing 0 of 40.
    @Test func theStrangersFortyLookAlikesAreNeverNamed() {
        let rows = [
            "back by 6 tonight",
            "paid 30 for it",
            "20 quid down the drain",
            "turning 40 on monday",
            "he's 12 already wow",
            "only 5 left in the box",
            "3 more to go",
            "got 2 of them yesterday",
            "catching the 7 tomorrow",
            "my 30 felt weird honestly",
            "up at 9 tomorrow",
            "she's almost 4 now",
            "spent like 50 on snacks",
            "the 10 was late again",
            "4 hours of sleep maybe",
            "a 5 out of 10 day",
            "lost 15 bucks somewhere",
            "need to leave at 8 friday",
            "kids are 6 and 9",
            "12 emails still unread",
            "such a rough night",
            "a night in finally",
            "long night ahead tomorrow",
            "barely slept last night",
            "the night was so quiet",
            "my evening is free",
            "quiet evening on friday",
            "lovely evening honestly",
            "tired all evening",
            "nothing planned this evening",
            "long week ahead",
            "whole week off monday",
            "the week flew by",
            "busy week again ugh",
            "what a week",
            "this year was a lot",
            "next year maybe",
            "year off to a slow start",
            "the year went fast",
            "maybe later this year",
        ]
        #expect(rows.count == 40)
        for row in rows {
            let named = SpeaksFirstOpening.cutThing(row, dated: true)
            #expect(named == nil, "named: \(row) -> \(named ?? "")")
        }
    }
}
