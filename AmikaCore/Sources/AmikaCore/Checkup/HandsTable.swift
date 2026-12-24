import Foundation

// "Her hands, proven on this phone" (the person, 2026-12-24: "I need her to be able to really do things"): one table of
// what her hands need on this iPhone and how each thing stands. The checkup's rows (HandsCheck), the lines at the top of
// Settings' "What she can do" and her answer to "what can you do?" (HandsCan) all read this one table, so they cannot
// disagree. The app fills it from iOS (PhoneHandsDevice); nothing here asks for a permission.

/// What she can do with her hands on the iPhone, in the order the checkup tries them.
public enum HandsAbility: String, Codable, Sendable, CaseIterable {
    case alarm, timer, reminder, urgentReminder, calendarEvent, readToday, placeSearch, driveTime, leaveNudge, placeReminder,
         contact, message

    /// Its name in the checkup's row.
    public var title: String {
        switch self {
        case .alarm: "alarm"
        case .timer: "timer"
        case .reminder: "reminder"
        case .urgentReminder: "urgent reminder"
        case .calendarEvent: "calendar event"
        case .readToday: "read today's events"
        case .placeSearch: "place search near me"
        case .driveTime: "drive time"
        case .leaveNudge: "leave-time nudge"
        case .placeReminder: "place reminder"
        case .contact: "contact lookup"
        case .message: "message draft"
        }
    }

    /// How she says it: "I can <said>".
    public var said: String {
        switch self {
        case .alarm: "set alarms"
        case .timer: "run timers"
        case .reminder: "remind you at a time"
        case .urgentReminder: "ring a reminder like an alarm"
        case .calendarEvent: "add to your calendar"
        case .readToday: "read you your day"
        case .placeSearch: "find places near you"
        case .driveTime: "tell you a drive time"
        case .leaveNudge: "nudge you when it's time to leave"
        case .placeReminder: "remind you at a place"
        case .contact: "look up a number in your contacts"
        case .message: "draft a text for you to send"
        }
    }

    /// It rings: how it would ring is part of its row.
    public var rings: Bool { self == .alarm || self == .timer || self == .urgentReminder }

    /// AGENT.md's tools it goes through ("What she can do").
    public var tools: [String] {
        switch self {
        case .alarm: ["alarms"]
        case .timer: ["timers"]
        case .reminder, .urgentReminder: ["reminders"]
        case .calendarEvent: ["calendar.add"]
        case .readToday: ["calendar.read"]
        case .placeSearch, .driveTime: ["places"]
        case .leaveNudge: ["calendar.read", "places"]
        case .placeReminder: ["places.remind"]
        case .contact: ["contacts.read"]
        case .message: ["compose"]
        }
    }

    /// Done with no turn of theirs to ask in, so a tool on "ask first" works as off (PhoneLeaveTime.on).
    var actsAlone: Bool { self == .leaveNudge }

    /// The iOS permissions it needs. With no AlarmKit an alarm goes by notification (PhoneHands.book).
    public func permissions(alarmKit: Bool) -> [HandsPermission] {
        switch self {
        case .alarm, .timer, .urgentReminder: alarmKit ? [.alarms] : [.notifications]
        case .reminder: [.notifications]
        case .calendarEvent, .readToday: [.calendars]
        case .placeSearch, .driveTime: [.location]
        case .leaveNudge: [.calendars, .location, .notifications]
        case .placeReminder: [.locationAlways, .notifications]
        case .contact: [.contacts]
        case .message: []
        }
    }
}

/// The iOS permissions her hands need, in the order Settings lists them.
public enum HandsPermission: String, Codable, Sendable, CaseIterable, Identifiable {
    case notifications, alarms, location, locationAlways, calendars, reminders, contacts

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .notifications: "Notifications"
        case .alarms: "Alarms (AlarmKit)"
        case .location: "Location while using"
        case .locationAlways: "Location always, Precise on"
        case .calendars: "Calendars, full access"
        case .reminders: "Apple's Reminders"
        case .contacts: "Contacts"
        }
    }
}

