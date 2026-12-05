import Foundation

// Crash, hang and launch diagnostics kept on the iPhone (task device-truth, docs/INSTALL.md "When something breaks").
// MetricKit (MXMetricManager, iOS only: Apple lists no watchOS for it) hands the app a diagnostic payload as JSON
// (MXDiagnosticPayload.jsonRepresentation()). The app saves that JSON as it came into a folder of its own, and the
// Debug screen reads it back in plain words. Nothing here opens a connection: a payload leaves the iPhone only when
// the user taps Share (DiagnosticsTests scans this file and the app's for network calls), and Delete All removes the
// folder (DeleteAll.Store.diagnostics).
//
// The payload's shape (Apple's MetricKit documentation and its WWDC20 sample): top-level arrays `crashDiagnostics`,
// `hangDiagnostics`, `appLaunchDiagnostics`, `cpuExceptionDiagnostics`, `diskWriteExceptionDiagnostics`, plus
// `timeStampBegin`/`timeStampEnd`. Each entry has `diagnosticMetaData` (appVersion, appBuildVersion, osVersion,
// deviceType, and per kind: signal, exceptionType, exceptionCode, terminationReason, exceptionReason; hangDuration;
// launchDuration; totalCPUTime; writesCaused) and a `callStackTree` of addresses. Durations come as text with a unit
// ("20 sec", "1,500 ms"). Every field is read as optional: a payload that lacks one still shows.

public enum DiagnosticKind: String, Sendable, Codable, CaseIterable {
    case crash, hang, launch, cpu, diskWrites

    /// The payload's array for this kind.
    public var payloadKey: String {
        switch self {
        case .crash: "crashDiagnostics"
        case .hang: "hangDiagnostics"
        case .launch: "appLaunchDiagnostics"
        case .cpu: "cpuExceptionDiagnostics"
        case .diskWrites: "diskWriteExceptionDiagnostics"
        }
    }

    public var title: String {
        switch self {
        case .crash: "Crash"
        case .hang: "Froze"
        case .launch: "Slow start"
        case .cpu: "Used too much CPU"
        case .diskWrites: "Wrote too much to storage"
        }
    }
}

/// One diagnostic, in plain words.
public struct DiagnosticEntry: Sendable, Equatable, Identifiable {
    public var id: String
    public var kind: DiagnosticKind
    /// "1.5 (42)", or "Unknown version".
    public var version: String
    /// "iPhone OS 27.0 (24A100)", or "".
    public var os: String
    /// When the iPhone handed it to the app (the event itself was before, within the payload's 24 hours).
    public var receivedAt: Date
    /// What happened, in plain words: "bad memory access (SIGSEGV)", "for 3.5 s".
    public var detail: String

    public init(id: String, kind: DiagnosticKind, version: String, os: String, receivedAt: Date, detail: String) {
        self.id = id
        self.kind = kind
        self.version = version
        self.os = os
        self.receivedAt = receivedAt
        self.detail = detail
    }
}

public enum DiagnosticPayloadReader {
    public struct NotAPayload: Error, Equatable {}

    /// Review fable-app item 16: when Delete All (or the Debug screen's Delete) ran, seconds since 1970. MetricKit
    /// hands the next launch its past payloads again; one that ended before this is dropped, so deleted reports do
    /// not come back. Kept by Delete All's sweep (DeleteAll.keptKeys): a time, nothing of his.
    public static let deletedAtKey = "amika.diagnostics.deletedAt"

    /// The payload's `timeStampEnd` (else `timeStampBegin`), as MetricKit writes it ("2026-12-05 09:59:00 +0000"), or
    /// ISO 8601. Nil when neither reads. Not measured: the format of a real payload on his iPhone.
    public static func endTime(of json: Data) -> Date? {
        guard let root = (try? JSONSerialization.jsonObject(with: json)) as? [String: Any] else { return nil }
        for key in ["timeStampEnd", "timeStampBegin"] {
            guard let text = string(root[key]) else { continue }
            if let date = ISO8601.parse(text) { return date }
            for format in ["yyyy-MM-dd HH:mm:ss Z", "yyyy-MM-dd HH:mm:ss"] {
                let formatter = DateFormatter()
                formatter.locale = Locale(identifier: "en_US_POSIX")
                formatter.timeZone = TimeZone(identifier: "UTC")
                formatter.dateFormat = format
                if let date = formatter.date(from: text) { return date }
            }
        }
        return nil
    }

