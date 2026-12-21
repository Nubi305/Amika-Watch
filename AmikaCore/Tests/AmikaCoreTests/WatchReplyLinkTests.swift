import Foundation
import Testing
@testable import AmikaCore

// watch-link step 8 (review-60 MUST 1-3): a reply from the thread screen follows the link's outcome, a Retry carries the
// same id (so the iPhone takes it once), a repeat Quick Idea is acked again, and "Send to iPhone" says "sent" only on
// the ack. The clock is passed in (R-024).
@Suite("Watch reply link: no double reply, no false Not sent, a lost idea ack is answered again")
struct WatchReplyLinkTests {
    let ask = ReplyAsk(id: "r-1", timestamp: 0, threadId: "t-1", source: .gmail, text: "On my way", confirmed: true)

    @Test func theBackstopOutlastsTheLinksLongestHold() {
        let hold = LinkPolicy.retryWindow(of: .replyRequest(ask)) + LinkPolicy.attemptTimeout
        #expect(ReplyTracker.linkBackstop > hold)
        #expect(ReplyTracker.resultTimeout > 0)
    }

    @Test func aReplyTheLinkStillHoldsIsNeverNotSent() {
        var tracker = ReplyTracker()
        tracker.start(id: ask.id, threadId: ask.threadId, source: .gmail, text: ask.text, queued: false, now: 0)
        // review-60: 20 s used to read "Not sent" while the link kept trying for 90 s.
        for at in stride(from: 0.0, to: ReplyTracker.linkBackstop, by: 5) {
            let changed = tracker.tick(now: at)
            #expect(!changed)
            #expect(tracker.status(threadId: ask.threadId) == .sending, "at \(at)")
        }
        // The link gave up and the offline queue keeps it: still pending.
        tracker.apply(.requeued(id: ask.id), now: 95)
        #expect(tracker.status(threadId: ask.threadId) == .queued)
        #expect(tracker.status(threadId: ask.threadId)?.offersRetry == false)
        let queuedTick = tracker.tick(now: 10_000)
        #expect(!queuedTick)  // the queue may keep it a day: no clock of the tracker's own ends it
        tracker.apply(.resent(id: ask.id), now: 20_000)
        #expect(tracker.status(threadId: ask.threadId) == .sending)
    }

    @Test func aGiveUpThatMayHaveArrivedReadsNotSureOnTheThreadToo() {
        var tracker = ReplyTracker()
        tracker.start(id: ask.id, threadId: ask.threadId, source: .gmail, text: ask.text, queued: false, now: 0)
        tracker.apply(.gaveUp(id: ask.id, .unknown), now: 120)
        let status = tracker.status(threadId: ask.threadId)
        #expect(status == .unsure)
        #expect(status?.outcome == .unknown)
        #expect(status?.text.hasPrefix("Not sent") == false)
        #expect(status?.offersRetry == true)  // safe: the retry carries the same id
        // One that cannot have left says Not sent.
        var other = ReplyTracker()
        other.start(id: "r-2", threadId: "t-2", source: .outlook, text: "Yes", queued: false, now: 0)
        other.apply(.gaveUp(id: "r-2", .notSent), now: 120)
        #expect(other.status(threadId: "t-2") == .failed(ReplyTracker.noAnswer))
    }

    @Test func anAckedReplyWithNoResultIsNotSureNeverNotSent() {
        var tracker = ReplyTracker()
        tracker.start(id: ask.id, threadId: ask.threadId, source: .gmail, text: ask.text, queued: false, now: 0)
        tracker.apply(.acked(id: ask.id), now: 2)
        let early = tracker.tick(now: 2 + ReplyTracker.resultTimeout - 1)
        #expect(!early)
        #expect(tracker.status(threadId: ask.threadId) == .sending)
        let late = tracker.tick(now: 2 + ReplyTracker.resultTimeout)
        #expect(late)
        #expect(tracker.status(threadId: ask.threadId) == .unsure)
        // The result still lands if it comes late.
        let landed = tracker.result(id: ask.id, success: true, error: "")
        #expect(landed == .sent)
        // An acked reply is not put back in the queue's "Queued" state by a stale requeue.
        var acked = ReplyTracker()
        acked.start(id: "r-3", threadId: "t-3", source: .gmail, text: "ok", queued: false, now: 0)
        acked.apply(.acked(id: "r-3"), now: 1)
        acked.apply(.requeued(id: "r-3"), now: 2)
        #expect(acked.status(threadId: "t-3") == .sending)
    }

