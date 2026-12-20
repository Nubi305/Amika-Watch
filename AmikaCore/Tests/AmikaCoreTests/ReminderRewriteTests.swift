import Foundation
import Testing
@testable import AmikaCore

/// A notification center that answers as told: takes, refuses, or never answers (and may take it late).
actor FakeRewriteCenter: ReminderRewriteCenter {
    enum Answer { case takes, refuses, noAnswer, noAnswerThenTakesLate }
    var pending: Set<String>
    var answer: Answer
    var booked: [ReminderNotification] = []
    /// An answer for one id (its new one), else `answer`.
    var answers: [String: Answer] = [:]

    init(pending: Set<String>, answer: Answer, answers: [String: Answer] = [:]) {
        self.pending = pending
        self.answer = answer
        self.answers = answers
    }

    func pendingIds() async -> Set<String> { pending }

    func book(_ note: ReminderNotification) async -> Bool? {
        booked.append(note)
        switch answers[note.identifier] ?? answer {
        case .takes: pending.insert(note.identifier); return true
        case .refuses: return false
        case .noAnswer: return nil
        case .noAnswerThenTakesLate: pending.insert(note.identifier); return nil  // iOS took it after the wait gave up
        }
    }

    func remove(_ ids: [String]) async { pending.subtract(ids) }
}

// Review 52, MUST 1. Fixed clock (R-024); made-up words (D-009).
@Suite("a rewrite never deletes the reminder they set")
struct ReminderRewriteTests {
    let now = Date(timeIntervalSince1970: 1_806_000_000)
    var booking: HandsBooking { HandsBooking(id: "r1", kind: .reminder, fireAt: 1_806_003_600, text: "water the made-up fern") }
    var note: ReminderNotification {
        ReminderNotification(identifier: booking.notificationId, fireDate: Date(timeIntervalSince1970: booking.fireAt),
                             title: "Amika", body: "It's 3. You wanted to water the made-up fern.")
    }
    var ledger: HandsLedger {
        var l = HandsLedger()
        l.add(booking, now: now)
        return l
    }

    /// The ledger and the center agree: what the ledger lists as booked is pending under one of its ids.
    func matches(_ ledger: HandsLedger, _ pending: Set<String>) -> Bool {
        ledger.pending(now: now).allSatisfy { b in b.allNotificationIds.contains(where: pending.contains) }
    }

    @Test func aRewriteThatTimesOutKeepsTheOriginalPending() async {
        for answer in [FakeRewriteCenter.Answer.noAnswer, .noAnswerThenTakesLate, .refuses] {
            let center = FakeRewriteCenter(pending: [booking.notificationId], answer: answer)
            let outcome = await ReminderRewrite.run(booking, note: note, center: center)
            #expect(outcome == .kept(booking.notificationId))
            let pending = await center.pending
            #expect(pending == [booking.notificationId])  // the original stays; a late new one is withdrawn
            #expect(matches(ledger, pending))
        }
    }

    @Test func aConfirmedRewriteReplacesTheOriginalUnderTheOtherId() async {
        let center = FakeRewriteCenter(pending: [booking.notificationId], answer: .takes)
        let outcome = await ReminderRewrite.run(booking, note: note, center: center)
        #expect(outcome == .replaced(old: booking.notificationId, new: booking.rewriteNotificationId))
        let pending = await center.pending
        #expect(pending == [booking.rewriteNotificationId])
        #expect(matches(ledger, pending))
        // and the next rewrite goes back the other way
        let again = await ReminderRewrite.run(booking, note: note, center: center)
        #expect(again == .replaced(old: booking.rewriteNotificationId, new: booking.notificationId))
        #expect(await center.pending == [booking.notificationId])
    }

    @Test func nothingPendingIsNeverBookedAnew() async {
        let center = FakeRewriteCenter(pending: [], answer: .takes)
        #expect(await ReminderRewrite.run(booking, note: note, center: center) == .notPending)
        #expect(await center.booked.isEmpty)
    }

    @Test func cancellingTakesEitherId() {
        #expect(booking.allNotificationIds.contains(booking.notificationId))
        #expect(booking.allNotificationIds.contains(booking.rewriteNotificationId))
    }

    // MARK: review 52 re-check, MUST 1: the persistent follow-ups are written again too

    var nagging: HandsBooking {
        HandsBooking(id: "p1", kind: .reminder, fireAt: 1_806_003_600, text: "call the made-up plumber", strength: .persistent)
    }
    let utc = TimeZone(identifier: "UTC")!

    /// After it first rang (and its first follow-up), the rest of the follow-ups are pending under their first ids.
    var stillNagging: Set<String> { Set(nagging.followUpIds.dropFirst()) }

    @Test(arguments: [HerReminder.Style(plain: true), HerReminder.Style(hideWords: true)])
    func bothTriggersRewriteTheFollowUpsThatArePending(style: HerReminder.Style) async throws {
        // a care episode (plain) or the Lock Screen switch / "Keep her words off" (hideWords)
        let notes = ReminderRewrite.notes(nagging, style: style, timeZone: utc)
        #expect(notes.count == 1 + ReminderStrength.maxFollowUps)
        #expect(notes.dropFirst().allSatisfy { $0.body.hasPrefix("Still waiting: ") })
        let center = FakeRewriteCenter(pending: stillNagging, answer: .takes)
        let outcomes = await ReminderRewrite.runAll(notes, center: center)
        #expect(outcomes.first == .notPending)  // it rang already: not booked again
        let pending = await center.pending
        #expect(pending == Set(nagging.followUpIds.dropFirst().map(ReminderRewrite.other)))
        let bodies = await center.booked.map(\.body)
        #expect(bodies.count == stillNagging.count)
        if style.hideWords {
            #expect(bodies.allSatisfy { !$0.contains("plumber") })  // their words are off every one
        } else {
            #expect(bodies.allSatisfy { $0.contains("You wanted to call the made-up plumber.") })  // the plain line
        }
        // a Done after it takes back every follow-up under either id
        #expect(Set(nagging.allNotificationIds).isSuperset(of: pending))
    }

    @Test func aFollowUpWhoseRewriteTimesOutKeepsItsOldOne() async {
        let notes = ReminderRewrite.notes(nagging, style: HerReminder.Style(hideWords: true), timeZone: utc)
        let stuck = ReminderStrength.followUpId(nagging.notificationId, 3)
        let center = FakeRewriteCenter(pending: stillNagging, answer: .takes,
                                       answers: [ReminderRewrite.other(stuck): .noAnswerThenTakesLate])
        let outcomes = await ReminderRewrite.runAll(notes, center: center)
        #expect(outcomes.contains(.kept(stuck)))
        let pending = await center.pending
        #expect(pending.contains(stuck) && !pending.contains(ReminderRewrite.other(stuck)))
        #expect(pending.count == stillNagging.count)  // none lost, none doubled
    }

    @Test func anAlarmStrengthReminderHasNothingToRewrite() {
        let urgent = HandsBooking(id: "u1", kind: .reminder, fireAt: 1_806_003_600, text: "x", strength: .urgent)
        #expect(ReminderRewrite.notes(urgent, style: HerReminder.Style(), timeZone: utc).isEmpty)
        #expect(ReminderRewrite.notes(booking, style: HerReminder.Style(), timeZone: utc).count == 1)  // gentle: no follow-ups
    }
}
