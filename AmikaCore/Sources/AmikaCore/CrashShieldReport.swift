import Foundation

// crash-shield step 6 (docs/briefs/crash-shield.md): one-tap reports with no personal content (D-188).
//
// A report is built from fixed fields only: the app, its version and build, the device family and model identifier,
// the OS version, how the run ended (BadEnding), what stepped down, Safe Mode, the breadcrumbs (fixed kinds and
// numbers), and Apple's MetricKit crash and hang payloads with the one field that can hold app text removed
// (`exceptionReason`: an exception's message, which may quote data). Every free string is cut to a version's alphabet.
// The person sees the whole text before anything is sent, and it leaves the device only by their tap (the share
// sheet). The shelf keeps the newest 20 on the device; Delete All removes them.

public struct ShieldReport: Codable, Sendable, Equatable, Identifiable {
    public enum Kind: String, Codable, Sendable {
        /// The last run ended in front without leaving.
        case crash
        /// Main did not answer for over 8 s (it may have recovered).
        case hang
    }

    public var id: String
    /// "iPhone" or "Apple Watch".
    public var app: String
    public var kind: Kind
    public var version: String
    public var build: String
    /// "iPhone18,2", "Watch7,3" (the model identifier, no name the person gave it).
    public var device: String
    /// "iOS 27.2.1".
    public var os: String
    /// When it was made (seconds since 1970).
    public var madeAt: Double
    public var ending: BadEnding?
    public var hangSeconds: Double?
    public var hangSubsystem: ShieldSubsystem?
    public var steppedDown: [Step]
    public var safeMode: Bool
    public var breadcrumbs: [Breadcrumb]
    /// MetricKit payloads (JSON), scrubbed (`ShieldReport.scrub`). iPhone only: MetricKit has no watchOS version.
    public var diagnostics: [String]
    /// What KSCrash (local-only) or the shield's hang breadcrumb says about the cause (NativeCrash): its pattern, the
    /// exception and signal names, the crashed thread's frames. nil: nothing more is known.
    public var native: NativeCrash?
    /// The main thread's stops in that run and what it was doing in the longest (FreezeLog). iPhone only.
    public var freezes: FreezeLog?
    /// The person opened the share sheet for it at least once (whether they sent it there is theirs, unseen here).
    public var sent: Bool = false

    public struct Step: Codable, Sendable, Equatable {
        public var subsystem: ShieldSubsystem
        public var level: GuardLevel
        public init(subsystem: ShieldSubsystem, level: GuardLevel) {
            self.subsystem = subsystem
            self.level = level
        }
    }

    public init(id: String, app: String, kind: Kind, version: String, build: String, device: String, os: String,
                madeAt: Double, ending: BadEnding? = nil, hangSeconds: Double? = nil, hangSubsystem: ShieldSubsystem? = nil,
                steppedDown: [Step] = [], safeMode: Bool = false, breadcrumbs: [Breadcrumb] = [], diagnostics: [String] = [],
                native: NativeCrash? = nil, freezes: FreezeLog? = nil) {
        self.id = Self.clean(id, limit: 60)
        self.app = app == "Apple Watch" ? "Apple Watch" : "iPhone"
        self.kind = kind
        self.version = Self.clean(version)
        self.build = Self.clean(build)
        self.device = Self.clean(device)
        self.os = Self.clean(os)
        self.madeAt = madeAt
        if var ending {
            ending.build = Self.clean(ending.build)
            self.ending = ending
        } else {
            self.ending = nil
        }
        self.hangSeconds = hangSeconds
        self.hangSubsystem = hangSubsystem
        self.steppedDown = steppedDown
        self.safeMode = safeMode
        self.breadcrumbs = Array(breadcrumbs.suffix(BreadcrumbLog.capacity))
        self.diagnostics = diagnostics.compactMap { Self.scrub($0) }
        // Built again through NativeCrash's init: every name is cut to identifier characters, here too.
        self.native = native.map {
            NativeCrash(pattern: $0.pattern, source: $0.source, signal: $0.signal, mach: $0.mach, code: $0.code,
                        exception: $0.exception, termination: $0.termination, frames: $0.frames)
        }
        self.freezes = freezes.flatMap { $0.isEmpty ? nil : $0.cleaned() }
    }

