import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// The iPhone's client to the Bridge (spec 5.2, 25.3). Only the iPhone uses it: the Watch never talks to the
// Bridge (spec 2.2). The transport is a protocol so tests run without a network.

public struct HTTPRequest: Sendable, Equatable {
    public var method: String
    public var url: URL
    public var headers: [String: String]
    public var body: Data?
    public var timeout: TimeInterval
}

public struct HTTPResponse: Sendable, Equatable {
    public var status: Int
    public var headers: [String: String]
    public var body: Data

    public init(status: Int, headers: [String: String] = [:], body: Data = Data()) {
        self.status = status
        self.headers = headers
        self.body = body
    }

    /// Header lookup ignoring case, as HTTP requires.
    public func header(_ name: String) -> String? {
        headers.first { $0.key.caseInsensitiveCompare(name) == .orderedSame }?.value
    }
}

public protocol HTTPTransport: Sendable {
    func send(_ request: HTTPRequest) async throws -> HTTPResponse
}

public enum BridgeError: Error, Equatable, Sendable {
    /// 401: wrong API key. Spec 16.10: "Bridge auth failed - Check API key".
    case unauthorized
    /// 429: too many wrong keys from this IP; blocked for 10 minutes.
    case rateLimited
    /// The Bridge could not be reached (PC asleep, wrong IP, no Wi-Fi).
    case unreachable(String)
    /// Any other non-success status.
    case badStatus(Int)
    /// The body was not what the contract says.
    case invalidResponse
    /// The request was refused before sending (e.g. plain HTTP to a non-LAN host).
    case insecureURL(String)

    /// What the user sees (spec 16.10).
    public var userMessage: String {
        switch self {
        case .unauthorized: "Bridge auth failed - Check API key"
        case .rateLimited: "Too many wrong keys - Bridge blocked this phone for 10 minutes"
        case .unreachable: "Bridge offline - Check Mac is on"
        case .badStatus(let status): "Bridge error \(status)"
        case .invalidResponse: "Bridge sent something unexpected - Update the Bridge"
        case .insecureURL(let reason): reason
        }
    }
}

public enum DigestFetch: Sendable, Equatable {
    case fresh(DigestResponse, etag: String?)
    case notModified
}

public enum BridgeDevice: String, Sendable {
    case watch, phone
}

public final class BridgeClient: Sendable {
    public let baseURL: URL
    private let apiKey: String
    private let transport: HTTPTransport
    private let timeout: TimeInterval
    private let silenceLimit: TimeInterval

    /// `silenceLimit`: how long a stream may give no event (a test's own is shorter).
    public init(baseURL: URL, apiKey: String, transport: HTTPTransport, timeout: TimeInterval = 10,
                silenceLimit: TimeInterval = AwaitBound.bridgeSilence) throws {
        if case .rejected(let reason) = BridgeURLPolicy.check(baseURL) {
            throw BridgeError.insecureURL(reason)
        }
        self.baseURL = baseURL
        self.apiKey = apiKey
        self.transport = transport
        self.timeout = timeout
        self.silenceLimit = silenceLimit
    }

    public func health() async throws -> HealthResponse {
        let response = try await send("GET", "health", authenticated: false)
        try Self.check(response, allow: [200])
        return try Self.decode(HealthResponse.self, response.body)
    }

    /// The longest the Bridge waits for her whole reply (TALK_TIMEOUT_S): 30 s, what setup-mac.sh sets on an Intel Mac
    /// (D-73; replies took 15.6-17.9 s on GitHub's Intel runner, run 47023882878). Not measured on the user's Mac.
    public static let longestBridgeTalkTimeout: TimeInterval = 30
    /// Every wait for her turn, from this one place (intel-waits): the Bridge's longest TALK_TIMEOUT_S plus 5 s, so
    /// the Bridge's own 503 fallback ("can't talk right now") always arrives before the app gives up.
    public static let turnTimeout: TimeInterval = longestBridgeTalkTimeout + 5

    /// The longest a stream may go without an event of her reply. Not streamed, the whole turn comes at once: never
    /// shorter than that turn's own wait.
    var silence: MindBound {
        let limit = max(silenceLimit, transport is HTTPStreamTransport ? 0 : turnWait + 5)
        return MindBound(firstToken: limit, quiet: limit)
    }
    /// Her turn's wait: never shorter than `turnTimeout`, whatever timeout this client was made with.
    var turnWait: TimeInterval { max(timeout, Self.turnTimeout) }

    /// Her reply. A 503 still carries a reply (`fallback == true`, "Amika is sleeping…"), so it is returned, not thrown:
    /// the Watch must say something (spec 4.6, "Never silent-fail").
    public func talk(_ request: TalkRequest) async throws -> TalkResponse {
        let response = try await send("POST", "talk", body: try Self.encode(request), timeout: turnWait)
        try Self.check(response, allow: [200, 503])
        return try Self.decode(TalkResponse.self, response.body)
    }

    /// The Watch's spoken turn: speech to text, then her reply. A 503 still carries her fallback line.
    public func audio(_ request: AudioRequest) async throws -> AudioResponse {
        let response = try await send("POST", "audio", body: try Self.encode(request), timeout: turnWait)
        try Self.check(response, allow: [200, 503])
        return try Self.decode(AudioResponse.self, response.body)
    }