    @Test func aFinishedReplyIgnoresLateLinkNews() {
        var tracker = ReplyTracker()
        tracker.start(id: ask.id, threadId: ask.threadId, source: .gmail, text: ask.text, queued: false, now: 0)
        tracker.result(id: ask.id, success: true, error: "")
        for event in [ReplyLinkEvent.acked(id: ask.id), .requeued(id: ask.id), .resent(id: ask.id), .gaveUp(id: ask.id, .unknown)] {
            tracker.apply(event, now: 50)
            #expect(tracker.status(threadId: ask.threadId) == .sent, "\(event)")
        }
        let none = tracker.retry(threadId: ask.threadId, queued: false, now: 60, newId: "r-new")
        #expect(none == nil)  // nothing to retry
    }

    @Test func retryKeepsTheIdSoTheIPhoneTakesTheReplyOnce() throws {
        var tracker = ReplyTracker()
        tracker.start(id: ask.id, threadId: ask.threadId, source: .gmail, text: ask.text, queued: false, now: 0)
        // The first copy reached the iPhone, its ack was lost, the link gave up as unknown.
        var phone = LinkReceiver()
        var emails = 0
        if phone.receive(dictionary: WCMessage.replyRequest(ask).dictionary(), now: 1) == .deliver { emails += 1 }
        tracker.apply(.gaveUp(id: ask.id, .unknown), now: 120)
        // Retry: the same id and text, pending again (no word from the iPhone, so it may have it).
        let retried = tracker.retry(threadId: ask.threadId, queued: false, now: 130, newId: "r-new")
        let entry = try #require(retried)
        #expect(entry.id == ask.id && entry.text == ask.text)
        #expect(tracker.status(threadId: ask.threadId) == .sending)
        let again = ReplyAsk(id: entry.id, timestamp: 130, threadId: entry.threadId, source: entry.source, text: entry.text,
                             confirmed: true)
        #expect(LinkWire.linkId(of: .replyRequest(again)) == LinkWire.linkId(of: .replyRequest(ask)))
        if phone.receive(dictionary: WCMessage.replyRequest(again).dictionary(), now: 131) == .deliver { emails += 1 }
        #expect(emails == 1)
        // A second Retry while the first is pending does nothing.
        let second = tracker.retry(threadId: ask.threadId, queued: false, now: 132, newId: "r-new")
        #expect(second == nil)
    }

    @Test func aRetryAfterTheIPhoneSaidNotSentGoesWithANewIdAndIsDelivered() throws {
        var tracker = ReplyTracker()
        tracker.start(id: ask.id, threadId: ask.threadId, source: .gmail, text: ask.text, queued: false, now: 0)
        var phone = LinkReceiver()
        let first = phone.receive(dictionary: WCMessage.replyRequest(ask).dictionary(), now: 1)
        #expect(first == .deliver)
        tracker.apply(.acked(id: ask.id), now: 1)
        tracker.result(id: ask.id, success: false, error: "Bridge offline")  // the iPhone took it and did not send it
        let retried = tracker.retry(threadId: ask.threadId, queued: false, now: 30, newId: "r-2")
        let entry = try #require(retried)
        #expect(entry.id == "r-2" && entry.text == ask.text)
        let again = ReplyAsk(id: entry.id, timestamp: 30, threadId: entry.threadId, source: entry.source, text: entry.text,
                             confirmed: true)
        let second = phone.receive(dictionary: WCMessage.replyRequest(again).dictionary(), now: 31)
        #expect(second == .deliver)  // review-60 re-check: the same id was dropped for a day and ended "not sure"
        let sent = tracker.result(id: "r-2", success: true, error: "")
        #expect(sent == .sent)
        // A failed Retry of that new id takes another new one.
        tracker.start(id: "r-3", threadId: "t-9", source: .gmail, text: "x", queued: false, now: 40)
        tracker.result(id: "r-3", success: false, error: "send_failed")
        let third = tracker.retry(threadId: "t-9", queued: false, now: 41, newId: "r-4")
        #expect(third?.id == "r-4")
        // After a link give-up (no word from the iPhone) the id stays.
        tracker.start(id: "r-5", threadId: "t-5", source: .gmail, text: "y", queued: false, now: 50)
        tracker.apply(.gaveUp(id: "r-5", .notSent), now: 140)
        let kept = tracker.retry(threadId: "t-5", queued: false, now: 141, newId: "r-6")
        #expect(kept?.id == "r-5")
    }

