import Foundation
import Testing
@testable import AmikaCore

/// A notification center that answers as told: takes, refuses, or never answers (and may take it late).
actor FakeRewriteCenter: ReminderRewriteCenter {
    enum Answer { case takes, refuses, noAnswer, noAnswerThenTakesLate }
    var pending: Set<String>
    var answer: Answer
    var booked: [ReminderNotification] = []

    init(pending: Set<String>, answer: Answer) {
        self.pending = pending
        self.answer = answer
    }

    func pendingIds() async -> Set<String> { pending }

    func book(_ note: ReminderNotification) async -> Bool? {
        booked.append(note)
        switch answer {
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
}
