import Foundation

// What is new on the Mac, for her desk bubbles (docs/briefs/desk-life.md step 3, R-27800). The Bridge's POST /hands/desk
// reads Mail, Messages, Calendar, Reminders and Updates through the tool host (bridge/hands/desk.py): only reads
// AGENT.md has on, counts and Contacts names, never content unless "Show previews" is on. DeskInbox turns its answers
// into glances: a glance only for something it hasn't seen, quiet by default (DeskLife's budget decides when a bubble
// shows), nothing at all in a care episode. Nothing here is logged or kept on disk; Delete All forgets it.

/// POST /hands/desk's body.
public struct DeskCheckRequest: Codable, Sendable, Equatable {
    public var sources: [String]
    public var previews: Bool

    public init(sources: [DeskSource], previews: Bool) {
        self.sources = sources.map(\.rawValue)
        self.previews = previews
    }
}

/// One thing a source found: an id with no content in it, and with previews on, a short cleaned line.
public struct DeskCheckItem: Codable, Sendable, Equatable {
    public var id: String
    public var preview: String?
    /// An event's start: after it, the glance is stale.
    public var expires: String?

    public init(id: String, preview: String? = nil, expires: String? = nil) {
        (self.id, self.preview, self.expires) = (id, preview, expires)
    }
}

/// What one source answered. `status`: "done", "ask" (AGENT.md has it on "ask first": the desk never asks), "off",
/// "needs_permission" (`line` says which macOS switch), "waiting" (Updates on battery), "error".
public struct DeskCheckSource: Codable, Sendable, Equatable {
    public var status: String
    public var count: Int?
    public var names: [String]?
    public var unnamed: Int?
    public var minutes: Int?
    public var items: [DeskCheckItem]?
    public var line: String?

    public init(status: String, count: Int? = nil, names: [String]? = nil, unnamed: Int? = nil, minutes: Int? = nil,
                items: [DeskCheckItem]? = nil, line: String? = nil) {
        (self.status, self.count, self.names, self.unnamed, self.minutes, self.items, self.line) =
            (status, count, names, unnamed, minutes, items, line)
    }
}

public struct DeskCheckResponse: Codable, Sendable, Equatable {
    public var care: Bool
    public var sources: [String: DeskCheckSource]

    public init(care: Bool, sources: [String: DeskCheckSource]) {
        (self.care, self.sources) = (care, sources)
    }
}

extension BridgeClient {
    /// POST /hands/desk: the sources asked for, each through AGENT.md; `care` true and nothing else in a care episode.
    public func deskCheck(_ request: DeskCheckRequest) async throws -> DeskCheckResponse {
        let response = try await raw("POST", "hands/desk", json: request, timeout: 200)
        switch response.status {
        case 200: break
        case 401: throw BridgeError.unauthorized
        case 429: throw BridgeError.rateLimited
        default: throw BridgeError.badStatus(response.status)
        }
        do {
            return try JSONDecoder().decode(DeskCheckResponse.self, from: response.body)
        } catch {
            throw BridgeError.invalidResponse
        }
    }
}

/// How often each source is asked (R-97200's bound is for test waits; these are the Mac's own pace). Updates are kept
/// by the Bridge for a day, so asking hourly costs nothing.
public enum DeskPolling {
    public static func every(_ source: DeskSource) -> TimeInterval {
        switch source {
        case .calendar, .reminders: return 60
        case .messages: return 120
        case .mail: return 300
        case .updates: return 3600
        }
    }

    /// The sources due at `now`, given when each was last asked.
    public static func due(_ on: [DeskSource], last: [DeskSource: Date], now: Date) -> [DeskSource] {
        on.filter { source in
            guard let at = last[source] else { return true }
            return now.timeIntervalSince(at) >= every(source) || now < at
        }
    }
}

/// The ids already seen per source, and what each source last said (for Settings: "needs permission", "ask first").
public struct DeskInbox: Sendable, Equatable {
    public private(set) var seen: [DeskSource: Set<String>] = [:]
    public private(set) var status: [DeskSource: DeskCheckSource] = [:]

    public init() {}

