// Review 52 (stale morning facts): a morning line written days ahead never quotes that day's weather or events from
// then; the facts go in only within 24 h, are read again when 6 h old, and a line that rang with none speaks the
// fresh day when opened. Fixed clocks (R-024); made-up lines (D-009).
import Foundation
import Testing
@testable import AmikaCore

@Suite("Review 52: her morning line never quotes stale facts")
struct MorningFreshTests {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    func h(_ hours: Double) -> Date { t0.addingTimeInterval(hours * 3600) }

    func morning(_ id: String, rings: Date, factsAt: Date?, filed: Bool = false, greeting: String? = "Morning, sunshine.") -> SpeaksFirstBooking {
        SpeaksFirstBooking(identifier: id, kind: .morning, fireDate: rings, hers: true, text: greeting ?? "Morning.",
                           filed: filed, greeting: greeting, factsAt: factsAt)
    }

    @Test func factsGoInOnlyWithin24HoursOfTheRing() {
        #expect(MorningFresh.addsFacts(ring: h(23), now: t0))
        #expect(MorningFresh.addsFacts(ring: h(24), now: t0))
        #expect(!MorningFresh.addsFacts(ring: h(24.1), now: t0))
        #expect(!MorningFresh.addsFacts(ring: h(72), now: t0))  // written three days ahead: her greeting only
        #expect(!MorningFresh.addsFacts(ring: h(-1), now: t0))  // rung already
    }

    @Test func aLineComingWithin24HoursIsReWrittenAndAgainWhenItsFactsAre6HoursOld() {
        var ledger = SpeaksFirstLedger()
        ledger.book(morning("far", rings: h(72), factsAt: nil), now: t0)          // too far: not yet
        ledger.book(morning("near", rings: h(20), factsAt: nil), now: t0)         // greeting only, now inside 24 h
        ledger.book(morning("fresh", rings: h(10), factsAt: h(-2)), now: t0)      // read 2 h ago: fine
        ledger.book(morning("old", rings: h(8), factsAt: h(-7)), now: t0)         // read 7 h ago: again
        ledger.book(morning("legacy", rings: h(9), factsAt: nil, greeting: nil), now: t0)  // an older build's: no greeting kept
        #expect(MorningFresh.due(ledger, now: t0).map(\.identifier) == ["old", "near"])
        // two days on, the far one has come within 24 h
        #expect(MorningFresh.due(ledger, now: h(50)).map(\.identifier) == ["far"])
    }

    @Test func reWritingChangesTheWordsOfAPendingLineOnly() {
        var ledger = SpeaksFirstLedger()
        ledger.book(morning("m", rings: h(20), factsAt: nil), now: t0)
        let wrote = ledger.rewrote("m", text: "Morning, sunshine. Rain later, 9 to 14°C.", factsAt: t0)
        #expect(wrote)
        #expect(ledger.bookings[0].text.hasSuffix("14°C."))
        #expect(ledger.bookings[0].factsAt == t0)
        #expect(ledger.bookings[0].greeting == "Morning, sunshine.")
        #expect(MorningFresh.due(ledger, now: t0).isEmpty)
        ledger.filed("m")
        let afterFiling = ledger.rewrote("m", text: "x", factsAt: t0)  // filed: her history has it as it rang
        let unknown = ledger.rewrote("none", text: "x", factsAt: t0)
        #expect(!afterFiling && !unknown)
    }

    @Test func aLineThatRangWithNoFreshFactsSpeaksTheDayReadWhenOpened() {
        var ledger = SpeaksFirstLedger()
        ledger.book(morning("bare", rings: h(1), factsAt: nil), now: t0)           // nothing re-wrote it
        ledger.book(morning("stale", rings: h(2), factsAt: h(-30)), now: t0)       // facts from the day before
        ledger.book(morning("ok", rings: h(3), factsAt: h(-1)), now: t0)           // read 4 h before it rang
        ledger.book(morning("filed", rings: h(0.5), factsAt: nil, filed: true), now: t0)
        ledger.book(morning("later", rings: h(30), factsAt: nil), now: t0)         // not rung
        #expect(MorningFresh.staleRung(ledger, now: h(4)).map(\.identifier) == ["bare", "stale"])
    }

    @Test func anOlderLedgerWithoutTheNewFieldsStillReads() throws {
        let old = #"{"identifier":"m","kind":"morning","fireDate":0,"hers":true,"text":"Hi","raw":"","filed":false}"#
        let b = try JSONDecoder().decode(SpeaksFirstBooking.self, from: Data(old.utf8))
        #expect(b.greeting == nil && b.factsAt == nil)
        var ledger = SpeaksFirstLedger()
        ledger.book(b, now: Date(timeIntervalSince1970: -10))
        #expect(MorningFresh.due(ledger, now: Date(timeIntervalSince1970: -10)).isEmpty)  // never re-written from nothing
    }

    @Test("The nightly pass has just read the day: every line within 24 h is due, however fresh its facts")
    func theNightTakesTheFreshOnesToo() {
        var ledger = SpeaksFirstLedger()
        ledger.book(morning("fresh", rings: h(10), factsAt: h(-2)), now: t0)
        ledger.book(morning("now", rings: h(11), factsAt: t0), now: t0)
        ledger.book(morning("far", rings: h(72), factsAt: h(-2)), now: t0)
        #expect(MorningFresh.due(ledger, now: t0).isEmpty)
        #expect(MorningFresh.due(ledger, now: t0, olderThan: 0).map(\.identifier) == ["fresh", "now"])
    }
}