    /// Letters, digits, space, dot, comma, dash, underscore and parentheses; at most `limit` characters. No sentence
    /// the person wrote survives this in a useful form, and nothing but versions and identifiers is meant to pass.
    public static func clean(_ text: String, limit: Int = 40) -> String {
        let allowed = text.unicodeScalars.filter {
            ($0.isASCII && CharacterSet.alphanumerics.contains($0)) || " .,-_()".unicodeScalars.contains($0)
        }
        return String(String(String.UnicodeScalarView(allowed)).prefix(limit))
    }

    /// Keys of a MetricKit payload that can carry the app's own text, removed wherever they appear.
    static let scrubbedKeys: Set<String> = ["exceptionReason", "composedMessage", "formatString", "arguments", "signpostData"]

    /// A MetricKit payload's JSON with `scrubbedKeys` removed; nil when it is not a JSON object.
    public static func scrub(_ json: String) -> String? {
        guard let data = json.data(using: .utf8), let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return nil }
        func strip(_ value: Any) -> Any {
            if let dict = value as? [String: Any] {
                var out: [String: Any] = [:]
                for (key, inner) in dict where !scrubbedKeys.contains(key) { out[key] = strip(inner) }
                return out
            }
            if let array = value as? [Any] { return array.map(strip) }
            return value
        }
        guard let cleaned = try? JSONSerialization.data(withJSONObject: strip(object), options: [.sortedKeys]) else { return nil }
        return String(data: cleaned, encoding: .utf8)
    }

    /// The card's and the list's line: "Closed unexpectedly 14 s after opening, while her mind was working."
    public var summary: String {
        switch kind {
        case .crash: (ending?.plain ?? "It closed unexpectedly.") + (native.map { " Cause: \($0.pattern.plain)." } ?? "")
        case .hang:
            "It stopped answering for \(Int((hangSeconds ?? HangWatchdog.hangAfter).rounded())) s"
                + (hangSubsystem.map { " while \($0.title) was working." } ?? ".")
        }
    }

    /// What the person sees before sending, and what the share sheet gets: plain text, every field named.
    public var text: String {
        var lines = [
            "Amika \(app) \(kind == .crash ? "crash" : "hang") report",
            "Made \(ISO8601.string(Date(timeIntervalSince1970: madeAt), timeZone: TimeZone(identifier: "UTC") ?? .current))",
            "No messages, names, places, photos or audio are in this report: only what the app was doing, as event names and numbers.",
            "",
            "App: Amika \(version) (\(build))",
            "Device: \(device)",
            "System: \(os)",
            "What happened: \(summary)",
        ]
        if let native { lines += native.lines }
        if let ending {
            lines.append("Run that ended: build \(ending.build), launched "
                + ISO8601.string(Date(timeIntervalSince1970: ending.launchedAt), timeZone: TimeZone(identifier: "UTC") ?? .current)
                + (ending.ranFor.map { String(format: ", ran %.1f s", $0) } ?? ", no breadcrumb written"))
        }
        if let freezes { lines += freezes.lines }
        lines.append("Safe Mode: " + (safeMode ? "on" : "off"))
        lines.append("Stepped down: " + (steppedDown.isEmpty ? "nothing"
            : steppedDown.map { "\($0.subsystem.rawValue) to \($0.level == .reduced ? "reduced" : "off")" }.joined(separator: ", ")))
        lines += ["", "Breadcrumbs (seconds since launch, oldest first):"]
        lines += breadcrumbs.isEmpty ? ["none"] : breadcrumbs.map(\.line)
        if !diagnostics.isEmpty {
            lines += ["", "Apple diagnostics (MetricKit):"]
            lines += diagnostics
        }
        return lines.joined(separator: "\n")
    }

    /// Over WatchConnectivity (Watch -> iPhone): the report as JSON in a userInfo dictionary.
    public static let wireType = "shield_report"

    public func wire() -> [String: Any] {
        guard let data = try? JSONEncoder().encode(self) else { return [:] }
        return ["type": Self.wireType, "protocol_version": wcProtocolVersion, "report": data]
    }

    /// From the Watch: decoded, then built again through `init` so every field is cleaned on the iPhone too.
    public init?(wire: [String: Any]) {
        guard wire["type"] as? String == Self.wireType, let data = wire["report"] as? Data,
              let decoded = try? JSONDecoder().decode(ShieldReport.self, from: data) else { return nil }
        self.init(id: decoded.id, app: decoded.app, kind: decoded.kind, version: decoded.version, build: decoded.build,
                  device: decoded.device, os: decoded.os, madeAt: decoded.madeAt, ending: decoded.ending,
                  hangSeconds: decoded.hangSeconds, hangSubsystem: decoded.hangSubsystem, steppedDown: decoded.steppedDown,
                  safeMode: decoded.safeMode, breadcrumbs: decoded.breadcrumbs, diagnostics: [], native: decoded.native,
                  freezes: decoded.freezes)
    }
}