    /// Glances for what is new. Mail, Messages and Updates: the first answer after she starts (or after the source is
    /// turned on) is taken as already seen, so she doesn't bring a pile of old unread. Calendar and Reminders are
    /// about now: a due one is new the first time she sees it. In care: nothing, and nothing marked seen.
    public mutating func glances(from response: DeskCheckResponse, at now: Date) -> [DeskGlance] {
        guard !response.care else { return [] }
        var found: [DeskGlance] = []
        for source in DeskSource.allCases {
            guard let answer = response.sources[source.rawValue] else { continue }
            status[source] = DeskCheckSource(status: answer.status, line: answer.line)
            guard answer.status == "done" else {
                seen[source] = nil  // off or not allowed: when it comes back, it starts over
                continue
            }
            let items = answer.items ?? []
            let ids = Set(items.map(\.id))
            let before = seen[source]
            seen[source] = ids
            let fresh = items.filter { before?.contains($0.id) != true }
            let baseline = before == nil && !Self.aboutNow.contains(source)
            guard !fresh.isEmpty, !baseline, let count = answer.count, count > 0 else { continue }
            let expires = fresh.compactMap { $0.expires.flatMap(ISO8601.parse) }.min()
            found.append(DeskGlance(id: source.rawValue, source: source, at: now, expires: expires,
                                    count: count, names: answer.names ?? [], minutesUntil: answer.minutes,
                                    unnamed: answer.unnamed ?? 0, preview: fresh.compactMap(\.preview).first))
        }
        return found
    }

    /// A source turned off on the Mac: forgotten, so turning it on again starts from what is there then.
    public mutating func drop(_ source: DeskSource) {
        seen[source] = nil
        status[source] = nil
    }

    /// Delete All.
    public mutating func forget() { self = DeskInbox() }

    static let aboutNow: Set<DeskSource> = [.calendar, .reminders]
}

/// The bubble's words: who and how many, never content, but for the preview line when "Show previews" is on.
public enum DeskBubbleText {
    public static func line(_ glance: DeskGlance) -> String {
        let n = glance.count
        let who = people(glance.names, unnamed: glance.unnamed)
        switch glance.source {
        case .mail:
            let what = n == 1 ? "A new mail" : "\(n) new mails"
            return who.map { "\(what) from \($0)" } ?? what
        case .messages:
            let what = n == 1 ? "A new message" : "\(n) new messages"
            return who.map { "\(what) from \($0)" } ?? what
        case .calendar:
            let when = glance.minutesUntil.map { $0 <= 1 ? "in a minute" : "in \($0) minutes" } ?? "soon"
            return glance.names.first.map { "\($0), \(when)" } ?? "Your next event starts \(when)"
        case .reminders:
            if let first = glance.names.first, n == 1 { return "Due now: \(first)" }
            return n == 1 ? "A reminder is due" : "\(n) reminders are due"
        case .updates:
            if let first = glance.names.first, n == 1 { return "A Mac update is ready: \(first)" }
            return n == 1 ? "A Mac update is ready" : "\(n) Mac updates are ready"
        }
    }

    /// The bubble's text: each glance's line, and the preview under it when there is one.
    public static func text(_ bubble: DeskBubble) -> String {
        bubble.glances.map { glance in
            guard let preview = glance.preview, !preview.isEmpty else { return line(glance) }
            return line(glance) + "\n\u{201C}" + preview + "\u{201D}"
        }.joined(separator: "\n")
    }

    /// "Robin", "Robin and Sam", "Robin, Sam and 2 others", "Robin and someone else"; nil when nobody is named.
    static func people(_ names: [String], unnamed: Int) -> String? {
        guard !names.isEmpty else { return nil }
        let shown = Array(names.prefix(2))
        let rest = names.count - shown.count + unnamed
        if rest == 0 {
            return shown.count == 1 ? shown[0] : "\(shown[0]) and \(shown[1])"
        }
        let others = rest == 1 ? (names.count > 2 ? "1 other" : "someone else") : "\(rest) others"
        return shown.count == 1 ? "\(shown[0]) and \(others)" : "\(shown[0]), \(shown[1]) and \(others)"
    }
}
