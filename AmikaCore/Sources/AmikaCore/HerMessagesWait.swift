import Foundation

// her-messages, inject-redteam round 2: the short wait before a reply goes by itself. "you're the best" may be the first
// half of "…for letting me take the car tonight": a second text within the wait stops the reply to the first, and both
// are read as one. A reply that waits is kept in her file, so one the app was stopped in reaches the person, not no one.

extension HerMessages {
    /// From when their text arrived. Short, since iOS ends a background intent after about 30 s; how long the automation
    /// itself waits is NOT MEASURED (a real iPhone only).
    public static let waitForMore: TimeInterval = 20
    /// One that waited longer than this was cut off (the app stopped or slept): it is held, never sent late.
    public static let waitCutOff: TimeInterval = 120

    /// A reply of hers in its wait: their text, not yet in the thread, and her words.
    public struct Parked: Codable, Sendable, Equatable, Identifiable {
        public var id: String
        public var contactId: String
        public var incoming: String
        public var reply: String
        public var at: Date
        public var sender: String

        public init(id: String = UUID().uuidString, contactId: String, incoming: String, reply: String, at: Date, sender: String) {
            (self.id, self.contactId, self.incoming, self.reply, self.at, self.sender) = (id, contactId, incoming, reply, at, sender)
        }
    }

    /// How a wait ended.
    public enum Waited: Sendable, Equatable {
        /// Nothing goes: a later text of theirs took it along, or the person paused, turned it off or forgot them.
        case nothing
        case send(String)
        /// Something else of theirs waits for the person now, or the wait was cut off: the person is asked.
        case hold(Held)
    }
}

extension HerMessages.State {
    /// Her reply starts its wait; nothing of the decision counts until `finish`. nil when the decision sends nothing.
    public mutating func park(_ decision: HerMessages.Decision, sender: String) -> HerMessages.Parked? {
        guard case .send(let id, let reply) = decision.outcome, let theirs = decision.lines.first else { return nil }
        let item = HerMessages.Parked(contactId: id, incoming: theirs.text, reply: reply, at: theirs.at, sender: sender)
        parked.append(item)
        return item
    }

    /// Their next text came: what waited for an answer is read together with it (`decide(before:)`).
    public mutating func takeParked(contact id: String) -> String? {
        let mine = parked.filter { $0.contactId == id }.map(\.incoming)
        parked.removeAll { $0.contactId == id }
        return mine.isEmpty ? nil : mine.joined(separator: "\n")
    }

    /// The wait is over. Everything that could stop her reply is looked at again, as it is now.
    public mutating func finish(_ item: HerMessages.Parked, _ decision: HerMessages.Decision, now: Date, cutOff: Bool = false) -> HerMessages.Waited {
        guard parked.contains(where: { $0.id == item.id }) else { return .nothing }
        parked.removeAll { $0.id == item.id }
        guard settings.enabled, !settings.paused,
              let contact = settings.contacts.first(where: { $0.id == item.contactId }), contact.answered(at: now) else {
            apply(decision, sending: false)
            return .nothing
        }
        let late = cutOff || now.timeIntervalSince(item.at) > HerMessages.waitCutOff || now < item.at
        let reason: HerMessages.HoldReason? = contact.flagged ? .afterCrisis : contact.unlooked != nil ? .notLooked
            : waits(on: contact.id) ? .stillWaiting : late ? .unsure : nil
        guard let reason else {
            apply(decision)
            return .send(item.reply)
        }
        apply(decision, sending: false)
        return .hold(hold(item, contact, reason))
    }

    /// Replies whose wait was cut off (the app was stopped): held for the person, each returned once to be shown.
    public mutating func recoverParked(now: Date) -> [HerMessages.Held] {
        let late = parked.filter { now.timeIntervalSince($0.at) > HerMessages.waitCutOff || now < $0.at }
        parked.removeAll { item in late.contains { $0.id == item.id } }
        return late.compactMap { item in
            guard let contact = settings.contacts.first(where: { $0.id == item.contactId }) else { return nil }
            threads[contact.id, default: HerMessages.Conversation()].add(HerMessages.Line(from: .them, text: item.incoming, at: item.at))
            return hold(item, contact, contact.flagged ? .afterCrisis : contact.unlooked != nil ? .notLooked : .unsure)
        }
    }

    private mutating func hold(_ item: HerMessages.Parked, _ contact: HerMessages.Contact, _ reason: HerMessages.HoldReason) -> HerMessages.Held {
        let draft = [.afterCrisis, .notLooked].contains(reason) ? nil : item.reply
        let held = HerMessages.held(contact, item.incoming, draft, [reason], item.at, sender: item.sender)
        keep(held)
        return held
    }
}
