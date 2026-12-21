import Foundation
import Testing
@testable import AmikaCore

/// A fake WatchConnectivity session with a clock of its own (R-024: no real date): each send can be lost before it
/// leaves (the sender gets an error), lost after it arrived (its reply is lost: the sender hears nothing), duplicated,
/// delayed and reordered. The sender is LinkSender, the receiver LinkReceiver with ActionOnce, as the managers use them.
private struct FakeSession {
    enum Fate { case deliver(delay: TimeInterval), notReachable, replyLost(delay: TimeInterval), duplicate(delay: TimeInterval, again: TimeInterval) }

    struct Packet { var at: TimeInterval; var linkId: String; var message: WCMessage; var replyLost: Bool }

    var now: TimeInterval = 1_000_000
    var sender = LinkSender()
    var receiver = LinkReceiver()
    var reachable = true
    var inFlight: [Packet] = []
    var replies: [(at: TimeInterval, linkId: String)] = []
    /// What the receiving app handed on, in order (the side effect that must happen once).
    var handled: [String] = []
    var gaveUp: [(String, LinkGiveUp)] = []
    var done: [String] = []
    var sends = 0
    /// Decides each send's fate, in order of sends.
    var fate: (Int, String) -> Fate = { _, _ in .deliver(delay: 0.1) }

    mutating func submit(_ message: WCMessage) {
        run(sender.submit(message, now: now, reachable: reachable))
    }

    mutating func run(_ actions: [LinkSender.Action]) {
        for action in actions {
            switch action {
            case .send(let id, let message):
                sends += 1
                switch fate(sends, id) {
                case .deliver(let d): inFlight.append(Packet(at: now + d, linkId: id, message: message, replyLost: false))
                case .replyLost(let d): inFlight.append(Packet(at: now + d, linkId: id, message: message, replyLost: true))
                case .duplicate(let d, let again):
                    inFlight.append(Packet(at: now + d, linkId: id, message: message, replyLost: false))
                    inFlight.append(Packet(at: now + again, linkId: id, message: message, replyLost: false))
                case .notReachable:
                    sender.failed(id, now: now, mayHaveArrived: false)  // WCSession's error handler, before it left
                }
            case .gaveUp(let id, _, let why):
                gaveUp.append((id, why))
            }
        }
    }

    /// Advances the clock in 0.1 s steps, delivering packets and replies when due and ticking the sender.
    mutating func advance(_ seconds: TimeInterval) {
        let end = now + seconds
        while now < end {
            now += 0.1
            for packet in inFlight.filter({ $0.at <= now }) {
                let d = packet.message.dictionary()
                if receiver.receive(dictionary: d, now: now) == .deliver { handled.append(packet.linkId) }
                if !packet.replyLost { replies.append((now + 0.05, packet.linkId)) }
            }
            inFlight.removeAll { $0.at <= now }
            for reply in replies.filter({ $0.at <= now }) where sender.acked(reply.linkId) != nil { done.append(reply.linkId) }
            replies.removeAll { $0.at <= now }
            run(sender.tick(now: now, reachable: reachable))
        }
    }
}

private func decision(_ id: String, approval: String = "oc-1", _ choice: ApprovalChoice = .approve) -> WCMessage {
    .approvalDecision(ApprovalDecisionAsk(id: id, timestamp: 1_000_000, approvalId: approval, decision: choice))
}

private func reply(_ id: String, _ text: String = "On my way") -> WCMessage {
    .replyRequest(ReplyAsk(id: id, timestamp: 1_000_000, threadId: "t-1", source: .gmail, text: text, confirmed: true))
}

@Suite("watch-link step 1: ids, acks, retry, no doubles")
struct WatchLinkTests {
    @Test func linkIdIsTheMessagesOwnTypeAndId() {
        #expect(LinkWire.linkId(of: decision("a1")) == "approval_decision:a1")
        #expect(LinkWire.linkId(of: reply("r1")) == "reply_request:r1")
        // A message read back from the wire (a retry, RetryQueue's copy on disk) has the same id.
        let back = WCMessage(dictionary: decision("a1").dictionary())!
        #expect(LinkWire.linkId(of: back) == "approval_decision:a1")
        #expect(LinkWire.ack("x") as? [String: String] == ["link_ack": "x"])
    }

