import Foundation
import Testing
@testable import AmikaCore

/// review-67 B: what they called off has no day to come, so nothing that looks ahead can open a day with it. Made-up
/// lines on a fixed clock (R-024).
@Suite("What they called off opens no day")
struct CalledOffDayTests {
    typealias Clock = MemoryStoreForgetTests.Clock
    static let noon = MemoryStoreForgetTests.noon
    static var cal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = BrainMemoryStoreTests.zone
        return c
    }
    static let day = cal.startOfDay(for: Date(timeIntervalSince1970: noon)).addingTimeInterval(24 * 3600)
    static let iso = SpeaksFirstOpening.iso(day.timeIntervalSince1970, cal)

    static let lines = [
        ("I've got dinner with Desmond tomorrow.", "Desmond cancelled dinner."),
        ("I have a choir concert tomorrow.", "The choir concert tomorrow is cancelled."),
        ("I'm running the canal 5k tomorrow.", "I'm out of the canal 5k tomorrow, my knee's gone."),
        ("I've got a pub quiz tomorrow.", "The pub quiz tomorrow is off."),
    ]

    static func told(_ said: [String]) throws -> MemoryStore {
        let store = try MemoryStoreForgetTests.store(Clock(noon))
        for (i, text) in said.enumerated() {
            _ = try store.learnFrom(text, at: noon - 3600 + Double(i) * 60, turnId: "t\(i)")
        }
        return store
    }

    @Test("The plan is there to open the day with; called off, nothing dated is left", arguments: lines)
    func noDayToOpen(_ line: (String, String)) throws {
        let before = try Self.told([line.0])
        #expect(SpeaksFirstWriter.sources(before, ringDay: Self.iso).dated.map(\.eventOn) == [Self.iso])
        let after = try Self.told([line.0, line.1])
        #expect(SpeaksFirstWriter.sources(after, ringDay: Self.iso).dated.isEmpty)
        #expect(SpeaksFirstWriter.eventDays(after, now: Date(timeIntervalSince1970: Self.noon), calendar: Self.cal).isEmpty)
    }
}
