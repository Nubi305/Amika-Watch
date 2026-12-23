import Foundation
import Testing
@testable import AmikaCore

// docs/briefs/awake-2.md step 5: the leave nudge's two answers. Fixed clock (R-024); made-up events and places.

private let zone = TimeZone(identifier: "America/New_York")!
private func at(_ iso: String) -> Date { ISO8601DateFormatter().date(from: iso)! }
private let now = at("2026-12-03T14:25:00-05:00")
private var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = zone; return c }
private let dentist = CalendarEvent(title: "dentist", start: at("2026-12-03T15:00:00-05:00"), location: "1 Made-up St")

private final class CountingETA: LeaveTimeETA, @unchecked Sendable {
    var minutes: Double
    private(set) var asked = 0
    init(_ minutes: Double) { self.minutes = minutes }
    func seconds(to address: String, arrivingBy arrival: Date) async -> TimeInterval? {
        asked += 1
        return minutes * 60
    }
}

@Suite("The leave nudge's answers: On my way, 10 more minutes")
struct LeaveAnswersTests {
    /// The nudge as it rang at 2:25 (25 minutes away, 10 minutes' lead).
    private var rung: LeaveNudge {
        var n = LeaveNudge(key: LeaveTime.key(dentist), title: "dentist", address: "1 Made-up St", start: dentist.start,
                           fireAt: now, rechecked: true)
        n.fromAt = now.addingTimeInterval(-600)
        return n
    }
    private func origin(_ minutesAgo: Double, lat: Double = 1) -> LeaveAway.Origin? {
        LeaveAway.origin(place: KnownPlace(latitude: lat, longitude: 2, at: now.addingTimeInterval(-minutesAgo * 60)), home: nil,
                         now: now, calendar: cal)
    }

    @Test func theTwoButtonsSayWhatTheyDoAndNeitherOpensTheApp() throws {
        let spec = try #require(NotificationCatalog.category(LeaveNotification.category))
        #expect(spec.actions.map(\.title) == ["On my way", "10 more minutes"])
        #expect(spec.actions.allSatisfy { !$0.opensApp && !$0.destructive && !$0.authenticationRequired })
        #expect(spec.hiddenPreviewsPlaceholder == HerReminder.hiddenPreviewsPlaceholder)
    }