    /// True when the payload is from before the last delete and must not be saved again. A payload whose time does
    /// not read is kept: a crash after the delete must not be lost.
    public static func fromBeforeDelete(_ json: Data, deletedAt: TimeInterval?) -> Bool {
        guard let deletedAt, let end = endTime(of: json) else { return false }
        return DeleteAll.isFromBeforeWipe(end.timeIntervalSince1970, wipedAt: deletedAt)
    }

    /// Every diagnostic in one payload (MXDiagnosticPayload.jsonRepresentation()). Throws only when the data is not a
    /// JSON object; unknown or missing fields are skipped.
    public static func entries(from json: Data, receivedAt: Date, idPrefix: String = "") throws -> [DiagnosticEntry] {
        guard let root = (try? JSONSerialization.jsonObject(with: json)) as? [String: Any] else { throw NotAPayload() }
        var out: [DiagnosticEntry] = []
        for kind in DiagnosticKind.allCases {
            let list = root[kind.payloadKey] as? [[String: Any]] ?? []
            for (index, item) in list.enumerated() {
                let meta = item["diagnosticMetaData"] as? [String: Any] ?? [:]
                out.append(DiagnosticEntry(
                    id: "\(idPrefix)\(kind.rawValue)-\(index)", kind: kind, version: version(meta),
                    os: string(meta["osVersion"]) ?? "", receivedAt: receivedAt, detail: detail(kind, meta)))
            }
        }
        return out
    }

    static func version(_ meta: [String: Any]) -> String {
        switch (string(meta["appVersion"]), string(meta["appBuildVersion"])) {
        case let (v?, b?): "\(v) (\(b))"
        case let (v?, nil): v
        case let (nil, b?): "build \(b)"
        default: "Unknown version"
        }
    }

    static func detail(_ kind: DiagnosticKind, _ meta: [String: Any]) -> String {
        switch kind {
        case .crash: crashWords(meta)
        case .hang: durationWords("for", meta["hangDuration"])
        case .launch: durationWords("took", meta["launchDuration"])
        case .cpu: durationWords("CPU busy", meta["totalCPUTime"])
        case .diskWrites: string(meta["writesCaused"]).map { "wrote \($0)" } ?? "amount not given"
        }
    }

    /// Signal numbers as Darwin numbers them (sys/signal.h).
    static let signals: [Int: (String, String)] = [
        4: ("SIGILL", "an illegal instruction"),
        5: ("SIGTRAP", "Swift stopped it on purpose (a nil unwrapped, an index out of range, a failed check)"),
        6: ("SIGABRT", "it stopped itself (abort)"),
        9: ("SIGKILL", "the system ended it"),
        10: ("SIGBUS", "bad memory access"),
        11: ("SIGSEGV", "bad memory access"),
    ]

    static func crashWords(_ meta: [String: Any]) -> String {
        var parts: [String] = []
        if let signal = int(meta["signal"]) {
            if let (name, words) = signals[signal] { parts.append("\(words) (\(name))") } else { parts.append("signal \(signal)") }
        } else if let type = int(meta["exceptionType"]) {
            parts.append("exception type \(type)")
        }
        let reason = string(meta["terminationReason"]) ?? ""
        // 0x8badf00d: the system's watchdog ended an app that did not answer in time (Apple TN2151).
        if reason.lowercased().contains("8badf00d") { parts.append("it did not answer in time (watchdog)") }
        if let objc = meta["exceptionReason"] as? [String: Any], let name = string(objc["exceptionName"]) {
            parts.append(name)
        }
        return parts.isEmpty ? "cause not given" : parts.joined(separator: "; ")
    }