/// How one permission stands on this iPhone.
public enum HandsPermissionState: String, Codable, Sendable, CaseIterable {
    case allowed, notAsked, refused
    /// Screen Time or a profile: they cannot change it in Settings themselves.
    case restricted
    /// "While Using", where she needs "Always".
    case whileUsing
    /// "Always", with Precise Location off.
    case approximate
    /// The calendar's "Add Events Only": she could add, and never read.
    case addOnly
    /// Contacts: only the people they picked. She works with those.
    case limited
    /// She does not use it (Apple's Reminders: hers are her own notifications).
    case notNeeded
    /// This iPhone has no such thing (no AlarmKit).
    case unavailable
    /// iOS did not answer.
    case unknown

    /// She can go ahead with it.
    public var works: Bool { self == .allowed || self == .limited || self == .notNeeded }

    /// In a row, after the permission's name.
    var words: String {
        switch self {
        case .allowed: "allowed"
        case .notAsked: "never asked"
        case .refused: "refused"
        case .restricted: "restricted on this iPhone"
        case .whileUsing: "only while using the app"
        case .approximate: "Precise Location is off"
        case .addOnly: "add events only"
        case .limited: "only the people you picked"
        case .notNeeded: "not needed"
        case .unavailable: "not on this iPhone"
        case .unknown: "iOS did not answer"
        }
    }

    /// "asked: yes, allowed": whether iOS ever asked, and what it is now.
    var asked: String {
        switch self {
        case .notAsked: "never asked"
        case .unavailable, .unknown, .notNeeded, .restricted: words
        default: "asked, \(words)"
        }
    }
}

/// What one tap on a permission's line in Settings does.
public enum HandsPermissionTap: Sendable, Equatable { case ask, settings, notificationSettings, nothing }

public extension HandsPermission {
    /// The line at the top of "What she can do": its real state.
    func line(_ state: HandsPermissionState) -> String {
        if self == .reminders { return "Not needed: her reminders are her own notifications, not in Apple's Reminders app." }
        switch state {
        case .allowed: return "Allowed."
        case .notAsked: return "Not asked yet. Tap to allow."
        case .refused: return "Off. Tap to change it in Settings, under Apps, Amika."
        case .restricted: return "Restricted on this iPhone, by Screen Time or a profile."
        case .whileUsing: return "Only while using. She needs Always to remind you at a place. Tap to change it: Settings, Apps, Amika, Location."
        case .approximate: return "Precise Location is off. She needs it to remind you at a place. Tap to change it: Settings, Apps, Amika, Location."
        case .addOnly: return "Add Events Only. She needs Full Access to read your day. Tap to change it."
        case .limited: return "Only the people you picked. Tap to change it."
        case .notNeeded: return "Not needed."
        case .unavailable: return "Not on this iPhone, so her alarms come as notifications: quiet when it is on Silent."
        case .unknown: return "iOS didn't answer just now. Tap to see it in Settings."
        }
    }

    /// The one place that changes it: iOS's own question while it was never asked, else its page in Settings.
    func tap(_ state: HandsPermissionState) -> HandsPermissionTap {
        switch state {
        case .notNeeded, .unavailable: return .nothing
        case .notAsked: return .ask
        case .whileUsing where self == .locationAlways: return .ask  // iOS asks once more; then Settings (the app falls through)
        default: return self == .notifications ? .notificationSettings : .settings
        }
    }

    /// In her answer to "what can you do?": the one switch, as they would look for it.
    func needed(_ state: HandsPermissionState) -> String {
        switch (self, state) {
        case (.notifications, _): "Notifications allowed"
        case (.alarms, _): "Alarms allowed"
        case (.location, _): "Location allowed"
        case (.locationAlways, .approximate): "Precise Location on"
        case (.locationAlways, _): "Location set to Always"
        case (.calendars, _): "full Calendar access"
        case (.reminders, _): "Reminders allowed"
        case (.contacts, _): "Contacts allowed"
        }
    }
}

/// One thing that is off, so she cannot do it here now.
public enum HandsBlock: Codable, Sendable, Equatable {
    case permission(HandsPermission, HandsPermissionState)
    /// Off in "What she can do" (AGENT.md); for what she does alone, "ask first" is off too.
    case tool(String)
    /// Settings' own Calendar switch.
    case calendarSwitch
    /// Location Services, for the whole iPhone.
    case locationServices
    /// Messages can send nothing here.
    case messages

