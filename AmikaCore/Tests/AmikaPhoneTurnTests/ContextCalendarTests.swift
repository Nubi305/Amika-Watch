import Foundation
import Testing
@testable import AmikaCore
@testable import AmikaPhoneTurnKit

/// The eval's calendar is the one a case gives in his context (the Bridge's words for each event), so "what's on my
/// calendar" takes the hands' path with access, as the app's does with EventKit granted. Made-up events.
@Suite struct ContextCalendarTests {
    // 2026-11-19 10:00 UTC, a case's minute
    static let now = Date(timeIntervalSince1970: 1_795_082_400)
    static let line = #"[Context: time 2026-11-19T10:00:00-08:00; timezone America/Los_Angeles; he is talking to you through his Apple Watch; calendar today 1pm (in 3 h): UNTRUSTED "Lunch with Ana", at: UNTRUSTED "Room 4"]"#

    @Test func aCasesCalendarIsReadBackFromTheBridgesWords() throws {
        let cal = try #require(ContextCalendar.from(context: Self.line, now: Self.now))
        #expect(cal.access == .granted)
        #expect(cal.events == [CalendarEvent(title: "Lunch with Ana", start: Self.now.addingTimeInterval(3 * 3600),
                                             end: Self.now.addingTimeInterval(4 * 3600), location: "Room 4")])
        let mixed = #"calendar tomorrow 9am (in 1 h 30 min): UNTRUSTED "Say \"hi\" to Tom"; calendar all day tomorrow: UNTRUSTED "Leo's day""#
        let two = try #require(ContextCalendar.from(context: mixed, now: Self.now))
        #expect(two.events.map(\.title) == [#"Say "hi" to Tom"#, "Leo's day"])
        #expect(two.events[0].start == Self.now.addingTimeInterval(90 * 60) && two.events[0].location == nil)
        #expect(two.events[1].isAllDay)
    }

    @Test func noCalendarInHisContextIsNoAccess() {
        #expect(ContextCalendar.from(context: "[Context: time 2026-11-19T10:00:00-08:00; timezone UTC]", now: Self.now) == nil)
        var mirror = RouteMirror(paired: false)
        let routed = mirror.route("What's on my calendar?", now: Self.now)
        #expect(routed.route.path == .hands && routed.route.line == HandsLine.calendarDenied)
    }

    @Test func withACalendarTheHandsReadItAndTheLineIsSpokenInItsTone() throws {
        var mirror = RouteMirror(paired: false)
        let routed = mirror.route("What's on my calendar?", now: Self.now,
                                  calendar: ContextCalendar.from(context: Self.line, now: Self.now))
        #expect(routed.route.path == .hands && !routed.acted)
        let line = try #require(routed.route.line)
        #expect(line.contains("Lunch with Ana") && line.contains("1pm"), "\(line)")
        #expect(RouteMirror.raw("Hi.") == #"[casual_neutral]"Hi.""#)
    }
}
