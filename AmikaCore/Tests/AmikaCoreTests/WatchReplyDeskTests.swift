import Foundation
import Testing
@testable import AmikaCore

/// The Bridge as the iPhone's real BridgeClient sees it: a status and a body per call, every request kept.
private final class ReplyBridge: HTTPTransport, @unchecked Sendable {
    var answers: [Result<HTTPResponse, Error>]
    private(set) var requests: [HTTPRequest] = []
    init(_ answers: [Result<HTTPResponse, Error>]) { self.answers = answers }
    func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        requests.append(request)
        return try answers.removeFirst().get()
    }
    var bodies: [[String: Any]] {
        requests.compactMap { $0.body.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any] }
    }
}

private func json(_ status: Int, _ body: String) -> Result<HTTPResponse, Error> {
    .success(HTTPResponse(status: status, headers: ["Content-Type": "application/json"], body: Data(body.utf8)))
}

private let ask = ReplyAsk(id: "w-1", timestamp: 100, threadId: "t-dinner", source: .gmail, text: "Yes, 7 works.", confirmed: true)

/// One request through the desk and the real client, as PhoneModel does it.
private func handle(_ ask: ReplyAsk, _ desk: inout WatchReplyDesk, _ bridge: ReplyBridge, now: TimeInterval = 200) async throws -> ReplyResult? {
    let client = try BridgeClient(baseURL: URL(string: "http://127.0.0.1:8765")!, apiKey: "made-up-key", transport: bridge)
    switch desk.receive(ask, now: now) {
    case .ignore: return nil
    case .answer(let result): return result
    case .send(let request):
        let outcome: Result<ReplyResponse, Error>
        do { outcome = .success(try await client.reply(request)) } catch { outcome = .failure(error) }
        return desk.finish(ask, outcome, now: now)
    }
}

