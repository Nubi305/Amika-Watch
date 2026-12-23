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

    /// How long the next text waits at most for a notification about the one before it.
    public static let tellWithin: TimeInterval = 5
    /// Telling the person never holds up what comes next: iOS's question whether she may notify can stay unanswered for
    /// ever, and every later text waited behind it, unread, crisis or not (Mac runs 51238146493 and 51262151152). Past the
    /// bound `post` goes on by itself: the notification comes once the question is answered.
    public static func tell(within seconds: TimeInterval = tellWithin, _ post: @escaping @Sendable () async -> Void) async {
        _ = await Deadline.value(within: seconds) { () -> Bool? in
            await post()
            return true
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
        guard case .send(let id, let reply) = decision.outcome, let theirs = decision.lines.first,
              settings.contacts.contains(where: { $0.id == id }) else { return nil }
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
        // the person wrote to them meanwhile: hers would come after theirs, to a text they may have answered
        if let last = wrote[contact.id], last > item.at {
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

    // MARK: - A held draft goes stale (review-65 round 3)

    /// Something went to them, or was put before the person to send: every draft to an earlier text is too old.
    public mutating func wrote(to id: String, at now: Date) {
        guard settings.contacts.contains(where: { $0.id == id }) else { return }
        wrote[id] = max(wrote[id] ?? now, now)
        for j in held.indices where held[j].contactId == id && held[j].at <= now { held[j].lapse() }
    }

    /// A newer text of theirs came: no draft to an earlier one goes any more, approved or not.
    mutating func newText(from id: String) {
        takeBack { $0.contactId == id }
        for j in held.indices where held[j].contactId == id { held[j].lapse() }
    }

    /// Approved replies the shortcut has not taken wait for the person again, as held texts.
    mutating func takeBack(_ which: (HerMessages.Outgoing) -> Bool) {
        let back = outbox.filter { $0.kind == .approved && $0.given == nil && which($0) }
        outbox.removeAll { item in back.contains { $0.id == item.id } }
        for item in back { if let text = item.held { keep(text) } }
    }

    /// The held texts of theirs that a new one from `sender` is read together with, oldest first: her draft is made again
    /// from the whole wait. Not those the person must look at, nor those another of their addresses or a group wrote.
    public func waited(contact id: String, sender: String) -> [HerMessages.Held] {
        let apart: Set<HerMessages.HoldReason> = HerMessages.mustLook.union([.whichPerson, .group, .afterCrisis, .notLooked, .automated])
        let theirs = (held + outbox.compactMap { $0.kind == .approved && $0.given == nil ? $0.held : nil })
            .filter { $0.contactId == id && $0.inGroup != true && apart.isDisjoint(with: $0.reasons)
                && HerMessages.key($0.sender ?? "") == HerMessages.key(sender) }
            .sorted { $0.at < $1.at }
        var out: [HerMessages.Held] = [], size = 0
        for item in theirs.reversed() {
            size += item.incoming.unicodeScalars.count + 1
            if size > HerMessages.maxIncoming / 2 { break }
            out.insert(item, at: 0)
        }
        return out
    }

    private mutating func hold(_ item: HerMessages.Parked, _ contact: HerMessages.Contact, _ reason: HerMessages.HoldReason) -> HerMessages.Held {
        let draft = [.afterCrisis, .notLooked].contains(reason) ? nil : item.reply
        let held = HerMessages.held(contact, item.incoming, draft, [reason], item.at, sender: item.sender)
        keep(held)
        return self.held.first { $0.id == held.id } ?? held
    }
}

// MARK: - Delete All, and the same text delivered twice (review-65 round 3)

extension HerMessages {
    /// Her state and the count of Delete Alls. A change begun before one is refused after it: reading and drafting take
    /// seconds, and what they come to must not be written into the wiped file.
    public struct Kept: Sendable {
        public private(set) var state: State
        public private(set) var wipes = 0

        public init(_ state: State = State()) { self.state = state }

        /// `since`: `wipes` as it was when the work began; nil: the person's own tap, now. False: refused.
        @discardableResult
        public mutating func change(since: Int? = nil, _ change: (inout State) -> Void) -> Bool {
            guard since == nil || since == wipes else { return false }
            change(&state)
            return true
        }

        public mutating func wipe() {
            state = State()
            wipes += 1
        }
    }

    /// The last texts to arrive, in memory only: the same one from the same sender within `sameDelivery` is one text
    /// delivered twice. The second neither gets a reply nor stops the first's.
    public struct Arrivals: Sendable {
        private var last: [(text: String, sender: String, at: Date)] = []
        public init() {}

        public mutating func isNew(_ text: String, from sender: String, at now: Date) -> Bool {
            last.removeAll { abs(now.timeIntervalSince($0.at)) > HerMessages.sameDelivery }
            let (text, sender) = (text.trimmingCharacters(in: .whitespacesAndNewlines), HerMessages.key(sender))
            guard !last.contains(where: { $0.text == text && $0.sender == sender }) else { return false }
            last.append((text, sender, now))
            return true
        }
    }
}
