import Foundation

// phone-wiring (docs/SPEC_STATUS.md 2.6, 2.10): the rules and texts behind the iPhone screens that show what the
// Bridge client already does. Plain logic, tested on Linux; the views in AmikaPhone/Views stay thin.

private let sevenDays: TimeInterval = 7 * 86_400

// MARK: - Chat that survives a relaunch (spec 13.7b, 18.2, 20.2: the last 50 turns, 7 days)

public struct CachedChatLine: Codable, Sendable, Equatable {
    public var fromAmika: Bool
    public var text: String
    public var at: Date
    /// Answered by Lite Amika on the iPhone (docs/LITE.md): labelled in Chat.
    public var lite: Bool
    /// Answered by her on the iPhone because Auto or his setting chose it (docs/PHONE_BRAIN.md): "on iPhone" in Chat.
    /// Optional, so a Chat saved by an older build still reads.
    public var phone: Bool?
    /// The turn this line was part of (TurnDoor; his line and hers alike), so the cache can drop a turn by its id.
    /// Optional: a Chat saved by an older build, or a line of no turn (Demo, a hand-off), has none.
    public var turnId: String?

    /// care-after: this line of hers had the crisis card beside it. Nothing of what flagged it. Optional, as above.
    public var card: Bool?

    public init(fromAmika: Bool, text: String, at: Date, lite: Bool = false, phone: Bool? = nil, turnId: String? = nil,
                card: Bool? = nil) {
        self.fromAmika = fromAmika
        self.text = text
        self.at = at
        self.lite = lite
        self.phone = phone
        self.turnId = turnId
        self.card = card
    }

    /// Its card after a relaunch, for as long as a lost one is shown again (TurnCards.markerKept): general words.
    public func careAgain(now: Date) -> CareNotice? {
        card == true && abs(now.timeIntervalSince(at)) < TurnCards.markerKept ? TurnCards.lostCare : nil
    }

    /// The label of this line, as ReplyMode.
    public var mode: ReplyMode { phone == true ? .phone : lite ? .lite : .full }
}

public enum ChatCache {
    /// Where older builds kept it, in UserDefaults (backed up). Now a file out of backups (PrivateFiles.chat), which
    /// Delete All removes; a value still under this key moves there once (PrivateFile.migrate).
    public static let key = "amika.chat.cache"
    public static let maxLines = 50
    public static let maxAge = sevenDays
    /// A line the iPhone relayed and the same line in the Bridge's history are one turn when their times are this
    /// close. An hour, not minutes: the two times come from two clocks (the iPhone's and the PC's), and a PC clock
    /// that is off must not double every turn.
    public static let sameTurnWindow: TimeInterval = 3_600

    /// What is kept and shown: nothing older than 7 days, the newest 50, oldest first.
    public static func pruned(_ lines: [CachedChatLine], now: Date) -> [CachedChatLine] {
        let fresh = lines.enumerated().filter { now.timeIntervalSince($0.element.at) <= maxAge }
        let ordered = fresh.sorted { $0.element.at == $1.element.at ? $0.offset < $1.offset : $0.element.at < $1.element.at }
        return Array(ordered.map(\.element).suffix(maxLines))
    }

    /// The Bridge's history plus what only this iPhone has (a turn the Bridge has not stored: Lite Amika's, a Look
    /// answer, an error line). A local line the Bridge also holds (same speaker and words, times within the window)
    /// is dropped, so loading the history never doubles a turn. Each history turn stands for one local line at
    /// most (the nearest in time), and keeps that line's Lite label: the Bridge's history does not carry it.
    public static func merged(local: [CachedChatLine], history: ChatHistory, now: Date) -> [CachedChatLine] {
        var remote = history.turns.compactMap { turn -> CachedChatLine? in
            guard let at = ISO8601.parse(turn.at) else { return nil }
            return CachedChatLine(fromAmika: turn.role == .amika, text: turn.text, at: at)
        }
        var taken: Set<Int> = []
        var onlyLocal: [CachedChatLine] = []
        for line in local {
            let candidates = remote.indices.filter { index in
                !taken.contains(index) && remote[index].fromAmika == line.fromAmika && remote[index].text == line.text
                    && abs(remote[index].at.timeIntervalSince(line.at)) <= sameTurnWindow
            }
            let nearest = candidates.min {
                abs(remote[$0].at.timeIntervalSince(line.at)) < abs(remote[$1].at.timeIntervalSince(line.at))
            }
            if let nearest {
                taken.insert(nearest)
                if line.lite { remote[nearest].lite = true }
                if line.card == true { remote[nearest].card = true }
                if line.phone == true { remote[nearest].phone = true }  // the Bridge's copy has no label: the iPhone's is kept
            } else {
                onlyLocal.append(line)
            }
        }
        return pruned(remote + onlyLocal, now: now)
    }