    /// `audio(_:)` plus the Bridge's stage timings from its `Server-Timing` header (empty when it sent none). For Amika Lab.
    public func audioTimed(_ request: AudioRequest) async throws -> (AudioResponse, [String: Double]) {
        let response = try await send("POST", "audio", body: try Self.encode(request), timeout: turnWait)
        try Self.check(response, allow: [200, 503])
        return (try Self.decode(AudioResponse.self, response.body), ServerTiming.parse(response.header("Server-Timing")))
    }

    public func digest(device: BridgeDevice, etag: String? = nil, forceRefresh: Bool = false) async throws -> DigestFetch {
        var path = "hourly-digest?device=\(device.rawValue)"
        if forceRefresh { path += "&force_refresh=true" }
        var headers: [String: String] = [:]
        if let etag, !forceRefresh { headers["If-None-Match"] = etag }
        let response = try await send("GET", path, headers: headers)
        if response.status == 304 { return .notModified }
        try Self.check(response, allow: [200])
        return .fresh(try Self.decode(DigestResponse.self, response.body), etag: response.header("ETag"))
    }

    /// Sends a reply. `confirmed` must be the user's own Yes; the Bridge refuses it otherwise.
    /// A refused send comes back as `success == false` with the Bridge's error word: "confirmation_required" (400),
    /// "unknown_thread" (404), "source_disconnected" / "source_not_connected" (409), "send_failed" (502),
    /// "source_throttled" (503). Keep the draft and offer Retry (spec 4.9).
    /// The Bridge sends nothing on the first request: it answers with a token for exactly this reply
    /// (bridge/reply_confirm.py), and the same reply goes again with it, once, only after the user's Yes. A Bridge
    /// from before that sends on the first request, as it did.
    public func reply(_ request: ReplyRequest) async throws -> ReplyResponse {
        let response = try await send("POST", "reply", body: try Self.encode(request))
        try Self.check(response, allow: [200, 400, 404, 409, 502, 503])
        let first = try Self.decode(ReplyResponse.self, response.body)
        guard request.confirmed, request.confirm == nil, response.status == 400, first.error == "confirmation_required",
              let token = try? Self.decode(ReplyConfirmToken.self, response.body).confirm, !token.isEmpty else { return first }
        var again = request
        again.confirm = token
        let sent = try await send("POST", "reply", body: try Self.encode(again))
        try Self.check(sent, allow: [200, 400, 404, 409, 502, 503])
        return try Self.decode(ReplyResponse.self, sent.body)
    }

    private struct ReplyConfirmToken: Decodable { var confirm: String }

    // MARK: - message triage actions (M5, local to the Bridge)

    /// Mute (or unmute) a sender: never NEEDS_REPLY again (spec 16.6).
    public func mute(_ request: MuteRequest) async throws -> DigestActionResponse {
        try await action("digest/mute", try Self.encode(request))
    }

    /// Hide a thread for `minutes` (default 60); it comes back if it still needs a reply.
    public func snooze(_ request: SnoozeRequest) async throws -> DigestActionResponse {
        try await action("digest/snooze", try Self.encode(request))
    }

    /// Mark Done on the Bridge only; Gmail/Outlook are not changed.
    public func markDone(_ request: DoneRequest) async throws -> DigestActionResponse {
        try await action("digest/done", try Self.encode(request))
    }

    /// Phone Settings: each account's status and address, and the muted senders.
    public func mailSources() async throws -> MailSourcesResponse {
        let response = try await send("GET", "digest/sources")
        try Self.check(response, allow: [200])
        return try Self.decode(MailSourcesResponse.self, response.body)
    }

    /// Settings, Disconnect Gmail/Outlook (spec 20.2): the Bridge deletes its token (and revokes it at Google).
    public func disconnectMail(_ source: MessageSource) async throws -> DigestActionResponse {
        try await action("digest/disconnect", try Self.encode(DisconnectRequest(source: source)))
    }

    private func action(_ path: String, _ body: Data) async throws -> DigestActionResponse {
        let response = try await send("POST", path, body: body)
        try Self.check(response, allow: [200, 400])
        return try Self.decode(DigestActionResponse.self, response.body)
    }

    /// The newest `limit` lines of the conversation (1...500), oldest first, for the Chat view.
    public func chatHistory(limit: Int = 50) async throws -> ChatHistory {
        let response = try await send("GET", "chat/history?limit=\(min(max(limit, 1), 500))")
        try Self.check(response, allow: [200])
        return try Self.decode(ChatHistory.self, response.body)
    }

    public func look(_ request: LookRequest) async throws -> LookResponse {
        let response = try await send("POST", "look", body: try Self.encode(request))
        try Self.check(response, allow: [200, 400, 413, 503])
        if response.status == 503 {
            // bridge-ops GPU guard (spec 17.4): {"error": "pc_busy"} with Retry-After. Any other 503 stays an error.
            struct Refusal: Decodable { var error: String }
            guard (try? JSONDecoder().decode(Refusal.self, from: response.body))?.error == LookResponse.pcBusyError else {
                throw BridgeError.badStatus(503)
            }
            return LookResponse(description: LookResponse.pcBusyText, timestamp: response.header("X-Server-Time") ?? "",
                                photoTaken: false, photoDeleted: true, error: LookResponse.pcBusyError)
        }
        return try Self.decode(LookResponse.self, response.body)
    }

