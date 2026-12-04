// Runs on the macOS runner (.github/workflows/art-proof.yml, stage "reply"); not compiled in the Linux container.
import XCTest

/// Spec 13, "a reply dictated on the Watch sends", from the iPhone's side (docs/briefs/watch-reply.md): the real
/// iPhone app on a simulator, pointed at a real Bridge on the runner (.github/scripts/watch_reply.py: mock brain, the
/// Gmail fake with one made-up thread, a made-up key), is handed `reply_request` messages as the Watch sends them
/// (a DEBUG, simulator-only launch switch: paired-simulator WatchConnectivity does not work on the runner, F-ci-64).
/// The test reads what the fake Gmail received, the Bridge's own reply log, and each `reply_result` the app sent
/// the Watch (the app also posts it to the stand-in Watch beside the Bridge), from the file watch_reply.py keeps
/// (this runner has no plain-HTTP exception; a simulator reads the Mac's /tmp).
///
/// AMIKA_WATCH_REPLY (set by the workflow): "on" hands the app the requests; "off" launches the same app without the
/// switch, and both tests must then FAIL (the must-fail check). Anywhere else (ci.yml) they are skipped.
final class PhoneWatchReplyUITests: XCTestCase {
    /// watch_reply.py's ports, key, thread and text. Made up; the key is not a secret.
    static let bridgeURL = "http://127.0.0.1:8765"
    static let downURL = "http://127.0.0.1:8799"  // nothing listens here: the Bridge is down
    static let observer = "http://127.0.0.1:8766"
    static let stateFile = "/tmp/amika-watch-reply/state.json"
    static let bridgeKey = "watch-reply-made-up-key-0123456789abcdef"
    static let thread = "t-watch-reply-dinner"
    static let goneThread = "t-watch-reply-gone"
    static let text = "Yes, Friday at 7 works. See you there!"

    private var mode = ""

    override func setUpWithError() throws {
        continueAfterFailure = true
        let mode = ProcessInfo.processInfo.environment["AMIKA_WATCH_REPLY"] ?? ""
        guard mode == "on" || mode == "off" else { throw XCTSkip("the reply proof runs in .github/workflows/art-proof.yml (stage reply) only") }
        self.mode = mode
    }

    private func ask(_ id: String, thread: String, text: String, confirmed: Bool = true) -> [String: Any] {
        ["type": "reply_request", "id": id, "timestamp": Date().timeIntervalSince1970, "thread_id": thread, "source": "gmail",
         "text": text, "confirmed": confirmed]
    }

    @discardableResult
    private func launch(bridge: String, asks: [[String: Any]]) throws -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-amika.bridgeURL", bridge, "-AmikaUITestBridgeKey", Self.bridgeKey,
                               "-AmikaUITestWatchObserver", "\(Self.observer)/watch"]
        if mode == "on" {
            let wire = try JSONSerialization.data(withJSONObject: asks).base64EncodedString()
            app.launchArguments += ["-AmikaUITestWatchReply", wire]
        }
        app.launch()
        return app
    }

    /// "/gmail", "/watch" or "/replies": watch_reply.py's lists, as it last wrote them.
    private func get(_ path: String) -> [[String: Any]] {
        guard let data = FileManager.default.contents(atPath: Self.stateFile),
              let state = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [] }
        return state[String(path.dropFirst())] as? [[String: Any]] ?? []
    }

    /// The `reply_result` messages the app sent the Watch, waiting up to `timeout` for every id in `ids`.
    private func watchTold(_ ids: Set<String>, timeout: TimeInterval = 45) -> [String: [[String: Any]]] {
        let end = Date().addingTimeInterval(timeout)
        var byId: [String: [[String: Any]]] = [:]
        repeat {
            byId = Dictionary(grouping: get("/watch"), by: { $0["id"] as? String ?? "" })
            if ids.isSubset(of: Set(byId.keys)) { break }
            Thread.sleep(forTimeInterval: 1)
        } while Date() < end
        print("WATCH-REPLY [\(mode)] the Watch was told: \(byId)")
        return byId
    }

    private func check(_ told: [String: [[String: Any]]], _ id: String, success: Bool, says words: String,
                       file: StaticString = #filePath, line: UInt = #line) {
        let got = told[id] ?? []
        XCTAssertFalse(got.isEmpty, "the Watch was told nothing for \(id)", file: file, line: line)
        for message in got {
            XCTAssertEqual(message["type"] as? String, "reply_result", file: file, line: line)
            XCTAssertEqual(message["success"] as? Bool, success, "\(id): \(message)", file: file, line: line)
            let error = message["error"] as? String ?? ""
            // Swift's "".contains("") is false: a sent reply's error must be empty, a refusal's must hold the words.
            XCTAssertTrue(words.isEmpty ? error.isEmpty : error.contains(words), "\(id) says \(error)", file: file, line: line)
        }
    }

    /// Sent, sent again by the Watch's retry, refused by the Bridge (unknown thread), and never confirmed.
    func testA_SentInTheThreadOnceAndRefusalsSayNotSent() throws {
        try launch(bridge: Self.bridgeURL, asks: [
            ask("wr-sent", thread: Self.thread, text: Self.text),
            ask("wr-sent", thread: Self.thread, text: Self.text),  // the Watch's RetryQueue, same request again
            ask("wr-unknown", thread: Self.goneThread, text: "This thread is gone."),
            ask("wr-unconfirmed", thread: Self.thread, text: "Not confirmed on the Watch.", confirmed: false),
        ])
        let told = watchTold(["wr-sent", "wr-unknown", "wr-unconfirmed"])
        check(told, "wr-sent", success: true, says: "")
        check(told, "wr-unknown", success: false, says: "no longer in the digest")
        check(told, "wr-unconfirmed", success: false, says: "confirm the reply first")

        let gmail = get("/gmail")
        print("WATCH-REPLY [\(mode)] the fake Gmail got: \(gmail)")
        XCTAssertEqual(gmail.count, 1, "one dictation, one email (the retry and the refusals send nothing): \(gmail)")
        if let sent = gmail.first {
            XCTAssertEqual(sent["thread_id"] as? String, Self.thread, "sent in the thread")
            XCTAssertEqual(sent["text"] as? String, Self.text)
            XCTAssertEqual(sent["subject"] as? String, "Re: Dinner on Friday?")
            XCTAssertFalse((sent["in_reply_to"] as? String ?? "").isEmpty, "In-Reply-To names the message answered")
            XCTAssertTrue((sent["to"] as? String ?? "").contains("robin@example.com"))
        }

        let replies = get("/replies")
        print("WATCH-REPLY [\(mode)] the Bridge logged: \(replies)")
        let sentLines = replies.filter { $0["event"] as? String == "reply" && $0["thread_id"] as? String == Self.thread }
        XCTAssertEqual(sentLines.count, 1, "the Bridge was asked once for the thread: \(replies)")
        XCTAssertEqual(sentLines.first?["status"] as? String, "sent")
        XCTAssertTrue(replies.contains { $0["thread_id"] as? String == Self.goneThread && $0["status"] as? String == "unknown_thread" })
    }

    /// The Bridge is down: the Watch is told "Not sent", and nothing is sent.
    func testB_BridgeDownTellsTheWatchNotSent() throws {
        let before = get("/gmail").count
        try launch(bridge: Self.downURL, asks: [ask("wr-down", thread: Self.thread, text: "Sent while the Bridge is down.")])
        let told = watchTold(["wr-down"])
        check(told, "wr-down", success: false, says: "Bridge offline")
        XCTAssertEqual(get("/gmail").count, before, "nothing reached Gmail while the Bridge was down")
    }
}
