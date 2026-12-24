import Foundation

// Real tasks step 3 (docs/briefs/real-tasks.md): Settings > "What she can do". One screen: every tool the phone
// enforces (AgentPolicy.enforcedPhone), each with its switch and one plain sentence, and "Turn on everything", which
// sets the switches and then walks the iOS permissions in a row. The same walk is an optional row of easy-setup's
// Setup card. Everything here is pure and tested on Linux; the system prompts are the app's (PhonePermissions).
//
// What "Turn on everything" leaves alone, by design:
// - calendar.add keeps "ask first": its ask is her read-back, so the event is added only on their yes (AgentHands.gate).
//   A calendar.add that was off becomes "ask first", never "on" without the read-back.
// - shortcuts.run is AgentPolicy.warnOn: Settings asks before it is set to on, so a bulk switch does not skip that
//   question. It stays as it is, and the screen says why.
// - places.remind stays as it is: it needs location, which is asked for on its own (review-48, the lead's ruling).
// - compose goes on: a message or call still opens the system sheet, and iOS needs their tap to send.
// - The care episode's holds (HandsVet.episodeHeld) are code, not switches: no AGENT.md value reaches them.

public enum HerAbilities {
    /// The tools the screen lists: the phone's own (a switch shown is a switch obeyed), in AGENT.md's order.
    public static var shown: [AgentTool] { AgentPolicy.tools.filter { AgentPolicy.enforcedPhone.contains($0.id) } }

    /// One plain sentence for each tool the screen lists.
    public static func sentence(_ id: String) -> String {
        switch id {
        case "reminders": return "Sets reminders for you, as her own notifications and not in Apple's Reminders app."
        case "alarms": return "Sets, lists and turns off your alarms."
        case "timers": return "Starts timers and tells you when they're up."
        case "calendar.read": return "Tells you what's on your calendar."
        case "calendar.add": return "Adds, moves or cancels an event after she reads it back and you say yes."
        case "lists": return "Adds to and reads your lists, like groceries."
        case "weather": return "Tells you the weather where you are."
        case "places": return "Finds places near you and how long it takes to get there."
        case "music": return "Plays, skips and pauses your music."
        case "facts": return "Answers questions with a definite answer, like a capital or a date."
        case "compose": return "Starts a message or a call; you tap send yourself."
        case "shortcuts.run": return "Runs a Shortcut you name."
        case "health.read": return "Reads your sleep, steps and heart rate, never writes them."
        case "contacts.read": return "Finds a person in your contacts when you name them, or tells you their number."
        case "share.receive": return "Takes what you share to her from other apps."
        case "places.remind": return "Reminds you when you arrive at or leave a place you set, like home or work."
        case "home.read": return "Tells you how the lights, locks and other things in your Apple Home are set."
        case "home.control": return "Changes the Apple Home things on your list, and always asks before a lock or a door."
        default: return AgentPolicy.tools.first { $0.id == id }?.label ?? id
        }
    }

    /// Why a tool is left as it is by "Turn on everything" (nil: it goes on).
    public static func keptLine(_ id: String) -> String? {
        switch id {
        case "calendar.add": return "Stays ask first: she reads the event back and adds, moves or cancels it only on your yes."
        case "shortcuts.run": return "Set this one yourself: she warns you first, because a Shortcut can do anything it was built to do."
        case "places.remind": return "Set this one yourself: it needs your location, so it is asked for on its own."
        case "home.read", "home.control": return "Set this one yourself: it reaches your Apple Home, so it is asked for on its own."
        default: return nil
        }
    }

    /// Tools "Turn on everything" leaves as they are because they need a permission asked for on its own (review-48,
    /// the lead's ruling): place reminders need location, and that is asked when they are set up, not in a bulk walk.
    /// Her Apple Home (smart-home, read-only by default) is asked for on its own too (batch55, the lead's ruling).
    public static let askedAlone: Set<String> = ["places.remind", "home.read", "home.control"]

    /// The value "Turn on everything" gives `id`, from its value now.
    public static func everythingValue(_ id: String, now value: String) -> String {
        switch id {
        case "calendar.add": return AgentPolicy.ask
        case _ where AgentPolicy.warnOn.contains(id) || askedAlone.contains(id): return value
        default: return AgentPolicy.on
        }
    }