    @Test func aRetryWhileAwayIsQueued() throws {
        var tracker = ReplyTracker()
        tracker.start(id: ask.id, threadId: ask.threadId, source: .gmail, text: ask.text, queued: false, now: 0)
        tracker.apply(.gaveUp(id: ask.id, .notSent), now: 100)
        let retried = tracker.retry(threadId: ask.threadId, queued: true, now: 101, newId: "r-new")
        #expect(retried != nil)
        #expect(tracker.status(threadId: ask.threadId) == .queued)
        #expect(tracker.lastFailed == nil)
    }

    // MARK: a Quick Idea is deduped after its crisis screen (step 8 MUST 2, step 9 MUST 3)

    /// The iPhone as PhoneModel runs it: the link gate (which lets Quick Ideas through), then QuickIdeaArrivals, then
    /// the screen (`read` false: it could not read the idea in time, so no ack: idea-care).
    struct IdeaPhone {
        var gate = LinkReceiver()
        var arrivals = QuickIdeaArrivals()
        var screened: [String] = []
        var acks: [String] = []
        var inScreen: Set<String> = []

        mutating func arrive(_ idea: QuickIdea, at: TimeInterval) {
            guard gate.receive(dictionary: WCMessage.quickIdea(idea).dictionary(), now: at) == .deliver else { return }
            switch arrivals.arrive(idea.id, now: at) {
            case .screen: inScreen.insert(idea.id)
            case .ackAgain: acks.append(idea.id)
            case .ignore: break
            }
        }

        mutating func screenEnds(_ id: String, read: Bool, at: TimeInterval) {
            guard inScreen.remove(id) != nil else { return }
            if read {
                screened.append(id)
                arrivals.acked(id, now: at)
                acks.append(id)
            } else {
                arrivals.unread(id)
            }
        }
    }

    @Test func anUnreadIdeaIsScreenedWhenTheWatchSendsItAgain() {
        let idea = QuickIdea(id: "idea-1", text: "I can't do this anymore", createdAt: Date(timeIntervalSince1970: 10))
        var phone = IdeaPhone()
        phone.arrive(idea, at: 20)
        phone.screenEnds(idea.id, read: false, at: 25)  // the screen could not read it in time: not acked
        #expect(phone.acks.isEmpty && phone.screened.isEmpty)
        phone.arrive(idea, at: 80)  // the Watch still has it and sends it again
        phone.screenEnds(idea.id, read: true, at: 82)
        #expect(phone.screened == ["idea-1"])  // review-60 re-check: it used to be acked unread at the gate and lost
        #expect(phone.acks == ["idea-1"])
    }

    @Test func aTakenIdeaIsAckedAgainAndNotScreenedAgain() {
        let idea = QuickIdea(id: "idea-2", text: "Call the dentist", createdAt: Date(timeIntervalSince1970: 10))
        var phone = IdeaPhone()
        phone.arrive(idea, at: 20)
        phone.screenEnds(idea.id, read: true, at: 21)  // its ack is lost on the way
        phone.arrive(idea, at: 80)
        #expect(phone.screened == ["idea-2"])
        #expect(phone.acks == ["idea-2", "idea-2"])
        // The Watch's gate takes the second ack: a link id it never saw (the first never reached it).
        var watch = LinkReceiver()
        let verdict = watch.receive(dictionary: WCMessage.quickIdeaAck(id: "idea-2", timestamp: 80).dictionary(), now: 81)
        #expect(verdict == .deliver)
    }

    @Test func aCopyThatComesWhileTheFirstIsScreenedIsLeftToIt() {
        let idea = QuickIdea(id: "idea-3", text: "Buy milk", createdAt: Date(timeIntervalSince1970: 10))
        var phone = IdeaPhone()
        phone.arrive(idea, at: 20)
        phone.arrive(idea, at: 21)  // screening still under way (or held while Delete All runs)
        #expect(phone.acks.isEmpty)
        phone.screenEnds(idea.id, read: true, at: 22)
        #expect(phone.screened == ["idea-3"] && phone.acks == ["idea-3"])
    }

