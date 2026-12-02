import Foundation

// A Bridge that lives inside the app, for UI tests only (launch argument -AmikaUITestBridge): the iPhone's real
// client and screens run against it with no network. Its answers are the contract's JSON; UITestBridgeTests decodes
// every one through BridgeClient, so it cannot drift from what the client reads.

public final class UITestBridge: HTTPTransport, @unchecked Sendable {
    public struct Options: OptionSet, Sendable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        /// Gmail's sign-in has expired (digest badge, Reconnect, a refused reply).
        public static let gmailDisconnected = Options(rawValue: 1)
        /// GET /export exists (bridge-ops).
        public static let export = Options(rawValue: 2)
        /// The first reply fails with send_failed; the next one goes through (Retry).
        public static let replyFailsOnce = Options(rawValue: 4)
        /// The PC's clock is 12 minutes ahead.
        public static let clockAhead = Options(rawValue: 8)
    }

    private let options: Options
    private let now: @Sendable () -> Date
    private let lock = NSLock()
    private var hidden: Set<String> = []
    private var replies = 0
    private var disconnected: Set<String> = []
    private var feedback = 0

    public init(options: Options = [], now: @escaping @Sendable () -> Date = { Date() }) {
        self.options = options
        self.now = now
        if options.contains(.gmailDisconnected) { disconnected.insert("gmail") }
    }

    /// From the app's launch arguments: -AmikaUITestBridge turns it on, the others pick a scenario.
    public static func fromLaunchArguments(_ arguments: [String]) -> UITestBridge? {
        guard arguments.contains("-AmikaUITestBridge") else { return nil }
        var options: Options = []
        if arguments.contains("-AmikaUITestGmailDisconnected") { options.insert(.gmailDisconnected) }
        if arguments.contains("-AmikaUITestExport") { options.insert(.export) }
        if arguments.contains("-AmikaUITestReplyFailsOnce") { options.insert(.replyFailsOnce) }
        if arguments.contains("-AmikaUITestClockAhead") { options.insert(.clockAhead) }
        return UITestBridge(options: options)
    }

    public var feedbackReceived: Int { lock.withLock { feedback } }

    public func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        let path = request.url.path.split(separator: "/").joined(separator: "/")
        let body = (request.body.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any]) ?? [:]
        return lock.withLock { answer(request.method, path, body) }
    }

    private var stamp: String { ISO8601.string(now(), timeZone: TimeZone(identifier: "UTC") ?? .current) }
    private var serverStamp: String {
        ISO8601.string(now().addingTimeInterval(options.contains(.clockAhead) ? 12 * 60 : 0), timeZone: TimeZone(identifier: "UTC") ?? .current)
    }

    private func json(_ object: Any, status: Int = 200) -> HTTPResponse {
        let data = (try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])) ?? Data()
        return HTTPResponse(status: status, headers: ["Content-Type": "application/json", ClockDrift.header: serverStamp], body: data)
    }

    private func status(_ source: String) -> String { disconnected.contains(source) ? "disconnected" : "connected" }

    private func action(_ applied: Bool = true) -> HTTPResponse {
        json(["success": true, "applied": applied, "updated_at": stamp, "until": NSNull(), "error": ""])
    }

    private func answer(_ method: String, _ path: String, _ body: [String: Any]) -> HTTPResponse {
        switch (method, path) {
        case ("GET", "health"):
            return json(["status": "ok", "openamika": "up", "gmail": status("gmail"), "outlook": status("outlook"),
                         "server_time": serverStamp, "version": "0.1.0"])
        case ("GET", "hourly-digest"):
            return digest()
        case ("GET", "digest/sources"):
            return json(["mode": "live", "muted_senders": [] as [String], "sources": ["gmail", "outlook"].map { source in
                ["source": source, "status": status(source), "account_email": "me@example.com", "last_sync": stamp, "error": ""]
            }])
        case ("POST", "digest/done"), ("POST", "digest/snooze"):
            if let id = body["thread_id"] as? String { hidden.insert(id) }
            return action()
        case ("POST", "digest/mute"):
            if let email = body["sender_email"] as? String {
                for item in Self.items where item["sender_email"] as? String == email { hidden.insert(item["id"] as? String ?? "") }
            }
            return action()
        case ("POST", "digest/disconnect"):
            if let source = body["source"] as? String { disconnected.remove(source) }
            return action()
        case ("POST", "reply"):
            replies += 1
            if disconnected.contains(body["source"] as? String ?? "") {
                return json(["success": false, "error": "source_disconnected"], status: 409)
            }
            if options.contains(.replyFailsOnce), replies == 1 { return json(["success": false, "error": "send_failed"], status: 502) }
            if let id = body["thread_id"] as? String { hidden.insert(id) }
            return json(["success": true, "error": ""])
        case ("GET", "chat/history"):
            let at = ISO8601.string(now().addingTimeInterval(-3_600), timeZone: TimeZone(identifier: "UTC") ?? .current)
            return json(["turns": [
                ["id": 1, "session_id": "ui-test", "role": "user", "text": "Good morning Amika", "at": at],
                ["id": 2, "session_id": "ui-test", "role": "amika", "text": "Good morning! Two people are waiting on you.", "at": at],
            ]])
        case ("GET", "debug"):
            return json(debug())
        case ("POST", "feedback"):
            feedback += 1
            return json(["received": true])
        case ("GET", "export") where options.contains(.export):
            return json(["chat": [] as [String], "digest": [] as [String], "settings": [:] as [String: String]])
        case ("POST", "settings"), ("GET", "settings"):
            return json(["detail": "not in the UI test Bridge"], status: 404)
        default:
            return json(["detail": "Not Found"], status: 404)
        }
    }

    static var items: [[String: Any]] { [
        ["id": "ui-g-1", "sender_name": "Sarah Lee", "sender_email": "sarah@example.com", "subject": "Dinner Friday?",
         "snippet": "Does 7 work for you?", "urgency": "NEEDS_REPLY", "urgency_reason": "Asked a question",
         "suggested_reply": "Yes, 7 works.", "received_at": "2026-12-01T14:45:00-05:00", "source": "gmail", "priority": "high",
         "has_attachment": true, "is_invite": false],
        ["id": "ui-o-1", "sender_name": "Lee Wong", "sender_email": "lee@example.org", "subject": "Planning sync",
         "snippet": "Lee invited you", "urgency": "NEEDS_REPLY", "urgency_reason": "Calendar invite: not answered yet",
         "suggested_reply": NSNull(), "received_at": "2026-12-01T14:30:00-05:00", "source": "outlook", "priority": "medium",
         "has_attachment": false, "is_invite": true],
    ] }

    private func digest() -> HTTPResponse {
        let shown = Self.items.filter { item in
            !hidden.contains(item["id"] as? String ?? "") && !disconnected.contains(item["source"] as? String ?? "")
        }
        return json(["digest_id": "ui-\(shown.count)-\(hidden.count)", "timestamp": stamp, "needs_reply_count": shown.count,
                     "waiting_count": 0, "items": shown, "summary": "You have \(shown.count) that need you.", "more_count": 98,
                     "source_status": ["gmail": status("gmail"), "outlook": status("outlook")]])
    }

    private func debug() -> [String: Any] {
        ["version": "0.1.0", "started_at": stamp, "uptime_s": 7_200, "server_time": serverStamp, "timezone": "UTC",
         "openamika_mode": "live", "openamika": "up", "last_talk_at": stamp, "last_digest_at": stamp, "last_look_at": NSNull(),
         "last_error_kind": NSNull(), "last_error_at": NSNull(), "errors_24h": 0, "auth_failures_24h": 0, "blocked_ips": 0,
         "last_purge_at": NSNull(), "last_purge_rows": NSNull(), "backup_age_days": 1.5, "bonjour": "advertising",
         "lan_only": true, "api_key_rotation": "none", "health_context_enabled": false, "health_context_age_s": NSNull(),
         "store_counts": ["feedback": feedback],
         "capabilities": options.contains(.export) ? ["export"] : [] as [String]]
    }
}