    /// "Turn on everything": the phone's tools set as above, every other tool (the Mac's) untouched. Returns the new
    /// policy and the ids that changed, in AGENT.md's order.
    public static func everythingOn(_ policy: AgentPolicy) -> (policy: AgentPolicy, changed: [String]) {
        var next = policy
        var changed: [String] = []
        for tool in shown {
            let now = policy.settings[tool.id] ?? tool.defaultValue
            let value = everythingValue(tool.id, now: now)
            if value != now, next.set(tool.id, value) { changed.append(tool.id) }
        }
        return (next, changed)
    }

    /// Whether everything that "Turn on everything" would turn on is on (its button then says so).
    public static func allOn(_ policy: AgentPolicy) -> Bool { everythingOn(policy).changed.isEmpty }
}

// MARK: - The permission walk

/// The iOS permissions her tools need, in the order the walk asks them.
public enum PhonePermission: String, Sendable, CaseIterable, Identifiable {
    case notifications, calendars, contacts, location, music, health, siri

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .notifications: "Notifications"
        case .calendars: "Calendars (full access)"
        case .contacts: "Contacts"
        case .location: "Location while using"
        case .music: "Apple Music"
        case .health: "Health"
        case .siri: "Siri"
        }
    }

    /// One sentence of why, shown before iOS asks.
    public var why: String {
        switch self {
        case .notifications: "So your reminders, timers and alarms can reach you."
        case .calendars: "So she can tell you what's on and add what you ask, after you say yes."
        case .contacts: "So she can find the person you name for a message or a call."
        case .location: "So weather and places are about where you are, only while you use her."
        case .music: "So she can play your music."
        case .health: "So she can read your sleep, steps and heart rate when you ask. She never writes to Health."
        case .siri: "So you can say \"Ask Amika\" to Siri."
        }
    }

    /// The tools that need it (for the screen's footer and the walk's skip).
    public var tools: [String] {
        switch self {
        case .notifications: ["reminders", "timers", "alarms"]
        case .calendars: ["calendar.read", "calendar.add"]
        case .contacts: ["contacts.read", "compose"]
        case .location: ["weather", "places"]
        case .music: ["music"]
        case .health: ["health.read"]
        case .siri: []
        }
    }
}

/// What iOS answered for one permission.
public enum AbilityAnswer: String, Sendable, Equatable {
    case allowed
    case refused
    /// iOS asked, and never tells an app what was chosen (Health's read types).
    case askedNotTold
    /// Nothing to ask: Siri reaches her App Shortcuts with no permission of its own.
    case nothingToAsk
    /// Not possible on this device (no Health on this iPhone, say).
    case unavailable

    /// The result shown under the permission.
    public func line(_ permission: PhonePermission) -> String {
        switch self {
        case .allowed: return "Allowed."
        case .refused: return "Not allowed. You can allow it in Settings."
        case .askedNotTold: return "Asked. iOS doesn't tell apps what you chose for Health; you can check it in the Health app."
        case .nothingToAsk:
            return permission == .siri ? "Nothing to allow: Siri already knows \"Ask Amika\"." : "Nothing to allow."
        case .unavailable: return "Not on this iPhone."
        }
    }

    /// A refused permission gets an "Open Settings" button.
    public var opensSettings: Bool { self == .refused }
}

/// The walk: each permission in order, asked once, each result kept.
public struct PermissionWalk: Sendable, Equatable {
    public private(set) var answers: [PhonePermission: AbilityAnswer] = [:]

    public init() {}

    /// The next permission to ask, or nil when the walk is done.
    public var next: PhonePermission? { PhonePermission.allCases.first { answers[$0] == nil } }
    public var done: Bool { next == nil }

    public mutating func record(_ answer: AbilityAnswer, for permission: PhonePermission) {
        answers[permission] = answer
    }

    /// The permissions that need Settings to allow them.
    public var refused: [PhonePermission] { PhonePermission.allCases.filter { answers[$0] == .refused } }

    /// One line for the whole walk when it is done.
    public var summary: String? {
        guard done else { return nil }
        let refused = refused
        if refused.isEmpty { return "Everything is on. She can do all she knows how to." }
        return "Everything else is on. Still to allow in Settings: " + refused.map(\.title).joined(separator: ", ") + "."
    }
}
