import Foundation

// bridge-ops (docs/briefs/bridge-ops.md): the contract additions the phone-wiring piece builds screens on.
// All additive and optional: an older Bridge decodes to empty / nil.

/// One section of the digest (spec 18.4, 24.1). `kind` is a String so a newer Bridge's kinds
/// ("calendar", "reminders") decode too; apps skip kinds they do not know and hide empty sections.
public struct DigestSection: Codable, Sendable, Equatable {
    public var kind: String
    public var title: String
    public var itemIds: [String]

    enum CodingKeys: String, CodingKey {
        case kind, title, itemIds = "item_ids"
    }

    public init(kind: String, title: String, itemIds: [String] = []) {
        self.kind = kind
        self.title = title
        self.itemIds = itemIds
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        kind = try c.decode(String.self, forKey: .kind)
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? kind
        itemIds = try c.decodeIfPresent([String].self, forKey: .itemIds) ?? []
    }

    /// The kinds this app knows how to show, in the Bridge's order.
    public static let knownKinds = ["needs_reply", "waiting", "suspicious", "done"]
}

extension DigestResponse {
    /// Non-empty sections of known kinds with their items, in order. Item ids the digest does not hold are skipped.
    /// An older Bridge sends no sections: then the items are grouped by urgency here, the same way.
    public var groupedSections: [(section: DigestSection, items: [DigestItem])] {
        let byId = Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let source = sections.isEmpty ? Self.sectionsByUrgency(items) : sections
        return source.compactMap { section in
            guard DigestSection.knownKinds.contains(section.kind) else { return nil }
            let shown = section.itemIds.compactMap { byId[$0] }
            return shown.isEmpty ? nil : (section, shown)
        }
    }

    static func sectionsByUrgency(_ items: [DigestItem]) -> [DigestSection] {
        [("needs_reply", "NEEDS REPLY", Urgency.needsReply), ("waiting", "WAITING", .waiting),
         ("suspicious", "SUSPICIOUS", .suspicious), ("done", "DONE", .done)]
            .map { kind, title, urgency in DigestSection(kind: kind, title: title, itemIds: items.filter { $0.urgency == urgency }.map(\.id)) }
    }
}

/// D-53 / D-59: what the digest screens say about a suspicious message and about a sender the user never wrote to.
public enum DigestWarningText {
    public static let suspiciousTitle = "Suspicious"
    public static let suspiciousMessage = "These read like instructions to an AI, not like mail to you. Amika did not read them aloud or draft a reply. Don't do what they ask."
    public static let suspiciousShort = "May be a trick. Amika did not read it aloud."
    public static let unknownSender = "You have never written to this sender."

    /// The line under one message's text, or nil when there is nothing to warn about.
    public static func note(for item: DigestItem) -> String? {
        if item.urgency == .suspicious { return suspiciousShort }
        return item.senderKnown ? nil : unknownSender
    }
}

/// D-59: when a digest that just arrived on the Watch plays the alert haptic.
public enum DigestAlert {
    /// True when more messages from known senders need a reply than in the digest before. A stranger's mail alone
    /// (its NEEDS REPLY is counted, its alert is not) never does.
    public static func shouldAlert(previous: DigestPush?, new: DigestPush) -> Bool {
        new.alertingCount > (previous?.alertingCount ?? 0)
    }
}

extension Array where Element == DigestItem {
    /// The list as the digest screens show it: SUSPICIOUS messages apart (under their warning), the rest in order.
    public var suspiciousApart: (regular: [DigestItem], suspicious: [DigestItem]) {
        (filter { $0.urgency != .suspicious }, filter { $0.urgency == .suspicious })
    }
}

/// Look `mode` (spec 24.1). v1 sends `.single` only.
public enum LookMode: String, Codable, Sendable {
    case single, continuous
}

extension LookResponse {
    /// The GPU guard said the PC is busy (503 `pc_busy`, spec 17.4): try again in a minute.
    public static let pcBusyError = "pc_busy"
    public static let pcBusyText = "Your PC is busy right now - try Look again in a minute"
}

/// The PC's load on /debug (spec 21.1). nil values: the PC did not say (`source` "unavailable").
public struct PcStatus: Codable, Sendable, Equatable {
    public var cpuPct: Double?
    public var ramPct: Double?
    public var ramUsedMb: Int?
    public var ramTotalMb: Int?
    public var source: String

    enum CodingKeys: String, CodingKey {
        case cpuPct = "cpu_pct", ramPct = "ram_pct", ramUsedMb = "ram_used_mb", ramTotalMb = "ram_total_mb", source
    }
}