    /// In a row: the exact permission or switch.
    public var words: String {
        switch self {
        case .permission(let p, let state): "\(p.title): \(state.words)"
        case .tool(let id): "\"\(Self.label(id))\" is off in What she can do"
        case .calendarSwitch: "Calendar is off in Amika's Settings"
        case .locationServices: "Location Services is off for this iPhone"
        case .messages: "Messages is not set up on this iPhone"
        }
    }

    /// In her answer.
    var needed: String {
        switch self {
        case .permission(let p, let state): p.needed(state)
        case .tool(let id): "\"\(Self.label(id))\" on in What she can do"
        case .calendarSwitch: "the Calendar switch on in my Settings"
        case .locationServices: "Location Services on"
        case .messages: "Messages set up"
        }
    }

    /// The tool's own label; an id that is not one of hers is never printed.
    static func label(_ id: String) -> String { AgentPolicy.tools.first { $0.id == id }?.label ?? "a tool" }
}

public struct HandsTable: Sendable, Equatable {
    public var states: [HandsPermission: HandsPermissionState]
    /// AGENT.md's switches as they are now.
    public var policy: AgentPolicy
    /// Settings' Calendar switch (the leave-time nudge needs it).
    public var calendarSwitch: Bool
    public var locationServices: Bool
    /// iOS has AlarmKit; without it an alarm is a notification.
    public var alarmKit: Bool
    public var canText: Bool

    public init(states: [HandsPermission: HandsPermissionState], policy: AgentPolicy, calendarSwitch: Bool, locationServices: Bool = true,
                alarmKit: Bool = true, canText: Bool = true) {
        (self.states, self.policy, self.calendarSwitch, self.locationServices, self.alarmKit, self.canText) =
            (states, policy, calendarSwitch, locationServices, alarmKit, canText)
    }

    public func state(_ p: HandsPermission) -> HandsPermissionState {
        if p == .reminders { return .notNeeded }
        if p == .alarms, !alarmKit { return .unavailable }
        return states[p] ?? .unknown
    }

    /// Everything that stops `ability` here now; empty: nothing does.
    public func blocks(_ ability: HandsAbility) -> [HandsBlock] {
        var out: [HandsBlock] = ability.tools.compactMap { id in
            let gate = policy.gate(id)
            return gate == .refuse || (gate == .ask && ability.actsAlone) ? .tool(id) : nil
        }
        if ability == .leaveNudge, !calendarSwitch { out.append(.calendarSwitch) }
        let needs = ability.permissions(alarmKit: alarmKit)
        if !locationServices, needs.contains(.location) || needs.contains(.locationAlways) { out.append(.locationServices) }
        out += needs.compactMap { p in
            // iOS answers "denied" for every app while Location Services is off: that switch is the one to name
            if !locationServices, p == .location || p == .locationAlways { return nil }
            let state = state(p)
            return state.works ? nil : .permission(p, state)
        }
        if ability == .message, !canText { out.append(.messages) }
        return out
    }

    /// A permission's line at the top of "What she can do".
    public func line(_ p: HandsPermission) -> String {
        if !locationServices, p == .location || p == .locationAlways {
            return "Location Services is off for this iPhone. Turn it on in Settings, under Privacy & Security."
        }
        return p.line(state(p))
    }

    /// How an alarm of hers rings on this iPhone.
    public var ring: HandsRing { alarmKit ? .alarmKit : .notification }
}

/// How something of hers rings.
public enum HandsRing: String, Codable, Sendable {
    case alarmKit, notification

    var words: String {
        switch self {
        case .alarmKit: "rings through AlarmKit, also on Silent and in a Focus"
        case .notification: "rings as a plain notification, silent when the iPhone is on Silent"
        }
    }

    /// Her confirmation when what she booked rings only as a notification: one clause, and never "even on silent".
    static let quiet = "It's a notification, so it stays quiet if your iPhone is on Silent."

    /// Her line for a booking, true to how it will ring.
    public static func said(_ line: String, booked: [HandsBooking], alarmKit: Bool) -> String {
        guard !alarmKit, booked.contains(where: \.rings) else { return line }
        if let loud = ReminderStrength.urgent.confirmation, line.contains(loud) {
            return line.replacingOccurrences(of: loud, with: quiet)
        }
        return line + " " + quiet
    }
}

public extension HandsReply {
    /// What the reply books.
    var bookings: [HandsBooking] {
        actions.compactMap { if case .book(let booking) = $0 { booking } else { nil } }
    }
}
