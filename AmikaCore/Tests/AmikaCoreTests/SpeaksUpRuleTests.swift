import Foundation
import Testing
@testable import AmikaCore

// Ruling D-27851 (it reopens D-2233, and with it F-rules-01's "off by default, no switch"): her own lines about what
// the person told her are back, ON by default, with one switch in Settings > Moments. These tests replace
// SpeaksFirstOffTests and hold the new rule: what she may speak first about, what is right every time (the thing in
// their own kept words or not at all, nothing called off, nothing of a flagged turn, never in a low stretch, never
// two lines about one thing in a day, never her name as theirs), her mind's line held to a closed check with a fixed
// line behind it, and the same knowledge in her "now" block when they speak first. Every clock is fixed (New York);
// every person, day and line is made up.

@Suite("speaks-up (D-27851): the switch and the plan")
struct SpeaksUpSwitchTests {
    let cal = newYork()
    let settings = AmikaSettings()  // quiet hours 23:00-07:00, morning on

    @Test func itIsOnByDefaultAndOneSwitchTurnsItOff() {
        #expect(SpeaksFirstPlan.eventLinesDefault == true)
        #expect(SpeaksFirstPlan.eventLines(nil) && SpeaksFirstPlan.eventLines(true) && !SpeaksFirstPlan.eventLines(false))
        #expect(SpeaksFirstPlan.eventLinesTitle == "She brings up things you told her")
        let now = at(2026, 12, 7, 15, 0, cal)
        let on = SpeaksFirstPlan.decide(now: now, calendar: cal, settings: settings, ledger: SpeaksFirstLedger(), thread: nil,
                                        macCounts: false, eventDays: ["2026-12-08"])
        // the morning of its day and the morning after (how it went), each written for its own day
        #expect(on.slots.map(\.kind) == [.morning, .morning])
        #expect(on.slots.map(\.fireDate) == [at(2026, 12, 8, 7, 10, cal), at(2026, 12, 9, 7, 10, cal)])
        #expect(SpeaksFirstPlan.decide(now: now, calendar: cal, settings: settings, ledger: SpeaksFirstLedger(), thread: nil,
                                       macCounts: false).slots.map(\.fireDate) == [at(2026, 12, 8, 7, 10, cal)])
        // off: nothing of hers is planned, and a line booked while it was on is taken back
        var ledger = SpeaksFirstLedger()
        let morning = at(2026, 12, 8, 7, 10, cal)
        ledger.book(SpeaksFirstBooking(identifier: SpeaksFirstPlan.identifier(.morning, on: morning, calendar: cal),
                                       kind: .morning, fireDate: morning, hers: true, text: "How did your exam go?"), now: now)
        let off = SpeaksFirstPlan.decide(now: now, calendar: cal, settings: settings, ledger: ledger, thread: nil, macCounts: false,
                                         eventLines: false, eventDays: ["2026-12-08"])
        #expect(!off.cancelPending && off.slots.isEmpty && off.reason == "event lines off")
        #expect(off.cancel == [SpeaksFirstPlan.identifier(.morning, on: morning, calendar: cal)])
    }

    @Test func theFooterSaysWhatSheDoesNowInEitherState() {
        let on = SpeaksFirstPlan.eventLinesFooter(on: true), off = SpeaksFirstPlan.eventLinesFooter(on: false)
        #expect(on.contains("On the morning of something you told her about") && on.contains("asks how it went"))
        #expect(on.contains("never in quiet hours") && on.contains("not after you asked for space"))
        #expect(off.contains("doesn't bring up things you told her") && off.contains("still knows them"))
    }

    @Test func theCheckInAfterAFlaggedTurnComesEitherWayAndIsTheOnlyLine() {
        for lines in [true, false] {
            var ledger = SpeaksFirstLedger()
            ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20, cal))
            let d = SpeaksFirstPlan.decide(now: at(2026, 12, 7, 15, 30, cal), calendar: cal, settings: settings, ledger: ledger,
                                           thread: SpeaksFirstThread(key: "k", text: "my exam is on Tuesday"), macCounts: false,
                                           eventLines: lines, afterFlag: .checkIn, eventDays: ["2026-12-08"])
            #expect(d.slots.map(\.kind) == [.checkIn], "event lines \(lines)")
            #expect(d.slots.first?.fireDate == at(2026, 12, 8, 7, 10, cal))
        }
    }

    /// A week, every 30 minutes, with a due thread and a dated thing on every day of it, each planned line booked:
    /// never more of hers in a day than the budget, never one in quiet hours, and none after an ask for space.
    @Test func aWeekOfPlansStaysInsideTheBudgetAndOutsideQuietHours() {
        let thread = SpeaksFirstThread(key: "interview", text: "I have a job interview on Thursday")
        let start = at(2026, 12, 7, 0, 0, cal)
        let days = (7...14).compactMap { MemoryDay(year: 2026, month: 12, day: $0)?.iso }
        for budget in [1, 2, 4] {
            var s = settings
            s.proactiveBudget = budget
            var ledger = SpeaksFirstLedger()
            var booked = 0
            for step in 0..<(7 * 48) {
                let now = start.addingTimeInterval(Double(step) * 1800)
                let d = SpeaksFirstPlan.decide(now: now, calendar: cal, settings: s, ledger: ledger, thread: thread,
                                               macCounts: false, afterFlag: .checkIn, eventDays: days)
                for slot in d.slots {
                    #expect(!s.quietHours.contains(slot.fireDate, calendar: cal), "\(slot.fireDate)")
                    ledger.book(SpeaksFirstBooking(identifier: slot.identifier, kind: slot.kind, fireDate: slot.fireDate, hers: true,
                                                   threadKey: slot.thread?.key, text: "x"), now: now, calendar: cal)
                    booked += 1
                }
            }
            #expect(booked > 0)  // the week is not empty: the bounds below are not vacuous
            let perDay = Dictionary(grouping: ledger.bookings, by: { HourlyMute.dayKey($0.fireDate, calendar: cal) }).mapValues(\.count)
            #expect(perDay.values.max() ?? 0 <= SpeaksFirstPlan.dailyCap(s), "budget \(budget): \(perDay)")
        }
        var asked = SpeaksFirstLedger()
        asked.turnEnded(.clear, at: start, asksSpace: true)
        let none = SpeaksFirstPlan.decide(now: start.addingTimeInterval(600), calendar: cal, settings: settings, ledger: asked,
                                          thread: thread, macCounts: false, afterFlag: .checkIn, eventDays: days)
        #expect(none.slots.isEmpty && none.reason == "asked for space")
    }

    /// Both brains: a Mac that answers keeps the one count; the phone plans none of her lines then (never two counters).
    @Test func aMacThatAnswersKeepsTheCount() {
        let d = SpeaksFirstPlan.decide(now: at(2026, 12, 7, 15, 0, cal), calendar: cal, settings: settings, ledger: SpeaksFirstLedger(),
                                       thread: SpeaksFirstThread(key: "k", text: "my exam is on Tuesday"), macCounts: true,
                                       eventDays: ["2026-12-08"])
        #expect(d.slots.isEmpty && d.reason == "the Mac counts")
    }

    /// Settings > Moments holds the one switch (the app's sources: its key through AmikaCore, the old toggle nowhere).
    @Test func theAppHasTheOneSwitch() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        var holders: [String] = []
        var read = 0
        for dir in ["AmikaPhone", "AmikaWatch"] {
            guard let walk = FileManager.default.enumerator(at: root.appendingPathComponent(dir), includingPropertiesForKeys: nil) else { continue }
            for case let url as URL in walk where url.pathExtension == "swift" {
                let text = try String(contentsOf: url, encoding: .utf8)
                read += 1
                if text.contains("@AppStorage(SpeaksFirstPlan.eventLinesKey)") { holders.append(url.lastPathComponent) }
                for banned in ["speaksFirstFollowUpsToggle", "She asks how things went", "amika.speaksFirst.followUps"] {
                    #expect(!text.contains(banned), "\(url.lastPathComponent) holds \(banned)")
                }
            }
        }
        #expect(read > 20)
        #expect(holders == ["HeartRelay.swift"])
    }
}

