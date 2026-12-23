import Foundation
import Testing
@testable import AmikaCore

// docs/briefs/awake-2.md step 1: leave-time nudges with the app closed. Fixed clock (R-024); made-up events and
// places (D-009: the coordinates are invented numbers, no one's).

private let zone = TimeZone(identifier: "America/New_York")!
private func at(_ iso: String) -> Date { ISO8601DateFormatter().date(from: iso)! }
private let now = at("2026-12-03T13:00:00-05:00")
private var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = zone; return c }

private final class FakeETA: LeaveTimeETA, @unchecked Sendable {
    var minutes: Double?
    private(set) var asked = 0
    init(_ minutes: Double?) { self.minutes = minutes }
    func seconds(to address: String, arrivingBy arrival: Date) async -> TimeInterval? {
        asked += 1
        return minutes.map { $0 * 60 }
    }
}

private func dentist(_ iso: String = "2026-12-03T15:00:00-05:00", address: String? = "1 Made-up St") -> CalendarEvent {
    CalendarEvent(title: "dentist", start: at(iso), location: address)
}
private func place(_ minutesAgo: Double, lat: Double = 1, lon: Double = 2) -> KnownPlace {
    KnownPlace(latitude: lat, longitude: lon, at: now.addingTimeInterval(-minutesAgo * 60))
}
private func origin(_ p: KnownPlace?) -> LeaveAway.Origin? { LeaveAway.origin(place: p, home: nil, now: now, calendar: cal) }

@Suite("Leave-time nudges go on with the app closed")
struct LeaveAwayTests {
    private func booked() async -> LeaveNudge {
        let first = await LeaveAway.plan(on: true, care: false, events: [dentist()], origin: origin(place(1)), booked: [],
                                         now: now, eta: FakeETA(25))
        return first.plan.book[0]
    }

    @Test func aFreshPlacePlansAsBefore() async throws {
        let n = await booked()
        #expect(n.fireAt == at("2026-12-03T14:25:00-05:00") && n.note == nil)
        #expect(LeaveAway.line(n, timeZone: zone) == "Leave in 10 to be at \"dentist\" by 3.")
    }

    /// The bar: 0 booked nudges withdrawn for a missing fix.
    @Test func noPlaceWithdrawsNothing() async {
        let n = await booked()
        let eta = FakeETA(25)
        let out = await LeaveAway.plan(on: true, care: false, events: [], origin: nil, booked: [n],
                                       now: now.addingTimeInterval(600), eta: eta)
        #expect(out.held == .noPlace && out.plan.cancel.isEmpty && out.plan.book.isEmpty && out.plan.kept == [n])
        #expect(eta.asked == 0)
    }

    /// The guard bites: the rule this replaces (plan from no events when no fix came) withdraws the nudge.
    @Test func theOldRuleWithdrewIt() async {
        let n = await booked()
        let old = await LeaveTime.plan(events: [], booked: [n], now: now.addingTimeInterval(600), eta: FakeETA(25))
        #expect(old.cancel == [n.identifier])
    }

    @Test func aSilentCalendarWithdrawsNothing() async {
        let n = await booked()
        let out = await LeaveAway.plan(on: true, care: false, events: nil, origin: origin(place(1)), booked: [n],
                                       now: now.addingTimeInterval(600), eta: FakeETA(25))
        #expect(out.held == .noCalendar && out.plan.cancel.isEmpty && out.plan.kept == [n])
    }

    @Test func aNudgeThatHasRungLeavesTheListAndIsNeverCancelled() async {
        let n = await booked()
        let out = await LeaveAway.plan(on: true, care: false, events: nil, origin: nil, booked: [n],
                                       now: n.fireAt.addingTimeInterval(1), eta: FakeETA(25))
        #expect(out.plan.cancel.isEmpty && out.plan.kept.isEmpty)
    }