    /// Chat search (spec 4.2 screen 2): her words or the user's, any case.
    public static func search(_ lines: [CachedChatLine], query: String) -> [CachedChatLine] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return lines }
        return lines.filter { matches($0.text, query: q) }
    }

    /// One line against the search field (an empty query matches everything).
    public static func matches(_ text: String, query: String) -> Bool {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return q.isEmpty || text.localizedCaseInsensitiveContains(q)
    }

    public static func encode(_ lines: [CachedChatLine], now: Date) -> Data? {
        try? JSONEncoder().encode(pruned(lines, now: now))
    }

    /// The saved lines, minus what has grown older than 7 days since. Unreadable data reads as no lines.
    public static func decode(_ data: Data?, now: Date) -> [CachedChatLine] {
        guard let data, let lines = try? JSONDecoder().decode([CachedChatLine].self, from: data) else { return [] }
        return pruned(lines, now: now)
    }
}

/// Spec 19.4 texts for Home and Chat.
public enum HomeText {
    public static let chatEmpty = "Say Hi to Amika to start"
    public static let homeEmpty = "No messages yet - Amika is listening"
    public static let tapToRetry = "Tap to retry"
    public static let noChatMatches = "No match in your conversation"
}

/// Home's digest area (spec 19.4 Home Loading / Error / Empty).
public enum HomeDigestState: Equatable, Sendable {
    /// Skeleton for the count.
    case loading
    /// 10 s passed with nothing: "No messages yet - Amika is listening" + "Tap to retry".
    case waitedTooLong
    /// The Bridge failed: banner + Retry + the last digest's time.
    case error(String)
    case ready

    public static func of(hasDigest: Bool, error: String?, waited: TimeInterval) -> HomeDigestState {
        if let error, !error.isEmpty { return .error(error) }
        if hasDigest { return .ready }
        return waited >= ErrorMatrix.spinnerTimeout ? .waitedTooLong : .loading
    }
}

// MARK: - Digest kept on the iPhone (spec 20.2, 16.8: 50 items, 7 days)

public struct DigestCache: Codable, Sendable, Equatable {
    public static let key = "amika.digest.cache"
    public static let maxItems = 50
    public static let maxAge = sevenDays

    public var digest: DigestResponse
    public var savedAt: Date

    public init(digest: DigestResponse, savedAt: Date) {
        var kept = digest
        kept.items = Array(digest.items.prefix(Self.maxItems))
        self.digest = kept
        self.savedAt = savedAt
    }

    /// The cached digest, or nil once it is older than 7 days.
    public func digest(now: Date) -> DigestResponse? {
        now.timeIntervalSince(savedAt) <= Self.maxAge ? digest : nil
    }

    public static func decode(_ data: Data?, now: Date) -> DigestCache? {
        guard let data, let cache = try? JSONDecoder().decode(DigestCache.self, from: data), cache.digest(now: now) != nil
        else { return nil }
        return cache
    }
}

// MARK: - Digest: filter by source, "Open Gmail to see all" (spec 4.2 screen 3, 16.6, 23.5)

public enum DigestSourceFilter: String, CaseIterable, Sendable, Identifiable {
    case all, gmail, outlook

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .all: "All"
        case .gmail: "Gmail"
        case .outlook: "Outlook"
        }
    }

    public func apply(_ items: [DigestItem]) -> [DigestItem] {
        switch self {
        case .all: items
        case .gmail: items.filter { $0.source == .gmail }
        case .outlook: items.filter { $0.source == .outlook }
        }
    }
}

extension MessageSource: Identifiable {
    public var id: String { rawValue }
    public var displayName: String { self == .gmail ? "Gmail" : "Outlook" }
}

public struct MailLink: Sendable, Equatable, Identifiable {
    public var source: MessageSource
    public var title: String
    public var url: URL
    public var id: String { source.rawValue }
}

public enum MailLinks {
    /// The provider's own inbox in the browser (or its app, through a universal link).
    public static func inbox(_ source: MessageSource) -> URL {
        URL(string: source == .gmail ? "https://mail.google.com/mail/" : "https://outlook.live.com/mail/")!
    }

    /// Spec 23.5: "98 more - Open Gmail to see all". nil when the digest shows everything.
    public static func moreLine(count: Int) -> String? {
        count > 0 ? "\(count) more" : nil
    }

    /// One link per source the digest reads (or both when it does not say).
    public static func openAll(for digest: DigestResponse) -> [MailLink] {
        guard digest.moreCount > 0 else { return [] }
        let named = MessageSource.allCases.filter { digest.sourceStatus[$0.rawValue] == "connected" }
        let sources = named.isEmpty ? Array(Set(digest.items.map(\.source))).sorted { $0.rawValue < $1.rawValue } : named
        return sources.map { MailLink(source: $0, title: "Open \($0.displayName) to see all", url: inbox($0)) }
    }
}

// MARK: - Mail accounts: Reconnect and Disconnect (spec 16.6, 16.10, 19.4 Digest Error, 20.2; D-42)

