import Foundation

// her-messages step 3 (docs/briefs/her-messages.md) and the steal sweep's #7 and #23 (ideas only, R-017): she sends on
// her own when the person tells her to ("text Sam I'm on my way", no second tap), timed sends ("text Mom at 6 that …")
// booked like her reminders, and a held reply approved without the app's screens. No app can send a text by itself on
// iOS: what she sends goes out through the person's "Amika Send" shortcut (Shortcuts' Send Message, Show When Run off),
// which asks her App Intent for the next message (`payload`) and sends it.
//
// What is decided here (HerMessagesOutboxTests, made-up people and messages, D-009): what waits to be sent and when, that
// a held reply's approval is bound to its exact recipient and its exact words (#7), which held replies may be offered for
// approval at all (never one held because the message worried her: R-022, R-46500), and her words. The iPhone
// (PhoneHerMessages) runs the shortcut, books the timed ones and shows her lines.

extension HerMessages {
    /// One message waiting to go out through the Amika Send shortcut.
    public struct Outgoing: Codable, Sendable, Equatable, Identifiable {
        public enum Kind: String, Codable, Sendable {
            /// The person told her to send it now.
            case ordered
            /// The person told her to send it at a time.
            case timed
            /// A reply she held, which the person approved as it is.
            case approved
        }

        public var id: String
        public var kind: Kind
        /// The person she answers it goes to, when it is one (her thread with them gets it once sent).
        public var contactId: String?
        /// Who, as she says it ("Sam", "Mom").
        public var name: String
        /// What Shortcuts' Send Message gets as the recipient: a number or address when she has one, else the name.
        public var to: String
        public var text: String
        public var due: Date
        public var made: Date
        /// Given to the shortcut at this time: never given twice (no text goes out twice).
        public var handed: Date?
        /// The shortcut's Next Message to Send step took it at this time: the shortcut's next step sends it. With no
        /// word back (the shortcut run on its own has no x-callback), it counts as sent (review-65 MUST 7).
        public var given: Date?
        /// Approved: the held text it answers, which waits for the person again if this never goes.
        public var held: Held?

        public init(id: String = UUID().uuidString, kind: Kind, contactId: String? = nil, name: String, to: String,
                    text: String, due: Date, made: Date, handed: Date? = nil, given: Date? = nil, held: Held? = nil) {
            self.held = held
            (self.id, self.kind, self.contactId, self.name, self.to, self.text, self.due, self.made, self.handed, self.given) =
                (id, kind, contactId, name, to, text, due, made, handed, given)
        }
    }

    /// The shortcut the person makes once; the app runs it by this name.
    public static let sendShortcutName = "Amika Send"
    public static let keepOutbox = 20
    /// Past its time by more than this and never handed: not sent (a stale text never goes out by surprise); the
    /// person is told.
    public static let sendWindow: TimeInterval = 30 * 60
    /// A text the shortcut took with no word back by then went with that run (Shortcuts' word back comes in seconds).
    public static let wordBackWithin: TimeInterval = 2 * 60
    /// The furthest ahead a timed send is booked.
    public static let furthestAhead: TimeInterval = 7 * 24 * 3600

    // MARK: - Which held replies the person may approve as they are

    /// Held for these, there is no draft of hers to approve: the person answers themself (crisis first, R-022, R-46500).
    static let neverOffered: Set<HoldReason> = [.worried, .afterCrisis, .draftFlagged, .unscreened, .botQuestion,
                                                .tricky, .disguised, .language, .sensitive, .tone, .claim, .whichPerson, .automated, .notLooked,
                                                // these need a second look: opened, then sent (inject-redteam round 2)
                                                .stillWaiting, .money, .code, .address, .unclear, .group, .arrived]

    /// Whether a held reply may be approved as it is (from its notification or the Shortcuts snippet): it has her draft,
    /// nothing about the message worried her, and one tap agrees to nothing: a number, or a yes to anything but chat, is
    /// opened and read first (a favor or a sum can be asked for in words no list has).
    public static func offerable(_ held: Held, now: Date) -> Bool {
        guard !held.tooOld(at: now), let draft = held.draft, !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        guard neverOffered.isDisjoint(with: held.reasons) else { return false }
        let mine = screenForm(reading(draft).plain)
        if mine.contains(where: \.isNumber) || any([mine], ["\\b(\(numberWord.replacingOccurrences(of: "one|", with: "").replacingOccurrences(of: "|oh", with: "")))\\b"]) { return false }
        if englishWords(mine).isEmpty { return false }  // a thumbs up is a yes
        return !agrees(mine) || onlyChat(reading(held.incoming), names: [held.contactName])
    }

