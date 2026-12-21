import Foundation
import Testing
@testable import AmikaCore

@Suite("watch-link step 2: an approval covers only what it showed")
struct ApprovalSealTests {
    private let card = CardContent(kind: "booking", target: "ap-1", slot: "Fri 3:00 PM", amount: "$20.00",
                                   recipient: "Luigi's", words: "Book a table for 2?")

    private let approval = Approval(id: "oc-1", source: .openamikaCall, title: "Let Amika run gmail send_email?",
                                    detail: "to: sam@example.com, amount: $20, at 7pm. Body: 7 works for me.",
                                    server: "gmail", risk: .high, createdAt: "2026-12-01T15:00:00-05:00",
                                    expiresAt: "2026-12-01T15:10:00-05:00")

    @Test func theSameCardHasTheSameSeal() {
        #expect(ApprovalSeal.seal(card) == ApprovalSeal.seal(card))
        #expect(ApprovalSeal.seal(card).count == 64)
    }

    @Test func changingTheSlotVoidsIt() {
        var c = card
        c.slot = "Fri 4:00 PM"
        #expect(ApprovalSeal.seal(c) != ApprovalSeal.seal(card))
    }

    @Test func changingTheAmountVoidsIt() {
        var c = card
        c.amount = "$200.00"
        #expect(ApprovalSeal.seal(c) != ApprovalSeal.seal(card))
    }

    @Test func changingTheRecipientVoidsIt() {
        var c = card
        c.recipient = "Mario's"
        #expect(ApprovalSeal.seal(c) != ApprovalSeal.seal(card))
    }

    @Test func changingTheWordsVoidsIt() {
        var c = card
        c.words = "Book a table for 3?"
        #expect(ApprovalSeal.seal(c) != ApprovalSeal.seal(card))
        c = card
        c.target = "ap-2"
        #expect(ApprovalSeal.seal(c) != ApprovalSeal.seal(card))
        c = card
        c.kind = "payment"
        #expect(ApprovalSeal.seal(c) != ApprovalSeal.seal(card))
    }

    @Test func textMovedBetweenFieldsOrAnAbsentFieldIsAnotherSeal() {
        let a = CardContent(kind: "k", target: "t", slot: "ab", amount: nil, words: "c")
        let b = CardContent(kind: "k", target: "t", slot: "a", amount: "b", words: "c")
        let empty = CardContent(kind: "k", target: "t", slot: "", words: "c")
        let absent = CardContent(kind: "k", target: "t", slot: nil, words: "c")
        #expect(ApprovalSeal.seal(a) != ApprovalSeal.seal(b))
        #expect(ApprovalSeal.seal(empty) != ApprovalSeal.seal(absent))
    }

    /// Every field an approval card shows: a change in any one voids the decision; the time it was made is not shown.
    @Test func eachShownFieldOfAnApprovalIsSealed() {
        let seal = ApprovalSeal.seal(approval)
        var changes: [String: Approval] = [:]
        var a = approval; a.title = "Let Amika run gmail send_draft?"; changes["title"] = a
        a = approval; a.detail = "to: eve@example.com, amount: $20, at 7pm. Body: 7 works for me."; changes["recipient in detail"] = a
        a = approval; a.detail = "to: sam@example.com, amount: $2000, at 7pm. Body: 7 works for me."; changes["amount in detail"] = a
        a = approval; a.detail = "to: sam@example.com, amount: $20, at 9pm. Body: 7 works for me."; changes["slot in detail"] = a
        a = approval; a.detail = "to: sam@example.com, amount: $20, at 7pm. Body: 9 works for me."; changes["words"] = a
        a = approval; a.server = "outlook"; changes["server"] = a
        a = approval; a.job = "j-1"; changes["job"] = a
        a = approval; a.risk = .low; changes["risk"] = a
        a = approval; a.source = .bridge; changes["source"] = a
        a = approval; a.expiresAt = "2026-12-01T16:10:00-05:00"; changes["expires"] = a
        a = approval; a.id = "oc-2"; changes["id"] = a
        for (field, changed) in changes {
            #expect(ApprovalSeal.seal(changed) != seal, "\(field)")
            #expect(ApprovalSeal.check(seal: seal, current: changed) == .changed, "\(field)")
        }
        a = approval
        a.createdAt = "2026-12-01T15:05:00-05:00"
        #expect(ApprovalSeal.seal(a) == seal)
    }

    @Test func theIPhonesCheck() {
        let seal = ApprovalSeal.seal(approval)
        #expect(ApprovalSeal.check(seal: seal, current: approval) == .matches)
        #expect(ApprovalSeal.check(seal: seal, current: nil) == .gone)  // gone since: not decided, already handled
        #expect(ApprovalSeal.check(seal: nil, current: approval) == .unsealed)  // an older Watch app
        #expect(ApprovalSeal.check(seal: "", current: approval) == .unsealed)
    }

    @Test func theSealCrossesTheWire() {
        let ask = ApprovalDecisionAsk(id: "d1", timestamp: 5, approvalId: "oc-1", decision: .approve,
                                      cardSeal: ApprovalSeal.seal(approval))
        let back = WCMessage(dictionary: WCMessage.approvalDecision(ask).dictionary())
        #expect(back == .approvalDecision(ask))
        let old = ApprovalDecisionAsk(id: "d2", timestamp: 5, approvalId: "oc-1", decision: .deny)
        #expect(WCMessage.approvalDecision(old).dictionary()["card_seal"] == nil)
        #expect(WCMessage(dictionary: WCMessage.approvalDecision(old).dictionary()) == .approvalDecision(old))
    }

    @Test func aChangedCardIsNotALandedDecision() {
        let result = ActionResult(ok: false, error: ApprovalSeal.cardChanged)
        #expect(!result.decisionLanded && !result.alreadyHandled)
        var queue = ApprovalQueue()
        queue.update([approval])
        queue.markDecided(approval.id)
        let landed = queue.settle(approval.id, result)
        #expect(!landed)
        #expect(queue.open.map(\.id) == [approval.id])  // still pending: the new card can be decided
    }

    @Test func theWatchCardAfterAPush() {
        #expect(CardAfterPush.of(shown: approval, open: [approval]) == .same)
        #expect(CardAfterPush.of(shown: approval, open: []) == .gone)
        var moved = approval
        moved.detail = "to: sam@example.com, amount: $20, at 8pm. Body: 7 works for me."
        #expect(CardAfterPush.of(shown: approval, open: [moved]) == .changed(moved))
    }

    @Test func aHoldOnTheOldCardDoesNotApproveTheNewOne() {
        // The card changed while the ring filled: the Watch starts a new hold (showChanged), so the old press ends in
        // nothing; only a full hold on the new card approves.
        var hold = ApprovalHold(cardTimeout: 10)
        _ = hold.handle(.show(at: 0))
        _ = hold.handle(.pressDown(at: 1))
        hold = ApprovalHold(cardTimeout: 10)  // the new card
        _ = hold.handle(.show(at: 1.5))
        let effect = hold.handle(.pressUp(at: 1 + ApprovalHold.holdDuration))
        #expect(effect != .approve)
    }
}