/// The reports kept on the device, newest first in `all()`; at most 20 (the oldest dropped).
public struct ShieldReportShelf: Sendable {
    public static let limit = 20
    public let directory: URL
    /// The hang watchdog's thread and main can both save: one at a time.
    private static let lock = NSLock()

    public init(directory: URL) {
        self.directory = directory
    }

    private func url(_ id: String) -> URL { directory.appendingPathComponent("report-\(ShieldReport.clean(id, limit: 60)).json") }

    /// `keeping`: a report never dropped to make room (the one the card still offers).
    public func save(_ report: ShieldReport, keeping: String? = nil) {
        Self.lock.withLock { saveLocked(report, keeping: keeping) }
    }

    private func saveLocked(_ report: ShieldReport, keeping: String?) {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        guard let data = try? JSONEncoder().encode(report) else { return }
        try? data.write(to: url(report.id), options: .atomic)
        let all = self.all()
        let kept = all.contains { $0.id == keeping } ? 1 : 0
        let others = all.filter { $0.id != keeping }
        for old in others.dropFirst(Self.limit - kept) { try? FileManager.default.removeItem(at: url(old.id)) }
    }

    /// Newest first (by madeAt, then id).
    public func all() -> [ShieldReport] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
        return names.filter { $0.hasPrefix("report-") && $0.hasSuffix(".json") }
            .compactMap { name -> ShieldReport? in
                guard let data = try? Data(contentsOf: directory.appendingPathComponent(name)) else { return nil }
                return try? JSONDecoder().decode(ShieldReport.self, from: data)
            }
            .sorted { ($0.madeAt, $0.id) > ($1.madeAt, $1.id) }
    }

    public func markSent(_ id: String) {
        Self.lock.withLock {
            guard var report = all().first(where: { $0.id == id }) else { return }
            report.sent = true
            saveLocked(report, keeping: nil)
        }
    }

    public func deleteAll() { Self.lock.withLock { try? FileManager.default.removeItem(at: directory) } }
}

/// The card and the screen's words (step 6).
public enum ShieldReportText {
    public static let cardTitle = "Amika closed unexpectedly. Send a report?"
    public static let cardNote = "The report says what the app was doing, as event names and numbers. It has none of your messages, names or places. You see all of it before it is sent, and it goes only where you choose."
    public static let reviewButton = "See the report"
    public static let sendButton = "Send report"
    public static let notNowButton = "Not now"
    public static let doneButton = "Done"
    /// The Watch's card: the report goes to the person's iPhone, which sends it on (MetricKit has no watchOS version).
    public static let watchSendButton = "Send to iPhone"
    public static let watchNote = "It goes to your iPhone (Settings > About > Crashes and Hangs), with none of your messages. It leaves the iPhone only if you send it there."
    public static let listTitle = "Reports"
    public static let none = "No reports on this iPhone"
    /// There is no API that opens TestFlight's own feedback from an app: said plainly where the app runs from it.
    public static let testFlightNote = "Running from TestFlight: you can also open the TestFlight app, choose Amika and tap Send Beta Feedback. The app cannot open that for you."
}