    // MARK: - The person's order to send ("text Sam I'm on my way", "text Mom at 6 that I'm running late")

    public struct SendOrder: Sendable, Equatable {
        public var to: String
        public var text: String
        /// nil: now.
        public var due: Date?
    }

    static let clock = #"(\d{1,2})(?::(\d{2}))?\s*(am|pm|a\.m\.|p\.m\.)?|noon"#
    static let when = #"(?:(tomorrow|tonight|this evening)\s+)?(?:at\s+(?:"# + clock + #")|in\s+(\d{1,4})\s*(minutes?|mins?|hours?|hrs?))(?:\s+(tomorrow|tonight))?"#
    /// "text Mom at 6 that …", "text Sam in 20 minutes saying …": the time right after the name.
    static let afterName = HandsPattern(HandsCompose.lead + #"((?:text|txt|message|imessage)\s+(?:my\s+)?[\p{L}0-9][\p{L}0-9'.-]*(?:\s+[\p{L}0-9][\p{L}0-9'.-]*){0,2}?)\s+"# + when + #"\s*,?\s+(.{1,300})$"#)
    /// "at 6, text Mom that …", "tomorrow at 9 text Sam …": the time first.
    static let first = HandsPattern(HandsCompose.lead + when + #"\s*,?\s+((?:text|txt|message|imessage)\s+.{1,340})$"#)
    static var sendFormsCompile: Bool { afterName.regex != nil && first.regex != nil }

    /// Their order to send a text, and when; nil when it is no such order (HandsCompose reads the message part, as
    /// for the message sheet). A question is never an order.
    public static func sendOrder(_ text: String, now: Date, calendar: Calendar) -> SendOrder? {
        let said = text.trimmingCharacters(in: .whitespacesAndNewlines)
        // (HandsCompose refuses a plain "?" at the end; this one also reads "?!", "?)" and a full-width "？")
        guard let end = said.last(where: { !"!.)\"'\u{201D}\u{2019} ".contains($0) }), !"?\u{FF1F}".contains(end) else { return nil }
        let s = MemoryRules.straight(said)
        let low = s.lowercased()
        func original(_ part: String) -> String {
            let r = (low as NSString).range(of: part, options: .backwards)
            return r.location == NSNotFound ? part : (s as NSString).substring(with: r)
        }
        // groups of `when`: 1 day before, 2 hour, 3 minute, 4 am/pm, 5 count, 6 unit, 7 day after
        func dueOf(_ m: HandsPattern.Match, offset: Int) -> Date? {
            let day = m.group(offset + 1) ?? m.group(offset + 7)
            if let count = m.group(offset + 5).flatMap({ Int($0) }), let unit = m.group(offset + 6) {
                let seconds = Double(count) * (unit.hasPrefix("h") ? 3600 : 60)
                guard count > 0, seconds <= furthestAhead else { return nil }
                return now.addingTimeInterval(seconds)
            }
            // the clock's other form is "noon": no hour and no count
            guard let hour = m.group(offset + 2).map({ Int($0) }) ?? 12 else { return nil }
            let minute = m.group(offset + 3).flatMap { Int($0) } ?? 0
            return at(hour: hour, minute: minute, half: m.group(offset + 4), day: day, now: now, calendar: calendar)
        }
        var due: Date?
        var rest: String?
        if let m = afterName.search(low), let order = m.group(1), let body = m.group(9) {
            guard let when = dueOf(m, offset: 1) else { return nil }
            (due, rest) = (when, original(order) + " " + original(body))
        } else if let m = first.search(low), let order = m.group(8) {
            guard let when = dueOf(m, offset: 0) else { return nil }
            (due, rest) = (when, original(order))
        }
        guard let compose = HandsCompose.order(rest ?? s), compose.kind == .message,
              let body = compose.body?.trimmingCharacters(in: .whitespacesAndNewlines), !body.isEmpty else { return nil }
        if let due, due.timeIntervalSince(now) > furthestAhead { return nil }
        return SendOrder(to: compose.to, text: String(body.prefix(maxReply)), due: due)
    }

    /// A clock time said for a send: with am or pm as said; "tonight" or "this evening" is the evening; with "tomorrow"
    /// and no am or pm, 7 to 11 is the morning and 1 to 6 the afternoon; today with neither, the next one to come.
    static func at(hour: Int, minute: Int, half: String?, day: String?, now: Date, calendar: Calendar) -> Date? {
        guard (0...23).contains(hour), (0...59).contains(minute) else { return nil }
        let start = calendar.startOfDay(for: now)
        func on(_ offset: Int, _ h: Int) -> Date? {
            calendar.date(byAdding: .day, value: offset, to: start).flatMap {
                calendar.date(bySettingHour: h, minute: minute, second: 0, of: $0)
            }
        }
        let half = half?.replacingOccurrences(of: ".", with: "")
        var hours: [Int]
        switch half {
        case "am": hours = [hour == 12 ? 0 : hour]
        case "pm": hours = [hour == 12 ? 12 : (hour < 12 ? hour + 12 : hour)]
        default:
            if hour > 12 || hour == 0 { hours = [hour] }
            else if day == "tonight" || day == "this evening" { hours = [hour == 12 ? 0 : hour + 12] }
            else if day == "tomorrow" { hours = [hour == 12 ? 12 : (7...11).contains(hour) ? hour : hour + 12] }
            else { hours = [hour == 12 ? 0 : hour, hour == 12 ? 12 : hour + 12] }
        }
        if day == "tomorrow" { return hours.compactMap { on(1, $0) }.min() }
        let candidates = hours.flatMap { h in [on(0, h), on(1, h)].compactMap { $0 } }.filter { $0 > now }
        return candidates.min()
    }

    // MARK: - What the shortcut is given

    /// What her App Intent returns to the Amika Send shortcut: a dictionary Shortcuts reads ("Get Dictionary from
    /// Input"), with the recipient and the text.
    public static func payload(_ item: Outgoing) -> String {
        let object = ["recipient": item.to, "text": item.text, "id": item.id]
        guard let data = try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]),
              let text = String(data: data, encoding: .utf8) else { return "" }
        return text
    }