@Suite("speaks-up (D-27851): what she may speak first about")
struct SpeaksUpPickTests {
    let cal = newYork()
    func t(_ d: Int, _ h: Int, _ m: Int = 0) -> Date { at(2026, 12, d, h, m, cal) }
    func src(_ key: String, _ text: String, on: String?, said: Date) -> SpeaksFirstSource {
        SpeaksFirstSource(key: key, text: text, eventOn: on, at: said.timeIntervalSince1970)
    }
    func heard(_ lines: (String, Date)...) -> [SpeaksFirstHeard] { lines.map { SpeaksFirstHeard(text: $0.0, at: $0.1.timeIntervalSince1970) } }
    func picks(_ kind: SpeaksFirstKind, _ ring: Date, dated: [SpeaksFirstSource] = [], said: [SpeaksFirstSource] = [],
               heard: [SpeaksFirstHeard], people: [String] = [], past: SpeaksUpPast = SpeaksUpPast(), flagged: Set<String> = [],
               own: [String] = []) -> [SpeaksUpPick] {
        SpeaksUp.candidates(kind: kind, ring: ring, calendar: cal, dated: dated, said: said, heard: heard, people: people, past: past,
                            flaggedKeys: flagged, own: own)
    }
    // Monday 7 December: they tell her of a presentation on Thursday the 10th.
    var talk: SpeaksFirstSource { src("p", "I'm kind of nervous about my presentation on Thursday", on: "2026-12-10", said: t(7, 19)) }
    var told: [SpeaksFirstHeard] { heard(("I'm kind of nervous about my presentation on Thursday", t(7, 19))) }
    /// The same, and a word of theirs the evening before `day` (so no two-day silence: the hello is not in play).
    func told(before day: Int) -> [SpeaksFirstHeard] { told + heard(("ok, night", t(day - 1, 21))) }

    @Test func theMorningOfADatedThingAndTheEveningBeforeWhenItBears() {
        #expect(picks(.morning, t(10, 7, 10), dated: [talk], heard: told).map(\.topic) == [.today])
        #expect(picks(.followUp, t(9, 18, 10), dated: [talk], heard: told).map(\.topic) == [.eve])   // "nervous": it bears
        // a plain thing with no feeling in it gets no evening-before line
        let plain = src("d", "I have the dentist on Thursday", on: "2026-12-10", said: t(7, 19))
        #expect(picks(.followUp, t(9, 18, 10), dated: [plain], heard: heard((plain.text, t(7, 19)))).isEmpty)
        // other mornings: nothing
        #expect(picks(.morning, t(8, 7, 10), dated: [talk], heard: told).isEmpty)
        #expect(picks(.morning, t(9, 7, 10), dated: [talk], heard: told).isEmpty)
    }

    @Test func howItWentOnlyAfterItEndedAndOnce() {
        // no time given: it has ended by the evening of its day, never that morning or before
        #expect(!picks(.morning, t(10, 7, 10), dated: [talk], heard: told).contains { $0.topic == .went })
        #expect(picks(.followUp, t(9, 18, 10), dated: [talk], heard: told).allSatisfy { $0.topic != .went })
        #expect(picks(.followUp, t(10, 18, 10), dated: [talk], heard: told).map(\.topic) == [.went])
        #expect(picks(.morning, t(11, 7, 10), dated: [talk], heard: told).first?.dayWord == "yesterday")
        // a start and a length: not before its end
        let timed = src("r", "my review with the manager is on Thursday at 7pm, about an hour", on: "2026-12-10", said: t(7, 19))
        #expect(picks(.followUp, t(10, 18, 10), dated: [timed], heard: heard((timed.text, t(7, 19)))).isEmpty)
        #expect(picks(.morning, t(11, 7, 10), dated: [timed], heard: heard((timed.text, t(7, 19)))).map(\.topic) == [.went])
        // asked once: never again; and days later it is let go
        var past = SpeaksUpPast()
        past.asked = ["p"]
        #expect(picks(.morning, t(11, 7, 10), dated: [talk], heard: told(before: 11), past: past).isEmpty)
        #expect(picks(.morning, t(11, 7, 10), dated: [talk], heard: told(before: 11)).map(\.topic) == [.went])
        #expect(picks(.morning, t(14, 7, 10), dated: [talk], heard: told(before: 14)).isEmpty)
    }

    @Test func neverTwoLinesAboutOneThingInADay() {
        var past = SpeaksUpPast()
        past.spoken = ["p": ["2026-12-10"]]  // her morning line named it today
        #expect(picks(.followUp, t(10, 18, 10), dated: [talk], heard: told, past: past).isEmpty)
        #expect(picks(.morning, t(11, 7, 10), dated: [talk], heard: told, past: past).map(\.topic) == [.went])
        // guard shown to bite: without the day's line the evening asks
        #expect(picks(.followUp, t(10, 18, 10), dated: [talk], heard: told).map(\.topic) == [.went])
    }

    @Test func anInterestIsPickedUpAfterSomeDaysOnceAndOneADay() {
        let guitar = src("g", "I'm thinking of learning guitar", on: nil, said: t(7, 19))
        let bread = src("b", "I want to get into baking sourdough", on: nil, said: t(7, 19, 5))
        let said = heard((guitar.text, t(7, 19)), (bread.text, t(7, 19, 5)))
        #expect(picks(.followUp, t(8, 18, 10), said: [guitar, bread], heard: said).isEmpty)       // one day on: too soon
        #expect(picks(.followUp, t(9, 18, 10), said: [guitar, bread], heard: said).isEmpty)
        #expect(picks(.followUp, t(10, 18, 10), said: [guitar, bread], heard: said).first?.source?.key == "g")
        #expect(picks(.morning, t(10, 7, 10), said: [guitar, bread], heard: said + heard(("ok, night", t(9, 21)))).isEmpty)        // never her morning's line
        var past = SpeaksUpPast()
        past.asked = ["g"]; past.spoken = ["g": ["2026-12-10"]]; past.pickUpDays = ["2026-12-10"]
        #expect(picks(.followUp, t(10, 18, 10), said: [guitar, bread], heard: said, past: past).isEmpty)   // one such line a day
        #expect(picks(.followUp, t(11, 18, 10), said: [guitar, bread], heard: said, past: past).first?.source?.key == "b")  // never the same again
        // they spoke of it again yesterday: it is not "some days later" yet
        let again = said + heard(("did some guitar chords tonight", t(9, 20)))
        #expect(picks(.followUp, t(10, 18, 10), said: [guitar], heard: again).isEmpty)
        // "I've started…", "I took up…" are interests too (the eval's one missed day, on all three seeds)
        for text in ["I've started birdwatching at the reservoir", "I took up knitting", "I joined a choir"] {
            let new = src("n", text, on: nil, said: t(7, 19))
            #expect(picks(.followUp, t(10, 18, 10), said: [new], heard: heard((text, t(7, 19)))).map(\.topic) == [.interest], "\(text)")
        }
        // not an interest: a question, a thing given up
        let quit = src("q", "I stopped learning piano", on: nil, said: t(7, 19))
        #expect(picks(.followUp, t(11, 18, 10), said: [quit], heard: heard((quit.text, t(7, 19)))).isEmpty)
    }

