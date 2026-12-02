import Foundation

// "Amika crashed last time - Send report?" (spec 21.1). A flag is set while the app is in front and cleared when it
// leaves the front the normal way; a launch that finds it set means the last run ended in front without leaving:
// a crash (or the system killing a frozen app). The flag is not set for a launch in the background (a refresh, a
// WatchConnectivity wake), which the system ends without telling the app; so a crash in the background is not seen.
// The report is a fixed line of versions: no message text, nothing the user said.

public struct CrashMarker: Sendable, Equatable {
    /// UserDefaults keys (both removed by Delete All like every other key).
    public static let runningKey = "amika.crash.running"
    public static let offerKey = "amika.crash.offer"

    public static let prompt = "Amika crashed last time - Send report?"
    public static let sendButton = "Send"
    public static let dismissButton = "Dismiss"
    public static let sent = "Report sent"
    public static let queued = "Report will be sent when the Bridge is back"

    /// The app is in front (stored).
    public private(set) var running: Bool
    /// The question is still to be answered (stored, so it survives a launch that never reached the front).
    public private(set) var offer: Bool

    public init(running: Bool, offer: Bool) {
        self.running = running
        self.offer = offer
    }

    /// At launch, before any UI.
    public mutating func launched() {
        if running { offer = true }
        running = false
    }

    public mutating func cameToFront() {
        running = true
    }

    /// Left the front (background, or a normal end).
    public mutating func leftFront() {
        running = false
    }

    /// Send or Dismiss.
    public mutating func answered() {
        offer = false
    }
}

public struct CrashReport: Sendable, Equatable, Codable {
    /// "watch" or "phone".
    public var app: String
    public var version: String
    public var build: String
    /// "watchOS 26.2".
    public var os: String
    /// When the user sent it (seconds since 1970): the crash itself was some time before.
    public var at: TimeInterval

    public init(app: String, version: String, build: String, os: String, at: TimeInterval) {
        self.app = Self.clean(app)
        self.version = Self.clean(version)
        self.build = Self.clean(build)
        self.os = Self.clean(os)
        self.at = at
    }

    /// Version strings only: letters, digits, space, dot, dash, at most 40 characters. Whatever arrives over
    /// WatchConnectivity, no sentence fits through here.
    static func clean(_ text: String) -> String {
        let allowed = text.unicodeScalars.filter {
            ($0.isASCII && (CharacterSet.alphanumerics.contains($0))) || $0 == " " || $0 == "." || $0 == "-"
        }
        return String(String(String.UnicodeScalarView(allowed)).prefix(40))
    }

    /// The line stored by the Bridge's /feedback.
    public var feedbackLine: String {
        "[crash report] app=\(app) version=\(version) build=\(build) os=\(os) sent=\(ISO8601.string(Date(timeIntervalSince1970: at), timeZone: TimeZone(identifier: "UTC") ?? .current))"
    }

    public var feedbackRequest: FeedbackRequest {
        FeedbackRequest(said: feedbackLine, shouldSay: "")
    }
}

/// Crash reports waiting on the iPhone for the Bridge (its own and the Watch's): at most 5, oldest dropped.
public struct CrashReportOutbox: Sendable, Equatable, Codable {
    public static let capacity = 5
    public static let storageKey = "amika.crash.outbox"

    public private(set) var reports: [CrashReport] = []

    public init() {}

    public mutating func add(_ report: CrashReport) {
        reports.append(report)
        if reports.count > Self.capacity { reports.removeFirst(reports.count - Self.capacity) }
    }

    public mutating func sent(_ report: CrashReport) {
        if let index = reports.firstIndex(of: report) { reports.remove(at: index) }
    }

    public var isEmpty: Bool { reports.isEmpty }
}