    static func durationWords(_ lead: String, _ value: Any?) -> String {
        guard let seconds = seconds(value) else { return "\(lead) an unknown time" }
        return "\(lead) \(formatSeconds(seconds))"
    }

    /// "20 sec", "1,500 ms", "2.5 s", "1 min", or a bare number (seconds).
    public static func seconds(_ value: Any?) -> Double? {
        if let number = value as? NSNumber { return number.doubleValue }
        guard let text = string(value)?.replacingOccurrences(of: ",", with: "").trimmingCharacters(in: .whitespaces),
              !text.isEmpty else { return nil }
        let numberPart = text.prefix { $0.isNumber || $0 == "." }
        guard let number = Double(numberPart) else { return nil }
        let unit = text.dropFirst(numberPart.count).trimmingCharacters(in: .whitespaces).lowercased()
        switch unit {
        case "", "s", "sec", "secs", "second", "seconds": return number
        case "ms", "msec", "millisecond", "milliseconds": return number / 1000
        case "min", "mins", "minute", "minutes": return number * 60
        case "h", "hr", "hrs", "hour", "hours": return number * 3600
        default: return nil
        }
    }

    static func formatSeconds(_ seconds: Double) -> String {
        if seconds < 10 { return String(format: "%.1f s", seconds) }
        if seconds < 120 { return "\(Int(seconds.rounded())) s" }
        return "\(Int((seconds / 60).rounded())) min"
    }

    static func string(_ value: Any?) -> String? {
        if let text = value as? String { return text.isEmpty ? nil : text }
        if let number = value as? NSNumber { return number.stringValue }
        return nil
    }

    static func int(_ value: Any?) -> Int? {
        if let number = value as? NSNumber { return number.intValue }
        if let text = value as? String { return Int(text) }
        return nil
    }
}

/// The folder of saved payloads. The app gives it a folder in Application Support; tests give it a temporary one.
public struct DiagnosticStore: Sendable {
    public let directory: URL
    /// The newest this many payloads are kept: a crash loop does not fill the iPhone.
    public let limit: Int

    public init(directory: URL, limit: Int = 30) {
        self.directory = directory
        self.limit = limit
    }

    static let prefix = "diagnostic-"