    // MARK: - M6/M7: settings, health context, avatar, feedback, Delete All, debug

    /// The Bridge's copy of the settings (e.g. to restore them after reinstalling the app).
    public func settings() async throws -> SettingsResponse {
        let response = try await send("GET", "settings")
        try Self.check(response, allow: [200])
        return try Self.decode(SettingsResponse.self, response.body)
    }

    /// Sends the iPhone's settings (the source of truth, spec 16.8). Call it whenever the user changes one.
    public func updateSettings(_ settings: BridgeSettings) async throws -> SettingsResponse {
        let response = try await send("POST", "settings", body: try Self.encode(settings))
        try Self.check(response, allow: [200])
        return try Self.decode(SettingsResponse.self, response.body)
    }

    /// The Watch's latest health values. A 409 is returned, not thrown: `bridgeHasHealthOff` means "POST /settings again".
    public func sendHealthContext(_ request: HealthContextRequest) async throws -> HealthContextResponse {
        let response = try await send("POST", "health-context", body: try Self.encode(request))
        try Self.check(response, allow: [200, 409])
        return try Self.decode(HealthContextResponse.self, response.body)
    }

    public func avatarState() async throws -> AvatarStateResponse {
        let response = try await send("GET", "avatar-state")
        try Self.check(response, allow: [200])
        return try Self.decode(AvatarStateResponse.self, response.body)
    }

    public func sendFeedback(_ request: FeedbackRequest) async throws -> FeedbackResponse {
        let response = try await send("POST", "feedback", body: try Self.encode(request))
        try Self.check(response, allow: [200])
        return try Self.decode(FeedbackResponse.self, response.body)
    }

    /// Delete All on the Bridge (and OpenAmika's memory in live mode). Every outcome carries a body with counts and
    /// `userMessage`, so it is returned, not thrown. OpenAmika may wait for her to finish speaking and back her memory
    /// up first, so this call gets a long timeout.
    public func deleteAllData(force: Bool = false) async throws -> DeleteDataResponse {
        let response = try await send("DELETE", "data", body: try Self.encode(DeleteDataRequest(force: force)),
                                      timeout: Self.deleteTimeout)
        try Self.check(response, allow: [200, 202, 400, 409, 500, 502, 503])  // 202: finishing (RT-09)
        do {
            return try Self.decode(DeleteDataResponse.self, response.body)
        } catch where response.status != 200 {
            // No Delete All body (an unhandled Bridge error or a proxy answered in plain text): the status is the news.
            throw BridgeError.badStatus(response.status)
        }
    }

    public func debugInfo() async throws -> DebugInfo {
        let response = try await send("GET", "debug")
        try Self.check(response, allow: [200])
        return try Self.decode(DebugInfo.self, response.body)
    }

    /// GET /export (bridge-ops, spec 20.3): everything the Bridge keeps about the user, as one JSON file.
    public func exportData() async throws -> BridgeExport {
        let response = try await send("GET", "export")
        try Self.check(response, allow: [200])
        do {
            return try BridgeExport(json: response.body)
        } catch {
            throw BridgeError.invalidResponse
        }
    }

    /// The Bridge allows OpenAmika up to 120 s for a memory wipe; a little more so the answer is not cut off.
    public static let deleteTimeout: TimeInterval = 130

    // MARK: - Amika Lab (docs/LAB.md): counts and timings only

    /// Stores a Lab report on the Bridge (POST /diagnostics).
    public func postDiagnostics(_ report: LabReport) async throws -> DiagnosticsStored {
        let response = try await send("POST", "diagnostics", body: try report.json())
        try Self.check(response, allow: [200])
        return try Self.decode(DiagnosticsStored.self, response.body)
    }

    /// The Lab reports the Bridge holds, newest first (GET /diagnostics).
    public func listDiagnostics() async throws -> DiagnosticsList {
        let response = try await send("GET", "diagnostics")
        try Self.check(response, allow: [200])
        return try Self.decode(DiagnosticsList.self, response.body)
    }

    /// Crisis care Lab check (D-31): the guard screens 3 made-up lines on the PC (POST /crisis/selftest).
    /// A CPU-only guard can take tens of seconds per line, so this waits longer than a normal call.
    public func crisisSelftest() async throws -> CrisisSelftest {
        let response = try await send("POST", "crisis/selftest", timeout: Self.crisisSelftestTimeout)
        try Self.check(response, allow: [200])
        return try Self.decode(CrisisSelftest.self, response.body)
    }

    public static let crisisSelftestTimeout: TimeInterval = 180
    /// The Live2D switch (D-28): which of OpenAmika's models the Bridge can serve (GET /live2d/models).
    public func live2dModels() async throws -> Live2DModelsResponse {
        let response = try await send("GET", "live2d/models")
        try Self.check(response, allow: [200])
        return try Self.decode(Live2DModelsResponse.self, response.body)
    }

    /// One Live2D file for the web view, by a path `Live2DScheme.bridgePath(for:)` accepted. Any status comes back
    /// as is (the web runtime handles a 404); only paths under /live2d/ are sent.
    public func live2dFile(_ bridgePath: String) async throws -> HTTPResponse {
        guard bridgePath.hasPrefix("/live2d/") else { throw BridgeError.invalidResponse }
        return try await send("GET", String(bridgePath.dropFirst()), timeout: 30)
    }