    @Test func theRouterGivesTheAnswerForTheEvent() {
        let info = [LeaveNotification.keyKey: "k1"]
        #expect(NotificationRouter.route(category: LeaveNotification.category, action: LeaveNotification.onMyWayAction, userInfo: info)
                == .leaveAnswered(key: "k1", .onMyWay))
        #expect(NotificationRouter.route(category: LeaveNotification.category, action: LeaveNotification.tenMoreAction, userInfo: info)
                == .leaveAnswered(key: "k1", .tenMore))
        #expect(NotificationRouter.route(category: LeaveNotification.category, action: SystemNotificationAction.tap, userInfo: info)
                == .open(deepLink: "amika://home"))
        #expect(NotificationRouter.route(category: LeaveNotification.category, action: SystemNotificationAction.dismiss, userInfo: info) == .ignore)
        #expect(NotificationRouter.route(category: LeaveNotification.category, action: LeaveNotification.onMyWayAction, userInfo: [:]) == .ignore)
        #expect(NotificationRouter.route(category: LeaveNotification.category, action: "amika-leave.other", userInfo: info) == .ignore)
        // shown in front too, as her other reminders are (its id is under ReminderPlan's prefix)
        #expect(ForegroundNotifications.shows(identifier: LeaveNudge(key: "k1", title: "t", address: "a", start: now, fireAt: now, rechecked: false).identifier,
                                              category: LeaveNotification.category, thread: ""))
    }

    @Test func onMyWayEndsItAndNoLaterWakePlansThatEventAgain() async {
        let out = LeaveAnswers.apply(.onMyWay, key: rung.key, booked: [rung], now: now.addingTimeInterval(30))
        #expect(out.book == nil && out.cancel == [rung.identifier] && out.kept.map(\.answer) == [.onMyWay])
        // a wake two minutes on, from a new place much nearer: without the answer this books a new nudge
        let later = now.addingTimeInterval(120)
        let eta = CountingETA(5)
        let near = LeaveAway.origin(place: KnownPlace(latitude: 1.2, longitude: 2, at: later), home: nil, now: later, calendar: cal)
        let unanswered = await LeaveAway.plan(on: true, care: false, events: [dentist], origin: near, booked: [rung], now: later, eta: eta)
        #expect(unanswered.plan.book.count == 1, "the guard below is shown to bite: the unanswered event is planned again")
        let plan = await LeaveAway.plan(on: true, care: false, events: [dentist], origin: near, booked: out.kept, now: later, eta: eta)
        #expect(plan.plan.book.isEmpty && plan.plan.cancel.isEmpty && plan.plan.kept == out.kept)
        #expect(eta.asked == 1, "an answered event asks for no travel time")
    }

    @Test func tenMoreRingsOnceMoreTenMinutesOnAndNoWakeMovesIt() async {
        let tapped = now.addingTimeInterval(45)
        let out = LeaveAnswers.apply(.tenMore, key: rung.key, booked: [rung], now: tapped)
        let again = out.book
        #expect(again?.fireAt == tapped.addingTimeInterval(600) && again?.identifier == rung.identifier && out.cancel.isEmpty)
        #expect(out.kept == [again].compactMap { $0 })
        #expect(LeaveAnswers.line(out.kept[0], timeZone: zone) == "Time to go: \"dentist\" is at 3.")
        #expect(LeaveAnswers.line(out.kept[0], timeZone: zone, hideWords: true) == "Time to go, to be there by 3.")
        let note = LeaveAnswers.notification(out.kept[0], timeZone: zone)
        #expect(note.fireDate == tapped.addingTimeInterval(600) && note.interruption == .timeSensitive && note.title == HerReminder.title)
        // wakes before it rings, from elsewhere, with no place, with no calendar: it stays as asked
        let later = tapped.addingTimeInterval(180)
        let eta = CountingETA(3)
        let near = LeaveAway.origin(place: KnownPlace(latitude: 1.2, longitude: 2, at: later), home: nil, now: later, calendar: cal)
        for (events, origin) in [([dentist], near), (nil, near), ([dentist], nil)] as [([CalendarEvent]?, LeaveAway.Origin?)] {
            let plan = await LeaveAway.plan(on: true, care: false, events: events, origin: origin, booked: out.kept, now: later, eta: eta)
            #expect(plan.plan.book.isEmpty && plan.plan.cancel.isEmpty && plan.plan.kept == out.kept)
        }
        #expect(eta.asked == 0)
        // after it rang, a wake still plans nothing more for that event
        let rang = tapped.addingTimeInterval(660)
        let after = await LeaveAway.plan(on: true, care: false, events: [dentist], origin: near, booked: out.kept, now: rang, eta: eta)
        #expect(after.plan.book.isEmpty && after.plan.cancel.isEmpty)
    }

    @Test func tenMoreNeverRingsOnceTheEventHasBegun() {
        // tapped 9 minutes before the start: ten minutes on is after it
        let late = dentist.start.addingTimeInterval(-9 * 60)
        let out = LeaveAnswers.apply(.tenMore, key: rung.key, booked: [rung], now: late)
        #expect(out.book == nil && out.kept.map(\.answer) == [.tenMore])
        // exactly ten minutes before: it would ring at the start, which is not before it
        #expect(LeaveAnswers.apply(.tenMore, key: rung.key, booked: [rung], now: dentist.start.addingTimeInterval(-600)).book == nil)
        #expect(LeaveAnswers.apply(.tenMore, key: rung.key, booked: [rung], now: dentist.start.addingTimeInterval(-601)).book != nil)
        // an answer after the start, or for an event not kept: nothing changes
        #expect(LeaveAnswers.apply(.tenMore, key: rung.key, booked: [rung], now: dentist.start.addingTimeInterval(1)) == .init(kept: [rung]))
        #expect(LeaveAnswers.apply(.onMyWay, key: "other", booked: [rung], now: now) == .init(kept: [rung]))
    }

    @Test func tenMoreTwiceIsTenMoreFromTheSecondTap() {
        let first = LeaveAnswers.apply(.tenMore, key: rung.key, booked: [rung], now: now)
        let second = LeaveAnswers.apply(.tenMore, key: rung.key, booked: first.kept, now: now.addingTimeInterval(600))
        #expect(second.book?.fireAt == now.addingTimeInterval(1200) && second.kept.count == 1)
        let gone = LeaveAnswers.apply(.onMyWay, key: rung.key, booked: second.kept, now: now.addingTimeInterval(700))
        #expect(gone.cancel == [rung.identifier] && gone.book == nil, "On my way withdraws the one more nudge")
    }

    @Test func theOneMoreNudgeGoesWithTheSwitchTheEventAndACareEpisode() async {
        let out = LeaveAnswers.apply(.tenMore, key: rung.key, booked: [rung], now: now)
        let later = now.addingTimeInterval(60)
        let eta = CountingETA(5)
        let off = await LeaveAway.plan(on: false, care: false, events: nil, origin: nil, booked: out.kept, now: later, eta: eta)
        #expect(off.plan.cancel == [rung.identifier] && off.plan.kept.isEmpty)
        let gone = await LeaveAway.plan(on: true, care: false, events: [], origin: origin(0), booked: out.kept, now: later, eta: eta)
        #expect(gone.plan.cancel == [rung.identifier] && gone.plan.kept.isEmpty && gone.plan.book.isEmpty)
        let care = await LeaveAway.plan(on: true, care: true, events: [dentist], origin: origin(0), booked: out.kept, now: later, eta: eta)
        #expect(care.plan.cancel == [rung.identifier] && care.plan.book.isEmpty)
        // "On my way" is remembered through a care episode: nothing is said about that event after it either
        let way = LeaveAnswers.apply(.onMyWay, key: rung.key, booked: [rung], now: now)
        let inCare = await LeaveAway.plan(on: true, care: true, events: [dentist], origin: origin(0), booked: way.kept, now: later, eta: eta)
        #expect(inCare.plan.kept == way.kept && inCare.plan.cancel.isEmpty)
    }

    @Test func aNudgeKeptByAnOlderBuildStillReads() throws {
        let old = #"[{"key":"k","title":"t","address":"a","start":0,"fireAt":0,"rechecked":false}]"#
        let read = try JSONDecoder().decode([LeaveNudge].self, from: Data(old.utf8))
        #expect(read[0].answer == nil && read[0].note == nil)
    }
}