public enum MailReconnect {
    /// D-42: mail sign-in stays on the PC (the iPhone holds no mail token), so Reconnect explains the PC step.
    public static func command(_ source: MessageSource) -> String { "python -m bridge.connect \(source.rawValue)" }

    public static func title(_ source: MessageSource) -> String { "Reconnect \(source.displayName)" }

    public static func steps(_ source: MessageSource) -> [String] {
        [
            "Sign-in happens on your Mac, so your \(source.displayName) password and token never touch this iPhone.",
            "On the Mac, open a terminal in the amika-watch-bridge folder.",
            "Run: \(command(source))",
            "Sign in to \(source.displayName) in the browser window that opens.",
            "Back here, tap Check Again.",
        ]
    }

    /// Sources whose sign-in has expired, Gmail first: from the digest's `source_status`, or from GET /digest/sources.
    public static func disconnected(digest: DigestResponse?, sources: MailSourcesResponse?) -> [MessageSource] {
        MessageSource.allCases.filter { source in
            digest?.sourceStatus[source.rawValue] == "disconnected"
                || sources?.sources.contains { $0.source == source && $0.status == "disconnected" } == true
        }
    }

    /// The spec's word for it: "Gmail disconnected - Reconnect" (ErrorMatrix, spec 16.10).
    public static func badge(_ source: MessageSource) -> String {
        ErrorMatrix.row(source == .gmail ? .gmailAuthExpired : .outlookAuthExpired).phoneText ?? "\(source.displayName) disconnected"
    }
}

/// The banner over the Digest list (spec 19.4 Digest Error): Reconnect when a sign-in expired, Retry otherwise.
public struct DigestProblem: Sendable, Equatable {
    public enum Fix: Sendable, Equatable { case retry, reconnect(MessageSource) }

    public var title: String
    public var message: String?
    public var fix: Fix
    /// The digest still loaded (from the other source or the cache): a warning, not an error.
    public var isWarning: Bool

    public var buttonTitle: String {
        switch fix {
        case .retry: "Retry"
        case .reconnect: ErrorMatrix.row(.gmailAuthExpired).phoneButton ?? "Reconnect"
        }
    }

    /// One banner per problem: every disconnected source, then (only if nothing explains it) the load error.
    public static func problems(error: String?, disconnected: [MessageSource]) -> [DigestProblem] {
        let failed = error.map { !$0.isEmpty } ?? false
        var all = disconnected.map { source in
            DigestProblem(title: failed ? "Couldn't load messages - \(source.displayName) disconnected" : MailReconnect.badge(source),
                          message: failed ? error : "Its messages are missing until you sign in again on the Mac.",
                          fix: .reconnect(source), isWarning: !failed)
        }
        if all.isEmpty, failed {
            all.append(DigestProblem(title: "Couldn't load messages", message: error, fix: .retry, isWarning: false))
        }
        return all
    }
}

/// One account in Settings > Message sources (spec 16.6 "Show account email in Settings").
public struct MailAccountRow: Sendable, Equatable, Identifiable {
    public var source: MessageSource
    public var detail: String
    public var canDisconnect: Bool
    public var needsReconnect: Bool
    public var id: String { source.rawValue }

    /// What a mail row says for the Bridge's made-up threads (mail-truth).
    public static let sample = "Sample - made-up messages, not your mail"

    public static func rows(_ response: MailSourcesResponse?) -> [MailAccountRow] {
        MessageSource.allCases.map { source in
            let status = response?.sources.first { $0.source == source }
            return row(source, status: status, mode: response?.mode)
        }
    }

    static func row(_ source: MessageSource, status: MailSourceStatus?, mode: String?) -> MailAccountRow {
        guard let status else {
            return MailAccountRow(source: source, detail: "Status unknown - the Bridge has not answered", canDisconnect: false,
                                  needsReconnect: false)
        }
        let email = status.accountEmail.flatMap { $0.isEmpty ? nil : $0 }
        switch status.status {
        case "disconnected":
            return MailAccountRow(source: source, detail: MailReconnect.badge(source), canDisconnect: true, needsReconnect: true)
        case "not_connected" where mode != "mock":
            return MailAccountRow(source: source, detail: "Not connected - run \(MailReconnect.command(source)) on the Mac",
                                  canDisconnect: false, needsReconnect: false)
        case "mock", "not_connected":
            // mail-truth: made-up threads (the Bridge's DIGEST_MODE=mock, development and tests) are never "Connected".
            return MailAccountRow(source: source, detail: MailAccountRow.sample, canDisconnect: false, needsReconnect: false)
        default:
            let state = status.badge ?? "Connected"
            return MailAccountRow(source: source, detail: email.map { "\(state) - \($0)" } ?? state, canDisconnect: true,
                                  needsReconnect: false)
        }
    }
}

public enum MailDisconnect {
    public static func confirmation(_ source: MessageSource) -> String {
        "The Bridge deletes its \(source.displayName) sign-in. Amika stops reading and sending \(source.displayName) mail until you connect it again on the Mac."
    }