    /// Amika's art from the PC (docs/ALIVE.md): the pack's index, or nil when the PC has none (404 `no_art_pack`:
    /// the apps keep what they have, else the placeholder). Checked whole by ArtPackIndex.decode.
    public func artIndex() async throws -> ArtPackIndex? {
        let response = try await send("GET", "art/manifest")
        if response.status == 404 { return nil }
        try Self.check(response, allow: [200])
        do {
            return try ArtPackIndex.decode(response.body)
        } catch {
            throw BridgeError.invalidResponse
        }
    }

    /// One file of the pack. Only names the index allows are asked for; the caller checks the hash (ArtPackStore.stage).
    public func artFile(target: String, name: String) async throws -> Data {
        guard ArtPackIndex.knownTargets.contains(target), ArtPackIndex.isSafeName(name),
              !name.hasSuffix(".mov") else { throw BridgeError.invalidResponse }
        let response = try await send("GET", "art/file/\(target)/\(name)", timeout: 60)
        try Self.check(response, allow: [200])
        return response.body
    }

    // MARK: - plumbing

    /// An authenticated request whose body is not JSON the client decodes (GET /export).
    func raw(_ method: String, _ path: String, timeout: TimeInterval? = nil) async throws -> HTTPResponse {
        try await send(method, path, timeout: timeout)
    }

    /// An authenticated request with a JSON body, for pieces in other files (BrainChoice.swift); the caller checks it.
    func raw<T: Encodable>(_ method: String, _ path: String, json: T, timeout: TimeInterval? = nil) async throws -> HTTPResponse {
        try await send(method, path, body: try Self.encode(json), timeout: timeout)
    }

    private func send(_ method: String, _ path: String, headers: [String: String] = [:], body: Data? = nil,
                      authenticated: Bool = true, timeout: TimeInterval? = nil) async throws -> HTTPResponse {
        guard let url = URL(string: path, relativeTo: baseURL.appendingSlash()) else { throw BridgeError.invalidResponse }
        var all = headers
        if authenticated { all["X-API-Key"] = apiKey }
        if body != nil { all["Content-Type"] = "application/json" }
        let request = HTTPRequest(method: method, url: url.absoluteURL, headers: all, body: body, timeout: timeout ?? self.timeout)
        do {
            return try await transport.send(request)
        } catch let error as BridgeError {
            throw error
        } catch {
            throw BridgeError.unreachable(String(describing: error))
        }
    }

    private static func check(_ response: HTTPResponse, allow: Set<Int>) throws {
        switch response.status {
        case 401: throw BridgeError.unauthorized
        case 429: throw BridgeError.rateLimited
        case let status where !allow.contains(status): throw BridgeError.badStatus(status)
        default: return
        }
    }

    private static func encode<T: Encodable>(_ value: T) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(value)
    }

    private static func decode<T: Decodable>(_ type: T.Type, _ data: Data) throws -> T {
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            throw BridgeError.invalidResponse
        }
    }

    // MARK: - Quick Idea (#17, bridge/ideas.py)

    /// Saves an idea. Resending the same id is harmless (200, `duplicate: true`).
    public func postIdea(_ request: IdeaRequest) async throws -> IdeaResponse {
        let response = try await send("POST", "ideas", body: try Self.encode(request))
        // idea-care: the Bridge's crisis screen held it (422 held_for_care): its own error, so the relay shows the card
        if IdeaDelivery.isHeldForCare(status: response.status, body: response.body) { throw IdeaHeldForCare() }
        try Self.check(response, allow: [200, 201])
        return try Self.decode(IdeaResponse.self, response.body)
    }

    /// Ideas the Bridge received after `since` (an ISO time with offset), oldest first.
    public func ideas(since: String? = nil, limit: Int = 100) async throws -> IdeasList {
        var path = "ideas?limit=\(limit)"
        if let since { path += "&since=\(QueryValue.encode(since))" }
        let response = try await send("GET", path)
        try Self.check(response, allow: [200])
        return try Self.decode(IdeasList.self, response.body)
    }
}

extension URL {
    fileprivate func appendingSlash() -> URL {
        absoluteString.hasSuffix("/") ? self : URL(string: absoluteString + "/") ?? self
    }
}

/// URLSession over the system's networking. The app uses this; tests use a fake.
public struct URLSessionTransport: HTTPTransport {
    /// RT-13 / review N5: nothing the Bridge answers (digest snippets, chat history, alerts) is kept on disk. The
    /// shared session's URLCache writes responses to Library/Caches, which Delete All would not reach; this one is
    /// ephemeral and has no cache at all. The digest's ETag is the client's own (If-None-Match, 304), not the cache's.
    public static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: configuration)
    }()

    public init() {}

    public func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        var urlRequest = URLRequest(url: request.url, timeoutInterval: request.timeout)
        urlRequest.httpMethod = request.method
        urlRequest.httpBody = request.body
        for (name, value) in request.headers { urlRequest.setValue(value, forHTTPHeaderField: name) }
        let (data, response) = try await Self.session.data(for: urlRequest)
        guard let http = response as? HTTPURLResponse else { throw BridgeError.invalidResponse }
        var headers: [String: String] = [:]
        for (key, value) in http.allHeaderFields {
            if let key = key as? String, let value = value as? String { headers[key] = value }
        }
        return HTTPResponse(status: http.statusCode, headers: headers, body: data)
    }
}