@Suite("A reply dictated on the Watch, on the iPhone (WatchReplyDesk)")
struct WatchReplyDeskTests {
    @Test func sentGoesToTheBridgeConfirmedAndTellsTheWatchSent() async throws {
        var desk = WatchReplyDesk()
        let bridge = ReplyBridge([json(200, #"{"success":true,"error":""}"#)])
        let result = try #require(try await handle(ask, &desk, bridge))
        #expect(result == ReplyResult(id: "w-1", timestamp: 200, threadId: "t-dinner", success: true, error: ""))
        #expect(bridge.requests.count == 1 && bridge.requests[0].method == "POST" && bridge.requests[0].url.path == "/reply")
        let body = try #require(bridge.bodies.first)
        #expect(body["thread_id"] as? String == "t-dinner" && body["source"] as? String == "gmail")
        #expect(body["text"] as? String == "Yes, 7 works." && body["confirmed"] as? Bool == true)
        #expect(bridge.requests[0].headers["X-API-Key"] == "made-up-key")
    }

    @Test func refusedByTheBridgeTellsTheWatchWhy() async throws {
        let cases: [(Int, String, String)] = [
            (404, "unknown_thread", "this message is no longer in the digest. Pull to refresh"),
            (409, "source_disconnected", MailReconnect.badge(.gmail)),
            (502, "send_failed", "Gmail did not take it"),
            (503, "source_throttled", "Gmail is busy. Try again in a minute"),
            (400, "confirmation_required", "confirm the reply first"),
        ]
        for (status, word, why) in cases {
            var desk = WatchReplyDesk()
            let bridge = ReplyBridge([json(status, #"{"success":false,"error":"\#(word)"}"#)])
            let result = try #require(try await handle(ask, &desk, bridge))
            #expect(!result.success && result.error == why, "\(status) \(word): \(result.error)")
            #expect(!result.error.hasPrefix("Not sent"), "the Watch writes 'Not sent - ' itself")
        }
    }

    @Test func bridgeDownTellsTheWatchNotSentAndARetryTriesAgain() async throws {
        var desk = WatchReplyDesk()
        let bridge = ReplyBridge([.failure(URLError(.cannotConnectToHost)), json(200, #"{"success":true,"error":""}"#)])
        let down = try #require(try await handle(ask, &desk, bridge))
        #expect(!down.success && down.error == BridgeError.unreachable("").userMessage)
        #expect(ReplyTracker.Status.failed(down.error).text == "Not sent - Bridge offline - Check Mac is on")
        // The Watch's queued retry of the same request: the Bridge was never reached, so it is asked now.
        let again = try #require(try await handle(ask, &desk, bridge, now: 300))
        #expect(again.success && bridge.requests.count == 2)
    }

    @Test func wrongKeyIsNotSentWithTheReason() async throws {
        var desk = WatchReplyDesk()
        let bridge = ReplyBridge([json(401, #"{"detail":"unauthorized"}"#)])
        let result = try #require(try await handle(ask, &desk, bridge))
        #expect(!result.success && result.error == "Bridge auth failed - Check API key")
    }

    @Test func unconfirmedNeverReachesTheBridge() async throws {
        var desk = WatchReplyDesk()
        var unconfirmed = ask
        unconfirmed.confirmed = false
        let bridge = ReplyBridge([])
        let result = try #require(try await handle(unconfirmed, &desk, bridge))
        #expect(!result.success && result.error == WatchReplyDesk.unconfirmed && bridge.requests.isEmpty)
    }

    @Test func demoThreadAndEmptyTextNeverReachTheBridge() async throws {
        var desk = WatchReplyDesk()
        let bridge = ReplyBridge([])
        var demo = ask
        demo.id = "w-demo"
        demo.threadId = "demo-1"
        var empty = ask
        empty.id = "w-empty"
        empty.text = "  \n"
        #expect(try await handle(demo, &desk, bridge)?.error == WatchReplyDesk.demo)
        #expect(try await handle(empty, &desk, bridge)?.success == false)
        #expect(bridge.requests.isEmpty)
    }

    @Test func queuedRetryOfASentReplyIsAnsweredWithoutASecondEmail() async throws {
        var desk = WatchReplyDesk()
        let bridge = ReplyBridge([json(200, #"{"success":true,"error":""}"#)])
        _ = try await handle(ask, &desk, bridge)
        // The Watch never heard back and its RetryQueue sends the same request hours later.
        let again = try #require(try await handle(ask, &desk, bridge, now: 200 + 20 * 3600))
        #expect(again.success && again.id == ask.id && bridge.requests.count == 1)
        // The user's own Retry is a new request: it goes.
        var retry = ask
        retry.id = "w-2"
        bridge.answers = [json(200, #"{"success":true,"error":""}"#)]
        #expect(try await handle(retry, &desk, bridge)?.success == true && bridge.requests.count == 2)
    }

    @Test func aCopyArrivingWhileTheFirstIsOnItsWayIsIgnored() {
        var desk = WatchReplyDesk()
        guard case .send = desk.receive(ask, now: 1) else { Issue.record("not sent"); return }
        #expect(desk.receive(ask, now: 2) == .ignore)
        let result = desk.finish(ask, .success(ReplyResponse(success: true)), now: 3)
        #expect(result.success)
        #expect(desk.receive(ask, now: 4) == .answer(ReplyResult(id: "w-1", timestamp: 4, threadId: "t-dinner", success: true, error: "")))
    }

    @Test func remembersABoundedFewForTwoDaysAndSurvivesARelaunch() throws {
        var desk = WatchReplyDesk()
        for n in 0..<60 {
            var one = ask
            one.id = "w-\(n)"
            _ = desk.receive(one, now: 0)
            _ = desk.finish(one, .success(ReplyResponse(success: true)), now: 0)
        }
        #expect(desk.answered.count == WatchReplyDesk.capacity && desk.answered.first?.id == "w-10")
        var copy = ask
        copy.id = "w-59"
        guard case .send = desk.receive(ask, now: 0) else { Issue.record("an unseen id must be sent"); return }
        let stored = try JSONEncoder().encode(desk)
        var relaunched = try JSONDecoder().decode(WatchReplyDesk.self, from: stored)
        #expect(relaunched.inFlight.isEmpty)  // nothing is running after a relaunch
        #expect(relaunched.receive(copy, now: 3600) == .answer(ReplyResult(id: "w-59", timestamp: 3600, threadId: "t-dinner", success: true, error: "")))
        guard case .send = relaunched.receive(copy, now: WatchReplyDesk.keptFor + 1) else { Issue.record("forgotten after two days"); return }
        relaunched.clear()
        #expect(relaunched.answered.isEmpty && relaunched.inFlight.isEmpty)
    }

    @Test func theResultCrossesTheWireAsTheWatchReadsIt() throws {
        var desk = WatchReplyDesk()
        _ = desk.receive(ask, now: 1)
        let result = desk.finish(ask, .success(ReplyResponse(success: false, error: "send_failed")), now: 2)
        let wire = WCMessage.replyResult(result).dictionary()
        #expect(wire["type"] as? String == "reply_result")
        #expect(WCMessage(dictionary: wire) == .replyResult(result))
        var tracker = ReplyTracker()
        tracker.start(id: ask.id, threadId: ask.threadId, source: .gmail, text: ask.text, queued: false, now: 0)
        #expect(tracker.result(id: result.id, success: result.success, error: result.error)?.text == "Not sent - Gmail did not take it")
    }

    @Test func launchSwitchHandsTheAppTheWatchsRequestsAndOnlyAnObserverOnThisMachine() throws {
        let wire: [[String: Any]] = [
            WCMessage.replyRequest(ask).dictionary(),
            ["type": "talk_request", "id": "x"],  // not a reply: left out
            WCMessage.replyRequest(ReplyAsk(id: "w-2", timestamp: 1, threadId: "t-2", source: .outlook, text: "ok", confirmed: false)).dictionary(),
        ]
        let encoded = try JSONSerialization.data(withJSONObject: wire).base64EncodedString()
        let arguments = ["-amika.bridgeURL", "http://127.0.0.1:8765", WatchReplyArguments.asks, encoded,
                         WatchReplyArguments.observer, "http://127.0.0.1:8766/watch"]
        let asks = WatchReplyArguments.requests(in: arguments)
        #expect(asks.map(\.id) == ["w-1", "w-2"] && asks[0] == ask && asks[1].source == .outlook && !asks[1].confirmed)
        #expect(WatchReplyArguments.observerURL(in: arguments)?.absoluteString == "http://127.0.0.1:8766/watch")
        // Switch off: nothing is injected.
        #expect(WatchReplyArguments.requests(in: ["-amika.bridgeURL", "http://127.0.0.1:8765"]).isEmpty)
        #expect(WatchReplyArguments.requests(in: [WatchReplyArguments.asks, "not base64!"]).isEmpty)
        for elsewhere in ["http://192.168.1.10:8766/watch", "https://127.0.0.1:8766/watch", "http://example.com/watch"] {
            #expect(WatchReplyArguments.observerURL(in: [WatchReplyArguments.observer, elsewhere]) == nil, "\(elsewhere)")
        }
        let result = ReplyResult(id: "w-1", timestamp: 5, threadId: "t-dinner", success: true, error: "")
        let posted = try #require(try JSONSerialization.jsonObject(with: WatchReplyArguments.body(result)) as? [String: Any])
        #expect(posted["type"] as? String == "reply_result" && posted["success"] as? Bool == true && posted["id"] as? String == "w-1")
    }
}