    /// Google access is revoked by the Bridge. Microsoft's sign-in service offers no revoke for one app's token
    /// (its OpenID metadata lists no revocation endpoint), so the user is told how to withdraw it there.
    public static func done(_ source: MessageSource, response: DigestActionResponse) -> String {
        guard response.success else { return "Not disconnected: \(response.error.isEmpty ? "the Bridge refused" : response.error)" }
        guard response.applied else { return "Nothing to disconnect: the Bridge holds no \(source.displayName) sign-in." }
        switch source {
        case .gmail: return "Gmail disconnected. The Bridge deleted its sign-in and asked Google to revoke it."
        case .outlook:
            return "Outlook disconnected. The Bridge deleted its sign-in. To withdraw the permission at Microsoft too, "
                + "remove the app from your Microsoft account's app permissions."
        }
    }
}

// MARK: - Thread actions and the reply draft (spec 16.6, 19.2, 4.9)

public enum ThreadAction: String, CaseIterable, Sendable, Identifiable {
    case markDone, snooze, muteSender

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .markDone: "Mark Done"
        case .snooze: "Snooze 1h"
        case .muteSender: "Mute Sender"
        }
    }

    public var symbol: String {
        switch self {
        case .markDone: "checkmark.circle"
        case .snooze: "clock"
        case .muteSender: "bell.slash"
        }
    }

    /// What the user reads after the Bridge answered. None of these changes Gmail or Outlook (spec 16.6).
    public func resultLine(_ response: DigestActionResponse, item: DigestItem) -> String {
        guard response.success else { return "\(title) failed: \(response.error.isEmpty ? "the Bridge refused" : response.error)" }
        guard response.applied else { return "A newer change from another device was kept" }
        switch self {
        case .markDone: return "Marked done"
        case .snooze: return "Snoozed for 1 hour"
        case .muteSender:
            return "Muted \(item.senderEmail.isEmpty ? item.senderName : item.senderEmail) - \(MutedSenders.whereToUndo)"
        }
    }

    public func failureLine(_ error: BridgeError) -> String { "\(title) failed: \(error.userMessage)" }
}

/// What happened to a reply (spec 4.9): a failed send keeps the draft and offers Retry.
public struct ReplyOutcome: Sendable, Equatable {
    public var sent: Bool
    public var message: String
    public var keepDraft: Bool
    public var offerRetry: Bool
    /// The source's sign-in expired: offer Reconnect too.
    public var reconnect: MessageSource?

    /// A reply to a Demo Mode thread (spec 16.2): nothing goes to the Bridge, and the screen says so.
    public static func demo(_ item: DigestItem) -> ReplyOutcome? {
        DemoMode.isDemo(item)
            ? ReplyOutcome(sent: false, message: DemoMode.replyNotSent, keepDraft: true, offerRetry: false, reconnect: nil)
            : nil
    }

    public static func of(_ response: ReplyResponse, source: MessageSource) -> ReplyOutcome {
        if response.success { return ReplyOutcome(sent: true, message: "Sent", keepDraft: false, offerRetry: false, reconnect: nil) }
        switch response.error {
        case "source_disconnected":
            return failed("Not sent - \(MailReconnect.badge(source))", retry: true, reconnect: source)
        case "source_not_connected":
            return failed("Not sent - \(source.displayName) is not connected on the Mac", retry: false)
        case "source_throttled":
            return failed("Not sent - \(source.displayName) is busy. Try again in a minute", retry: true)
        case "unknown_thread":
            return failed("Not sent - this message is no longer in the digest. Pull to refresh", retry: false)
        case "confirmation_required":
            return failed("Not sent - confirm the reply first", retry: true)
        default:
            return failed("Not sent - \(source.displayName) did not take it", retry: true)
        }
    }

    public static func of(_ error: BridgeError) -> ReplyOutcome {
        failed("Not sent - \(error.userMessage)", retry: true)
    }

    private static func failed(_ message: String, retry: Bool, reconnect: MessageSource? = nil) -> ReplyOutcome {
        ReplyOutcome(sent: false, message: message, keepDraft: true, offerRetry: retry, reconnect: reconnect)
    }
}

// MARK: - Quiet Hours pickers (spec 4.1, US10)

extension ClockTime {
    public init(date: Date, calendar: Calendar) {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        self.init(hour: parts.hour ?? 0, minute: parts.minute ?? 0)
    }

    /// This time on `day`, for a time picker.
    public func date(on day: Date, calendar: Calendar) -> Date {
        calendar.date(bySettingHour: hour, minute: minute, second: 0, of: calendar.startOfDay(for: day)) ?? day
    }
}

extension QuietHours {
    /// Under the pickers: what the two times mean.
    public var note: String {
        if !enabled { return "Off: Amika may speak at any hour." }
        if start == end { return "Start and end are the same, so no hour is quiet. Pick two different times." }
        return start < end ? "Quiet from \(start.text) to \(end.text): haptics only, no voice."
            : "Quiet from \(start.text) to \(end.text) the next morning: haptics only, no voice."
    }
}