/// Spec 16.13 / 20.1 threat 7: plain HTTP only to a LAN address (with a warning); anything else must be HTTPS.
public enum BridgeURLPolicy {
    public enum Verdict: Equatable, Sendable {
        case ok
        case lanHTTP(warning: String)
        case rejected(String)
    }

    public static let lanWarning = "Plain HTTP: only use this on your home Wi-Fi. On public Wi-Fi, use Tailscale (HTTPS)."

    public static func check(_ url: URL) -> Verdict {
        guard let scheme = url.scheme?.lowercased(), let host = url.host?.lowercased(), !host.isEmpty else {
            return .rejected("Bridge URL must look like http://192.168.1.10:8000")
        }
        if scheme == "https" { return .ok }
        guard scheme == "http" else { return .rejected("Bridge URL must start with http:// or https://") }
        return isLAN(host) ? .lanHTTP(warning: lanWarning)
            : .rejected("Plain HTTP is only allowed to a LAN address. Use https:// (e.g. Tailscale) for \(host).")
    }

    static func isLAN(_ host: String) -> Bool {
        if host == "localhost" || host.hasSuffix(".local") { return true }
        let parts = host.split(separator: ".").compactMap { Int($0) }
        guard parts.count == 4, parts.allSatisfy({ (0...255).contains($0) }) else { return false }
        switch (parts[0], parts[1]) {
        case (10, _), (127, _), (192, 168): return true
        case (172, let second): return (16...31).contains(second)
        case (169, 254): return true
        default: return false
        }
    }
}

// MARK: - v1.5 approvals and helper jobs (docs/V15_DESIGN.md sections 2, 3)

extension BridgeClient {
    public func approvals() async throws -> ApprovalsResponse {
        let response = try await send("GET", "approvals")
        try Self.check(response, allow: [200])
        return try Self.decode(ApprovalsResponse.self, response.body)
    }

    /// The user's decision. 404 (unknown or expired), 409 (already decided or IoT statement not accepted) and 502
    /// (brain down) come back as an `ActionResult` with `ok == false`, so the caller can say why.
    public func decide(approvalId: String, _ decision: ApprovalChoice, text: String? = nil) async throws -> ActionResult {
        let path = "approvals/" + Self.pathSegment(approvalId)
        let response = try await send("POST", path, body: try Self.encode(ApprovalDecisionRequest(decision: decision, text: text)))
        try Self.check(response, allow: [200, 404, 409, 410, 502])
        return try Self.decode(ActionResult.self, response.body)
    }

    public func jobs() async throws -> JobsResponse {
        let response = try await send("GET", "jobs")
        try Self.check(response, allow: [200])
        return try Self.decode(JobsResponse.self, response.body)
    }

    /// The job is named in the body (POST /jobs/stop), not the path: the Bridge's router decodes "%2F" before it
    /// matches a route, so a "/" in a job id would never arrive in a path segment (review N8).
    public func stopJob(server: String, job: String) async throws -> ActionResult {
        let response = try await send("POST", "jobs/stop", body: try Self.encode(JobActionRequest(server: server, job: job)))
        try Self.check(response, allow: [200, 404, 422, 502])
        return try Self.decode(ActionResult.self, response.body)
    }

    public func answerJob(server: String, job: String, text: String) async throws -> ActionResult {
        let response = try await send("POST", "jobs/answer",
                                      body: try Self.encode(JobActionRequest(server: server, job: job, text: text)))
        try Self.check(response, allow: [200, 404, 422, 502])
        return try Self.decode(ActionResult.self, response.body)
    }

    /// One URL path segment: everything but unreserved characters is percent-encoded. Fine for approval ids (letters,
    /// digits, "-", "_", "."); not for names that may hold a "/" (the Bridge's router decodes "%2F" first): those go
    /// in a body.
    static func pathSegment(_ text: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return text.addingPercentEncoding(withAllowedCharacters: allowed) ?? text
    }
}

// MARK: - Lite Amika (docs/LITE.md)

extension BridgeClient {
    /// GET /persona/summary: the short persona summary the iPhone caches for Lite Amika.
    public func personaSummary() async throws -> PersonaSummary {
        let response = try await send("GET", "persona/summary")
        try Self.check(response, allow: [200])
        return try Self.decode(PersonaSummary.self, response.body)
    }

    /// Lite turns, once the Bridge is back: they join its chat history (docs/LITE.md).
    public func addLiteHistory(_ turns: [LiteTurn]) async throws -> LiteHistoryStored {
        let response = try await send("POST", "chat/history", body: try Self.encode(LiteHistoryUpload(turns: turns)))
        try Self.check(response, allow: [200])
        return try Self.decode(LiteHistoryStored.self, response.body)
    }

    /// The same Bridge with another timeout: Lite Amika probes a sleeping PC with a short one.
    public func withTimeout(_ seconds: TimeInterval) -> BridgeClient {
        // The URL already passed the policy check in init, so this cannot throw.
        (try? BridgeClient(baseURL: baseURL, apiKey: apiKey, transport: transport, timeout: seconds)) ?? self
    }
}

// MARK: - hourly clip (docs/HOURLY.md), appended by the hourly piece

