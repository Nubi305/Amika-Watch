import Foundation

// The one link type (docs/briefs/ways-in.md, item 4): every `amika://` link a widget, the complication, the Live
// Activity, a notification or an App Intent makes is built here, and every link the app is handed is read here.
// DeepLink.tab (Alerts.swift) reads its tab from this type, so a link opens the same place on every path.
// An unknown host opens Home and nothing else; a link never pairs, sends or deletes by itself.

/// A place in the app, as an `amika://` link.
public enum AmikaLink: Sendable, Equatable, Hashable {
    /// The Amika tab, as she is.
    case home
    /// The Amika tab, and a listening turn starts (the Talk button's own path).
    case talk
    /// Chat; `reply` is the id of one of her replies to show, when the link names one.
    case chat(reply: String?)
    /// A reminder she set; `id` is the reminder's (ReminderPush.id).
    case reminder(id: String)
    /// Chat at her last reply that carries the crisis card (CrisisCard): where an App Intent sends a flagged turn.
    case crisis
    case digest
    case camera
    case settings
    /// `amika://pair...` selects Settings only: pairing stays the scanner's, with its own checks.
    case pair
    /// Tabs and screens on the Amika tab that already had links: sparks, approvals, ideas, journal, moment/<kind>.
    case amikaTab(String)

    public static let scheme = "amika"

    /// The Amika-tab hosts older links use; kept so each still parses to itself and opens the Amika tab.
    static let amikaTabHosts: Set<String> = ["sparks", "approvals", "ideas", "journal", "moment"]

    /// nil for a link that is not ours (another scheme); `.home` for an `amika://` link this app doesn't know.
    public init?(url: URL) {
        guard url.scheme?.lowercased() == Self.scheme else { return nil }
        let host = (url.host ?? "").lowercased()
        let parts = url.pathComponents.filter { $0 != "/" }
        let first = parts.first.flatMap(Self.cleanId)
        switch host {
        case "home", "": self = .home
        case "talk": self = .talk
        case "chat": self = .chat(reply: first)
        case "reminder": self = first.map { .reminder(id: $0) } ?? .home
        case "crisis": self = .crisis
        case "digest": self = .digest
        case "camera", "look": self = .camera
        case "settings": self = .settings
        case "pair": self = .pair
        case _ where Self.amikaTabHosts.contains(host): self = .amikaTab(parts.isEmpty ? host : host + "/" + parts.joined(separator: "/"))
        default: self = .home
        }
    }

    public init?(string: String) {
        guard let url = URL(string: string.trimmingCharacters(in: .whitespacesAndNewlines)) else { return nil }
        self.init(url: url)
    }

    /// The link's text, as a widget or notification carries it.
    public var string: String {
        switch self {
        case .home: return "amika://home"
        case .talk: return "amika://talk"
        case .chat(let reply): return reply.flatMap(Self.cleanId).map { "amika://chat/\($0)" } ?? "amika://chat"
        case .reminder(let id): return Self.cleanId(id).map { "amika://reminder/\($0)" } ?? "amika://home"
        case .crisis: return "amika://crisis"
        case .digest: return "amika://digest"
        case .camera: return "amika://camera"
        case .settings: return "amika://settings"
        case .pair: return "amika://pair"
        case .amikaTab(let path): return "amika://\(path)"
        }
    }

    public var url: URL { URL(string: string) ?? URL(string: "amika://home")! }

    /// The iPhone tab the link selects.
    public var tab: PhoneTab {
        switch self {
        case .home, .talk, .reminder, .amikaTab: return .amika
        case .chat, .crisis: return .chat
        case .digest: return .digest
        case .camera: return .camera
        case .settings, .pair: return .settings
        }
    }

    /// What opening the link does in the app (reviewer round 38-4, D-447). A link never starts the microphone, not
    /// even amika://talk: it opens the Amika tab, where the Talk button is; listening starts only from Amika's own
    /// intent or control (TalkRequestMailbox), never from a URL any app or web page can open. Before first run is
    /// finished a link changes nothing (first run stays on screen), except that amika://crisis still shows the card:
    /// the numbers never wait behind first run.
    public func action(firstRunDone: Bool) -> LinkAction {
        let crisis = self == .crisis
        guard firstRunDone else { return LinkAction(tab: nil, showsCrisisCard: crisis) }
        return LinkAction(tab: tab, showsCrisisCard: crisis)
    }

    /// An id from a link: letters, digits, `-`, `_` and `.` (not dots alone), at most 128 characters; anything else is not an id.
    static func cleanId(_ raw: String) -> String? {
        let id = raw.removingPercentEncoding ?? raw
        guard !id.isEmpty, id.count <= 128, !id.allSatisfy({ $0 == "." }),
              id.unicodeScalars.allSatisfy({ CharacterSet.alphanumerics.contains($0) && $0.isASCII || "-_.".unicodeScalars.contains($0) })
        else { return nil }
        return id
    }
}

/// The links each surface outside the app makes, in one place, so a test can read every one.
public enum AmikaLinks {
    /// iPhone widgets (Home Screen and Lock Screen): to her.
    public static let phoneWidget = AmikaLink.home
    /// The iPhone's Live Activity: Sparks while a helper job runs (where jobs are), else back to her on the Amika tab
    /// (during Talk the turn is already running there: `.home`, never a second turn).
    public static func liveActivity(jobsRunning: Int) -> AmikaLink { jobsRunning > 0 ? .amikaTab("sparks") : .home }
    /// The Watch complication and Smart Stack: Talk (the face's tap is the quickest way to her).
    public static let watchComplication = AmikaLink.talk
    /// The Watch's next-event complication: to her (the Watch has no calendar screen).
    public static let watchNextEvent = AmikaLink.home
    /// A reminder she set, when it rings.
    public static func reminder(_ id: String) -> AmikaLink { .reminder(id: id) }
    /// The evening summary notification: the digest.
    public static let eveningSummary = AmikaLink.digest

    /// The link a booked reminder or evening summary carries (ReminderBooking), by its notification identifier.
    public static func booked(identifier: String) -> AmikaLink {
        if identifier == EveningSummaryPlan.identifier { return eveningSummary }
        if identifier.hasPrefix(ReminderPlan.prefix) { return reminder(String(identifier.dropFirst(ReminderPlan.prefix.count))) }
        return .home
    }
}

/// What a link does in the app: the tab it selects (nil: none, first run stays) and whether the crisis card shows at
/// once, by itself (reviewer round 38-3a: the numbers do not wait for her line in Chat). There is no field that starts
/// the microphone: no link can (D-447).
public struct LinkAction: Sendable, Equatable {
    public var tab: PhoneTab?
    public var showsCrisisCard: Bool

    public init(tab: PhoneTab?, showsCrisisCard: Bool) {
        (self.tab, self.showsCrisisCard) = (tab, showsCrisisCard)
    }
}