// MARK: - Settings > Debug and Report Bug (spec 16.12, 17.13, 21.1, 17.3)

public enum OpenAmikaStatus {
    /// /health's `openamika` word as the user reads it; "down" is the ErrorMatrix text, not the raw status.
    public static func text(_ raw: String) -> String {
        switch raw.lowercased() {
        case "up", "ok": "Connected"
        case "mock": "Mock Amika (Bridge test mode)"
        // amika-brain on a Mac: up, her model still loading and reading her persona (a minute or more on Intel).
        // A Talk now gets her "I'm still waking up" line at once; nothing to fix.
        case "warming": "Waking up (her model is loading)"
        case "down": ErrorMatrix.row(.openAmikaDown).phoneText ?? "OpenAmika down"
        case "-", "": "Not checked"
        default: raw
        }
    }
}

/// WatchConnectivity as the iPhone sees it (spec 22.5).
public struct WatchLink: Sendable, Equatable {
    public var supported: Bool
    public var activated: Bool
    public var paired: Bool
    public var appInstalled: Bool
    public var reachable: Bool

    public init(supported: Bool, activated: Bool, paired: Bool, appInstalled: Bool, reachable: Bool) {
        self.supported = supported
        self.activated = activated
        self.paired = paired
        self.appInstalled = appInstalled
        self.reachable = reachable
    }

    public var line: String {
        if !supported { return "Not supported on this device" }
        if !activated { return "Not activated" }
        if !paired { return "No Watch paired" }
        if !appInstalled { return "Watch paired, Amika not installed on it" }
        return reachable ? "Connected (reachable now)" : "Paired, not reachable right now"
    }
}

/// Reaching the Bridge: the last failure's hints (spec 16.2) and "Bridge moved? Re-scan" after three misses in a row.
public struct ConnectionTrouble: Sendable, Equatable {
    public private(set) var failuresInARow = 0
    public private(set) var hints: [String] = []
    public private(set) var lastError: String?
    public private(set) var lastErrorAt: Date?

    public init() {}

    /// After each connection test: nil = it answered.
    public mutating func record(_ error: BridgeError?, now: Date) {
        guard let error else {
            failuresInARow = 0
            hints = []
            return
        }
        if case .unreachable = error { failuresInARow += 1 } else { failuresInARow = 0 }
        hints = ConnectionTest.hints(for: error)
        lastError = error.userMessage
        lastErrorAt = now
    }

    public func movedPrompt(saved: URL?, discovered: [URL] = []) -> String? {
        BridgeMoved.prompt(saved: saved, discovered: discovered, failuresInARow: failuresInARow)
    }
}

/// Everything the Debug screen and the bug report show. Statuses, times, versions and counts only: no message text,
/// no chat line, no photo, no audio, no health value, no key and no address (spec 21.4 Bug Report).
public struct DebugSnapshot: Sendable, Equatable {
    public var appVersion: String
    public var system: String
    public var bridgeStatus: String
    public var openAmika: String
    public var bridge: DebugInfo?
    public var mail: [MailAccountRow]
    public var watch: WatchLink
    public var healthContextOn: Bool
    public var lastError: String?
    public var lastErrorAt: Date?
    public var lastDigestAt: String?
    public var clockWarning: String?
    public var liteNow: Bool

    public init(appVersion: String, system: String, bridgeStatus: String, openAmika: String, bridge: DebugInfo?,
                mail: [MailAccountRow], watch: WatchLink, healthContextOn: Bool, lastError: String?, lastErrorAt: Date?,
                lastDigestAt: String?, clockWarning: String?, liteNow: Bool) {
        self.appVersion = appVersion
        self.system = system
        self.bridgeStatus = bridgeStatus
        self.openAmika = openAmika
        self.bridge = bridge
        self.mail = mail
        self.watch = watch
        self.healthContextOn = healthContextOn
        self.lastError = lastError
        self.lastErrorAt = lastErrorAt
        self.lastDigestAt = lastDigestAt
        self.clockWarning = clockWarning
        self.liteNow = liteNow
    }
}

public struct DebugRow: Sendable, Equatable, Identifiable {
    public var title: String
    public var value: String
    public var id: String { title }
}

