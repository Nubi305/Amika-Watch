import Foundation
import Testing
@testable import AmikaCore

// speaks-first, round 7 (the lead, structural): she never asks how a thing went before it has ended (a hard gate on
// the booked line, a property over slot and event times), and a state held for a span ("<a setting> on <a state>
// until <a time>") is no event, while a real event beside it is still picked. Made-up words; fixed made-up clocks.

@Suite("speaks-first round 7: never a went-ask before the end")
struct SpeaksFirstTimeSanityTests {
    let cal = newYork()

    /// Every slot of three days, every clock hour an event can start at: whenever she asks how it went, its start
    /// plus the default length is behind the slot.
    @Test func noWentAskBeforeTheEndAtAnySlot() {
        let said = at(2026, 12, 6, 9, 0).timeIntervalSince1970
        var asks = 0
        for startHour in 0..<24 {
            let h12 = startHour % 12 == 0 ? 12 : startHour % 12
            let text = "my shift is on monday at \(h12)\(startHour < 12 ? "am" : "pm")"
            let row = SpeaksFirstSource(key: "k", text: text, eventOn: "2026-12-07", at: said)
            let start = at(2026, 12, 7, startHour, 0)
            for day in [7, 8, 9] {
                for minutes in stride(from: 0, to: 24 * 60, by: 10) {
                    let ring = at(2026, 12, day, minutes / 60, minutes % 60)
                    for kind in [SpeaksFirstKind.morning, .followUp] {
                        guard let p = SpeaksFirstOpening.pick(kind: kind, ring: ring, calendar: cal, dated: [row], open: nil,
                                                              heard: [], asked: []), p.asks else { continue }
                        asks += 1
                        #expect(start.addingTimeInterval(SpeaksFirstOpening.defaultLength) <= ring, "\(text) asked at \(ring)")
                    }
                }
            }
        }
        #expect(asks > 0)
    }

    /// An evening word, or a clock time we cannot read, is taken at its latest (21:00): never asked that evening.
    @Test func anEveningThingIsNeverAskedThatEvening() {
        let said = at(2026, 12, 6, 9, 0).timeIntervalSince1970
        for text in ["got my shift tonight", "evening shift on monday", "my shift is on monday at 7", "late shift monday",
                     "dinner shift monday", "night shift on monday"] {
            let row = SpeaksFirstSource(key: "k", text: text, eventOn: "2026-12-07", at: said)
            for minutes in stride(from: 12 * 60, to: 23 * 60, by: 10) {
                let ring = at(2026, 12, 7, minutes / 60, minutes % 60)
                let p = SpeaksFirstOpening.pick(kind: .followUp, ring: ring, calendar: cal, dated: [row], open: nil, heard: [], asked: [])
                #expect(p == nil || p?.asks == false, "\(text) at \(ring)")
            }
        }
    }

    /// Her memory dated it a day early ("shift tonight" said after midnight): its words win, so the evening of the day
    /// it starts asks nothing, and the morning after does.
    @Test func aRowDatedADayEarlyIsNotAskedBeforeItsWordsEnd() {
        let row = SpeaksFirstSource(key: "k", text: "got my shift tonight", eventOn: "2026-12-06",
                                    at: at(2026, 12, 7, 0, 30).timeIntervalSince1970)
        let evening = SpeaksFirstOpening.pick(kind: .followUp, ring: at(2026, 12, 7, 18, 10), calendar: cal, dated: [row], open: nil,
                                              heard: [], asked: [])
        #expect(evening == nil)
        #expect(!SpeaksFirstOpening.ended(row, by: at(2026, 12, 7, 18, 10), calendar: cal))
        #expect(SpeaksFirstOpening.ended(row, by: at(2026, 12, 8, 7, 10), calendar: cal))
    }

    @Test func theStartAndItsEnd() {
        #expect(SpeaksFirstOpening.startHour("interview at 3pm") == 15)
        #expect(SpeaksFirstOpening.startHour("interview at 10:30am") == 10.5)
        #expect(SpeaksFirstOpening.startHour("gig at 20:30 friday") == 20.5)
        #expect(SpeaksFirstOpening.startHour("dinner tonight") == 21)
        #expect(SpeaksFirstOpening.startHour("exam at 9") == 21)  // not clear: its latest
        #expect(SpeaksFirstOpening.startHour("dentist in the morning") == 9)
        #expect(SpeaksFirstOpening.startHour("dentist appointment") == 12)
        let row = SpeaksFirstSource(key: "k", text: "interview at 3pm monday", eventOn: "2026-12-07", at: at(2026, 12, 5, 9, 0).timeIntervalSince1970)
        #expect(SpeaksFirstOpening.end(of: row, calendar: cal) == at(2026, 12, 7, 17, 0))
    }
}

@Suite("speaks-first round 7: a state held for a span is no event")
struct SpeaksFirstWindowTests {
    let cal = newYork()

    @Test func aWindowedStateGivesNoThing() {
        for row in ["phone on silent until 9 tomorrow", "heating on low till 6 tonight", "laptop in sleep mode until monday",
                    "status set to away until noon tomorrow", "keeping the tv off till friday", "notifications muted until 8 tomorrow",
                    "music on shuffle til midnight", "router left off until tomorrow morning", "alarm paused until monday"] {
            #expect(SpeaksFirstOpening.reading(row, dated: true) == nil, "\(row)")
        }
    }

    @Test func theRealEventBesideItIsStillPicked() {
        let cases: [(String, String)] = [
            ("phone on silent until 9, got my dentist appointment at 10 tomorrow", "dentist appointment"),
            ("heating on low till 6 tonight and i have a job interview tomorrow", "job interview"),
            ("laptop in sleep mode until monday. driving test on monday", "driving test"),
            ("status set to away until noon; got my eye test tomorrow", "eye test"),
        ]
        let said = at(2026, 12, 6, 20, 0).timeIntervalSince1970
        for (text, thing) in cases {
            #expect(SpeaksFirstOpening.cutThing(text, dated: true) == thing, "\(text)")
            let row = SpeaksFirstSource(key: "k", text: text, eventOn: "2026-12-07", at: said)
            let p = SpeaksFirstOpening.pick(kind: .morning, ring: at(2026, 12, 8, 7, 10), calendar: cal, dated: [row], open: nil,
                                            heard: [], asked: [])
            #expect(p?.thing == thing, "\(text) -> \(p?.line ?? "nil")")
        }
    }

    /// An event with its own end time is not a state: still named.
    @Test func anEventWithAnEndIsStillAnEvent() {
        // The window rule leaves an event's own span alone (whether the rest names it is the earlier rounds' read).
        #expect(SpeaksFirstOpening.withoutWindows("my shift is from 2 until 10 on monday") == "my shift is from 2 until 10 on monday")
        #expect(SpeaksFirstOpening.withoutWindows("work from 9 till 5 on friday") == "work from 9 till 5 on friday")
        #expect(SpeaksFirstOpening.cutThing("got my shift on friday until 10pm", dated: true) == "shift")
        #expect(SpeaksFirstOpening.cutThing("I have a job interview on Monday") == "job interview")
    }
}
