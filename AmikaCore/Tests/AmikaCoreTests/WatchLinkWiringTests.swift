import Foundation
import Testing
@testable import AmikaCore

// watch-link step 8 (review-60 MUST 4): the core types are tested on their own; these pins hold each place the apps
// call them. The app targets do not build on Linux (D-07), so their sources are read as text (macOS CI compiles them).
// review-60 switched off both dedupe gates, the acked send, the seal check, beginOnce, the seal on the card and the
// stale-age input, and the suite still passed; each of those (and step 8's own wiring) is a pin here, and
// `eachPinFailsWithItsWiringOff` shows a pin fails when its line is commented out, deleted or bypassed.
@Suite("Watch link wiring: every call site of the link's core types is held")
struct WatchLinkWiringTests {
    struct Pin: Sendable {
        var file: String
        var line: String
        var why: String
        /// How many call sites carry it (a line used for both the approval and the job stop).
        var times = 1
    }

    static let pins: [Pin] = [
        // dedupe: a repeat is not handed on, on either side
        Pin(file: "AmikaWatch/Services/WatchConnectivityManager.swift",
            line: #"guard watchLinkSeen.receive(dictionary: dictionary, now: Date().timeIntervalSince1970) == .deliver else {"#,
            why: "the Watch's dedupe gate"),
        Pin(file: "AmikaPhone/Services/PhoneServices.swift",
            line: #"guard phoneLinkSeen.receive(dictionary: dictionary, now: Date().timeIntervalSince1970) == .deliver else {"#,
            why: "the iPhone's dedupe gate"),
        // the receiver acks with the link id
        Pin(file: "AmikaWatch/Services/WatchConnectivityManager.swift",
            line: #"replyHandler(LinkWire.linkId(of: message).map(LinkWire.ack) ?? [:])"#, why: "the Watch's ack reply"),
        Pin(file: "AmikaPhone/Services/PhoneServices.swift",
            line: #"replyHandler(LinkWire.linkId(of: message).map(LinkWire.ack) ?? [:])"#, why: "the iPhone's ack reply"),
        // the acked send, its ack and its give-up
        Pin(file: "AmikaWatch/Services/WatchConnectivityManager.swift",
            line: #"if LinkPolicy.isAcked(message) { return submitAcked(message, onGiveUp: onError) }"#,
            why: "the user's actions go through the acked link"),
        Pin(file: "AmikaWatch/Services/WatchConnectivityManager.swift",
            line: #"linkAckHandlers.removeValue(forKey: id)?()"#, why: "the caller hears the ack"),
        Pin(file: "AmikaWatch/Services/WatchConnectivityManager.swift",
            line: #"if let onAcked, LinkPolicy.isAcked(message), let id = LinkWire.linkId(of: message) { linkAckHandlers[id] = onAcked }"#,
            why: "an ack callback is kept for its message"),
        Pin(file: "AmikaWatch/Services/WatchConnectivityManager.swift",
            line: #"onRequeued?(item.message)"#, why: "a give-up the queue keeps is still pending"),
        // approvals: the seal goes out with the card, the iPhone checks it, and a decision runs once
        Pin(file: "AmikaWatch/Views/ApprovalCard.swift",
            line: #"cardSeal: ApprovalSeal.seal(card))"#, why: "the seal on the card"),
        Pin(file: "AmikaPhone/Views/SparksView.swift",
            line: #"switch ApprovalSeal.check(seal: ask.cardSeal, current: approvals.first { $0.id == ask.approvalId }, listRead: listRead) {"#,
            why: "the iPhone's seal check"),
        Pin(file: "AmikaPhone/Views/SparksView.swift", line: #"error: ApprovalSeal.cardChanged))"#,
            why: "a changed card is refused"),
        Pin(file: "AmikaPhone/Views/SparksView.swift", line: #"error: ApprovalSeal.goneError))"#,
            why: "a gone approval reads already handled"),
        Pin(file: "AmikaPhone/Views/SparksView.swift", line: #"once.wait(key, requestId: requestId)"#,
            why: "a second decision in flight waits for the first one's result"),
        Pin(file: "AmikaPhone/Views/SparksView.swift", line: #"for waiter in once.finish(key, landed: landed) {"#,
            why: "the waiters are answered"),
        Pin(file: "AmikaWatch/Views/ApprovalCard.swift",
            line: #"guard let target = requests.answered(result.id, now: now)?.target else { return }"#,
            why: "a late result after a give-up still settles the card"),
        Pin(file: "AmikaWatch/Views/ApprovalCard.swift",
            line: #"guard let self, self.requests.gaveUp(ask.id, now: self.now) != nil else { return }"#,
            why: "a give-up keeps the request for a late result (approval and job stop)", times: 2),
        Pin(file: "AmikaPhone/Services/PhoneServices.swift", line: #"if WatchOutbox.isAnswer(message) {"#,
            why: "the iPhone's answers wait in the outbox until the Watch acks them"),
        Pin(file: "AmikaWatch/ViewModels/WatchViewModel.swift",
            line: #"guard TypedTalk.giveUpApplies(to: turn, talkId: talkId, state: talk.state, careShown: lastCare != nil || lateCare != nil)"#,
            why: "a typed turn's give-up touches only that turn, never a care reply"),
        Pin(file: "AmikaPhone/Views/SparksView.swift",
            line: #"guard let key = ActionOnce.key(for: message), beginOnce(key, requestId: ask.id, target: ask.approvalId) else { return }"#,
            why: "an approval runs once"),
        Pin(file: "AmikaPhone/Views/SparksView.swift",
            line: #"guard let key = ActionOnce.key(for: message), beginOnce(key, requestId: ask.id, target: Job("#,
            why: "a job stop runs once"),
        Pin(file: "AmikaPhone/Views/SparksView.swift", line: #"switch once.begin(key) {"#, why: "beginOnce asks ActionOnce"),
        // the status ages out
        Pin(file: "AmikaWatch/Services/WatchResilience.swift",
            line: #"inputs.statusStaleAge = freshness.staleAge(now: Date().timeIntervalSince1970)"#, why: "the stale-age input"),
        Pin(file: "AmikaWatch/Services/WatchResilience.swift",
            line: #"self?.freshness.heard(at: Date().timeIntervalSince1970)"#, why: "a phone_link report is fresh"),
        Pin(file: "AmikaWatch/ViewModels/WatchViewModel.swift",
            line: #"WatchResilience.shared.statusHeard()"#, why: "a bridge_status is fresh"),
        // step 8: the reply follows the link, Retry keeps the id, "sent" only on the ack, a repeat idea is re-acked
        Pin(file: "AmikaWatch/ViewModels/WatchViewModel.swift",
            line: #"let sent = sendOrQueueToPhone(.replyRequest(ask), onAcked: replyAcked(ask.id))"#, why: "a reply hears its ack"),
        Pin(file: "AmikaWatch/ViewModels/WatchViewModel.swift",
            line: #"guard let entry = replies.retry(threadId: threadId, queued: false, now: now, newId: UUID().uuidString) else { return }"#,
            why: "Retry goes through the tracker (same id, or a new one after the iPhone refused it)"),
        Pin(file: "AmikaWatch/ViewModels/WatchViewModel.swift",
            line: #"let ask = ReplyAsk(id: entry.id, timestamp: now, threadId: entry.threadId, source: entry.source,"#,
            why: "Retry sends the same id"),
        Pin(file: "AmikaWatch/Services/WatchResilience.swift",
            line: #"if case .replyRequest(let ask) = message { model.replyLink(.gaveUp(id: ask.id, outcome)) }"#,
            why: "the thread screen hears the give-up's outcome"),
        Pin(file: "AmikaWatch/Services/WatchResilience.swift",
            line: #"if case .replyRequest(let ask) = message { self?.model?.replyLink(.requeued(id: ask.id)) }"#,
            why: "the thread screen hears the requeue"),
        Pin(file: "AmikaWatch/Services/WatchResilience.swift",
            line: #"case .replyRequest(let ask): self?.model?.replyLink(.resent(id: ask.id))"#, why: "the thread screen hears the resend"),
        Pin(file: "AmikaWatch/ViewModels/WatchViewModel.swift",
            line: #"self.banner = PhoneHandoffWords.sent"#, why: "\"Sent to iPhone\" only in the ack callback"),
        Pin(file: "AmikaPhone/Views/SparksView.swift", line: #"if ask.cardSeal != nil, !uiTestMode { listRead = await refresh() }"#,
            why: "a failed list read is known to the seal check"),
        Pin(file: "AmikaPhone/Views/SparksView.swift", line: #"error: ApprovalSeal.uncheckedError))"#,
            why: "an approval that could not be checked is not decided and not already handled"),
        Pin(file: "AmikaPhone/Models/PhoneModel.swift", line: #"switch ideaArrivals.arrive(idea.id, now: Date().timeIntervalSince1970) {"#,
            why: "a Quick Idea is deduped where it is screened, not at the link gate"),
        Pin(file: "AmikaPhone/Models/PhoneModel.swift", line: #"ideaArrivals.unread(idea.id)"#,
            why: "an idea the screen could not read is screened again when the Watch resends it"),
    ]

    /// True when `line` is in `text` as code at least `times` times: on lines that are not commented out, before any
    /// `//` on them.
    static func holds(_ line: String, in text: String, times: Int = 1) -> Bool {
        let needle = line.components(separatedBy: "//").first ?? line
        return text.components(separatedBy: "\n").filter { raw in
            (raw.components(separatedBy: "//").first ?? "").contains(needle)
        }.count >= times
    }

    @Test func everyCallSiteIsWired() throws {
        for pin in Self.pins {
            let text = try ResilienceAuditTests.source(pin.file)
            #expect(Self.holds(pin.line, in: text, times: pin.times), "\(pin.why): \(pin.file) lost \(pin.line)")
        }
    }

    @Test func eachPinFailsWithItsWiringOff() throws {
        for pin in Self.pins {
            let text = try ResilienceAuditTests.source(pin.file)
            let lines = text.components(separatedBy: "\n")
            let at = try #require(lines.firstIndex { $0.contains(pin.line) }, "\(pin.why)")
            var commented = lines
            commented[at] = "// " + lines[at]
            var deleted = lines
            deleted.remove(at: at)
            var bypassed = lines
            bypassed[at] = lines[at].replacingOccurrences(of: pin.line, with: "if true {")
            for off in [commented, deleted, bypassed] {
                #expect(!Self.holds(pin.line, in: off.joined(separator: "\n"), times: pin.times),
                        "\(pin.why): the pin would miss it off")
            }
        }
    }

    @Test func sendToPhoneSaysSentOnlyInTheAckCallback() throws {
        let text = try ResilienceAuditTests.source("AmikaWatch/ViewModels/WatchViewModel.swift")
        let start = try #require(text.range(of: "func sendToPhone(_ text: String) {"))
        let tail = text[start.upperBound...]
        let end = try #require(tail.range(of: "\n    }\n"))
        let body = String(tail[..<end.lowerBound])
        let open = try #require(body.range(of: "onAcked: {"))
        let close = try #require(body[open.upperBound...].range(of: "\n        })"))
        let inside = String(body[open.upperBound..<close.lowerBound])
        let outside = String(body[..<open.lowerBound]) + String(body[close.upperBound...])
        #expect(inside.contains("PhoneHandoffWords.sent") && inside.contains("Haptics.play(.success"))
        // Outside the callback: sending or queued, with a click, never "sent" or the success haptic.
        #expect(!outside.contains("PhoneHandoffWords.sent") && !outside.contains(".success"))
        #expect(outside.contains("PhoneHandoffWords.sending") && outside.contains("PhoneHandoffWords.queued"))
    }
}