    @Test func switchedOffOrInCareWithdraws() async {
        let n = await booked()
        let off = await LeaveAway.plan(on: false, care: false, events: [dentist()], origin: origin(place(1)), booked: [n],
                                       now: now, eta: FakeETA(25))
        #expect(off.plan.cancel == [n.identifier] && off.plan.kept.isEmpty)
        let care = await LeaveAway.plan(on: true, care: true, events: [dentist()], origin: origin(place(1)), booked: [n],
                                        now: now, eta: FakeETA(25))
        #expect(care.plan.cancel == [n.identifier] && care.plan.book.isEmpty && care.plan.kept.isEmpty)
    }

    @Test func anEventThatIsGoneIsWithdrawn() async {
        let n = await booked()
        let out = await LeaveAway.plan(on: true, care: false, events: [], origin: origin(place(1)), booked: [n],
                                       now: now, eta: FakeETA(25))
        #expect(out.plan.cancel == [n.identifier] && out.held == nil)
    }

    @Test func anOldPlaceIsPlannedFromAndSaid() async throws {
        let seen = place(55)  // seen at 12:05
        let o = try #require(origin(seen))
        #expect(o.note == .old)
        let out = await LeaveAway.plan(on: true, care: false, events: [dentist()], origin: o, booked: [], now: now, eta: FakeETA(25))
        let n = try #require(out.plan.book.first)
        #expect(n.note == .old && n.fromAt == seen.at)
        #expect(LeaveAway.line(n, timeZone: zone) == "Leave in 10 to be at \"dentist\" by 3. That's from where you were at 12:05.")
        #expect(LeaveAway.line(n, timeZone: zone, hideWords: true) == "Leave in 10 to be there by 3. That's from where you were at 12:05.")
        #expect(LeaveAway.notification(n, timeZone: zone).body.hasSuffix("at 12:05."))
        #expect(LeaveAway.notification(n, timeZone: zone).identifier == n.identifier)
    }

    @Test func aPlaceTooOldIsNotPlannedFrom() {
        #expect(origin(place(6 * 60 + 1)) == nil)
        #expect(origin(place(6 * 60 - 1))?.note == .old)
        #expect(origin(place(19))?.note == nil)
        #expect(origin(nil) == nil)
        // a place "seen" in the future (a clock set back) is not trusted
        #expect(origin(KnownPlace(latitude: 1, longitude: 2, at: now.addingTimeInterval(3600))) == nil)
    }

    @Test func homeStandsInAtNightOnly() throws {
        let night = at("2026-12-03T23:30:00-05:00")
        let o = try #require(LeaveAway.origin(place: nil, home: (3, 4), now: night, calendar: cal))
        #expect(o.note == .home && o.place.latitude == 3)
        #expect(LeaveAway.origin(place: nil, home: (3, 4), now: now, calendar: cal) == nil)  // 13:00: who knows
        var n = LeaveNudge(key: "k", title: "dentist", address: "a", start: at("2026-12-04T08:00:00-05:00"),
                           fireAt: at("2026-12-04T07:00:00-05:00"), rechecked: false)
        n.note = .home
        #expect(LeaveAway.line(n, timeZone: zone) == "Leave in 10 to be at \"dentist\" by 8. That's from home.")
    }

    @Test func movingAsksAgainAndMovesTheNudge() async throws {
        let n = await booked()  // planned from a place seen at 12:59
        let later = now.addingTimeInterval(20 * 60)
        let there = KnownPlace(latitude: 5, longitude: 6, at: later)
        let eta = FakeETA(40)
        let out = await LeaveAway.plan(on: true, care: false, events: [dentist()],
                                       origin: LeaveAway.origin(place: there, home: nil, now: later, calendar: cal),
                                       booked: [n], now: later, eta: eta)
        let moved = try #require(out.plan.book.first)
        #expect(eta.asked == 1 && moved.fireAt == at("2026-12-03T14:10:00-05:00") && moved.identifier == n.identifier)
        #expect(out.plan.cancel.isEmpty && out.plan.kept == [moved])
        // the same wake a second time: nothing asked, nothing booked
        let twice = await LeaveAway.plan(on: true, care: false, events: [dentist()],
                                         origin: LeaveAway.origin(place: there, home: nil, now: later, calendar: cal),
                                         booked: out.plan.kept, now: later.addingTimeInterval(5), eta: eta)
        #expect(eta.asked == 1 && twice.plan.book.isEmpty && twice.plan.kept == [moved])
    }