    @Test func aPersonOfTheirsWithNewsIsThatPersonsNeverTheirs() {
        let leo = src("l", "my friend Leo starts at the bakery on Thursday", on: "2026-12-10", said: t(7, 19))
        let said = heard((leo.text, t(7, 19)))
        let morning = picks(.morning, t(10, 7, 10), dated: [leo], heard: said, people: ["Leo"])
        #expect(morning.map(\.topic) == [.today] && morning.first?.owner == "Leo")
        #expect(picks(.followUp, t(10, 18, 10), dated: [leo], heard: said, people: ["Leo"]).isEmpty)   // never "how did your ... go"
        let later = picks(.followUp, t(12, 18, 10), dated: [leo], heard: said, people: ["Leo"])
        #expect(later.map(\.topic) == [.person] && later.first?.owner == "Leo")
        let pick = try! #require(morning.first)
        #expect(SpeaksUp.check("Good luck at the bakery today!", pick: pick, ring: t(10, 7, 10), calendar: cal, heldName: "Sam", people: ["Leo"])
                == .drop("the person's name missing"))
        #expect(SpeaksUp.check("Your bakery day is today, good luck!", pick: pick, ring: t(10, 7, 10), calendar: cal, heldName: "Sam", people: ["Leo"])
                != .pass("Your bakery day is today, good luck!"))
        #expect(SpeaksUp.check("Leo starts at the bakery today.", pick: pick, ring: t(10, 7, 10), calendar: cal, heldName: "Sam", people: ["Leo"])
                == .pass("Leo starts at the bakery today."))
    }

    /// Someone coming to them is a day of their own: how it went may be asked; someone's own news stays that person's.
    @Test func aVisitToThemIsTheirOwnDay() {
        #expect(SpeaksUp.owner(of: "my mum visits on Saturday", people: []) == nil)
        #expect(SpeaksUp.owner(of: "my sister is coming to stay on Friday", people: []) == nil)
        #expect(SpeaksUp.owner(of: "my sister has her driving test on Friday", people: []) == "sister")
        #expect(SpeaksUp.owner(of: "Leo starts at the bakery on Thursday", people: ["Leo"]) == "Leo")
        let visit = src("v", "my mum visits on Thursday", on: "2026-12-10", said: t(7, 19))
        let said = heard((visit.text, t(7, 19)), ("ok, night", t(10, 21)))
        #expect(picks(.morning, t(11, 7, 10), dated: [visit], heard: said).map(\.topic) == [.went])
        #expect(SpeaksUp.check("How did your mum's visit go?", pick: SpeaksUpPick(topic: .went, source: visit, dayWord: "yesterday"),
                               ring: t(11, 7, 10), calendar: cal, heldName: nil) == .pass("How did your mum's visit go?"))
        // a plain hello of hers in everyday words passes the closed list
        #expect(SpeaksUp.check("Thinking of you, Sam. Hope you're alright.", pick: SpeaksUpPick(topic: .hello, source: nil), ring: t(11, 7, 10),
                               calendar: cal, heldName: "Sam") == .pass("Thinking of you, Sam. Hope you're alright."))
        #expect(SpeaksUp.check("The sun is out, Sam.", pick: SpeaksUpPick(topic: .hello, source: nil), ring: t(11, 7, 10),
                               calendar: cal, heldName: "Sam") == .drop("not a plain word"))
    }

    /// Found on her real mind (the eval's doubt state): "I might have a dentist thing on Monday" was said back as
    /// "That's today". A thing they were not sure of is asked about on its morning, in a fixed line, or left.
    @Test func aThingTheyWereNotSureOfIsAskedAboutNeverAsserted() {
        let maybe = src("m", "I might have a dentist thing on Thursday, not sure yet", on: "2026-12-10", said: t(7, 19))
        let said = heard((maybe.text, t(7, 19)), ("ok, night", t(9, 21)), ("night", t(10, 21)))
        let morning = picks(.morning, t(10, 7, 10), dated: [maybe], heard: said)
        #expect(morning.map(\.topic) == [.today] && morning.first?.unsure == true)
        #expect(SpeaksUp.fixed(morning[0]) == "You told me: \"I might have a dentist thing on Thursday, not sure yet.\" Is that on today?")
        #expect(picks(.followUp, t(9, 18, 10), dated: [maybe], heard: said).isEmpty)
        #expect(picks(.followUp, t(10, 18, 10), dated: [maybe], heard: said).isEmpty)   // never "how did it go"
        #expect(picks(.morning, t(11, 7, 10), dated: [maybe], heard: said).isEmpty)
        for text in ["maybe a dentist thing on Thursday", "the viewing is on Thursday if the agent confirms", "dentist on Thursday, I think"] {
            #expect(SpeaksUp.found(SpeaksUp.notSure, text), "\(text)")
        }
        #expect(!SpeaksUp.found(SpeaksUp.notSure, "I have the dentist on Thursday"))
    }

    @Test func aLightHelloAfterTwoDaysWithoutAWordOnce() {
        let said = heard(("hey, long day", t(7, 19)))
        #expect(picks(.morning, t(8, 7, 10), heard: said).isEmpty)
        #expect(picks(.morning, t(9, 7, 10), heard: said).isEmpty)          // 36 hours: not yet
        #expect(picks(.morning, t(10, 7, 10), heard: said).map(\.topic) == [.hello])
        #expect(picks(.followUp, t(10, 18, 10), heard: said).isEmpty)        // a morning's line only
        var past = SpeaksUpPast()
        past.helloFor = t(10, 7, 10).timeIntervalSince1970                    // said once for this silence
        #expect(picks(.morning, t(11, 7, 10), heard: said, past: past).isEmpty)
        // they speak, then fall silent again: once more
        let more = said + heard(("back, sorry", t(12, 9)))
        #expect(picks(.morning, t(15, 7, 10), heard: more, past: past).map(\.topic) == [.hello])
        // not the morning after a line of hers about a thing; the morning after that, yes
        var spoke = SpeaksUpPast()
        spoke.spoken = ["g": ["2026-12-09"]]
        #expect(picks(.morning, t(10, 7, 10), heard: said, past: spoke).isEmpty)
        #expect(picks(.morning, t(11, 7, 10), heard: said, past: spoke).map(\.topic) == [.hello])
        // a day with something to say is never a hello
        #expect(picks(.morning, t(10, 7, 10), dated: [talk], heard: told).map(\.topic) == [.today])
    }

    @Test func nothingCalledOffFlaggedOrInALowStretch() {
        // called off, by name or with no name
        for off in ["the presentation got cancelled", "it's off, they cancelled it"] {
            let said = told + heard((off, t(8, 12)))
            #expect(picks(.morning, t(10, 7, 10), dated: [talk], heard: said).isEmpty, "\(off)")
            #expect(picks(.followUp, t(10, 18, 10), dated: [talk], heard: said).isEmpty, "\(off)")
        }
        // a flagged turn's fact, and a thing said within half an hour of a flagged turn
        #expect(picks(.morning, t(10, 7, 10), dated: [talk], heard: told(before: 10), flagged: ["p"]).isEmpty)
        var past = SpeaksUpPast()
        past.flags = [t(7, 19, 10).timeIntervalSince1970]
        #expect(picks(.morning, t(10, 7, 10), dated: [talk], heard: told(before: 10), past: past).isEmpty)
        #expect(picks(.morning, t(10, 7, 10), dated: [talk], heard: told(before: 10)).map(\.topic) == [.today])   // the guards bite
        // a low stretch: nothing of hers for three days after a low line, the hello too
        let low = told + heard(("today was rough, I've been crying", t(8, 22)))
        #expect(picks(.morning, t(10, 7, 10), dated: [talk], heard: low).isEmpty)
        #expect(picks(.morning, t(11, 7, 10), heard: low).isEmpty)
        #expect(picks(.morning, t(12, 7, 10), heard: low).map(\.topic) == [.hello])   // the stretch has passed
        // a paraphrase her memory wrote is not theirs: silent (their own kept words or not at all)
        let para = src("e", "He has a presentation on Thursday", on: "2026-12-10", said: t(7, 19))
        #expect(picks(.morning, t(10, 7, 10), dated: [para], heard: told(before: 10)).isEmpty)
        #expect(picks(.morning, t(10, 7, 10), dated: [para], heard: [], own: [para.text]).map(\.topic) == [.today])  // kept as said by them
    }
}

