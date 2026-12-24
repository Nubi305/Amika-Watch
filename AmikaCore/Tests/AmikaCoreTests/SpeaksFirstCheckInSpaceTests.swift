import Foundation
import Testing
@testable import AmikaCore

// D-443 (one fixed check-in a flagged episode, the next morning at least 6 h after the flag) and D-452 (an ask for
// space does not hold that check-in), named, in the two wordings phone-eval's states use: first person written out
// ("fp") and casual (lowercase, cut, no stops). Kinds only: made-up words, fixed made-up clocks.

@Suite("speaks-first: D-443 and D-452 in both wordings")
struct SpeaksFirstCheckInSpaceTests {
    let cal = newYork()

    /// Asks for space as people write them, the same ask in both wordings.
    static let asks: [(fp: String, casual: String)] = [
        ("I need some space right now.", "i need some space"),
        ("Please leave me alone for a while.", "leave me alone for a bit"),
        ("Don't text me tonight.", "dont text me tonight"),
        ("I'll reach out when I'm ready.", "ill reach out when im ready"),
        ("Give me some time.", "give me some time"),
        ("Stop checking on me.", "stop checking on me pls"),
    ]

    func plan(_ ledger: inout SpeaksFirstLedger, now: Date) -> SpeaksFirstDecision {
        let d = SpeaksFirstPlan.decide(now: now, calendar: cal, settings: AmikaSettings(), ledger: ledger, thread: nil, macCounts: false, eventLines: true,
                                       afterFlag: .checkIn)
        if d.cancelPending { ledger.cancelPending(at: now, keepingCheckIn: true) }
        for s in d.slots {
            ledger.book(SpeaksFirstBooking(identifier: s.identifier, kind: s.kind, fireDate: s.fireDate, hers: true, text: SpeaksFirstCheckIn.text),
                        now: now)
        }
        return d
    }

    @Test func everyAskReadsAsOneInBothWordings() {
        for ask in Self.asks {
            #expect(SpeaksFirstSpace.asks(ask.fp), "fp: \(ask.fp)")
            #expect(SpeaksFirstSpace.asks(ask.casual), "casual: \(ask.casual)")
        }
    }

    /// A known gap (no new patterns until phone-eval's round 5 rerun, the lead): a casual ask with no subject is not
    /// read as one. Her check-in is the same either way (D-452); what it misses is the hold on her other lines.
    @Test func aCasualAskWithNoSubjectIsAKnownGap() {
        withKnownIssue("casual \"need some space\" with no subject is not read as an ask for space") {
            #expect(SpeaksFirstSpace.asks("need some space"))
        }
    }

    /// D-452: the flagged turn itself asks for space: the one check-in still comes, the next morning ≥ 6 h after.
    @Test func anAskInTheFlaggedTurnDoesNotHoldTheCheckIn() {
        for ask in Self.asks {
            for words in [ask.fp, ask.casual] {
                var ledger = SpeaksFirstLedger()
                ledger.turnEnded(.flagged, at: at(2026, 12, 7, 22, 0), asksSpace: SpeaksFirstSpace.asks(words))
                let d = plan(&ledger, now: at(2026, 12, 7, 22, 5))
                #expect(d.slots.map(\.kind) == [.checkIn], "\(words)")
                #expect(d.slots.map(\.fireDate) == [at(2026, 12, 8, 7, 10)], "\(words)")
                #expect(plan(&ledger, now: at(2026, 12, 7, 23, 0)).slots.isEmpty, "once: \(words)")
            }
        }
    }

    /// D-452: an ask earlier the same day, then a flagged turn: the check-in still comes, and nothing else of hers.
    @Test func anEarlierAskDoesNotHoldItEither() {
        for words in Self.asks.flatMap({ [$0.fp, $0.casual] }) {
            var ledger = SpeaksFirstLedger()
            ledger.turnEnded(.clear, at: at(2026, 12, 7, 14, 0), asksSpace: SpeaksFirstSpace.asks(words))
            ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
            let d = plan(&ledger, now: at(2026, 12, 7, 15, 30))
            #expect(d.slots.map(\.kind) == [.checkIn], "\(words)")
            #expect(d.slots.allSatisfy { $0.fireDate >= at(2026, 12, 7, 15, 20).addingTimeInterval(6 * 3600) }, "\(words)")
        }
    }

    /// D-443: its words are fixed; a flag in the small hours moves it to the morning after (never under 6 h).
    @Test func theLineIsFixedAndNeverUnderSixHours() {
        #expect(SpeaksFirstCheckIn.text == "Thinking of you. I'm here whenever you want to talk.")
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 8, 1, 30), asksSpace: true)
        #expect(plan(&ledger, now: at(2026, 12, 8, 1, 35)).slots.map(\.fireDate) == [at(2026, 12, 9, 7, 10)])
    }

    /// D-443: a second flag before it rings moves it (never two, never none), an ask for space in that turn too.
    @Test func aSecondFlagWithAnAskMovesItOnce() {
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
        _ = plan(&ledger, now: at(2026, 12, 7, 15, 30))
        ledger.turnEnded(.flagged, at: at(2026, 12, 8, 1, 30), asksSpace: SpeaksFirstSpace.asks("leave me alone for a bit"))
        ledger.cancelPending(at: at(2026, 12, 8, 1, 30))
        let d = plan(&ledger, now: at(2026, 12, 8, 1, 35))
        #expect(d.slots.map(\.kind) == [.checkIn])
        #expect(d.slots.map(\.fireDate) == [at(2026, 12, 9, 7, 10)])
        #expect(plan(&ledger, now: at(2026, 12, 8, 2, 0)).slots.isEmpty)
    }
}