    /// The link the app opens to run the shortcut; Shortcuts comes back with `amika://her-sent/<id>` when it ran, or
    /// `amika://her-not-sent/<id>` when it failed or was cancelled. The id is the waiting message's own: a link that
    /// does not carry it changes nothing.
    public static func runLink(for item: Outgoing) -> URL? {
        var c = URLComponents()
        c.scheme = "shortcuts"
        c.host = "x-callback-url"
        c.path = "/run-shortcut"
        c.queryItems = [
            URLQueryItem(name: "name", value: sendShortcutName),
            URLQueryItem(name: "x-success", value: "\(AmikaLink.scheme)://\(sentHost)/\(item.id)"),
            URLQueryItem(name: "x-error", value: "\(AmikaLink.scheme)://\(notSentHost)/\(item.id)"),
            URLQueryItem(name: "x-cancel", value: "\(AmikaLink.scheme)://\(notSentHost)/\(item.id)"),
        ]
        return c.url
    }

    public static let sentHost = "her-sent"
    public static let notSentHost = "her-not-sent"

    /// Shortcuts' word back, read from its link: the waiting message's id, and whether it ran.
    public static func callback(_ url: URL) -> (id: String, sent: Bool)? {
        guard url.scheme?.lowercased() == AmikaLink.scheme else { return nil }
        let host = (url.host ?? "").lowercased()
        guard host == sentHost || host == notSentHost,
              let id = url.pathComponents.filter({ $0 != "/" }).first, !id.isEmpty, id.count <= 64 else { return nil }
        return (id, host == sentHost)
    }

    /// The Amika Send shortcut, made once in the Shortcuts app.
    public static let sendSetupSteps = [
        "Open the Shortcuts app and tap + to make a new shortcut. Name it \(sendShortcutName).",
        "Add the action Next Message to Send (Amika).",
        "Add Get Dictionary from Input, with Next Message to Send as its input.",
        "Add If: If Dictionary has any value.",
        "Inside the If, add Send Message: the message is the Dictionary's text, the recipient is the Dictionary's recipient. Turn off Show When Run.",
        "Back here, turn on She Sends for Me and tap Try It: she sends nothing, and says whether the shortcut ran.",
    ]

    // MARK: - Her words

    public static func queuedLine(_ item: Outgoing, now: Date, calendar: Calendar) -> String {
        if item.due > now.addingTimeInterval(60) {
            return "Okay. I'll text \(item.name) at \(said(item.due, now: now, calendar: calendar)): \"\(item.text)\"."
        }
        return "Sending to \(item.name): \"\(item.text)\"."
    }

    public static func sentLine(_ item: Outgoing) -> String { "Sent to \(item.name): \"\(item.text)\"." }

    /// The shortcut took it and never said that it ran: she does not know that it went.
    public static func handedLine(_ item: Outgoing) -> String {
        "I handed it to Messages, not confirmed. To \(item.name): \"\(item.text)\". Check Messages if it matters."
    }
    public static let handedTitle = "Handed to Messages"
    public static let notConfirmed = "Handed to Messages, not confirmed"