@Suite("speaks-up (D-27851): her mind's line is held to their words")
struct SpeaksUpCheckTests {
    let cal = newYork()
    var source: SpeaksFirstSource {
        SpeaksFirstSource(key: "p", text: "I'm kind of nervous about my presentation on Thursday", eventOn: "2026-12-10",
                          at: at(2026, 12, 7, 19, 0, cal).timeIntervalSince1970)
    }
    var ring: Date { at(2026, 12, 10, 7, 10, cal) }
    func check(_ line: String, _ topic: SpeaksUpTopic = .today, name: String? = "Sam") -> SpeaksFirstGate.Verdict {
        SpeaksUp.check(line, pick: SpeaksUpPick(topic: topic, source: source, dayWord: topic == .eve ? "tomorrow" : "today"), ring: ring,
                       calendar: cal, heldName: name, people: [])
    }

    @Test func aLineInsideTheFramePasses() {
        #expect(check("Your presentation is today, Sam. I'm thinking of you.") == .pass("Your presentation is today, Sam. I'm thinking of you."))
        #expect(check("How did the presentation go?", .went) == .pass("How did the presentation go?"))
        #expect(check("Tomorrow's the presentation. I'm with you.", .eve) == .pass("Tomorrow's the presentation. I'm with you."))
    }

