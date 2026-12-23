import Foundation
import Testing
@testable import AmikaCore

/// docs/briefs/ship-fix.md 10: Home's Morning card is of the morning and tells the clock's time.
@Suite("ship-fix 10: the Morning card goes at noon and never tells an old time")
struct MorningCardTests {
    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = BrainMemoryStoreTests.zone
        return c
    }
    /// Mon 2026-11-16 in New York (made up), at `hour`:`minute`.
    static func at(_ hour: Int, _ minute: Int = 0) -> Date {
        Date(timeIntervalSince1970: BrainMemoryStoreTests.monday + Double(hour * 3600 + minute * 60))
    }
    /// Quiet hours end at 8: the morning window is 8 to 12.
    static var settings: AmikaSettings {
        var s = AmikaSettings()
        s.quietHours = QuietHours(enabled: true, start: ClockTime(hour: 23, minute: 0), end: ClockTime(hour: 8, minute: 0))
        return s
    }

    @Test("Shown in the morning window; not before it without her line; with her line from the day's start")
    func inTheMorning() {
        #expect(MorningCard.shows(now: Self.at(8, 5), calendar: Self.calendar, settings: Self.settings, hasHerLine: false))
        #expect(MorningCard.shows(now: Self.at(11, 10), calendar: Self.calendar, settings: Self.settings, hasHerLine: false))
        #expect(!MorningCard.shows(now: Self.at(6, 30), calendar: Self.calendar, settings: Self.settings, hasHerLine: false))
        #expect(MorningCard.shows(now: Self.at(6, 30), calendar: Self.calendar, settings: Self.settings, hasHerLine: true))
    }

    @Test("From noon on there is no Morning card, her line or not, late quiet hours or not", arguments: [12, 13, 17, 23])
    func notAfterNoon(hour: Int) {
        var late = Self.settings
        late.quietHours.end = ClockTime(hour: 10, minute: 0)  // its window would run to 14
        for settings in [Self.settings, late] {
            #expect(!MorningCard.shows(now: Self.at(hour), calendar: Self.calendar, settings: settings, hasHerLine: false))
            #expect(!MorningCard.shows(now: Self.at(hour), calendar: Self.calendar, settings: settings, hasHerLine: true))
        }
        #expect(MorningCard.shows(now: Self.at(11, 59), calendar: Self.calendar, settings: late, hasHerLine: false))
    }

    @Test("The card's words are of the time it is asked for: 11 at ten past eleven, not the 8 it was first drawn at")
    func theWordsFollowTheClock() {
        let clock = HourClock.twelve
        let early = MorningLocal.text(now: Self.at(8, 5), calendar: Self.calendar, clock: clock, settings: Self.settings,
                                      herLine: nil, sleepMinutes: nil, events: [])
        let later = MorningLocal.text(now: Self.at(11, 10), calendar: Self.calendar, clock: clock, settings: Self.settings,
                                      herLine: nil, sleepMinutes: nil, events: [])
        #expect(early.hasPrefix("Good morning. It's 8"))
        #expect(later.hasPrefix("Good morning. It's 11"))
    }

    @Test("Home hands the card the clock's time and renews it; the card makes no time of its own")
    func glue() throws {
        let card = try AppReviewRound5FixTests.source("AmikaPhone/Interaction/HeartRelay.swift")
        let start = try #require(card.range(of: "struct MorningHomeCard: View {"))
        let body = card[start.lowerBound...].prefix(2200)
        #expect(body.contains("var now = Date()"))
        #expect(!body.contains("let now = Date()"), "not a time made when the card was last drawn")
        #expect(body.contains("let shows = MorningCard.shows(now: now, calendar: .current, settings: model.settings, hasHerLine: herLine != nil)"))
        #expect(body.contains("Text(MorningLocal.text(now: now, calendar: .current"))
        let home = try AppReviewRound5FixTests.source("AmikaPhone/Views/PhoneViews.swift")
        #expect(home.contains("MorningHomeCard(model: model, now: clock)"))
        #expect(home.contains("private let clockTick = Timer.publish(every: MorningCard.asksEvery, on: .main, in: .common).autoconnect()"))
        #expect(home.contains(".onReceive(clockTick) { clock = $0 }"))
        #expect(home.contains(".onChange(of: scenePhase) { _, phase in if phase == .active { clock = Date() } }"))
        #expect(MorningCard.asksEvery <= 60)
    }
}