public enum DebugReport {
    public static func rows(_ s: DebugSnapshot, now: Date) -> [DebugRow] {
        var rows = [
            // The Watch app ships inside this app (one build), so it has this version whenever it is installed.
            DebugRow(title: "iPhone and Watch app", value: s.appVersion),
            DebugRow(title: "System", value: s.system),
            DebugRow(title: "Watch link", value: s.watch.line),
            DebugRow(title: "Bridge", value: s.bridgeStatus),
            DebugRow(title: "Bridge version", value: s.bridge?.version ?? "Unknown - the Bridge has not answered"),
            DebugRow(title: "OpenAmika", value: OpenAmikaStatus.text(s.bridge?.openamika ?? s.openAmika)),
        ]
        rows += s.mail.map { DebugRow(title: $0.source.displayName, value: mailStatus($0)) }
        rows.append(DebugRow(title: "Health Context", value: health(s)))
        rows.append(DebugRow(title: "Last digest", value: (s.bridge?.lastDigestAt ?? s.lastDigestAt) ?? "None yet"))
        rows.append(DebugRow(title: "Last error (iPhone)", value: s.lastError.map { text in
            s.lastErrorAt.map { "\(text) (\(TimeText.ago($0, now: now)) ago)" } ?? text
        } ?? "None"))
        if let bridge = s.bridge {
            rows.append(DebugRow(title: "Last error (Bridge)", value: bridge.lastErrorKind.map { kind in
                bridge.lastErrorAt.map { "\(kind) at \($0)" } ?? kind
            } ?? "None"))
            rows.append(DebugRow(title: "Bridge errors, 24 h", value: "\(bridge.errors24h)"))
            rows.append(DebugRow(title: "Wrong keys, 24 h", value: "\(bridge.authFailures24h)"))
            rows.append(DebugRow(title: "Bridge up for", value: uptime(bridge.uptimeS)))
            if let backup = bridge.backupWarning { rows.append(DebugRow(title: "Backup", value: backup)) }
        }
        if let clock = s.clockWarning { rows.append(DebugRow(title: "Mac clock", value: clock)) }
        if s.liteNow { rows.append(DebugRow(title: "Lite Amika", value: "Answering on this iPhone now")) }
        return rows
    }

    /// Report Bug: the rows as plain text, to copy or share (spec 21.4).
    public static func text(_ s: DebugSnapshot, now: Date) -> String {
        let header = ["Amika Watch bug report", "Made \(ISO8601.string(now, timeZone: TimeZone(identifier: "UTC") ?? .current))",
                      "No messages, photos, audio, health values, keys or addresses are in this report.", ""]
        return (header + rows(s, now: now).map { "\($0.title): \($0.value)" } + ["", "What happened:", ""]).joined(separator: "\n")
    }

    /// The account's address stays out of the report: only its state.
    static func mailStatus(_ row: MailAccountRow) -> String {
        if row.needsReconnect { return "Disconnected" }
        if let dash = row.detail.range(of: " - "), row.canDisconnect { return String(row.detail[..<dash.lowerBound]) }
        return row.detail
    }

    static func health(_ s: DebugSnapshot) -> String {
        guard s.healthContextOn else { return "Off" }
        guard let bridge = s.bridge else { return "On" }
        guard bridge.healthContextEnabled else { return "On here, off on the Bridge (it will follow)" }
        return bridge.healthContextAgeS.map { "On, last sent \(uptime($0)) ago" } ?? "On, nothing sent yet"
    }

    static func uptime(_ seconds: Int) -> String {
        switch seconds {
        case ..<60: "\(max(seconds, 0)) s"
        case ..<3600: "\(seconds / 60) min"
        case ..<86_400: "\(seconds / 3600) h"
        default: "\(seconds / 86_400) days"
        }
    }
}

// MARK: - Send Feedback and Export My Data (spec 21.5, 20.3)

public enum FeedbackForm {
    /// The Bridge's MAX_TEXT (bridge/schemas.py).
    public static let maxLength = 2_000
    public static let intro = "Tell Amika's keeper what she got wrong. It is saved on your Mac only, for review."
    public static let sent = "Thanks - saved on your Mac"

    /// nil until there is something to send. Text is trimmed and cut to what the Bridge accepts.
    public static func request(said: String, shouldSay: String, sessionId: String? = nil) -> FeedbackRequest? {
        let said = said.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !said.isEmpty else { return nil }
        let better = shouldSay.trimmingCharacters(in: .whitespacesAndNewlines)
        return FeedbackRequest(said: String(said.prefix(maxLength)), shouldSay: String(better.prefix(maxLength)), sessionId: sessionId)
    }

    public static func result(_ response: FeedbackResponse) -> String { response.received ? sent : "Not saved - try again" }
    public static func failure(_ error: BridgeError) -> String { "Not sent - \(error.userMessage)" }
}

public struct ExportedData: Sendable, Equatable {
    public var data: Data
    public var contentType: String
    public var filename: String
}

public enum ExportData {
    public static let capability = "export"
    public static let title = "Export My Data"
    public static let note = "Chat history, digest history and settings from your Mac. No photos or audio: none are kept."

    /// The button exists only when the Bridge says it has GET /export (GET /debug `capabilities`): never a dead button.
    public static func isAvailable(_ debug: DebugInfo?) -> Bool { debug?.capabilities?.contains(capability) == true }