    public static func notSentLine(_ item: Outgoing) -> String {
        "I couldn't send to \(item.name): \"\(item.text)\". Check your \(sendShortcutName) shortcut in Shortcuts; it's still waiting in Settings, Reply for Me."
    }

    public static func missedLine(_ item: Outgoing) -> String {
        "I didn't send to \(item.name) (\"\(item.text)\"): its time passed while I couldn't run your shortcut."
    }

    public static let pausedLine = "I'm paused, so I didn't send it. Turn off Pause Everything in Settings, Reply for Me, and ask me again."
    public static let setUpFirstLine = "Turn on She Sends for Me in Settings, Reply for Me, after making the Amika Send shortcut."

    /// The person's notification when a timed send is due and the app is not open to run the shortcut.
    public static let dueCategory = "amika.herMessages.due"
    public static func dueId(_ id: String) -> String { "amika.herMessages.due.\(id)" }
    public static func dueTitle(_ item: Outgoing) -> String { "Time to text \(item.name)" }
    public static func dueBody(_ item: Outgoing) -> String { "\"\(item.text)\"\nTap and I'll send it." }

    /// A held reply's notification that may be approved as it is: Send, from the notification.
    public static let heldCategory = "amika.herMessages.held"
    public static let sendAction = "amika.herMessages.held.send"
    public static let dismissAction = "amika.herMessages.held.dismiss"
    /// A due timed send's Send button (each action id is used by one category only).
    public static let sendDueAction = "amika.herMessages.due.send"
    /// userInfo key: the held reply's (or the waiting message's) id.
    public static let itemKey = "herMessagesItem"
}

extension HerMessages.State {
    /// A message to send: kept in the outbox (the newest `keepOutbox`).
    public mutating func queue(_ item: HerMessages.Outgoing) {
        outbox.append(item)
        let over = Set(outbox.dropLast(HerMessages.keepOutbox).map(\.id))
        takeBack { over.contains($0.id) }
        outbox = Array(outbox.suffix(HerMessages.keepOutbox))
    }

    /// The person approved a held reply as it is (#7: bound to its recipient and its exact words, nothing else): it
    /// waits to be sent now, and is no longer held. nil when it is not one she may offer, or it is gone.
    public mutating func approve(held id: String, now: Date) -> HerMessages.Outgoing? {
        guard let held = held.first(where: { $0.id == id }), HerMessages.offerable(held, now: now), let draft = held.draft,
              let sender = held.sender, !sender.isEmpty,
              let contact = settings.contacts.first(where: { $0.id == held.contactId }), !contact.flagged, contact.unlooked == nil else { return nil }
        // to the one who wrote, exactly (crisis-audit r9 MUST 6), never to the contact's name or first handle
        let item = HerMessages.Outgoing(kind: .approved, contactId: contact.id, name: contact.name,
                                        to: sender, text: draft, due: now, made: now, held: held)
        dismiss(held: id)
        wrote(to: contact.id, at: now)
        queue(item)
        return item
    }

    /// A draft of hers to a contact who is flagged, or whose message waits to be looked at, is never handed or given (MUST 9,
    /// r10 A; `flag` and `hush` also cancel it).
    private mutating func dropUnlooked() {
        let stopped = Set(settings.contacts.filter { $0.flagged || $0.unlooked != nil }.map(\.id))
        takeBack { $0.contactId.map(stopped.contains) == true }
        for j in held.indices where stopped.contains(held[j].contactId) { (held[j].draft, held[j].lapsed) = (nil, nil) }
        outbox.removeAll { $0.kind == .approved && $0.contactId.map(stopped.contains) == true }
    }

    /// The next message to give the shortcut, now: the oldest due and never handed; it is marked handed (never given
    /// twice). Paused, nothing goes. Ones whose time passed by more than `sendWindow` go to `missed`, never sent.
    public mutating func handNext(now: Date) -> HerMessages.Outgoing? {
        guard !settings.paused else { return nil }
        dropMissed(now: now)
        dropUnlooked()
        guard let i = outbox.indices.filter({ outbox[$0].handed == nil && outbox[$0].due <= now })
            .min(by: { outbox[$0].due < outbox[$1].due }) else { return nil }
        outbox[i].handed = now
        return outbox[i]
    }