    /// "diagnostic-20261204-140312-001.json" (UTC): sorts by time.
    static func fileName(_ date: Date, sequence: Int) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        func two(_ n: Int?) -> String { String(format: "%02d", n ?? 0) }
        return "\(prefix)\(c.year ?? 0)\(two(c.month))\(two(c.day))-\(two(c.hour))\(two(c.minute))\(two(c.second))-"
            + String(format: "%03d", sequence) + ".json"
    }

    static func date(ofFile name: String) -> Date? {
        guard name.hasPrefix(prefix), name.count >= prefix.count + 15 else { return nil }
        let stamp = name.dropFirst(prefix.count).prefix(15)  // yyyyMMdd-HHmmss
        let digits = stamp.replacingOccurrences(of: "-", with: "")
        guard digits.count == 14, digits.allSatisfy(\.isNumber) else { return nil }
        func part(_ from: Int, _ length: Int) -> Int {
            Int(digits.dropFirst(from).prefix(length)) ?? 0
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        return calendar.date(from: DateComponents(year: part(0, 4), month: part(4, 2), day: part(6, 2),
                                                  hour: part(8, 2), minute: part(10, 2), second: part(12, 2)))
    }

    /// The saved payload files, oldest first.
    public func files() -> [URL] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
        return names.filter { $0.hasPrefix(Self.prefix) && $0.hasSuffix(".json") }.sorted()
            .map { directory.appendingPathComponent($0) }
    }

    /// Saves one payload as it came (only if it holds at least one diagnostic) and drops the oldest past `limit`.
    /// Returns what it holds, in plain words.
    @discardableResult
    public func save(_ json: Data, receivedAt: Date) throws -> [DiagnosticEntry] {
        let entries = try DiagnosticPayloadReader.entries(from: json, receivedAt: receivedAt)
        guard !entries.isEmpty else { return [] }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var sequence = 0
        var url = directory.appendingPathComponent(Self.fileName(receivedAt, sequence: sequence))
        while FileManager.default.fileExists(atPath: url.path) {
            sequence += 1
            url = directory.appendingPathComponent(Self.fileName(receivedAt, sequence: sequence))
        }
        try json.write(to: url, options: .atomic)
        let all = files()
        for old in all.prefix(max(0, all.count - limit)) { try? FileManager.default.removeItem(at: old) }
        return entries
    }

    /// Every saved diagnostic, newest first. A file that no longer reads is skipped.
    public func entries() -> [DiagnosticEntry] {
        files().reversed().flatMap { url -> [DiagnosticEntry] in
            guard let data = try? Data(contentsOf: url) else { return [] }
            let name = url.lastPathComponent
            let at = Self.date(ofFile: name) ?? Date(timeIntervalSince1970: 0)
            return (try? DiagnosticPayloadReader.entries(from: data, receivedAt: at, idPrefix: name + "/")) ?? []
        }
    }

    /// Delete All (and the Debug screen's Delete): the folder and everything in it.
    public func deleteAll() {
        try? FileManager.default.removeItem(at: directory)
    }

    /// What Share hands the share sheet: the plain-words lines, then each payload as it came. Built only when the
    /// user taps Share; this type never sends it anywhere.
    public func shareText(now: Date) -> String {
        let list = entries()
        var lines = ["Amika iPhone diagnostics (MetricKit)",
                     "Made \(ISO8601.string(now, timeZone: TimeZone(identifier: "UTC") ?? .current))",
                     "Crash and hang reports kept on this iPhone: versions, causes and code addresses. No messages, photos or audio.",
                     ""]
        lines += list.isEmpty ? [DiagnosticsText.none] : list.map { DiagnosticsText.line($0, now: now) }
        for url in files() {
            guard let data = try? Data(contentsOf: url), let text = String(data: data, encoding: .utf8) else { continue }
            lines += ["", "== \(url.lastPathComponent)", text]
        }
        return lines.joined(separator: "\n")
    }
}

/// The Debug screen's words for the diagnostics section.
public enum DiagnosticsText {
    public static let section = "Crashes and Hangs"
    public static let none = "None on this iPhone"
    public static let note = "Apple's MetricKit hands these to the app, usually within a day. They stay on this iPhone: "
        + "only Share sends them, to where you choose. Delete All removes them."
    public static let shareButton = "Share Diagnostics"
    public static let deleteButton = "Delete Diagnostics"
    /// Apple's MetricKit has no watchOS version: the Watch's crash reports reach the Mac through the iPhone instead
    /// (tools/device_logs.py).
    public static let watchNote = "Watch crashes: on the Mac, run tools/device_logs.py (they come through this iPhone)."

    /// One row per diagnostic, newest first; at most `limit`, then a count of the rest.
    public static func rows(_ entries: [DiagnosticEntry], now: Date, limit: Int = 10) -> [DebugRow] {
        guard !entries.isEmpty else { return [DebugRow(title: "Diagnostics", value: none)] }
        var rows = entries.prefix(limit).enumerated().map { index, entry in
            // Titles must be unique (DebugRow's id): the number keeps two crashes apart.
            DebugRow(title: "\(index + 1). \(entry.kind.title)", value: value(entry, now: now))
        }
        if entries.count > limit { rows.append(DebugRow(title: "More", value: "\(entries.count - limit) older - in Share")) }
        return rows
    }

    static func value(_ entry: DiagnosticEntry, now: Date) -> String {
        let ago = TimeText.ago(entry.receivedAt, now: now)
        return "\(entry.detail). Version \(entry.version), " + (ago == "now" ? "just now" : "\(ago) ago")
    }

    static func line(_ entry: DiagnosticEntry, now: Date) -> String {
        let os = entry.os.isEmpty ? "" : ", \(entry.os)"
        return "\(entry.kind.title): \(entry.detail). Version \(entry.version)\(os), received "
            + ISO8601.string(entry.receivedAt, timeZone: TimeZone(identifier: "UTC") ?? .current)
    }
}