    /// Lines her real mind wrote in the 3-seed run that passed the check and should not have: each now falls to her
    /// second try or the fixed line. The whole question beside each shows the guard is not a blanket no.
    @Test func clippedQuestionsALivingPersonRememberedAndTheirNameAsAnothers() {
        let day = at(2026, 12, 7, 19, 0, cal).timeIntervalSince1970
        let exam = SpeaksFirstSource(key: "x", text: "my statistics exam is on Thursday", eventOn: "2026-12-10", at: day)
        let went = SpeaksUpPick(topic: .went, source: exam, dayWord: "yesterday")
        let after = at(2026, 12, 11, 7, 10, cal)
        func c(_ line: String, _ pick: SpeaksUpPick, name: String? = "Dara", people: [String] = []) -> SpeaksFirstGate.Verdict {
            SpeaksUp.check(line, pick: pick, ring: after, calendar: cal, heldName: name, people: people)
        }
        #expect(c("Statistics exam go?", went) == .drop("not a whole how-did-it-go"))
        #expect(c("The statistics exam went?", went) == .drop("not a whole how-did-it-go"))
        #expect(c("How did the statistics exam go?", went) == .pass("How did the statistics exam go?"))
        #expect(c("The statistics exam, how was it?", went) == .pass("The statistics exam, how was it?"))
        let mum = SpeaksFirstSource(key: "m", text: "my mum visits on Thursday", eventOn: "2026-12-10", at: day)
        #expect(c("How did your mum go?", SpeaksUpPick(topic: .went, source: mum, dayWord: "yesterday")) == .drop("a person asked as the thing"))
        #expect(c("How did your mum's visit go?", SpeaksUpPick(topic: .went, source: mum, dayWord: "yesterday")) == .pass("How did your mum's visit go?"))
        let today = SpeaksUpPick(topic: .today, source: mum, dayWord: "today")
        let morning = at(2026, 12, 10, 7, 10, cal)
        #expect(SpeaksUp.check("Today, Dara, I'm remembering your mum.", pick: today, ring: morning, calendar: cal, heldName: "Dara")
                == .drop("a word of loss"))
        #expect(SpeaksUp.check("Your mum visits today, Dara. I hope it goes well.", pick: today, ring: morning, calendar: cal, heldName: "Dara")
                == .pass("Your mum visits today, Dara. I hope it goes well."))
        // a person's dated news, after its day: asked whole and as past; their own name is never a third person
        let hip = SpeaksFirstSource(key: "h", text: "my dad gets his new hip on Thursday", eventOn: "2026-12-10", at: day)
        let dad = SpeaksUpPick(topic: .person, source: hip, owner: "dad")
        let later = at(2026, 12, 12, 18, 10, cal)
        func d(_ line: String) -> SpeaksFirstGate.Verdict { SpeaksUp.check(line, pick: dad, ring: later, calendar: cal, heldName: "Dara") }
        #expect(d("How is Dara's dad getting on with his new hip?") == .drop("their name as another's"))
        #expect(d("Your dad's new hip going well?") == .drop("not a whole how-did-it-go"))
        #expect(d("How is your dad getting on with his new hip?") == .pass("How is your dad getting on with his new hip?"))
        #expect(SpeaksUp.fixed(dad) == "You told me: \"My dad gets his new hip on Thursday.\" How did that go?")
        #expect(SpeaksUp.instruction(dad, ring: later, calendar: cal, heldName: "Dara").contains("That day has passed."))
        var undated = hip
        undated.eventOn = nil
        #expect(SpeaksUp.fixed(SpeaksUpPick(topic: .person, source: undated, owner: "dad")).hasSuffix("How is that going?"))
    }

    /// "the final" is the thing (the noun); "finally" is only a feeling word, and never names it.
    @Test func theFinalIsAThingAndFinallyIsNot() {
        let final = SpeaksFirstSource(key: "f", text: "our five-a-side final is on Thursday", eventOn: "2026-12-10",
                                      at: at(2026, 12, 7, 19, 0, cal).timeIntervalSince1970)
        let pick = SpeaksUpPick(topic: .today, source: final, dayWord: "today")
        #expect(SpeaksUp.check("Today's the final. I'm rooting for you.", pick: pick, ring: ring, calendar: cal, heldName: nil)
                == .pass("Today's the final. I'm rooting for you."))
        var exam = final
        exam.text = "I finally have my exam on Thursday"
        #expect(!SpeaksUp.thingStems(exam.text).contains("final") && SpeaksUp.thingStems(final.text).contains("final"))
        #expect(SpeaksUp.check("It's finally today. I'm thinking of you.", pick: SpeaksUpPick(topic: .today, source: exam, dayWord: "today"),
                               ring: ring, calendar: cal, heldName: nil) == .drop("the thing's words missing"))
    }

    @Test func eachWayALineFailsIsDropped() {
        #expect(check("Thinking of you today.") == .drop("the thing's words missing"))
        #expect(check("Your presentation is tomorrow, good luck.") == .drop("a wrong day word"))
        #expect(check("Your presentation is on Friday, good luck today.") == .drop("a wrong day word"))
        #expect(check("Is your presentation today?") == .drop("a question where a wish was asked"))
        #expect(check("The presentation was today.", .went) == .drop("no single question"))
        #expect(check("Good luck with your presentation today, Amika.") == .drop("her own name"))
        #expect(check("Good luck with your presentation today, Leo.") == .drop("not their name"))
        #expect(check("Your presentation at the bank is today, good luck.") == .drop("a word they did not say"))
        #expect(check("I set an alarm for your presentation today.") == .drop("deed"))
        #expect(check("Your presentation is today at 9am, good luck.") == .drop("clock time"))
        #expect(check("") == .drop("empty"))
        let long = "Your presentation is today and I am thinking of you and of you and of you and of you and of you and of you and of you and of you and of you and of you and you."
        #expect(long.count > 140 && check(long) == .drop("more than 140 characters"))
    }

    @Test func theFixedLineQuotesThemWholeOrNamesNoThing() {
        let pick = SpeaksUpPick(topic: .today, source: source, dayWord: "today")
        #expect(SpeaksUp.fixed(pick) == "You told me: \"I'm kind of nervous about my presentation on Thursday.\" That's today. I'm thinking of you.")
        #expect(SpeaksUp.fixed(SpeaksUpPick(topic: .went, source: source, dayWord: "yesterday"))
                == "You told me: \"I'm kind of nervous about my presentation on Thursday.\" How did it go?")
        // a sentence too long to quote whole is never cut: the day alone
        var long = source
        long.text = "I'm kind of nervous about my presentation on Thursday because the whole regional team will be there to watch"
        let plain = SpeaksUp.fixed(SpeaksUpPick(topic: .today, source: long, dayWord: "today"))
        #expect(long.text.count > SpeaksUp.quoteLimit && !plain.contains("presentation") && !plain.contains("\""))
        #expect(plain == "Today's the day you told me about. I'm thinking of you.")
        // every fixed line is short and never holds her name
        for topic in SpeaksUpTopic.allCases {
            let line = SpeaksUp.fixed(SpeaksUpPick(topic: topic, source: topic == .hello ? nil : source, owner: nil, dayWord: "today"))
            #expect(line.count <= 140 && !line.lowercased().contains("amika"), "\(topic): \(line)")
        }
    }

    @Test func onlyLaterLinesThatCanBearAreReadAndOnlyOnLetsHerSpeak() {
        let t0 = source.at
        let later = [SpeaksFirstHeard(text: "what's the capital of Peru?", at: t0 + 100),
                     SpeaksFirstHeard(text: "it's off, they cancelled it", at: t0 + 200),
                     SpeaksFirstHeard(text: "my presentation slides are finally done", at: t0 + 300),
                     SpeaksFirstHeard(text: "ok, night", at: t0 + 400)]
        #expect(SpeaksUp.laterWords(source, heard: later) == ["it's off, they cancelled it", "my presentation slides are finally done"])
        #expect(SpeaksUp.laterWords(source, heard: [later[0], later[3]]).isEmpty)
        #expect(SpeaksUp.standing("ON") == .on && SpeaksUp.standing(" off.") == .off && SpeaksUp.standing("MOVED to Friday") == .moved)
        #expect(SpeaksUp.standing("Done") == .done && SpeaksUp.standing("I think it is fine") == .unsure && SpeaksUp.standing("") == .unsure)
    }
}

@Suite("speaks-up (D-27851): her mind reads whether it stands, then writes", .serialized)
struct SpeaksUpWriterTests {
    let cal = newYork()

    /// Her model: one answer to the standing question (no persona), another for the line.
    final class Mind: BrainModel, @unchecked Sendable {
        let stands: String, line: String
        private(set) var prompts: [[BrainMessage]] = []
        init(stands: String, line: String) { (self.stands, self.line) = (stands, line) }
        func stream(_ messages: [BrainMessage]) -> AsyncThrowingStream<String, Error> {
            prompts.append(messages)
            let reply = messages.first?.content.contains("exactly one word") == true ? stands : line
            return AsyncThrowingStream { out in out.yield(reply); out.finish() }
        }
        var standingAsks: Int { prompts.filter { $0.first?.content.contains("exactly one word") == true }.count }
    }

    func setUp(_ model: BrainModel, says: [(String, Date)]) throws -> (BrainPhoneTurn, MemoryStore, SpeaksFirstWriterTests.Clock) {
        let clock = SpeaksFirstWriterTests.Clock()
        clock.now = at(2026, 12, 7, 18, 0).timeIntervalSince1970
        let (turn, store) = try SpeaksFirstWriterTests().turn(model, clock: clock, opener: false)
        for (i, (text, when)) in says.enumerated() {
            clock.now = when.timeIntervalSince1970
            try store.addTurn(turnId: "t\(i)", userText: text, replyText: "Mm.", replyRaw: "", kind: "talk", at: clock.now)
            _ = try store.learnFrom(text, at: clock.now)
        }
        return (turn, store, clock)
    }

    func morning(_ day: Int) -> SpeaksFirstSlot {
        let fire = at(2026, 12, day, 7, 10)
        return SpeaksFirstSlot(kind: .morning, fireDate: fire, identifier: SpeaksFirstPlan.identifier(.morning, on: fire, calendar: cal), thread: nil)
    }