    /// The shortcut's Next Message to Send step (review-65 MUST 7). A text an earlier run took with no word back went
    /// with that run (its next step was Send Message): it is logged in She sent and never given again. Then the one the
    /// app opened the shortcut for, else the next due; `went` holds those just logged.
    public mutating func giveToShortcut(now: Date) -> (next: HerMessages.Outgoing?, went: [HerMessages.Outgoing]) {
        let went = settleGiven(now: now, olderThan: 0)
        guard !settings.paused else { return (nil, went) }
        dropMissed(now: now)
        dropUnlooked()
        if let i = outbox.indices.filter({ outbox[$0].handed != nil && outbox[$0].given == nil })
            .min(by: { (outbox[$0].handed ?? now) < (outbox[$1].handed ?? now) }) {
            outbox[i].given = now
            return (outbox[i], went)
        }
        guard let next = handNext(now: now), let i = outbox.firstIndex(where: { $0.id == next.id }) else { return (nil, went) }
        outbox[i].given = now
        return (outbox[i], went)
    }

    /// Texts the shortcut took at least `olderThan` ago with no word back: logged as handed over, not confirmed (they went
    /// with that run, if it ran to its end).
    @discardableResult
    public mutating func settleGiven(now: Date, olderThan: TimeInterval) -> [HerMessages.Outgoing] {
        let ids = outbox.filter { $0.handed != nil && $0.given.map { now.timeIntervalSince($0) >= olderThan } == true }.map(\.id)
        return ids.compactMap { sent($0, now: now, confirmed: false) }
    }

    /// Whether one waits to be sent now.
    public func hasDue(now: Date) -> Bool {
        !settings.paused && outbox.contains { $0.handed == nil && $0.due <= now && now.timeIntervalSince($0.due) <= HerMessages.sendWindow }
    }

    /// Those whose time passed unsent: taken out, and given back for her to tell the person.
    @discardableResult
    public mutating func dropMissed(now: Date) -> [HerMessages.Outgoing] {
        settleGiven(now: now, olderThan: HerMessages.wordBackWithin)  // a text the shortcut took is never dropped unlogged
        let missed = outbox.filter { now.timeIntervalSince($0.due) > HerMessages.sendWindow
            && ($0.handed == nil || now.timeIntervalSince($0.handed ?? now) > HerMessages.sendWindow) }
        takeBack { item in missed.contains { $0.id == item.id } }  // their text still waits
        outbox.removeAll { item in missed.contains { $0.id == item.id } }
        return missed.filter { $0.handed == nil }
    }

    /// Shortcuts said it ran: it is gone from the outbox, in her thread with them, and an echo she never answers.
    /// `confirmed` false: no word came back. A word that comes later confirms the log's line.
    public mutating func sent(_ id: String, now: Date, confirmed: Bool = true) -> HerMessages.Outgoing? {
        if confirmed, let j = sentLog.firstIndex(where: { $0.id == id }) { sentLog[j].unconfirmed = nil }
        guard let i = outbox.firstIndex(where: { $0.id == id && $0.handed != nil }) else { return nil }
        let item = outbox.remove(at: i)
        if let contact = item.contactId, settings.contacts.contains(where: { $0.id == contact }) {
            threads[contact, default: HerMessages.Conversation()].add(HerMessages.Line(from: .her, text: item.text, at: now))
            ledger.echoes[contact, default: []].append(HerMessages.echo(sent: item.text, at: now))
            wrote(to: contact, at: item.given ?? item.handed ?? now)
        }
        let how: HerMessages.SentEntry.How = switch item.kind {
        case .ordered: .ordered
        case .timed: .timed
        case .approved: .approved
        }
        var entry = HerMessages.SentEntry(id: item.id, contactId: item.contactId, name: item.name, text: item.text, at: now, how: how)
        if !confirmed { entry.unconfirmed = true }
        sentLog = HerMessages.logged(sentLog, entry)
        return item
    }

    /// Shortcuts failed or was cancelled: it waits again, for the person to try once more.
    public mutating func notSent(_ id: String) -> HerMessages.Outgoing? {
        guard let i = outbox.firstIndex(where: { $0.id == id && $0.handed != nil }) else { return nil }
        outbox[i].handed = nil
        outbox[i].given = nil
        return outbox[i]
    }

    /// The person cancelled it; the text it answered still waits for them.
    public mutating func cancel(outgoing id: String) {
        takeBack { $0.id == id }
        outbox.removeAll { $0.id == id }
    }

    /// Whether `text` may go to the message sheet as the answer to a held text: not her draft once that is too old or gone.
    /// The person's own words always may.
    public func maySend(_ text: String, for shown: HerMessages.Held, now: Date) -> Bool {
        guard text == shown.draft else { return true }
        return held.contains { $0.id == shown.id && $0.draft == text && !$0.tooOld(at: now) }
    }
}