    @Test func retryQueuesCopyOnDiskKeepsTheLinkId() {
        var queue = RetryQueue()
        queue.enqueue(reply("r9"), now: 10)
        let restored = RetryQueue(plist: queue.plist())
        #expect(restored.items.map { LinkWire.linkId(of: $0.message) } == ["reply_request:r9"])
    }

    @Test func onlyActionsAndTheirAnswersAreAcked() {
        #expect(LinkPolicy.isAcked(decision("a")))
        #expect(LinkPolicy.isAcked(reply("r")))
        #expect(!LinkPolicy.isAcked(.digestRequest(id: "d", timestamp: 1)))
        let chunk = TalkChunk(id: "t", sessionId: "s", audioData: Data([1]), chunkIndex: 0, totalChunks: 1, isFinal: true,
                              timestamp: 1, context: WatchContext())
        #expect(!LinkPolicy.isAcked(.talkRequest(chunk)))  // Talk audio has its own resend and door
    }

    @Test func backoffDoublesThenHolds() {
        #expect((1...7).map { LinkBackoff.delay(afterAttempt: $0) } == [1, 2, 4, 8, 15, 15, 15])
    }

    @Test func cleanPathSendsOnceAndIsDone() {
        var s = FakeSession()
        s.submit(decision("a1"))
        s.advance(5)
        #expect(s.sends == 1 && s.handled == ["approval_decision:a1"] && s.done == ["approval_decision:a1"])
        #expect(s.sender.isEmpty && s.gaveUp.isEmpty)
    }

    @Test func aDroppedSendIsRetriedWithBackoffAndRunsOnce() {
        var s = FakeSession()
        s.fate = { n, _ in n <= 2 ? .notReachable : .deliver(delay: 0.2) }
        s.submit(reply("r1"))
        s.advance(0.5)
        #expect(s.sends == 1 && s.handled.isEmpty)  // waits 1 s before the second attempt
        s.advance(10)
        #expect(s.sends == 3 && s.handled == ["reply_request:r1"] && s.done == ["reply_request:r1"])
    }

    @Test func aLostReplyMeansARetryThatTheReceiverDropsButAcks() {
        var s = FakeSession()
        s.fate = { n, _ in n == 1 ? .replyLost(delay: 0.1) : .deliver(delay: 0.1) }
        s.submit(decision("a2"))
        s.advance(LinkPolicy.attemptTimeout + 5)
        #expect(s.sends == 2)
        #expect(s.handled == ["approval_decision:a2"])  // the approval ran once
        #expect(s.done == ["approval_decision:a2"] && s.gaveUp.isEmpty)
    }

    @Test func aDuplicatedMessageIsHandedOnOnce() {
        var s = FakeSession()
        s.fate = { _, _ in .duplicate(delay: 0.1, again: 3) }
        s.submit(reply("r2"))
        s.advance(10)
        #expect(s.handled == ["reply_request:r2"] && s.done == ["reply_request:r2"])
    }

    @Test func reorderedAndDelayedMessagesEachRunOnce() {
        var s = FakeSession()
        s.fate = { n, _ in n == 1 ? .deliver(delay: 4) : .deliver(delay: 0.1) }  // the first overtaken by the second
        s.submit(reply("first"))
        s.submit(reply("second"))
        s.advance(10)
        #expect(s.handled == ["reply_request:second", "reply_request:first"])
        #expect(Set(s.done) == ["reply_request:first", "reply_request:second"] && s.gaveUp.isEmpty)
    }

    @Test func neverReachableGivesUpAsNotSent() {
        var s = FakeSession()
        s.reachable = false
        s.submit(decision("a3"))
        s.advance(LinkPolicy.retryWindow(of: decision("a3")) + 1)
        #expect(s.sends == 0 && s.handled.isEmpty)
        #expect(s.gaveUp.map(\.1) == [.notSent])
    }

    @Test func everyAttemptFailingBeforeItLeftIsNotSent() {
        var s = FakeSession()
        s.fate = { _, _ in .notReachable }
        s.submit(decision("a4"))
        s.advance(LinkPolicy.retryWindow(of: decision("a4")) + 1)
        #expect(s.sends > 3 && s.handled.isEmpty && s.gaveUp.map(\.1) == [.notSent])
    }

    @Test func repliesAlwaysLostGiveUpAsUnknownNeverDoneAndRanOnce() {
        var s = FakeSession()
        s.fate = { _, _ in .replyLost(delay: 0.1) }
        s.submit(reply("r3"))
        s.advance(LinkPolicy.retryWindow(of: reply("r3")) + LinkPolicy.attemptTimeout + 1)
        #expect(s.handled == ["reply_request:r3"])
        #expect(s.done.isEmpty && s.gaveUp.map(\.1) == [.unknown])
    }