    public static func filename(contentType: String, now: Date, calendar: Calendar = Calendar(identifier: .gregorian)) -> String {
        let d = calendar.dateComponents([.year, .month, .day], from: now)
        let ext = contentType.contains("zip") ? "zip" : "json"
        return String(format: "amika-export-%04d-%02d-%02d.%@", d.year ?? 0, d.month ?? 0, d.day ?? 0, ext)
    }
}

extension BridgeClient {
    /// GET /export (bridge-ops): the user's data as the Bridge packs it. A Bridge without it answers 404
    /// (`BridgeError.badStatus(404)`); the iPhone asks `ExportData.isAvailable` first.
    public func exportData(now: Date = Date()) async throws -> ExportedData {
        let response = try await raw("GET", "export", timeout: 60)
        guard response.status == 200 else {
            throw response.status == 401 ? BridgeError.unauthorized : BridgeError.badStatus(response.status)
        }
        let type = response.header("Content-Type") ?? "application/json"
        return ExportedData(data: response.body, contentType: type, filename: ExportData.filename(contentType: type, now: now))
    }
}

// MARK: - Camera (spec 16.5, 17.10, 16.10)

public enum CameraPermission: String, Sendable, CaseIterable {
    case allowed, notAsked, denied, restricted

    public struct Row: Sendable, Equatable {
        public var text: String
        public var button: String?
        public var isProblem: Bool
    }

    /// The Camera tab's permission row. Denied is the ErrorMatrix line with its Open Settings button.
    public var row: Row {
        switch self {
        case .allowed: Row(text: "Camera allowed", button: nil, isProblem: false)
        case .notAsked: Row(text: "Camera: iPhone asks the first time Amika looks", button: nil, isProblem: false)
        case .denied:
            Row(text: ErrorMatrix.row(.cameraDenied).phoneText ?? "Camera denied", button: ErrorMatrix.row(.cameraDenied).phoneButton,
                isProblem: true)
        case .restricted: Row(text: "Camera is restricted on this iPhone (Screen Time or a profile)", button: nil, isProblem: true)
        }
    }
}

/// Spec 16.5: at most 1024 px on the long side, JPEG 70 %, under 300 KB; the Bridge refuses more than 1 MB.
public enum PhotoBudget {
    public static let targetBytes = 300_000
    public static let bridgeCapBytes = 1_000_000
    public static let longestSide = 1_024

    public struct Step: Sendable, Equatable {
        public var longestSide: Int
        public var quality: Double
    }

    /// The spec's size first; smaller only when a busy scene does not fit in 300 KB.
    public static let steps = [
        Step(longestSide: 1_024, quality: 0.7), Step(longestSide: 1_024, quality: 0.5), Step(longestSide: 768, quality: 0.6),
        Step(longestSide: 640, quality: 0.5), Step(longestSide: 512, quality: 0.4),
    ]

    /// The first encoding within the 300 KB target. If none fits, the smallest one, as long as the Bridge takes it.
    public static func fit(_ encode: (Step) -> Data?) -> Data? {
        var smallest: Data?
        for step in steps {
            guard let data = encode(step) else { continue }
            if data.count <= targetBytes { return data }
            if data.count < (smallest?.count ?? .max) { smallest = data }
        }
        return smallest.flatMap { $0.count <= bridgeCapBytes ? $0 : nil }
    }

    /// Which of the camera's photo sizes to capture at (maxPhotoDimensions): the smallest whose long side still
    /// covers 1024 px, else the largest there is. nil for an empty list.
    public static func captureSize(supported: [(width: Int, height: Int)]) -> (width: Int, height: Int)? {
        let bySize = supported.sorted { max($0.width, $0.height) < max($1.width, $1.height) }
        return bySize.first { max($0.width, $0.height) >= longestSide } ?? bySize.last
    }
}

/// The Camera tab's log: when a photo was taken, nothing else. 50 entries, 7 days.
public struct CameraLog: Codable, Sendable, Equatable {
    public static let key = "amika.camera.log"
    public static let maxEntries = 50
    public static let maxAge = sevenDays

    /// Newest first.
    public private(set) var taken: [Date]

    public init(taken: [Date] = [], now: Date) {
        self.taken = Self.pruned(taken, now: now)
    }

    public mutating func record(now: Date) {
        taken = Self.pruned([now] + taken, now: now)
    }

    public static func decode(_ data: Data?, now: Date) -> CameraLog {
        guard let data, let saved = try? JSONDecoder().decode(CameraLog.self, from: data) else { return CameraLog(now: now) }
        return CameraLog(taken: saved.taken, now: now)
    }

    public func lines(time: (Date) -> String) -> [String] {
        taken.map { "Photo taken at \(time($0)), deleted after analysis" }
    }

    static func pruned(_ dates: [Date], now: Date) -> [Date] {
        Array(dates.filter { now.timeIntervalSince($0) <= maxAge }.sorted(by: >).prefix(maxEntries))
    }
}

// MARK: - The iPhone's Talk button (spec 4.2 screen 1, 19.4 Chat Empty)