    @Test func theLinkGateLetsQuickIdeasThroughAndDedupesTheRest() {
        #expect(!LinkPolicy.dedupedAtGate(type: "quick_idea"))
        for type in ["reply_request", "approval_decision", "send_to_phone", "quick_idea_ack", "job_stop", "action_result"] {
            #expect(LinkPolicy.dedupedAtGate(type: type), "\(type)")
        }
        var gate = LinkReceiver()
        let wire = WCMessage.quickIdea(QuickIdea(id: "x", text: "a", createdAt: Date(timeIntervalSince1970: 1))).dictionary()
        let first = gate.receive(dictionary: wire, now: 1)
        let second = gate.receive(dictionary: wire, now: 2)
        #expect(first == .deliver && second == .deliver)
    }

    // MARK: MUST 3: the words of Send to iPhone

    @Test func sendToPhoneWordsSayWhereItStands() {
        #expect(PhoneHandoffWords.sending != PhoneHandoffWords.sent)
        #expect(!PhoneHandoffWords.sending.hasPrefix("Sent"))
        #expect(PhoneHandoffWords.queued == "Queued - will send when iPhone connects")
        #expect(BannerRetry.action(for: PhoneHandoffWords.sending) == nil)
    }
}

// watch-link step 8, review-60's first four SHOULD items.
@Suite("Watch link step 8: a typed give-up, the iPhone's answers, a second decision, a gone approval")
struct WatchLinkShouldTests {
    @Test func aTypedGiveUpTouchesOnlyItsOwnTurnWhileItWaits() {
        let thinking = TalkState.thinking(since: 10, slow: false)
        #expect(TypedTalk.giveUpApplies(to: "t1", talkId: "t1", state: thinking, careShown: false))
        #expect(TypedTalk.giveUpApplies(to: "t1", talkId: "t1", state: .thinking(since: 10, slow: true), careShown: false))
        // A newer turn, her answer, a failure already shown, a care reply: left as they are.
        #expect(!TypedTalk.giveUpApplies(to: "t1", talkId: "t2", state: thinking, careShown: false))
        #expect(!TypedTalk.giveUpApplies(to: "", talkId: "", state: thinking, careShown: false))
        for state in [TalkState.idle, .listening(startedAt: 1), .speaking(text: "Hi", fallback: false),
                      .replayOffered(text: "Hi"), .failed(.tooSlow), .paused(reason: "Water Lock")] {
            #expect(!TypedTalk.giveUpApplies(to: "t1", talkId: "t1", state: state, careShown: false), "\(state)")
        }
        #expect(!TypedTalk.giveUpApplies(to: "t1", talkId: "t1", state: thinking, careShown: true))
    }