// The app's files are not built on Linux: the glue is read from its source.
@Suite("The leave nudge's answers in the app: the notification path habits' Done uses")
struct LeaveAnswersSourceTests {
    private func file(_ path: String) throws -> String {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: repo.appendingPathComponent(path), encoding: .utf8)
    }

    @Test func bothNudgesCarryTheCategoryAndTheEventsKey() throws {
        let leave = try file("AmikaPhone/Services/PhoneLeaveTime.swift")
        #expect(leave.contains("ReminderBooking.request(note, tag: (LeaveNotification.category, [LeaveNotification.keyKey: nudge.key]))"))
        #expect(leave.contains("ReminderBooking.request(note, tag: (LeaveNotification.category, [LeaveNotification.keyKey: again.key]))"))
        #expect(!leave.contains("ReminderBooking.request(note)"), "a nudge booked without its answers")
    }

    @Test func theAnswerGoesThroughTheOneRouterAndTheCoreRule() throws {
        let notes = try file("AmikaPhone/Services/Notifications.swift")
        #expect(notes.contains("case .leaveAnswered(let key, let answer):\n            await PhoneLeaveTime.answered(key, answer)"))
        let leave = try file("AmikaPhone/Services/PhoneLeaveTime.swift")
        let from = try #require(leave.range(of: "static func answered(_ key: String, _ answer: LeaveAnswer"))
        let rest = leave[from.upperBound...]
        let body = String(rest[..<(try #require(rest.range(of: "\n    }\n"))).lowerBound])
        #expect(body.contains("LeaveAnswers.apply(answer, key: key, booked: kept, now: now)"))
        #expect(body.contains("center.removePendingNotificationRequests(withIdentifiers: outcome.cancel)"))
        // the one more nudge: not in a care episode, never while Delete All runs
        #expect(body.contains("guard let again = outcome.book, !SpeaksFirstPhone.book.careEpisode(turn: nil, at: now) else { return }"))
        #expect(body.components(separatedBy: "PhoneIntentDoor.deleting").count >= 4)
        // no second registration and no Watch-side fork: the categories are registered from the one catalog
        for path in ["AmikaPhone/Services/PhoneLeaveTime.swift", "AmikaPhone/Services/PhoneMoveWakes.swift"] {
            #expect(!(try file(path)).contains("setNotificationCategories"))
        }
    }

    @Test func anAnswerTappedDuringAPlanStands() throws {
        let leave = try file("AmikaPhone/Services/PhoneLeaveTime.swift")
        #expect(leave.contains("let answeredNow = kept.filter { $0.answer != nil }"))
        #expect(!leave.contains("\n        kept = booked\n"), "the pass's end must not write over an answer")
    }
}
