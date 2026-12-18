import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// The Mac app's Settings for SOUL.md and AGENT.md (docs/briefs/soul.md). The Mac app is sandboxed and cannot read
// the brain's folder, so it asks her brain on this Mac over its own port (amika-brain soul_routes.py). The brain's
// guard lets this Mac's own programs in: the app sends no Origin. Nothing changes until the person taps Save.

public struct BrainSoulState: Codable, Equatable, Sendable {
    public struct Pending: Codable, Equatable, Sendable {
        public var before: String
        public var after: String
        public var line: String
    }
    public var ok: Bool
    public var text: String
    public var shipped: Bool
    public var versions: Int
    public var cap: Int
    /// The lines the person locked: no proposal may change them; only `unlock` frees one.
    public var locked: [String]
    public var pending: Pending?
}

public struct BrainAgentState: Codable, Equatable, Sendable {
    public struct Tool: Codable, Equatable, Sendable, Identifiable {
        public var id: String
        public var label: String
        public var value: String
        public var `default`: String
        /// Whether Settings offers "ask first" (soul_routes.py): not where it works as off (agent_policy ASK_AS_OFF).
        public var ask: Bool? = nil
    }
    public var ok: Bool
    public var text: String
    public var tools: [Tool]
}

public enum BrainSoulError: Error, Equatable, Sendable {
    /// Her brain is not running on this Mac, or did not answer.
    case unreachable
    /// 422: the proposal cannot be saved; the brain's one plain sentence why (Soul.problemText).
    case refused(String)
    /// 409: no proposal to save, no version to undo, or the soul already is her original.
    case notDone
    case badStatus(Int)
}

public struct BrainSoulClient: Sendable {
    public static let defaultBase = URL(string: "http://127.0.0.1:5202")!
    public let base: URL
    let transport: HTTPTransport

    public init(base: URL = BrainSoulClient.defaultBase, transport: HTTPTransport) {
        self.base = base
        self.transport = transport
    }

    public func soul() async throws -> BrainSoulState { try await call("GET", "soul") }
    public func propose(_ text: String) async throws -> BrainSoulState { try await call("POST", "soul/propose", ["text": text]) }
    public func save() async throws -> BrainSoulState { try await call("POST", "soul/save") }
    public func discard() async throws -> BrainSoulState { try await call("POST", "soul/discard") }
    public func undo() async throws -> BrainSoulState { try await call("POST", "soul/undo") }
    public func reset() async throws -> BrainSoulState { try await call("POST", "soul/reset") }
    public func unlock(_ line: String) async throws -> BrainSoulState { try await call("POST", "soul/unlock", ["line": line]) }
    public func agent() async throws -> BrainAgentState { try await call("GET", "agent") }
    public func setTool(_ id: String, _ value: String) async throws -> BrainAgentState {
        try await call("POST", "agent", ["id": id, "value": value])
    }

    private func call<T: Decodable>(_ method: String, _ path: String, _ body: [String: String]? = nil) async throws -> T {
        var headers = ["Accept": "application/json"]
        var data: Data?
        if let body {
            headers["Content-Type"] = "application/json"
            data = try JSONEncoder().encode(body)
        }
        let response: HTTPResponse
        do {
            response = try await transport.send(HTTPRequest(method: method, url: base.appendingPathComponent(path),
                                                            headers: headers, body: data, timeout: 10))
        } catch {
            throw BrainSoulError.unreachable
        }
        switch response.status {
        case 200: return try JSONDecoder().decode(T.self, from: response.body)
        case 409: throw BrainSoulError.notDone
        case 422:
            let said = (try? JSONSerialization.jsonObject(with: response.body)) as? [String: Any]
            throw BrainSoulError.refused(said?["message"] as? String ?? "That can't be saved.")
        default: throw BrainSoulError.badStatus(response.status)
        }
    }
}
