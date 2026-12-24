import Foundation

// AGENT.md at the iPhone's hands (docs/briefs/soul.md): a reminder, timer or alarm booking and the calendar read go
// through AgentPolicy before PhoneHands acts. Off: her true line that it is switched off, nothing booked or read.
// Ask first: the reply is held and she asks; only the person's next turn, a closed yes within `AgentHeld.ttl`, lets
// it act. Anything else (another turn, a no, a flagged turn, time passing) acts on nothing. Listing and cancelling
// what is already booked is never held back: taking something away is always theirs.

public enum AgentHands {
    public static let askLine = "Want me to do that? Say yes and I will."
    public static let droppedLine = "Okay, I didn't."

    /// The AGENT.md tool a hands intent uses; nil only for listing and cancelling (taking away is always theirs).
    /// Exhaustive: a new intent does not compile until it is placed here.
    public static func tool(_ intent: HandsIntent) -> String? {
        switch intent {
        case .reminder: return "reminders"
        case .timer: return "timers"
        case .alarm: return "alarms"
        case .calendar: return "calendar.read"
        case .calendarAdd: return "calendar.add"  // errands step 1: her read-back is its ask (`gate`)
        case .weather: return "weather"  // errands step 3
        case .places: return "places"  // errands step 4
        case .music: return "music"  // errands step 5
        case .facts: return "facts"  // errands step 6
        case .compose: return "compose"  // errands step 7 (and contacts.read for a name: `tools`)
        case .shortcuts: return "shortcuts.run"  // hands-more item 1
        case .health: return "health.read"  // hands-more item 2
        case .placeReminder: return "places.remind"  // place-remind: its read-back is its ask (`gate`)
        case .calendarChange: return "calendar.add"  // her-skills: its read-back is its ask, and it reads first (`tools`)
        case .contact: return "contacts.read"  // her-skills
        case .listAdd, .listRead: return "lists"
        case .didToday: return nil  // her own log, read back to them
        case .abilities: return nil  // what she can do, read back to them
        case .listReminders, .cancelReminders, .listTimers, .cancelTimer, .listAlarms, .cancelAlarm: return nil
        case .listRemove, .listClear: return nil  // taking off a list is always theirs, as a cancel is
        }
    }

    /// The tool a booking uses, whatever intent made it.
    public static func tool(_ kind: HandsBooking.Kind) -> String {
        switch kind {
        case .reminder: return "reminders"
        case .timer: return "timers"
        case .alarm: return "alarms"
        }
    }

    /// The tools a reply would use: each booking's, "lists" for each list add and "calendar.add" for each event added
    /// (whatever intent made them), the calendar read on a calendar turn, the lists read on a list-read turn and
    /// calendar.add on an add's read-back.
    public static func tools(_ reply: HandsReply, intent: HandsIntent?) -> [String] {
        var found: [String] = []
        for action in reply.actions {
            if case .book(let booking) = action { found.append(tool(booking.kind)) }
            if case .listAdd = action { found.append("lists") }
            if case .addEvent = action { found.append("calendar.add") }
            if case .compose(let order) = action {
                found.append("compose")
                // hands-more item 3: a name is looked up in their contacts; a number said out loud needs none.
                if HandsCompose.number(order.to) == nil { found.append("contacts.read") }
            }
            if case .shortcut = action { found.append("shortcuts.run") }
            if case .health = action { found.append("health.read") }
            if case .facts = action { found.append("facts") }
            if case .music(let order) = action, order != .pause { found.append("music") }  // pausing is always theirs
            if case .places = action { found.append("places") }
            if case .weather = action { found.append("weather") }
            if case .placeLookup = action { found.append("places.remind") }
            if case .placeRemind = action { found.append("places.remind") }
            if case .changeEvent = action { found.append("calendar.add") }
            if case .contact = action { found.append("contacts.read") }
        }
        // her-skills: whatever intent made it (a read held for ask first has none), a change read back needs its switch on.
        if reply.proposesChange != nil || intent == .calendarChange { found.append("calendar.add") }
        if intent == .calendarChange { found.append("calendar.read") }
        if intent == .calendar { found.append("calendar.read") }
        if intent == .listRead { found.append("lists") }
        if intent == .calendarAdd { found.append("calendar.add") }
        if intent == .placeReminder { found.append("places.remind") }
        return found
    }