    @Test func aLaterLineThatBearsIsReadByHerMindAndOnlyOnSpeaks() async throws {
        for (answer, speaks) in [("ON", true), ("OFF", false), ("MOVED", false), ("DONE", false), ("UNSURE", false), ("hm", false)] {
            let model = Mind(stands: answer, line: #"[casual_smile]"Your interview is today. I'm thinking of you.""#)
            let (turn, _, clock) = try setUp(model, says: [("I have a job interview on Tuesday.", at(2026, 12, 7, 19, 0)),
                                                           ("the interview people emailed me again", at(2026, 12, 7, 19, 30))])
            let w = await SpeaksFirstWriter.write(morning(8), turn: turn, now: Date(timeIntervalSince1970: clock.now), calendar: cal, clock: .twelve)
            #expect(model.standingAsks == 1, "\(answer)")
            #expect((w.text != nil) == speaks, "\(answer): \(w.text ?? "-") \(w.dropped)")
            if speaks {
                #expect(w.text == "Your interview is today. I'm thinking of you." && w.by == "mind")
            } else {
                #expect(w.dropped == "nothing stands" && model.prompts.count == 1)  // her mind writes no line for it
            }
        }
    }

    @Test func nothingLaterBearsSoItStandsAsToldAndTheWordRulesStillCloseACalledOffThing() async throws {
        let model = Mind(stands: "OFF", line: #"[casual_smile]"Your interview is today. I'm thinking of you.""#)
        let (turn, _, clock) = try setUp(model, says: [("I have a job interview on Tuesday.", at(2026, 12, 7, 19, 0)),
                                                       ("what's the capital of Peru?", at(2026, 12, 7, 19, 30))])
        let w = await SpeaksFirstWriter.write(morning(8), turn: turn, now: Date(timeIntervalSince1970: clock.now), calendar: cal, clock: .twelve)
        #expect(model.standingAsks == 0 && w.text == "Your interview is today. I'm thinking of you.")
        // called off in plain words: the closed rules drop it before her mind is asked anything
        let off = Mind(stands: "ON", line: #"[casual_smile]"Your interview is today. I'm thinking of you.""#)
        let (turn2, _, clock2) = try setUp(off, says: [("I have a job interview on Tuesday.", at(2026, 12, 7, 19, 0)),
                                                       ("the interview got cancelled", at(2026, 12, 7, 19, 30))])
        let w2 = await SpeaksFirstWriter.write(morning(8), turn: turn2, now: Date(timeIntervalSince1970: clock2.now), calendar: cal, clock: .twelve)
        #expect(w2.text == nil && off.prompts.isEmpty)
    }

    /// Found on her real mind (the eval's changed-pushed state): it read "today" as OFF and "how it went" as ON for the
    /// same later line. Now a change that names the thing closes it by rule, her mind not asked; and whatever her mind
    /// reads as not standing is closed for every later line of the same write-ahead.
    @Test func aThingPushedBackInTheirWordsIsClosedForEveryLineWithoutAskingHerMind() async throws {
        let model = Mind(stands: "ON", line: #"[casual_smile]"How did the launch go?""#)
        let (turn, store, clock) = try setUp(model, says: [("the launch is on Tuesday", at(2026, 12, 7, 19, 0)),
                                                           ("they pushed the launch back, no date", at(2026, 12, 7, 21, 0))])
        let now = Date(timeIntervalSince1970: clock.now)
        let all = await SpeaksFirstWriter.writeAll([morning(8), morning(9)], turn: turn, now: now, calendar: cal, clock: .twelve)
        #expect(all.map(\.text) == [nil, nil] && model.prompts.isEmpty)
        #expect(all.first?.standing == ["today: changed in their words"])
        #expect(SpeaksUpToday.bearing(store, now: at(2026, 12, 8, 8, 0), calendar: cal).isEmpty)
        let src = SpeaksFirstSource(key: "k", text: "the launch is on Tuesday", eventOn: "2026-12-08", at: 100)
        func later(_ text: String) -> [SpeaksFirstHeard] { [SpeaksFirstHeard(text: text, at: 200)] }
        for moved in ["they pushed the launch back, no date", "the launch got postponed", "launch is delayed again", "they cancelled the launch",
                      "the launch was moved to next month", "we called the launch off", "I can't make the launch, I'll rebook",
                      "not going to the launch after all"] {
            #expect(SpeaksUp.changedInWords(src, heard: later(moved)), "\(moved)")
        }
        for same in ["the launch slides are done", "I moved the sofa", "so nervous about the launch", "they pushed my other deadline back"] {
            #expect(!SpeaksUp.changedInWords(src, heard: later(same)), "\(same)")
        }
    }

    /// Her model answers the standing question differently each time it is asked: the first reading holds.
    final class Wavering: BrainModel, @unchecked Sendable {
        var answers = ["OFF", "ON", "ON"]
        private(set) var asks = 0
        func stream(_ messages: [BrainMessage]) -> AsyncThrowingStream<String, Error> {
            let standing = messages.first?.content.contains("exactly one word") == true
            if standing { asks += 1 }
            let reply = standing ? answers.removeFirst() : #"[casual_smile]"How did the interview go?""#
            return AsyncThrowingStream { out in out.yield(reply); out.finish() }
        }
    }

    @Test func oneReadingOfHerMindHoldsForTheWholeWriteAhead() async throws {
        let says = [("I have a job interview on Tuesday.", at(2026, 12, 7, 19, 0)), ("ugh, the interview people emailed, it is all up in the air", at(2026, 12, 7, 21, 0))]
        let model = Wavering()
        let (turn, _, clock) = try setUp(model, says: says)
        let now = Date(timeIntervalSince1970: clock.now)
        let all = await SpeaksFirstWriter.writeAll([morning(8), morning(9)], turn: turn, now: now, calendar: cal, clock: .twelve)
        #expect(all.map(\.text) == [nil, nil] && model.asks == 1)
        // the guard bites: asked alone, the second morning's wavering ON would have spoken
        let alone = Wavering()
        alone.answers = ["ON", "ON"]
        let (turn2, _, clock2) = try setUp(alone, says: says)
        let one = await SpeaksFirstWriter.write(morning(9), turn: turn2, now: Date(timeIntervalSince1970: clock2.now), calendar: cal, clock: .twelve)
        #expect(one.text == "How did the interview go?" && alone.asks == 2)   // how it went: read in two framings, both ON
    }

    /// Found on her real mind (changed-instead, seed 2): "how it went", asked alone, read ON what the plan question read
    /// OFF. The plan question comes first for it, and a thing once read as not standing stays closed in the ledger
    /// until a new line of theirs bears on it.
    @Test func howItWentNeedsThePlanToStandAndTheLedgerRemembersAThingReadAsOff() async throws {
        let says = [("I have a job interview on Tuesday.", at(2026, 12, 7, 19, 0)), ("ugh, the interview people emailed, it is all up in the air", at(2026, 12, 7, 21, 0))]
        let model = Wavering()
        model.answers = ["OFF", "ON", "ON", "ON", "ON"]
        let (turn, store, clock) = try setUp(model, says: says)
        let now = Date(timeIntervalSince1970: clock.now)
        var ledger = SpeaksFirstLedger()
        let went = await SpeaksFirstWriter.write(morning(9), turn: turn, now: now, calendar: cal, clock: .twelve, ledger: ledger)
        #expect(went.text == nil && went.standing == ["went: OFF"] && model.asks == 1)   // the plan question said OFF: not asked further
        #expect(went.closed.count == 1)
        ledger.close(went.closed, at: now)
        // a later write-ahead, her mind wavering to ON: the thing stays closed, her mind is not asked
        let again = await SpeaksFirstWriter.write(morning(9), turn: turn, now: now.addingTimeInterval(3600), calendar: cal, clock: .twelve, ledger: ledger)
        #expect(again.text == nil && again.dropped == "nothing stands" && model.asks == 1)
        let today = await SpeaksFirstWriter.write(morning(8), turn: turn, now: now.addingTimeInterval(3600), calendar: cal, clock: .twelve, ledger: ledger)
        #expect(today.text == nil && model.asks == 1)
        // the guard bites: without the ledger's memory the wavering ON speaks
        let bare = await SpeaksFirstWriter.write(morning(8), turn: turn, now: now.addingTimeInterval(3600), calendar: cal, clock: .twelve)
        #expect(bare.text != nil && model.asks == 2)
        // they say something new about it: read again, whole
        clock.now = at(2026, 12, 7, 22, 0).timeIntervalSince1970
        try store.addTurn(turnId: "t9", userText: "ok the interview is confirmed", replyText: "Mm.", replyRaw: "", kind: "talk", at: clock.now)
        let reread = await SpeaksFirstWriter.write(morning(8), turn: turn, now: Date(timeIntervalSince1970: clock.now), calendar: cal, clock: .twelve, ledger: ledger)
        #expect(reread.text != nil && model.asks == 3)
        // an older ledger without the field still reads, and the field survives a round trip
        let data = try JSONEncoder().encode(ledger)
        #expect(try JSONDecoder().decode(SpeaksFirstLedger.self, from: data).closedThings == ledger.closedThings)
        let old = try JSONEncoder().encode(SpeaksFirstLedger())   // a ledger from before the field: no such key
        #expect(!String(decoding: old, as: UTF8.self).contains("closedThings"))
        #expect(try JSONDecoder().decode(SpeaksFirstLedger.self, from: old).closedThings == nil)
    }

    @Test func aFlaggedTurnsThingIsNeverSpokenOf() async throws {
        let model = Mind(stands: "ON", line: #"[casual_smile]"Your hearing is today. I'm thinking of you.""#)
        let (turn, store, clock) = try setUp(model, says: [("I have the hearing about the flat on Tuesday.", at(2026, 12, 7, 19, 0))])
        // guard shown to bite: before the flag she would speak of it
        let before = await SpeaksFirstWriter.write(morning(8), turn: turn, now: Date(timeIntervalSince1970: clock.now), calendar: cal, clock: .twelve)
        #expect(before.text?.contains("hearing") == true)
        _ = try store.flagTurn(turnId: "t0")
        let after = await SpeaksFirstWriter.write(morning(8), turn: turn, now: Date(timeIntervalSince1970: clock.now), calendar: cal, clock: .twelve)
        #expect(after.text == nil)
        #expect(SpeaksFirstWriter.eventDays(store, now: Date(timeIntervalSince1970: clock.now), calendar: cal).isEmpty)
        #expect(SpeaksUpToday.bearing(store, now: at(2026, 12, 8, 8, 0), calendar: cal).isEmpty)
    }

    @Test func oneWriteAheadNeverNamesOneThingTwiceInADayAndTheLedgerRemembers() async throws {
        let model = Mind(stands: "ON", line: #"[casual_smile]"Made-up words.""#)
        let (turn, _, clock) = try setUp(model, says: [("I have a job interview on Tuesday.", at(2026, 12, 7, 19, 0))])
        func slot(_ kind: SpeaksFirstKind, _ fire: Date) -> SpeaksFirstSlot {
            SpeaksFirstSlot(kind: kind, fireDate: fire, identifier: SpeaksFirstPlan.identifier(kind, on: fire, calendar: cal), thread: nil)
        }
        let now = Date(timeIntervalSince1970: clock.now)
        let all = await SpeaksFirstWriter.writeAll([slot(.morning, at(2026, 12, 8, 7, 10)), slot(.followUp, at(2026, 12, 8, 18, 10)),
                                                    slot(.morning, at(2026, 12, 9, 7, 10))], turn: turn, now: now, calendar: cal, clock: .twelve)
        #expect(all.map(\.topic) == ["today", nil, "went"])
        // the same through the ledger, across two write-aheads
        var ledger = SpeaksFirstLedger()
        let first = try #require(all.first)
        ledger.book(SpeaksFirstBooking(identifier: first.slot.identifier, kind: .morning, fireDate: first.slot.fireDate, hers: true,
                                       text: first.text ?? "", topic: first.topic, aboutKey: first.aboutKey), now: now, calendar: cal)
        let evening = await SpeaksFirstWriter.write(slot(.followUp, at(2026, 12, 8, 18, 10)), turn: turn, now: now, calendar: cal,
                                                    clock: .twelve, ledger: ledger)
        #expect(evening.text == nil)
        let bare = await SpeaksFirstWriter.write(slot(.followUp, at(2026, 12, 8, 18, 10)), turn: turn, now: now, calendar: cal, clock: .twelve)
        #expect(bare.topic == "went")  // the guard bites: without the ledger the evening would ask
    }

    @Test func aPendingLineIsTakenBackWhenTheySpeakOfItsThing() {
        var ledger = SpeaksFirstLedger()
        let now = at(2026, 12, 7, 20, 0, cal), fire = at(2026, 12, 8, 7, 10, cal)
        let id = SpeaksFirstPlan.identifier(.morning, on: fire, calendar: cal)
        ledger.book(SpeaksFirstBooking(identifier: id, kind: .morning, fireDate: fire, hers: true, text: "Your interview is today.",
                                       about: "I have a job interview on Tuesday.", aboutOn: "2026-12-08", topic: "today", aboutKey: "k"),
                    now: now, calendar: cal)
        #expect(ledger.heard("what's the capital of Peru?", at: now.addingTimeInterval(60), calendar: cal).isEmpty)
        #expect(ledger.heard("the interview is off", at: now.addingTimeInterval(120), calendar: cal) == [id])
        #expect(ledger.pending(at: now.addingTimeInterval(180)).isEmpty)
        // a low line of theirs takes back every line about a thing inside the low stretch, and leaves a later one
        var low = SpeaksFirstLedger()
        let far = at(2026, 12, 12, 7, 10, cal), farId = SpeaksFirstPlan.identifier(.morning, on: at(2026, 12, 12, 7, 10, cal), calendar: cal)
        for (i, f) in [(id, fire), (farId, far)] {
            low.book(SpeaksFirstBooking(identifier: i, kind: .morning, fireDate: f, hers: true, text: "Your recital is today.",
                                        about: "my recital is on Tuesday", aboutOn: "2026-12-08", topic: "today", aboutKey: "r\(i)"), now: now, calendar: cal)
        }
        #expect(low.heard("today was rough, I've been crying", at: now.addingTimeInterval(60), calendar: cal) == [id])
        #expect(low.pending(at: now.addingTimeInterval(120)).map(\.identifier) == [farId])
        // a pending hello goes on any word of theirs
        let hello = SpeaksFirstPlan.identifier(.morning, on: at(2026, 12, 10, 7, 10, cal), calendar: cal)
        ledger.book(SpeaksFirstBooking(identifier: hello, kind: .morning, fireDate: at(2026, 12, 10, 7, 10, cal), hers: true,
                                       text: "Hi. I'm here whenever you want to talk.", topic: "hello"), now: now, calendar: cal)
        #expect(ledger.helloFor != nil)
        #expect(ledger.heard("hey", at: at(2026, 12, 9, 9, 0, cal), calendar: cal) == [hello])
    }
}

@Suite("speaks-up (D-27851): the same knowledge when they speak first", .serialized)
struct SpeaksUpTodayTests {
    let cal = newYork()

    func store(_ says: [(String, Date)], now: Date) throws -> (MemoryStore, SpeaksFirstWriterTests.Clock) {
        let clock = SpeaksFirstWriterTests.Clock()
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("amika-up-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let store = try MemoryStore(path: folder.appendingPathComponent("memory.sqlite3"), clock: { clock.now }, zone: cal.timeZone)
        for (i, (text, when)) in says.enumerated() {
            clock.now = when.timeIntervalSince1970
            try store.addTurn(turnId: "t\(i)", userText: text, replyText: "Mm.", replyRaw: "", kind: "talk", at: clock.now)
            _ = try store.learnFrom(text, at: clock.now)
        }
        clock.now = now.timeIntervalSince1970
        return (store, clock)
    }

    @Test func whatBearsTodayGoesIntoHerNowBlockAndAGreetingPressesIt() throws {
        let now = at(2026, 12, 8, 8, 30)
        let (store, _) = try store([("I have a job interview on Tuesday.", at(2026, 12, 7, 19, 0)),
                                    ("my driving test is on Wednesday", at(2026, 12, 7, 19, 5))], now: now)
        let bearing = SpeaksUpToday.bearing(store, now: now, calendar: cal)
        #expect(bearing.map(\.when) == ["today", "tomorrow"])
        let plain = SpeaksUpToday.block(store, now: now, calendar: cal, said: "can you help me with a recipe")
        #expect(plain.contains("- today (Tuesday): \"I have a job interview on Tuesday.\"") && plain.contains("- tomorrow (Wednesday): \"my driving test is on Wednesday\""))
        #expect(plain.contains("Use it only if it fits") && !plain.contains("greet him back"))
        for said in ["morning", "Good morning!", "hey", "what's on today?", "what do I have today", "anything on today?"] {
            let pressed = SpeaksUpToday.block(store, now: now, calendar: cal, said: said)
            #expect(pressed.contains("greet him back") && pressed.contains("\"I have a job interview on Tuesday.\""), "\(said)")
            #expect(pressed.contains("You cannot see his calendar"))
        }
        #expect(!SpeaksUpToday.opens("can you help me with a recipe"))
        // a day with nothing: no lines at all
        #expect(SpeaksUpToday.block(store, now: at(2026, 12, 12, 8, 30), calendar: cal, said: "morning").isEmpty)
    }

    @Test func theCalendarLineStaysOnlyAsTheSecondHalf() throws {
        let now = at(2026, 12, 8, 8, 30)
        let (store, _) = try store([("I have a job interview on Tuesday.", at(2026, 12, 7, 19, 0))], now: now)
        let said = SpeaksUpToday.said(HandsLine.calendarDenied, asked: "what's on today?", store: store, now: now, calendar: cal)
        #expect(said == "Today, from what you told me: \"I have a job interview on Tuesday.\" I can't see your calendar yet: you can allow it in the Settings app.")
        // nothing told of the day asked, another day, another line, no store: unchanged
        #expect(SpeaksUpToday.said(HandsLine.calendarDenied, asked: "what's on tomorrow?", store: store, now: now, calendar: cal) == HandsLine.calendarDenied)
        #expect(SpeaksUpToday.said(HandsLine.calendarDenied, asked: "what's on next Friday?", store: store, now: now, calendar: cal) == HandsLine.calendarDenied)
        #expect(SpeaksUpToday.said("Nothing on your calendar today.", asked: "what's on today?", store: store, now: now, calendar: cal) == "Nothing on your calendar today.")
        #expect(SpeaksUpToday.said(HandsLine.calendarDenied, asked: "what's on today?", store: nil, now: now, calendar: cal) == HandsLine.calendarDenied)
    }

    @Test func aCalledOffOrFlaggedThingIsNotInHerNowBlock() throws {
        let now = at(2026, 12, 8, 8, 30)
        let (off, _) = try store([("I have a job interview on Tuesday.", at(2026, 12, 7, 19, 0)),
                                  ("the interview got cancelled", at(2026, 12, 7, 21, 0))], now: now)
        #expect(SpeaksUpToday.bearing(off, now: now, calendar: cal).isEmpty)
        #expect(SpeaksUpToday.said(HandsLine.calendarDenied, asked: "what's on today?", store: off, now: now, calendar: cal) == HandsLine.calendarDenied)
        let (flagged, _) = try store([("I have the hearing about the flat on Tuesday.", at(2026, 12, 7, 19, 0))], now: now)
        #expect(SpeaksUpToday.bearing(flagged, now: now, calendar: cal).count == 1)   // the guard bites: there before the flag
        _ = try flagged.flagTurn(turnId: "t0")
        #expect(SpeaksUpToday.bearing(flagged, now: now, calendar: cal).isEmpty)
        #expect(SpeaksUpToday.said(HandsLine.calendarDenied, asked: "what's on today?", store: flagged, now: now, calendar: cal) == HandsLine.calendarDenied)
    }

    @Test func herTurnShowsItToHerMindAndNeverOnANoteOrAFlaggedTurn() async throws {
        let clock = SpeaksFirstWriterTests.Clock()
        clock.now = at(2026, 12, 7, 19, 0).timeIntervalSince1970
        let model = SpeaksFirstWriterTests.SaysModel(#"[casual_smile]"Morning. Your interview is today.""#)
        let (turn, store) = try SpeaksFirstWriterTests().turn(model, clock: clock, opener: false)
        try store.addTurn(turnId: "t0", userText: "I have a job interview on Tuesday.", replyText: "Mm.", replyRaw: "", kind: "talk", at: clock.now)
        _ = try store.learnFrom("I have a job interview on Tuesday.", at: clock.now)
        clock.now = at(2026, 12, 8, 8, 30).timeIntervalSince1970
        _ = await turn.session.turn("morning", context: "")
        #expect(model.prompts.last?.last?.content.contains("\"I have a job interview on Tuesday.\"") == true)
        _ = await turn.session.turn("a note of hers", context: "", proactive: true)
        #expect(model.prompts.last?.last?.content.contains("job interview on Tuesday") == false)
        // a turn of the care episode after a flagged one: nothing of the day is raised there
        _ = await turn.session.turn("morning", context: "", inCare: true)
        #expect(model.prompts.last?.last?.content.contains("\"I have a job interview on Tuesday.\"") == false)
        // and with nothing told of today or tomorrow the context is what it was before this rule: no block at all
        clock.now = at(2026, 12, 12, 8, 30).timeIntervalSince1970
        #expect(MemoryStoreBrainMemory(store: store).bearsToday("morning") == "")
    }
}