extension BridgeClient {
    /// The hourly line in her voice as a WAV for a notification sound. Always a clip: without her TTS the Bridge
    /// sends its chime (`voice == "tone"`).
    public func hourlyClip(_ request: HourlyClipRequest) async throws -> HourlyClipResponse {
        let response = try await send("POST", "hourly/clip", body: try Self.encode(request))
        try Self.check(response, allow: [200])
        return try Self.decode(HourlyClipResponse.self, response.body)
    }
}

// MARK: - Our Story journal (docs/STORY.md), appended by the story piece

extension BridgeClient {
    /// The last `days` local dates' entries, newest first (GET /journal?days=).
    public func journal(days: Int = 30) async throws -> JournalList {
        let response = try await send("GET", "journal?days=\(days)")
        try Self.check(response, allow: [200])
        return try Self.decode(JournalList.self, response.body)
    }

    /// Writes today's entry now, or returns it when it exists (`created == false`).
    public func runJournal() async throws -> JournalRunResponse {
        let response = try await send("POST", "journal/run")
        try Self.check(response, allow: [200, 202])
        return try Self.decode(JournalRunResponse.self, response.body)
    }

    public func journalSettings() async throws -> JournalSettings {
        let response = try await send("GET", "journal/settings")
        try Self.check(response, allow: [200])
        return try Self.decode(JournalSettings.self, response.body)
    }

    public func updateJournalSettings(_ settings: JournalSettings) async throws -> JournalSettings {
        let response = try await send("POST", "journal/settings", body: try Self.encode(settings))
        try Self.check(response, allow: [200])
        return try Self.decode(JournalSettings.self, response.body)
    }

    /// The day's postcard PNG, or nil when there is none (yet). Kept in memory by the app, never in Photos.
    public func journalPostcard(date: String) async throws -> Data? {
        let response = try await send("GET", "journal/\(QueryValue.encode(date))/postcard")
        if response.status == 404 { return nil }
        try Self.check(response, allow: [200])
        return response.body.starts(with: [0x89, 0x50, 0x4E, 0x47]) ? response.body : nil
    }
}

// MARK: - heart & rituals (Moments.swift, bridge/moments.py), appended by the heart piece

extension BridgeClient {
    /// Above the Bridge's own budget for a moment (bridge/moments.py: digest 3 s + her voice 6 s), below the Watch's
    /// wait (MomentPolicy.watchWait): the Watch always gets an answer, even "unreachable".
    public static let momentTimeout: TimeInterval = 15

    /// POST /moments/claim: asks the Bridge's scheduler (the only proactive counter) for a moment.
    public func claimMoment(_ request: MomentClaimRequest) async throws -> MomentClaimResponse {
        let response = try await send("POST", "moments/claim", body: try Self.encode(request), timeout: Self.momentTimeout)
        try Self.check(response, allow: [200])
        return try Self.decode(MomentClaimResponse.self, response.body)
    }

    /// Last night's sleep goes along (the Bridge uses it only with Health Context on).
    public func morningBrief(sleepMinutes: Int? = nil) async throws -> MorningBrief {
        let path = sleepMinutes.map { "moments/morning?sleep_minutes=\(max(0, min($0, 1440)))" } ?? "moments/morning"
        let response = try await send("GET", path, timeout: Self.momentTimeout)
        try Self.check(response, allow: [200])
        return try Self.decode(MorningBrief.self, response.body)
    }
}

// MARK: - Lite Amika's model files (bridge/model_files.py, docs/LITE.md)

extension BridgeClient {
    /// The pinned Kokoro and Silero VAD files the Bridge serves (GET /models/manifest).
    public func modelManifest() async throws -> LiteModelManifest {
        let response = try await send("GET", "models/manifest")
        try Self.check(response, allow: [200])
        return try Self.decode(LiteModelManifest.self, response.body)
    }

    /// One file's bytes (GET /models/files/{sha256}). The Bridge may fetch it from Hugging Face first, so the timeout
    /// is long. The caller checks the SHA-256 again before keeping it.
    public func modelFile(_ file: LiteModelFile, timeout: TimeInterval = 300) async throws -> Data {
        guard file.sha256.count == 64, file.sha256.allSatisfy(\.isHexDigit) else { throw BridgeError.invalidResponse }
        let response = try await send("GET", "models/files/\(file.sha256)", timeout: timeout)
        try Self.check(response, allow: [200])
        guard response.body.count == file.size else { throw BridgeError.invalidResponse }
        return response.body
    }
}

// MARK: - v1.5 alerts and scheduled tasks (docs/V15_DESIGN.md sections 5, 6), appended by the alerts piece

extension BridgeClient {
    /// Alerts made after `since` (the last alert's `created_at`), oldest first.
    public func alerts(since: String? = nil, limit: Int = 50) async throws -> AlertsResponse {
        var path = "alerts?limit=\(limit)"
        if let since { path += "&since=\(QueryValue.encode(since))" }
        let response = try await send("GET", path)
        try Self.check(response, allow: [200])
        return try Self.decode(AlertsResponse.self, response.body)
    }

    public func reportFocus(_ report: FocusReport) async throws {
        let response = try await send("POST", "alerts/focus", body: try Self.encode(report))
        try Self.check(response, allow: [200])
    }

    /// One test alert through every channel (Settings, docs/BARK.md).
    public func sendTestAlert(kind: AlertKind = .notify) async throws -> AlertDelivery {
        let response = try await send("POST", "alerts/test", body: try Self.encode(["kind": kind.rawValue]))
        try Self.check(response, allow: [200])
        return try Self.decode(AlertDelivery.self, response.body)
    }