    /// (what to do now, what to hold for their yes). One tool off: nothing of the reply is done. One ask first: the
    /// whole reply waits for their yes. A reply that books nothing and reads no calendar passes as it is.
    /// A tool's gate as the hands read it: calendar.add's "ask first" is its read-back, so it runs (`gate`).
    public static func gate(tool: String, policy: AgentPolicy) -> AgentGate {
        let gate = policy.gate(tool)
        // place-remind: a place reminder on "ask first" is read back for their yes before anything is watched
        // (HandsPlaceRemind.reply's `askFirst`), so it is not asked twice either.
        return (tool == "calendar.add" || tool == "places.remind") && gate == .ask ? .run : gate
    }

    /// calendar.add's "ask first" is her read-back: the event is added only on their yes to it (HandsAfter), so it is
    /// not asked twice; off refuses the read-back and the add alike.
    /// `notTheirs`: an App Intent's turn (Siri, Shortcuts, an automation). The lead's review of hands-more 5-6, SHOULD:
    /// such a turn never creates a hold (a background automation must not leave "Run your X shortcut?" waiting for the
    /// person's next bare "yes"); she says `askInAmikaLine` and nothing waits.
    public static func gate(_ reply: HandsReply, intent: HandsIntent?, policy: AgentPolicy,
                            notTheirs: Bool = false) -> (now: HandsReply, held: HandsReply?) {
        let gates = tools(reply, intent: intent).map { gate(tool: $0, policy: policy) }
        if gates.contains(.refuse) { return (HandsReply(text: AgentPolicy.offReply), nil) }
        if gates.contains(.ask) { return notTheirs ? (HandsReply(text: askInAmikaLine), nil) : (HandsReply(text: askLine(for: reply)), reply) }
        return (reply, nil)
    }

    /// The re-review of c61a7a5, SHOULD: an App Intent's reply that would leave something waiting for their next turn
    /// (a read-back for their yes, a confirm, a "which one?", a list clear to confirm) waits for nothing: she says
    /// `askInAmikaLine` and nothing is done. nil: the reply leaves nothing waiting, and goes as it is.
    public static func intentWaitsForNothing(_ reply: HandsReply) -> HandsReply? {
        let waits = reply.proposes != nil || reply.proposesClear != nil || reply.proposesChange != nil || !reply.confirms.isEmpty || reply.asksWhich != nil
            || reply.placeWaits != nil || reply.actions.contains(where: isPlaceLookup)  // a lookup is read back for a yes
        return waits ? HandsReply(text: askInAmikaLine) : nil
    }

    /// Ask first, on an App Intent's turn: nothing is held; the person asks in Amika, where their yes is theirs.
    public static let askInAmikaLine = "I ask before I do that. Ask me in Amika and say yes there."

    /// The care episode holds what the reply would run (HandsVet.episodeHeld's tools: a shortcut, a place or fact
    /// lookup), even when it was held for ask first before the episode began: her fixed held line, nothing done.
    public static func episodeHeld(_ reply: HandsReply, careEpisode: Bool) -> HandsReply? {
        guard careEpisode else { return nil }
        let used = tools(reply, intent: nil)
        let line = used.contains("shortcuts.run") ? HandsVet.shortcutHeldLine
            : used.contains("places") || used.contains("facts") || reply.actions.contains(where: Self.isPlaceLookup)
                || reply.actions.contains(where: Self.isPlaceRemind)  // crisis-late (audit hole 7): a place watched too
                ? HandsVet.heldLine : nil
        guard let line else { return nil }
        var held = HandsReply(text: line)
        held.careHeld = true
        return held
    }