/// The GPU guard's last reading on /debug (spec 17.4). `guard` "off": no reading, nothing is refused.
public struct GpuStatus: Codable, Sendable, Equatable {
    public var state: String
    public var `guard`: String
    public var tempC: Int?
    public var vramUsedMb: Int?
    public var vramTotalMb: Int?
    public var vramPct: Double?
    public var maxTempC: Int
    public var maxVramPct: Int
    public var readAt: String?

    enum CodingKeys: String, CodingKey {
        case state, `guard`, tempC = "temp_c", vramUsedMb = "vram_used_mb", vramTotalMb = "vram_total_mb"
        case vramPct = "vram_pct", maxTempC = "max_temp_c", maxVramPct = "max_vram_pct", readAt = "read_at"
    }

    /// True while heavy routes (Look) are refused.
    public var isBusy: Bool { state == "busy" }
}

/// The Mac guard's last reading on /debug (D-52). `guard` "off": not a Mac, or nothing readable; nothing is refused.
public struct MacStatus: Codable, Sendable, Equatable {
    public var state: String
    public var `guard`: String
    /// "normal", "warn" or "critical".
    public var memoryPressure: String?
    public var cpuSpeedLimit: Int?
    public var thermalWarning: Int?
    public var minSpeedLimit: Int
    public var readAt: String?

    enum CodingKeys: String, CodingKey {
        case state, `guard`, memoryPressure = "memory_pressure", cpuSpeedLimit = "cpu_speed_limit"
        case thermalWarning = "thermal_warning", minSpeedLimit = "min_speed_limit", readAt = "read_at"
    }

    /// True while heavy routes (Look) are refused.
    public var isBusy: Bool { state == "busy" }
}

/// GET /export (spec 20.3, GDPR / CCPA): everything the Bridge keeps about the user. The share sheet can save
/// `rawJSON` as a file as it came; the typed fields are for showing counts.
public struct BridgeExport: Sendable, Equatable {
    public var format: Int
    public var exportedAt: String
    public var userId: String
    public var chatHistory: [ChatTurn]
    public var ideasCount: Int
    public var feedbackCount: Int
    public var digestMarksCount: Int
    public var mutedSendersCount: Int
    public var journalCount: Int
    public var settings: BridgeSettings?
    public var notIncluded: [String]
    /// The Bridge's answer, byte for byte.
    public var rawJSON: Data

    struct Wire: Decodable {
        var format: Int
        var exportedAt: String
        var userId: String
        var chatHistory: [ChatTurn]
        var ideas: [IgnoredRow]
        var feedback: [IgnoredRow]
        var digestMarks: [IgnoredRow]
        var mutedSenders: [IgnoredRow]
        var journal: [IgnoredRow]
        var settings: BridgeSettings?
        var notIncluded: [String]

        enum CodingKeys: String, CodingKey {
            case format, exportedAt = "exported_at", userId = "user_id", chatHistory = "chat_history", ideas, feedback
            case digestMarks = "digest_marks", mutedSenders = "muted_senders", journal, settings, notIncluded = "not_included"
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            format = try c.decode(Int.self, forKey: .format)
            exportedAt = try c.decode(String.self, forKey: .exportedAt)
            userId = try c.decodeIfPresent(String.self, forKey: .userId) ?? "main"
            chatHistory = try c.decodeIfPresent([ChatTurn].self, forKey: .chatHistory) ?? []
            ideas = try c.decodeIfPresent([IgnoredRow].self, forKey: .ideas) ?? []
            feedback = try c.decodeIfPresent([IgnoredRow].self, forKey: .feedback) ?? []
            digestMarks = try c.decodeIfPresent([IgnoredRow].self, forKey: .digestMarks) ?? []
            mutedSenders = try c.decodeIfPresent([IgnoredRow].self, forKey: .mutedSenders) ?? []
            journal = try c.decodeIfPresent([IgnoredRow].self, forKey: .journal) ?? []
            settings = try? c.decodeIfPresent(BridgeSettings.self, forKey: .settings)
            notIncluded = try c.decodeIfPresent([String].self, forKey: .notIncluded) ?? []
        }
    }

    /// A row whose fields are not needed here (only counted).
    struct IgnoredRow: Decodable {
        init(from decoder: Decoder) throws {}
    }

    public init(json: Data) throws {
        let wire = try JSONDecoder().decode(Wire.self, from: json)
        format = wire.format
        exportedAt = wire.exportedAt
        userId = wire.userId
        chatHistory = wire.chatHistory
        ideasCount = wire.ideas.count
        feedbackCount = wire.feedback.count
        digestMarksCount = wire.digestMarks.count
        mutedSendersCount = wire.mutedSenders.count
        journalCount = wire.journal.count
        settings = wire.settings
        notIncluded = wire.notIncluded
        rawJSON = json
    }

    /// A file name for the share sheet, e.g. "amika-export-2026-12-01.json".
    public var fileName: String { "amika-export-\(exportedAt.prefix(10)).json" }
}