    public func scheduledTasks() async throws -> ScheduledTasksResponse {
        let response = try await send("GET", "scheduled-tasks")
        try Self.check(response, allow: [200])
        return try Self.decode(ScheduledTasksResponse.self, response.body)
    }

    public func createScheduledTask(_ task: ScheduledTaskCreate) async throws -> ScheduledTask {
        let response = try await send("POST", "scheduled-tasks", body: try Self.encode(task))
        try Self.check(response, allow: [201])
        return try Self.decode(ScheduledTask.self, response.body)
    }

    public func updateScheduledTask(id: String, _ update: ScheduledTaskUpdate) async throws -> ScheduledTask {
        let response = try await send("PATCH", "scheduled-tasks/" + Self.pathSegment(id), body: try Self.encode(update))
        try Self.check(response, allow: [200])
        return try Self.decode(ScheduledTask.self, response.body)
    }

    public func deleteScheduledTask(id: String) async throws {
        let response = try await send("DELETE", "scheduled-tasks/" + Self.pathSegment(id))
        try Self.check(response, allow: [200])
    }

    public func runScheduledTask(id: String) async throws -> ScheduledTaskRun {
        let response = try await send("POST", "scheduled-tasks/" + Self.pathSegment(id) + "/run")
        try Self.check(response, allow: [200])
        return try Self.decode(ScheduledTaskRun.self, response.body)
    }
}

// MARK: - streamed talk (docs/V15_DESIGN.md section 1), appended by the streaming piece

extension BridgeClient {
    /// The longest silence a stream may have before it counts as dead. The Bridge sends a keep-alive every 5 s.
    public static let streamIdleTimeout: TimeInterval = 20

    /// Her reply as it is made: status lines, her words, then each sentence with her voice, then `done` (or `error`).
    /// Throws before the first event when the Bridge refuses (401, 429, another status) or cannot be reached, and
    /// `BridgeError.unreachable` when the stream breaks off before `done`. Cancelling the task that reads it closes
    /// the stream, which the Bridge takes as a Stop.
    public func talkStream(_ request: TalkRequest) -> AsyncThrowingStream<StreamEvent, Error> {
        events("talk/stream") { try Self.encode(request) }
    }

    /// The Watch's spoken turn, streamed: `transcript` first, then as `talkStream`.
    public func audioStream(_ request: AudioRequest) -> AsyncThrowingStream<StreamEvent, Error> {
        events("audio/stream") { try Self.encode(request) }
    }

    /// Stop (spec 18.2): the turn in flight ends at once and her brain is told where she was cut off.
    public func stopTalk(sessionId: String, playedMs: Int? = nil) async throws -> TalkStopResponse {
        let response = try await send("POST", "talk/stop", body: try Self.encode(TalkStopRequest(sessionId: sessionId, playedMs: playedMs)))
        try Self.check(response, allow: [200])
        return try Self.decode(TalkStopResponse.self, response.body)
    }

    /// Listen-ahead: his end is confirmed (the Watch's final chunk, no voice since his pause): the provisional turn the
    /// Bridge holds for this session may speak. False: none was held.
    public func confirmTalk(sessionId: String) async throws -> Bool {
        let response = try await send("POST", "talk/confirm", body: try Self.encode(TalkConfirmRequest(sessionId: sessionId)))
        try Self.check(response, allow: [200])
        return try Self.decode(TalkConfirmResponse.self, response.body).confirmed
    }

    /// The same streamed events for another route (`lookStream`, LookTurn.swift).
    func streamedEvents(_ path: String, body: @escaping @Sendable () throws -> Data) -> AsyncThrowingStream<StreamEvent, Error> {
        events(path, body: body)
    }

    /// The Bridge's keep-alives (every 5 s) hold the connection open however long it says nothing of her reply, so the
    /// events themselves have a limit (review-62): past `silence` with none, the stream is closed (which the Bridge
    /// takes as Stop) and fails as a lost connection does.
    private func events(_ path: String, body: @escaping @Sendable () throws -> Data) -> AsyncThrowingStream<StreamEvent, Error> {
        let limit = silence.quiet
        return silence.stream(rawEvents(path, body: body), stage: "bridge-cut",
                       cut: { _ in BridgeError.unreachable("no part of her reply for \(Int(limit)) s") }, tick: min(1, silence.quiet / 4),
                       now: { ProcessInfo.processInfo.systemUptime },
                       pause: { try? await Task.sleep(nanoseconds: UInt64(max(0, $0) * 1_000_000_000)) })
    }