    @Test func theIPhoneComingBackSendsWhatWaited() {
        var s = FakeSession()
        s.reachable = false
        s.submit(reply("r4"))
        s.advance(20)
        #expect(s.sends == 0)
        s.reachable = true
        s.advance(1)
        #expect(s.handled == ["reply_request:r4"] && s.done == ["reply_request:r4"])
    }

    @Test func theSameMessageSubmittedTwiceIsSentOnce() {
        var s = FakeSession()
        s.submit(reply("r5"))
        s.submit(reply("r5"))
        s.advance(3)
        #expect(s.sends == 1 && s.handled.count == 1)
    }

    @Test func nextWakeIsTheEarliestDueOrTimeout() {
        var sender = LinkSender()
        _ = sender.submit(decision("w1"), now: 100, reachable: true)
        #expect(sender.nextWake(now: 100) == 100 + LinkPolicy.attemptTimeout)
        sender.failed("approval_decision:w1", now: 101, mayHaveArrived: false)
        #expect(sender.nextWake(now: 101) == 102)
        #expect(LinkSender().nextWake(now: 1) == nil)
    }

    /// Many messages over a link that drops, delays, duplicates and reorders (a fixed seed): nothing runs twice, every
    /// message that was acked ran exactly once, and one given up as "not sent" never ran.
    @Test func soakOverABadLink() {
        var rng = SeededRandom(seed: 27)
        var s = FakeSession()
        var fates: [Int: FakeSession.Fate] = [:]
        for n in 1...4000 {
            switch rng.next() % 10 {
            case 0, 1: fates[n] = .notReachable
            case 2: fates[n] = .replyLost(delay: Double(rng.next() % 30) / 10)
            case 3: fates[n] = .duplicate(delay: 0.1, again: Double(rng.next() % 50) / 10)
            default: fates[n] = .deliver(delay: Double(rng.next() % 40) / 10)
            }
        }
        s.fate = { n, _ in fates[n] ?? .deliver(delay: 0.1) }
        for i in 0..<150 {
            s.submit(i % 3 == 0 ? decision("d\(i)", approval: "ap\(i)") : reply("r\(i)"))
            s.advance(Double(rng.next() % 20) / 10)
        }
        s.advance(400)
        #expect(Set(s.handled).count == s.handled.count)  // never twice
        #expect(s.done.allSatisfy { s.handled.contains($0) })
        for (id, why) in s.gaveUp where why == .notSent { #expect(!s.handled.contains(id)) }
        #expect(s.done.count + s.gaveUp.count == 150 && s.sender.isEmpty)
    }

    // MARK: receiver

    @Test func receiverKeepsIdsForADayAndABitThenForgets() {
        var r = LinkReceiver()
        #expect(r.receive("a", now: 0) == .deliver)
        #expect(r.receive("a", now: 24 * 3600) == .repeated)
        #expect(r.receive("a", now: LinkReceiver.keepFor + 1) == .deliver)
    }

    @Test func receiverIsBoundedOldestOut() {
        var r = LinkReceiver()
        for i in 0..<(LinkReceiver.capacity + 10) { _ = r.receive("id\(i)", now: Double(i)) }
        #expect(r.seen.count <= LinkReceiver.capacity)
        #expect(r.seen["id0"] == nil && r.seen["id\(LinkReceiver.capacity + 9)"] != nil)
    }

    @Test func receiverOnDiskRoundTripsAndPassesOtherMessages() {
        var r = LinkReceiver()
        _ = r.receive(dictionary: reply("r").dictionary(), now: 5)
        var back = LinkReceiver(plist: r.plist() as [String: Any])
        #expect(back.receive(dictionary: reply("r").dictionary(), now: 6) == .repeated)
        let digest = WCMessage.digestRequest(id: "d", timestamp: 1).dictionary()
        #expect(back.receive(dictionary: digest, now: 7) == .deliver && back.receive(dictionary: digest, now: 8) == .deliver)
    }

    @Test func gateSavesOnlyNewIds() {
        final class Saves: @unchecked Sendable { var count = 0 }
        let saves = Saves()
        let gate = LinkReceiverGate(LinkReceiver()) { _ in saves.count += 1 }
        #expect(gate.receive(dictionary: reply("g").dictionary(), now: 1) == .deliver)
        #expect(gate.receive(dictionary: reply("g").dictionary(), now: 2) == .repeated)
        #expect(saves.count == 1)
        gate.removeAll()
        #expect(gate.receive(dictionary: reply("g").dictionary(), now: 3) == .deliver)
    }

    // MARK: an approval tapped twice runs once

    @Test func anApprovalTappedTwiceRunsOnce() {
        var once = ActionOnce()
        let key = ActionOnce.key(for: decision("tap1", approval: "oc-7"))!
        #expect(key == ActionOnce.key(for: decision("tap2", approval: "oc-7")))  // two taps, two ids, one approval
        #expect(once.begin(key) == .run)
        #expect(once.begin(key) == .inFlight)  // the second tap while the first is on its way
        once.finish(key, landed: true)
        #expect(once.begin(key) == .alreadyLanded)
    }

    @Test func aDecisionThatDidNotLandMayBeMadeAgain() {
        var once = ActionOnce()
        let key = "approval:oc-8"
        _ = once.begin(key)
        once.finish(key, landed: false)
        #expect(once.begin(key) == .run)
        #expect(ActionOnce.key(for: .jobStop(JobStopAsk(id: "j", timestamp: 1, server: "hermes", job: "j1"))) == "job:hermes/j1")
        #expect(ActionOnce.key(for: reply("x")) == nil)
    }

    @Test func twoTapsOverADuplicatingLinkRunTheApprovalOnce() {
        var s = FakeSession()
        var once = ActionOnce()
        s.fate = { _, _ in .duplicate(delay: 0.1, again: 0.5) }
        s.submit(decision("tapA", approval: "oc-9"))
        s.submit(decision("tapB", approval: "oc-9"))
        s.advance(5)
        var ran = 0
        for id in s.handled {
            let ask = id == "approval_decision:tapA" ? decision("tapA", approval: "oc-9") : decision("tapB", approval: "oc-9")
            if once.begin(ActionOnce.key(for: ask)!) == .run { ran += 1; once.finish(ActionOnce.key(for: ask)!, landed: true) }
        }
        #expect(s.handled.count == 2 && ran == 1)
    }

    // MARK: the link status ages out

    @Test func linkStatusAgesOut() {
        var fresh = LinkFreshness()
        #expect(!fresh.isFresh(now: 0) && fresh.staleAge(now: 0) == nil)
        fresh.heard(at: 1_000)
        #expect(fresh.isFresh(now: 1_000 + LinkFreshness.maxAge))
        #expect(fresh.staleAge(now: 1_000 + 2 * 3600) == "2h")
        fresh.heard(at: 500)  // an older report does not move it back
        #expect(fresh.heardAt == 1_000)
    }

    @Test func aStaleStatusIsNotShownAsCurrent() {
        var inputs = WatchLinkInputs()
        inputs.phone = PhoneLinkReport(network: .wifi, bridgeDown: .pcAsleep, lowPower: false, timestamp: 1)
        #expect(WatchLinkText.banner(inputs) != nil)
        inputs.statusStaleAge = "2h"
        #expect(WatchLinkText.banner(inputs) == "Status from 2h ago - open Amika on iPhone")
        inputs.phone = nil  // and "connected" (no banner) is not what an old status shows either
        #expect(WatchLinkText.banner(inputs) == WatchLinkText.statusOld("2h"))
        inputs.iPhoneReachable = false  // the iPhone being away is live, and says more
        #expect(WatchLinkText.banner(inputs) != WatchLinkText.statusOld("2h"))
    }

    // MARK: R-022: a crisis turn from the Watch is never doubled

    @Test func aTalkChunkRepeatedAfterItsTurnEndedMakesNoSecondTurn() {
        var door = WatchTurnDoor(marker: { false })
        let last = TalkChunk(id: "crisis-talk", sessionId: "s", audioData: Data([1, 2]), chunkIndex: 0, totalChunks: 1,
                             isFinal: true, timestamp: 100, context: WatchContext())
        #expect(door.chunk(last, at: 100) == .take)
        door.add(last, at: 100)
        #expect(door.poll(at: 100.1).map(\.id) == ["crisis-talk"])  // complete: one turn
        #expect(door.chunk(last, at: 101) == .finishedAlready)  // the duplicate: no second turn
        #expect(door.poll(at: 102).isEmpty)
    }
}

/// A small fixed-seed generator (SplitMix64), so the soak test is the same on every run.
private struct SeededRandom {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
