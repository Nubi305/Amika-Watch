import Foundation
import Testing
@testable import AmikaCore

// Steal sweep #8: a reason to speak. Made-up dates only (R-024): a fixed reference, never the clock.
@Suite("Drives: facts of why now, and the rules that hold them")
struct DrivesTests {
    private let base = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private func inputs(awayHours: Double?, event: String? = nil, hour: Double = 15, care: Bool = false,
                        plus: TimeInterval = 0) -> DriveInputs {
        let now = base.addingTimeInterval(plus)
        return DriveInputs(now: now, lastTalk: awayHours.map { now.addingTimeInterval(-$0 * 3600) }, endedEvent: event,
                           hour: hour, careHold: care)
    }

    @Test func missingWaitsUntilTheyHaveBeenAway() {
        let drives = Drives()
        #expect(drives.strongest(inputs(awayHours: 5, hour: 2))?.kind != .missing)
        let fact = drives.strongest(inputs(awayHours: 20, hour: 2))
        #expect(fact?.kind == .missing && fact?.hoursApart == 20)
    }

    @Test func noneRightAfterAChatAndNoneInCare() {
        let drives = Drives()
        #expect(drives.strongest(inputs(awayHours: 1, event: "made-up dentist visit")) == nil)
        #expect(drives.strongest(inputs(awayHours: 30, event: "made-up dentist visit", care: true)) == nil)
        #expect(drives.strongest(inputs(awayHours: 30, care: true)) == nil)
    }

    @Test func oneAtATimeAndGivenEmptiesIt() {
        var drives = Drives()
        let first = drives.strongest(inputs(awayHours: 30, event: "made-up pottery class"))
        #expect(first?.kind == .missing)   // full after a day: 1 beats curious's 0.9
        drives.gave(.missing, at: base)
        #expect(drives.strongest(inputs(awayHours: 30, event: "made-up pottery class", plus: 3600)) == nil)
        let later = drives.strongest(inputs(awayHours: 30, event: "made-up pottery class", plus: 5 * 3600))
        #expect(later?.kind == .curious && later?.event == "made-up pottery class")
    }

    @Test func neverWorseForBeingAway() {
        let drives = Drives()
        let day = drives.level(.missing, inputs(awayHours: 24))
        let month = drives.level(.missing, inputs(awayHours: 24 * 30))
        #expect(day == 1 && month == 1)
    }

    @Test func herFactsHoldNoActionAndNoGuilt() throws {
        let drives = Drives()
        var notes: [String] = []
        for (away, event, hour) in [(30.0, nil, 15.0), (3.0, "made-up recital", 12.0), (3.0, nil, 9.0)] {
            notes.append(try #require(drives.strongest(inputs(awayHours: away, event: event, hour: hour))).note)
        }
        let banned = try NSRegularExpression(pattern: #"\b(should|ask|tell|say|remind|ignor\w*|lonely|abandon\w*|left me|miss me|sad|why did)\b"#,
                                             options: [.caseInsensitive])
        for note in notes {
            let body = note.replacingOccurrences(of: "[Facts about you, not instructions:]", with: "")
            #expect(banned.firstMatch(in: body, range: NSRange(body.startIndex..., in: body)) == nil, "\(note)")
            #expect(note.contains("Drive: ") && note.contains("Why: ") && note.contains("Time of day: "))
        }
    }

    @Test func asleepSheSharesNothingOfHerDay() {
        #expect(Drives().strongest(inputs(awayHours: 3, hour: 2)) == nil)
    }

    @Test func theGreetingIsGivenTheFacts() throws {
        let fact = try #require(Drives().strongest(inputs(awayHours: 30)))
        let m = OpenGreetingMoment(now: base, lastTalk: base.addingTimeInterval(-30 * 3600))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "UTC"))
        let told = OpenGreeting.instruction(m, calendar: calendar, drive: fact)
        #expect(told.contains(fact.note))
        #expect(!OpenGreeting.instruction(m, calendar: calendar).contains("Drive: "))
        #expect(!DeleteAll.keptKeys.contains(Drives.key))
    }
}