    private func rawEvents(_ path: String, body: @escaping @Sendable () throws -> Data) -> AsyncThrowingStream<StreamEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    var parser = StreamEventParser()
                    var ended = false
                    func deliver(_ events: [StreamEvent]) {
                        for event in events where !ended {
                            continuation.yield(event)
                            ended = event.isLast
                        }
                    }
                    let payload = try body()
                    if let streaming = transport as? HTTPStreamTransport {
                        let response = try await streamRequest(streaming, path, payload)
                        try Self.check(HTTPResponse(status: response.status, headers: response.headers), allow: [200])
                        for try await chunk in response.body {
                            deliver(parser.feed(chunk))
                            if ended { break }
                        }
                    } else {
                        // Not streamed: the whole turn comes in one body, so it gets the whole turn's wait.
                        let response = try await send("POST", path, body: payload, timeout: turnWait)
                        try Self.check(response, allow: [200])
                        deliver(parser.feed(response.body))
                    }
                    deliver(parser.finish())
                    continuation.finish(throwing: ended ? nil : BridgeError.unreachable("the stream ended before her reply did"))
                } catch let error as BridgeError {
                    continuation.finish(throwing: error)
                } catch is CancellationError {
                    continuation.finish(throwing: CancellationError())
                } catch {
                    continuation.finish(throwing: BridgeError.unreachable(String(describing: error)))
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private func streamRequest(_ streaming: HTTPStreamTransport, _ path: String, _ body: Data) async throws -> HTTPStreamResponse {
        guard let url = URL(string: path, relativeTo: baseURL.appendingSlash()) else { throw BridgeError.invalidResponse }
        let headers = ["X-API-Key": apiKey, "Content-Type": "application/json", "Accept": "text/event-stream"]
        return try await streaming.stream(HTTPRequest(method: "POST", url: url.absoluteURL, headers: headers, body: body,
                                                      timeout: Self.streamIdleTimeout))
    }
}

extension URLSessionTransport: HTTPStreamTransport {
    /// The body as URLSession receives it. One session per stream, ephemeral and without a cache like `session`;
    /// ending or dropping the returned stream cancels the request.
    public func stream(_ request: HTTPRequest) async throws -> HTTPStreamResponse {
        var urlRequest = URLRequest(url: request.url, timeoutInterval: request.timeout)
        urlRequest.httpMethod = request.method
        urlRequest.httpBody = request.body
        for (name, value) in request.headers { urlRequest.setValue(value, forHTTPHeaderField: name) }
        let receiver = StreamReceiver()
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        let session = URLSession(configuration: configuration, delegate: receiver, delegateQueue: nil)
        let task = session.dataTask(with: urlRequest)
        let body = AsyncThrowingStream<Data, Error> { continuation in
            receiver.attach(continuation)
            continuation.onTermination = { _ in
                task.cancel()
                session.finishTasksAndInvalidate()
            }
        }
        return try await withTaskCancellationHandler {
            let (status, headers) = try await withCheckedThrowingContinuation { (head: CheckedContinuation<(Int, [String: String]), Error>) in
                receiver.awaitHead(head)
                task.resume()
            }
            return HTTPStreamResponse(status: status, headers: headers, body: body)
        } onCancel: {
            task.cancel()
            session.finishTasksAndInvalidate()
        }
    }
}

/// URLSession's delegate for one streamed response: the status line first, then the body in the order it arrives.
final class StreamReceiver: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    private let lock = NSLock()
    private var head: CheckedContinuation<(Int, [String: String]), Error>?
    private var body: AsyncThrowingStream<Data, Error>.Continuation?

    func attach(_ continuation: AsyncThrowingStream<Data, Error>.Continuation) {
        lock.withLock { body = continuation }
    }

    func awaitHead(_ continuation: CheckedContinuation<(Int, [String: String]), Error>) {
        lock.withLock { head = continuation }
    }

    private func takeHead() -> CheckedContinuation<(Int, [String: String]), Error>? {
        lock.withLock {
            defer { head = nil }
            return head
        }
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse,
                    completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        if let http = response as? HTTPURLResponse {
            var headers: [String: String] = [:]
            for (key, value) in http.allHeaderFields {
                if let key = key as? String, let value = value as? String { headers[key] = value }
            }
            takeHead()?.resume(returning: (http.statusCode, headers))
        } else {
            takeHead()?.resume(throwing: BridgeError.invalidResponse)
        }
        completionHandler(.allow)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        _ = lock.withLock { body }?.yield(data)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        takeHead()?.resume(throwing: error ?? BridgeError.invalidResponse)
        lock.withLock { body }?.finish(throwing: error)
        session.finishTasksAndInvalidate()
    }
}

// MARK: - her knowledge of your day (docs/CONTEXT.md)

extension BridgeClient {
    /// The next 1-3 events. A 409 (`bridgeHasCalendarOff`) is returned, not thrown: POST /settings again.
    public func sendCalendarContext(_ request: CalendarContextRequest) async throws -> CalendarContextResponse {
        let response = try await send("POST", "calendar-context", body: try Self.encode(request))
        try Self.check(response, allow: [200, 409])
        return try Self.decode(CalendarContextResponse.self, response.body)
    }

    /// The location, already rounded by `WeatherLocationRequest`. A 409 (`bridgeHasWeatherOff`) is returned, not thrown.
    public func sendWeatherLocation(_ request: WeatherLocationRequest) async throws -> WeatherLocationResponse {
        let response = try await send("POST", "weather-location", body: try Self.encode(request))
        try Self.check(response, allow: [200, 409])
        return try Self.decode(WeatherLocationResponse.self, response.body)
    }

    public func weather() async throws -> WeatherResponse {
        let response = try await send("GET", "weather")
        try Self.check(response, allow: [200])
        return try Self.decode(WeatherResponse.self, response.body)
    }

    public func homeStatus() async throws -> HomeStatus {
        let response = try await send("GET", "home")
        try Self.check(response, allow: [200])
        return try Self.decode(HomeStatus.self, response.body)
    }
}