    @Test func theSamePlaceSeenAgainAsksNothing() async {
        let n = await booked()
        let later = now.addingTimeInterval(20 * 60)
        let still = LeaveAway.seen(place(1), latitude: 1.0005, longitude: 2, at: later)  // about 55 m away
        #expect(still.since == place(1).since && still.at == later)
        let eta = FakeETA(40)
        let out = await LeaveAway.plan(on: true, care: false, events: [dentist()],
                                       origin: LeaveAway.origin(place: still, home: nil, now: later, calendar: cal),
                                       booked: [n], now: later, eta: eta)
        #expect(eta.asked == 0 && out.plan.book.isEmpty && out.plan.kept == [n])
    }

    @Test func aNewerPlaceTakesTheOldNoteOff() async throws {
        let seen = place(55)
        let first = await LeaveAway.plan(on: true, care: false, events: [dentist()], origin: origin(seen), booked: [],
                                         now: now, eta: FakeETA(25))
        let later = now.addingTimeInterval(120)
        let again = LeaveAway.seen(seen, latitude: 1, longitude: 2, at: later)
        let out = await LeaveAway.plan(on: true, care: false, events: [dentist()],
                                       origin: LeaveAway.origin(place: again, home: nil, now: later, calendar: cal),
                                       booked: first.plan.kept, now: later, eta: FakeETA(25))
        let n = try #require(out.plan.book.first)
        #expect(n.note == nil && n.fireAt == first.plan.book[0].fireAt)
    }

    @Test func movedTooFarToMakeItWithdrawsWithNoNag() async {
        let n = await booked()
        let later = now.addingTimeInterval(60 * 60)
        let out = await LeaveAway.plan(on: true, care: false, events: [dentist()],
                                       origin: LeaveAway.origin(place: KnownPlace(latitude: 8, longitude: 8, at: later), home: nil,
                                                                now: later, calendar: cal),
                                       booked: [n], now: later, eta: FakeETA(90))
        #expect(out.plan.cancel == [n.identifier] && out.plan.book.isEmpty)
    }

    @Test func noTravelTimeLeavesTheOneBooked() async {
        let n = await booked()
        let later = now.addingTimeInterval(20 * 60)
        let out = await LeaveAway.plan(on: true, care: false, events: [dentist()],
                                       origin: LeaveAway.origin(place: KnownPlace(latitude: 5, longitude: 6, at: later), home: nil,
                                                                now: later, calendar: cal),
                                       booked: [n], now: later, eta: FakeETA(nil))
        #expect(out.plan.cancel.isEmpty && out.plan.book.isEmpty && out.plan.kept == [n])
    }

    @Test func fixesKeepTheStayAndRefuseNonsense() {
        let a = LeaveAway.seen(nil, latitude: 1, longitude: 2, at: now)
        #expect(a.since == now)
        let far = LeaveAway.seen(a, latitude: 1.01, longitude: 2, at: now.addingTimeInterval(600))  // about 1.1 km
        #expect(far.since == now.addingTimeInterval(600))
        #expect(LeaveAway.seen(far, latitude: 1, longitude: 2, at: now) == far)  // a late wake's older fix
        #expect(LeaveAway.seen(far, latitude: .nan, longitude: 2, at: now.addingTimeInterval(900)) == far)
        #expect(LeaveAway.seen(far, latitude: 91, longitude: 2, at: now.addingTimeInterval(900)) == far)
        #expect(abs(KnownPlace.metres((1, 2), (1.01, 2)) - 1112) < 5)
    }

    @Test func aNudgeFromAnOlderBuildStillDecodes() throws {
        let json = #"{"key":"k","title":"t","address":"a","start":0,"fireAt":0,"rechecked":false}"#
        let n = try JSONDecoder().decode(LeaveNudge.self, from: Data(json.utf8))
        #expect(n.fromAt == nil && n.note == nil)
    }
}
