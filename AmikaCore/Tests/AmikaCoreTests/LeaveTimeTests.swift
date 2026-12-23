import Foundation
import Testing
@testable import AmikaCore

// docs/briefs/remind-me.md item 3: leave-time nudges, with a fake ETA source. Fixed clock (R-024), made-up events (D-009).
// The live ETA (MapKit) is not measured without a device.

private let ny = TimeZone(identifier: "America/New_York")!
private func at(_ iso: String) -> Date { ISO8601DateFormatter().date(from: iso)! }
private let now = at("2026-12-03T13:00:00-05:00")

private final class FakeETA: LeaveTimeETA, @unchecked Sendable {
    var minutes: [String: Double]
    private(set) var asked: [String] = []
    init(_ minutes: [String: Double]) { self.minutes = minutes }
    func seconds(to address: String, arrivingBy arrival: Date) async -> TimeInterval? {
        asked.append(address)
        return minutes[address].map { $0 * 60 }
    }
}

private func dentist(_ iso: String = "2026-12-03T15:00:00-05:00", address: String? = "1 Made-up St") -> CalendarEvent {
    CalendarEvent(title: "dentist", start: at(iso), location: address)
}

struct LeaveTimeTests {
    @Test func oneNudgeAtTravelTimePlusTen() async throws {
        let eta = FakeETA(["1 Made-up St": 25])
        let plan = await LeaveTime.plan(events: [dentist()], booked: [], now: now, eta: eta)
        let n = try #require(plan.book.first)
        #expect(plan.book.count == 1 && plan.cancel.isEmpty && plan.kept == plan.book)
        #expect(n.fireAt == at("2026-12-03T14:25:00-05:00"))  // 15:00 - 25 min - 10 min
        #expect(LeaveTime.line(n, timeZone: ny) == "Leave in 10 to be at \"dentist\" by 3.")
        #expect(LeaveTime.line(n, timeZone: ny, hideWords: true) == "Leave in 10 to be there by 3.")
        #expect(n.identifier.hasPrefix(ReminderPlan.prefix) && !n.identifier.contains("dentist"))
        let note = LeaveTime.notification(n, timeZone: ny)
        #expect(note.title == "Amika" && note.interruption == .timeSensitive && note.fireDate == n.fireAt)
        #expect(note.body == "Leave in 10 to be at \"dentist\" by 3." && note.identifier == n.identifier)
    }

    // Review 52, MUST 2 (ruling D-65701): both sides of a care episode.
    @Test func inACareEpisodeNoNudgeIsBookedAndThoseBookedAreWithdrawn() async throws {
        let eta = FakeETA(["1 Made-up St": 25])
        let before = await LeaveTime.plan(events: [dentist()], booked: [], now: now, eta: eta, care: false)
        let n = try #require(before.book.first)  // outside care: booked as ever
        let care = await LeaveTime.plan(events: [dentist()], booked: before.kept, now: now, eta: eta, care: true)
        #expect(care.book.isEmpty && care.kept.isEmpty)
        #expect(care.cancel == [n.identifier])
        #expect(eta.asked == ["1 Made-up St"])  // Maps was asked nothing in care
        // the episode over: it is planned again from nothing kept
        let after = await LeaveTime.plan(events: [dentist()], booked: care.kept, now: now, eta: eta, care: false)
        #expect(after.book.map(\.identifier) == [n.identifier])
        // one that already rang is not "withdrawn"
        let rang = LeaveNudge(key: n.key, title: n.title, address: n.address, start: n.start, fireAt: now.addingTimeInterval(-60), rechecked: false)
        #expect(LeaveTime.inCare(booked: [rang], now: now).cancel.isEmpty)
    }

    @Test func onlyTimedEventsWithAnAddressWithinThreeHours() async {
        let eta = FakeETA(["1 Made-up St": 10, "Hall": 10])
        let events = [dentist(address: nil), dentist(address: "  "),
                      CalendarEvent(title: "Made-up fair", start: at("2026-12-03T00:00:00-05:00"), location: "Hall", isAllDay: true),
                      dentist("2026-12-03T16:30:01-05:00"),  // past 3 h
                      dentist("2026-12-03T12:30:00-05:00")]  // already begun
        let plan = await LeaveTime.plan(events: events, booked: [], now: now, eta: eta)
        #expect(plan.book.isEmpty)
        #expect(eta.asked.isEmpty)  // nothing asked of Maps for them
    }

    @Test func tooLateOrNoETAGivesNoNudge() async {
        let late = await LeaveTime.plan(events: [dentist()], booked: [], now: now, eta: FakeETA(["1 Made-up St": 115]))
        #expect(late.book.isEmpty)  // they'd have to leave at 12:55: no nag
        let none = await LeaveTime.plan(events: [dentist()], booked: [], now: now, eta: FakeETA([:]))
        #expect(none.book.isEmpty)
    }

    @Test func itIsRecheckedOnceThirtyMinutesBefore() async throws {
        let eta = FakeETA(["1 Made-up St": 25])
        let first = try #require(await LeaveTime.plan(events: [dentist()], booked: [], now: now, eta: eta).book.first)
        // 13:30: not yet in the half hour before 14:25: kept, not asked again
        let early = await LeaveTime.plan(events: [dentist()], booked: [first], now: at("2026-12-03T13:30:00-05:00"), eta: eta)
        #expect(early.book.isEmpty && early.kept == [first] && eta.asked.count == 1)
        // 14:00: the traffic is worse (40 min): moved to 14:10, marked rechecked
        eta.minutes["1 Made-up St"] = 40
        let check = await LeaveTime.plan(events: [dentist()], booked: [first], now: at("2026-12-03T14:00:00-05:00"), eta: eta)
        let again = try #require(check.book.first)
        #expect(again.fireAt == at("2026-12-03T14:10:00-05:00") && again.rechecked && again.identifier == first.identifier)
        // once only
        let after = await LeaveTime.plan(events: [dentist()], booked: [again], now: at("2026-12-03T14:05:00-05:00"), eta: eta)
        #expect(after.book.isEmpty && after.kept == [again] && eta.asked.count == 2)
    }

    @Test func aRecheckThatIsTooLateWithdrawsIt() async throws {
        let eta = FakeETA(["1 Made-up St": 25])
        let first = try #require(await LeaveTime.plan(events: [dentist()], booked: [], now: now, eta: eta).book.first)
        eta.minutes["1 Made-up St"] = 60
        let check = await LeaveTime.plan(events: [dentist()], booked: [first], now: at("2026-12-03T14:00:00-05:00"), eta: eta)
        #expect(check.book.isEmpty && check.cancel == [first.identifier] && check.kept.isEmpty)
    }

    @Test func aGoneOrMovedEventIsWithdrawnOrRebooked() async throws {
        let eta = FakeETA(["1 Made-up St": 25, "2 Other Rd": 5])
        let first = try #require(await LeaveTime.plan(events: [dentist()], booked: [], now: now, eta: eta).book.first)
        let gone = await LeaveTime.plan(events: [], booked: [first], now: now, eta: eta)
        #expect(gone.cancel == [first.identifier] && gone.book.isEmpty)
        let moved = await LeaveTime.plan(events: [dentist(address: "2 Other Rd")], booked: [first], now: now, eta: eta)
        #expect(moved.cancel.isEmpty && moved.book.first?.fireAt == at("2026-12-03T14:45:00-05:00"))
    }
}