    /// crisis-late (audit hole 7): a place reminder set on their yes is held in a care episode too.
    static func isPlaceRemind(_ action: HandsReply.Action) -> Bool {
        if case .placeRemind = action { return true }
        return false
    }

    /// place-remind: a named place looked up on the map is a place lookup, held in a care episode as any.
    static func isPlaceLookup(_ action: HandsReply.Action) -> Bool {
        if case .placeLookup = action { return true }
        return false
    }

    /// Her question for ask first: a shortcut is named ("Run your Morning shortcut?"), the rest ask plainly.
    public static func askLine(for reply: HandsReply) -> String {
        if reply.actions.count == 1, case .shortcut(let order)? = reply.actions.first { return HandsShortcuts.askLine(order) }
        return askLine
    }

    /// The gate before anything is read or asked of iOS (the calendar's permission): off or ask first for a
    /// calendar turn means EventKit is not touched this turn.
    public static func readsCalendar(_ intent: HandsIntent?, policy: AgentPolicy) -> Bool {
        switch intent {
        case .calendar: policy.gate("calendar.read") == .run
        // her-skills: a change looks the event up first, so calendar.read counts too; with calendar.add off nothing is read.
        case .calendarChange: policy.gate("calendar.read") == .run && policy.gate("calendar.add") != .refuse
        default: true
        }
    }
}

/// One held hands reply waiting for the person's yes.
public struct AgentHeld: Sendable {
    public static let ttl: TimeInterval = 120
    /// What waits: a reply to act on, or a calendar turn's words to read only after their yes (nothing is read before).
    private var held: (reply: HandsReply?, read: String?, at: Date)?
    /// Turns begun since the hold (began()): only the very next turn may answer it.
    private var turnsSince = 0

    public init() {}

    public var waiting: Bool { held != nil }

    public mutating func hold(_ reply: HandsReply, now: Date) { (held, turnsSince) = ((reply, nil, now), 0) }

    /// A calendar read held for "ask first": their words, read again only on their yes.
    public mutating func holdRead(_ text: String, now: Date) { (held, turnsSince) = ((nil, text, now), 0) }

    /// A turn begins, whichever path answers it (PhoneHands.turnBegins): the turn after the hold is the one that may
    /// answer it; once a second has begun (a turn the Mac or the Bridge answered, which never reaches the hands) what
    /// is held goes (the lead's review of bad3789b).
    public mutating func began() {
        guard held != nil else { return }
        turnsSince += 1
        if turnsSince > 1 { held = nil }
    }

    /// (was one held, the reply to act on, the calendar words to read) when this turn is a closed yes in time; nil
    /// otherwise. Every turn ends the hold; a flagged turn acts on nothing. `careEpisode`: the yes turn's care episode
    /// (SpeaksFirstBook.careEpisode(turn:at:)): a held place or fact lookup is not run in one, and `episodeHeld` says
    /// so (she says HandsVet.heldLine), as a lookup asked in the episode is held (the lead's re-review of 8a57bc9).
    public mutating func answer(_ text: String, now: Date, flagged: Bool = false, careEpisode: Bool = false)
        -> (had: Bool, reply: HandsReply?, read: String?, episodeHeld: Bool) {
        guard let h = held else { return (false, nil, nil, false) }
        held = nil
        let yes = !flagged && Soul.yes.contains(Soul.normalise(text)) && now.timeIntervalSince(h.at) <= Self.ttl
        if yes, careEpisode, let reply = h.reply, Self.looksUp(reply) { return (true, nil, nil, true) }
        return (true, yes ? h.reply : nil, yes ? h.read : nil, false)
    }

    /// The reply looks a place or a page up (HandsVet.episodeHeld's errands).
    public static func looksUp(_ reply: HandsReply) -> Bool {
        reply.actions.contains {
            switch $0 {
            case .places, .facts, .placeLookup: true
            default: false
            }
        }
    }

    /// Delete All, any turn the hands do not take, and any flagged turn (a care episode starts or goes on:
    /// SpeaksFirstBook.onFlagged): nothing held outlives it.
    public mutating func forget() { held = nil }
}
