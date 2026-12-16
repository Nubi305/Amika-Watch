import Foundation

// AGENT.md at the iPhone's hands (docs/briefs/soul.md): a reminder, timer or alarm booking and the calendar read go
// through AgentPolicy before PhoneHands acts. Off: her true line that it is switched off, nothing booked or read.
// Ask first: the reply is held and she asks; only the person's next turn, a closed yes within `AgentHeld.ttl`, lets
// it act. Anything else (another turn, a no, a flagged turn, time passing) acts on nothing. Listing and cancelling
// what is already booked is never held back: taking something away is always theirs.

public enum AgentHands {
    public static let askLine = "Want me to do that? Say yes and I will."
    public static let droppedLine = "Okay, I didn't."

    /// The AGENT.md tool a hands intent uses; nil for what is never gated (lists and cancels).
    public static func tool(_ intent: HandsIntent?) -> String? {
        switch intent {
        case .reminder: return "reminders"
        case .timer: return "timers"
        case .alarm: return "alarms"
        case .calendar: return "calendar.read"
        default: return nil
        }
    }

    /// (what to do now, what to hold for their yes). A reply that books nothing and reads no calendar passes as it is.
    public static func gate(_ reply: HandsReply, intent: HandsIntent?, policy: AgentPolicy) -> (now: HandsReply, held: HandsReply?) {
        guard let tool = tool(intent) else { return (reply, nil) }
        let books = reply.actions.contains { if case .book = $0 { return true } else { return false } }
        guard books || intent == .calendar else { return (reply, nil) }
        switch policy.gate(tool) {
        case .run: return (reply, nil)
        case .refuse: return (HandsReply(text: AgentPolicy.offReply), nil)
        case .ask: return (HandsReply(text: askLine), reply)
        }
    }
}

/// One held hands reply waiting for the person's yes.
public struct AgentHeld: Sendable {
    public static let ttl: TimeInterval = 120
    private var held: (reply: HandsReply, at: Date)?

    public init() {}

    public var waiting: Bool { held != nil }

    public mutating func hold(_ reply: HandsReply, now: Date) { held = (reply, now) }

    /// (was one held, the reply to act on when this turn is a closed yes in time). Every turn ends the hold; a
    /// flagged turn acts on nothing.
    public mutating func answer(_ text: String, now: Date, flagged: Bool = false) -> (had: Bool, reply: HandsReply?) {
        guard let h = held else { return (false, nil) }
        held = nil
        let yes = !flagged && Soul.yes.contains(Soul.normalise(text)) && now.timeIntervalSince(h.at) <= Self.ttl
        return (true, yes ? h.reply : nil)
    }

    public mutating func forget() { held = nil }
}