/// Tap to talk: she listens until you stop speaking (UtteranceRecorder: 1.5 s of silence, 10 s at most, or nothing
/// heard in 5 s), then answers. A tap, not a hold: VoiceOver and Switch Control cannot hold a button. A tap while
/// she listens cancels the turn.
public struct PhoneTalk: Sendable, Equatable {
    public enum State: Sendable, Equatable {
        case idle
        case listening
        case thinking
        case speaking
        case failed(String)
    }

    public enum Action: Sendable, Equatable { case startRecording, cancelRecording }

    public private(set) var state = State.idle

    public init() {}

    public var buttonTitle: String {
        switch state {
        case .idle, .failed: "Talk"
        case .listening: "Listening... Tap to cancel"
        case .thinking: "Amika is thinking..."
        case .speaking: "Amika is speaking..."
        }
    }

    /// Under the button: only when something went wrong (the button itself names the other states).
    public var problem: String? {
        if case .failed(let why) = state { return why }
        return nil
    }

    public var canTap: Bool { state != .thinking && state != .speaking }

    /// How long a problem line stays on screen (docs/briefs/app-pro.md: "I didn't catch that - try again" stayed for
    /// good, over a conversation that had moved on). A moment's miss goes by itself and when their next message is
    /// sent; a denied microphone is a state, not a moment, and stays until they tap Talk again or send.
    public static let problemStays: TimeInterval = 8
    private static var deniedLine: String { (ErrorMatrix.row(.micDenied).phoneText ?? "Mic denied") + " - allow it in iPhone Settings" }
    public var problemFades: Bool { problem != nil && problem != Self.deniedLine }

    /// The problem line has been up long enough (`problemStays`): gone, unless it is the denied microphone.
    public mutating func problemShown() { if problemFades { state = .idle } }
    /// They sent a message another way: the last Talk's problem is behind them.
    public mutating func movedOn() { if case .failed = state { state = .idle } }

    /// The button was tapped.
    public mutating func tap() -> Action? {
        switch state {
        case .idle, .failed:
            state = .listening
            return .startRecording
        case .listening:
            state = .idle
            return .cancelRecording
        case .thinking, .speaking:
            return nil
        }
    }

    /// The recorder finished: `heard` false when nobody spoke.
    public mutating func recorded(heard: Bool) {
        guard state == .listening else { return }
        state = heard ? .thinking : .failed(ErrorMatrix.row(.speechToTextFailed).phoneText ?? "I didn't catch that - try again")
    }

    public mutating func micFailed(denied: Bool) {
        state = .failed(denied ? Self.deniedLine : "The microphone is busy - try again")
    }

    /// Her reply is here: `spoken` false with her voice off or in quiet hours (text in Chat only).
    public mutating func replyArrived(spoken: Bool) { state = spoken ? .speaking : .idle }
    public mutating func finishedSpeaking() { if state == .speaking { state = .idle } }
}

// MARK: - Lines the screens show around the rules above

extension ReplyOutcome {
    /// Shown on the Digest list after the thread screen closes.
    public static func sentLine(to name: String) -> String { "Reply sent to \(name)" }
}

extension DebugReport {
    public static let note = "Statuses, times, versions and counts only. No messages, photos, audio, health values, keys or addresses."
    public static let copied = "Copied - paste it where you report the bug"
}

extension HomeText {
    public static let chatEmptyMessage = "Talk to her on your Watch, or tap Talk on the Amika tab. Your conversation shows up here."
}

extension MailReconnect {
    /// After "Check Again" on the Reconnect sheet.
    public static func checked(_ source: MessageSource, connected: Bool) -> String {
        connected ? "\(source.displayName) is connected again" : "\(source.displayName) is still disconnected - finish the sign-in on the Mac, then check again"
    }
}

/// Senders the user muted (spec 16.6), listed in Settings > Message sources > Accounts so a mute can be undone.
public enum MutedSenders {
    public static let title = "Muted senders"
    public static let whereToUndo = "undo in Settings > Message sources > Accounts"
    public static let note = "Mail from a muted sender stays out of the digest. Nothing changes in Gmail or Outlook."

    public static func unmuteTitle(_ sender: String) -> String { "Unmute \(sender)" }

    public static func unmuted(_ sender: String, response: DigestActionResponse) -> String {
        guard response.success else { return "Not unmuted: \(response.error.isEmpty ? "the Bridge refused" : response.error)" }
        return response.applied ? "Unmuted \(sender)" : "A newer change from another device was kept"
    }
}

/// D-53 / D-59: the suggested-reply chip on a thread. The Bridge drafts none for a sender never written to or for a
/// suspicious message; the screens hold to that even if an item carries one (an older Bridge, a cached digest).
public enum ReplySuggestion {
    public static func shown(for item: DigestItem) -> String? {
        guard item.senderKnown, item.urgency != .suspicious else { return nil }
        guard let text = item.suggestedReply, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return text
    }
}