    @Test func theIPhonesAnswersWaitInTheOutboxUntilAcked() throws {
        let answers: [WCMessage] = [
            .actionResult(ActionResultPush(id: "a1", timestamp: 1, target: "ap-1", ok: true)),
            .replyResult(ReplyResult(id: "r1", timestamp: 1, threadId: "t1", success: true, error: "")),
            .quickIdeaAck(id: "i1", timestamp: 1),
        ]
        var box = WatchOutbox()
        for answer in answers {
            #expect(WatchOutbox.isAnswer(answer))
            let key = try #require(WatchOutbox.key(for: answer))
            #expect(key == "answer:" + (LinkWire.linkId(of: answer) ?? "?"))
            box.keep(key: key, payload: try #require(WatchOutbox.payload(answer)), now: Date(timeIntervalSince1970: 100))
        }
        // Two answers never replace each other (their own keys); each goes only on its ack.
        let due = box.due(now: Date(timeIntervalSince1970: 200))
        #expect(due.count == 3)
        #expect(due.compactMap { WatchOutbox.message($0.payload) } == answers)
        box.acked(key: due[0].key, at: due[0].at)
        #expect(box.due(now: Date(timeIntervalSince1970: 201)).count == 2)
        // The Watch drops the repeat of an answer it already took (the outbox copy after the first send landed).
        var watch = LinkReceiver()
        let first = watch.receive(dictionary: answers[0].dictionary(), now: 1)
        let repeatCopy = watch.receive(dictionary: answers[0].dictionary(), now: 2)
        #expect(first == .deliver && repeatCopy == .repeated)
        // Not answers: a Talk's parts, a digest request.
        #expect(!WatchOutbox.isAnswer(.digestRequest(id: "d", timestamp: 1)))
        #expect(WatchOutbox.key(for: .digestRequest(id: "d", timestamp: 1)) == nil)
    }

    @Test func aSecondDecisionInFlightGetsTheFirstOnesResult() {
        var once = ActionOnce()
        let begin1 = once.begin("approval:ap-1")
        let begin2 = once.begin("approval:ap-1")
        #expect(begin1 == .run && begin2 == .inFlight)
        once.wait("approval:ap-1", requestId: "req-2")
        once.wait("approval:ap-1", requestId: "req-2")  // the same request twice waits once
        once.wait("approval:ap-9", requestId: "req-x")  // nothing in flight for it: nothing to wait on
        let waiters = once.finish("approval:ap-1", landed: true)
        #expect(waiters == ["req-2"])
        #expect(once.waiting.isEmpty)
        let after = once.begin("approval:ap-1")
        #expect(after == .alreadyLanded)
        let none = once.finish("approval:ap-1", landed: true)
        #expect(none.isEmpty)
    }

    @Test func aLateResultAfterAGiveUpStillSettlesTheCard() {
        var requests = ActionRequests()
        requests.sent("req-1", target: "ap-1")
        let target = requests.gaveUp("req-1", now: 100)
        #expect(target == "ap-1")
        let twice = requests.gaveUp("req-1", now: 101)
        #expect(twice == nil)  // the give-up is said once
        let late = requests.answered("req-1", now: 130)
        #expect(late?.target == "ap-1" && late?.late == true)
        let again = requests.answered("req-1", now: 131)
        #expect(again == nil)
        // On time: not late. Not from here: nil.
        requests.sent("req-2", target: "srv/job")
        let onTime = requests.answered("req-2", now: 5)
        #expect(onTime?.target == "srv/job" && onTime?.late == false)
        let stranger = requests.answered("other", now: 5)
        #expect(stranger == nil)
        // Too late: forgotten.
        requests.sent("req-3", target: "ap-3")
        _ = requests.gaveUp("req-3", now: 0)
        let tooLate = requests.answered("req-3", now: ActionRequests.keepLateFor + 1)
        #expect(tooLate == nil)
    }

    @Test func aGoneApprovalReadsAlreadyHandledNotChanged() {
        let approval = Approval(id: "ap-1", source: .bridge, title: "Send it?", detail: "to Sam", createdAt: "")
        let seal = ApprovalSeal.seal(approval)
        #expect(ApprovalSeal.check(seal: seal, current: nil) == .gone)
        // watch-link step 9: a list that could not be read never says gone: not decided, may be decided again.
        #expect(ApprovalSeal.check(seal: seal, current: nil, listRead: false) == .unchecked)
        #expect(ApprovalSeal.check(seal: seal, current: approval, listRead: false) == .matches)
        let unchecked = ActionResult(ok: false, error: ApprovalSeal.uncheckedError)
        #expect(!unchecked.decisionLanded && !unchecked.alreadyHandled)
        #expect(ActionNote.after(unchecked) == ApprovalSeal.uncheckedNote)
        #expect(ActionNote.outcome(of: unchecked) == .notSent)
        var once = ActionOnce()
        _ = once.begin("approval:ap-1")
        once.finish("approval:ap-1", landed: unchecked.decisionLanded)
        let again = once.begin("approval:ap-1")
        #expect(again == .run)  // not marked landed
        let result = ActionResult(ok: false, error: ApprovalSeal.goneError)
        #expect(result.alreadyHandled && result.decisionLanded)
        #expect(ActionNote.after(result) == "Already handled")
        #expect(ActionNote.after(ActionResult(ok: false, error: ApprovalSeal.cardChanged)) == ApprovalSeal.changedNote)
        // The queue drops it on that answer.
        var queue = ApprovalQueue(pending: [approval])
        let settled = queue.settle("ap-1", result)
        #expect(settled)
        #expect(queue.open.isEmpty)
    }
}
