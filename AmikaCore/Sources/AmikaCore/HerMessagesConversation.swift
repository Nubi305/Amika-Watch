import Foundation

// her-messages step 2 (docs/briefs/her-messages.md): her thread with each person the person chose, on this iPhone only
// (D-009): what came in, what she sent, and the person's standing orders for that person ("tell Sam I'm busy until 5",
// "be warm with Mom", "reply to Alex for me today"). The person gives orders to her by voice or text (`command`, read in
// her hands' turn on the iPhone, after the turn's crisis screen) or in the person's screen in Settings. Her drafts read
// the orders and the recent thread (`HerMessages.ask`). Forget a person, and Delete All, remove it.
//
// A closed grammar, like her other hands (D-431/D-434): the whole utterance is one of the forms below, and every form
// but "reply to X for me" names someone she already answers. "tell <name> …" is a standing order only for a person she
// answers for them (she says so, and how to text them now); for anyone else it stays the message sheet (HandsCompose).

extension HerMessages {
    /// One message in her thread with a person.
    public struct Line: Codable, Sendable, Equatable, Identifiable {
        public enum From: String, Codable, Sendable { case them, her }
        public var id: String
        public var from: From
        public var text: String
        public var at: Date
        /// Their message flagged the crisis screen, sounded worried, or was not read in time: the person sees it here,
        /// and it never goes into her drafts.
        public var keptFromDrafts: Bool
        /// The held reply (its id) this message of theirs waits in, until the person answers or dismisses it. Nil in an
        /// older file.
        public var waiting: String?

        public init(id: String = UUID().uuidString, from: From, text: String, at: Date, keptFromDrafts: Bool = false) {
            (self.id, self.from, self.text, self.at, self.keptFromDrafts) = (id, from, text, at, keptFromDrafts)
        }
    }

    /// A standing order from the person for one contact.
    public struct Order: Codable, Sendable, Equatable, Identifiable {
        public var id: String
        public var text: String
        public var given: Date
        /// It ends then ("until 5", "today"); nil: until the person removes it.
        public var until: Date?

        public init(id: String = UUID().uuidString, text: String, given: Date, until: Date? = nil) {
            (self.id, self.text, self.given, self.until) = (id, text, given, until)
        }

        public func standing(at now: Date) -> Bool { until.map { $0 > now } ?? true }
    }

    public struct Conversation: Codable, Sendable, Equatable {
        /// Oldest first; the oldest go past `keepLines`.
        public var lines: [Line] = []
        public var orders: [Order] = []

        public static let keepLines = 60
        public static let keepOrders = 12
        public static let maxOrder = 240
        /// Her drafts see at most this many earlier lines, from the last day, each cut to `contextChars`.
        public static let contextLines = 8
        public static let contextWindow: TimeInterval = 24 * 3600
        public static let contextChars = 300

        public init() {}

        enum CodingKeys: String, CodingKey { case lines, orders }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            lines = (try? c.decode([Line].self, forKey: .lines)) ?? []
            orders = (try? c.decode([Order].self, forKey: .orders)) ?? []
        }

        public mutating func add(_ line: Line) {
            lines = Array((lines + [line]).suffix(Self.keepLines))
        }

        /// A new order; the same words again replace the old one (its new end with them).
        public mutating func add(_ order: Order) {
            var order = order
            order.text = String(order.text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.maxOrder))
            guard !order.text.isEmpty else { return }
            orders.removeAll { HerMessages.key($0.text) == HerMessages.key(order.text) }
            orders = Array((orders + [order]).suffix(Self.keepOrders))
        }

        /// The orders that stand at `now`.
        public func orders(at now: Date) -> [Order] { orders.filter { $0.standing(at: now) } }

        /// What her draft may read of the thread: the last lines of the day before `now`, never one kept from drafts.
        public func recent(before now: Date) -> [Line] {
            Array(lines.filter { !$0.keptFromDrafts && $0.at < now && now.timeIntervalSince($0.at) < Self.contextWindow }
                .suffix(Self.contextLines))
        }

        /// A message of theirs from the last day still waits for the person.
        func waits(at now: Date) -> Bool {
            lines.contains { $0.waiting != nil && $0.at <= now && now.timeIntervalSince($0.at) < Self.contextWindow }
        }

        mutating func settled(_ held: String) {
            for i in lines.indices where lines[i].waiting == held { lines[i].waiting = nil }
        }

        mutating func prune(now: Date) { orders.removeAll { !$0.standing(at: now) } }
    }

    // MARK: - The person's orders to her, said or typed

    public enum Command: Sendable, Equatable {
        /// A standing order for a person she answers.
        case order(contactId: String, name: String, text: String, until: Date?)
        /// "reply to Alex for me today": she answers them (added when new) until then.
        case answer(name: String, until: Date?)
        /// "stop replying to Sam": she stops answering them; their thread stays until the person forgets them.
        case stop(contactId: String, name: String)
        /// "forget my orders for Sam".
        case clearOrders(contactId: String, name: String)
        /// One of these forms, about someone she does not answer for them.
        case notChosen(name: String)
    }

    static let name = #"([\p{L}0-9][\p{L}0-9'.-]*(?:\s+[\p{L}0-9][\p{L}0-9'.-]*){0,2}?)"#
    static let lead = HandsCompose.lead
    static let whenForm = HandsPattern(lead + #"(?:when(?:ever)?|if)\s+"# + name
        + #"\s+(?:texts|writes|messages|replies|asks|answers|gets back(?: to (?:me|you))?)(?:\s+(?:me|you))?(?:\s+(?:anything|something|back))?,?\s+(?:then\s+)?(.{2,240})$"#)
    static let beForm = HandsPattern(lead + #"be\s+((?:[\p{L}'-]+\s+){0,3}?[\p{L}'-]+)\s+(?:with|to|towards?)\s+"# + name + #"(?:\s+(?:for me|today|please))?$"#)
    static let tellForm = HandsPattern(lead + #"(tell|let)\s+(.{1,280})$"#)
    static let answerForm = HandsPattern(lead
        + #"(?:reply|respond|answer|text back|write back)\s+(?:to\s+)?(?:for me\s+to\s+)?(.{1,60}?)(?:\s+for me)?(?:\s+(today|tonight|this evening|for the rest of the day|until\s+.{1,20}))?$"#)
    static let stopForm = HandsPattern(lead
        + #"(?:(?:stop|quit)\s+(?:replying|answering|responding|texting back|writing back)(?:\s+to)?|(?:don't|do not|dont)\s+(?:reply|answer|respond)(?:\s+to)?(?:\s+any(?:\s*more)?)?)\s+"# + name + #"(?:\s+(?:any\s*more|for me))?$"#)
    static let clearForm = HandsPattern(lead
        + #"(?:forget|clear|drop|cancel|remove|delete)\s+(?:all\s+)?(?:of\s+)?(?:my\s+|the\s+|your\s+)?(?:orders|instructions|rules)\s+(?:for|about|on|with)\s+"# + name + #"$"#)
    static var allFormsCompile: Bool {
        [whenForm, beForm, tellForm, answerForm, stopForm, clearForm, untilClock, untilWord, today, thingsNotPeople]
            .allSatisfy { $0.regex != nil }
    }

    /// The person's order to her about the people she answers, or nil (not one of these forms: her other hands or her
    /// mind read it). A question is never an order.
    public static func command(_ text: String, contacts: [Contact], now: Date, calendar: Calendar) -> Command? {
        let said = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !said.hasSuffix("?") else { return nil }
        var s = MemoryRules.straight(said)
        while let last = s.last, ".!".contains(last) { s.removeLast() }
        let low = s.lowercased()
        func original(_ part: String) -> String {
            let r = (low as NSString).range(of: part, options: .backwards)
            return r.location == NSNotFound ? part : (s as NSString).substring(with: r)
        }
        func person(_ raw: String) -> Contact? { contact(named: raw, in: contacts) }

        if let m = clearForm.search(low), let raw = m.group(1) {
            guard let c = person(raw) else { return .notChosen(name: original(raw)) }
            return .clearOrders(contactId: c.id, name: c.name)
        }
        if let m = stopForm.search(low), let raw = m.group(1) {
            guard let c = person(raw) else { return .notChosen(name: original(raw)) }
            return .stop(contactId: c.id, name: c.name)
        }
        if let m = whenForm.search(low), let raw = m.group(1), let what = m.group(2) {
            guard let c = person(raw) else { return .notChosen(name: original(raw)) }
            let words = original(what)
            return .order(contactId: c.id, name: c.name, text: words, until: ends(words, now: now, calendar: calendar))
        }
        // "be patient with my kids" about anyone she does not answer is talk
        if let m = beForm.search(low), let raw = m.group(2), let how = m.group(1), let c = person(raw) {
            return .order(contactId: c.id, name: c.name, text: "Be \(original(how)) with them", until: nil)
        }
        if let m = tellForm.search(low), let verb = m.group(1), let rest = m.group(2) {
            // The longest name she answers that opens the rest: "tell Sam Rivera I'm busy" is Sam Rivera.
            let words = rest.split(separator: " ").map(String.init)
            for count in stride(from: min(3, words.count - 1), through: 1, by: -1) {
                let raw = words.prefix(count).joined(separator: " ")
                guard let c = person(raw) else { continue }
                var body = Array(words.dropFirst(count))
                if verb == "let" {
                    guard body.first == "know" else { return nil }
                    body.removeFirst()
                }
                if body.first == "that" { body.removeFirst() }
                guard !body.isEmpty else { return nil }
                let what = original(body.joined(separator: " "))
                return .order(contactId: c.id, name: c.name, text: "Tell them " + what,
                              until: ends(what, now: now, calendar: calendar))
            }
            return nil  // anyone else: the message sheet (HandsCompose) or talk
        }
        if let m = answerForm.search(low), let raw = m.group(1) {
            var who = raw.trimmingCharacters(in: .whitespaces)
            if who.hasPrefix("my ") { who = String(who.dropFirst(3)) }
            guard !who.isEmpty, !HandsCompose.notAName.matches(who), who.split(separator: " ").count <= 3,
                  thingsNotPeople.search(who) == nil else { return nil }
            let until = m.group(2).flatMap { ends($0, now: now, calendar: calendar) }
            if let c = person(who) { return .answer(name: c.name, until: until) }
            // someone new only when the person says it is for them: "reply to Alex for me (today)"
            guard low.range(of: #"\bfor me\b"#, options: .regularExpression) != nil else { return nil }
            return .answer(name: titled(original(who)), until: until)
        }
        return nil
    }

    static let thingsNotPeople = HandsPattern(#"\b(e-?mails?|mail|messages?|texts?|calls?|phone|comments?|posts?|reviews?|questions?|everyone|everybody|anyone|all|people)\b"#)

    /// The person she answers by the name said: the whole name, a number, or a first name only one of them has.
    public static func contact(named raw: String, in contacts: [Contact]) -> Contact? {
        var said = key(raw)
        if said.hasPrefix("my ") { said = String(said.dropFirst(3)) }
        guard !said.isEmpty else { return nil }
        if let c = contacts.first(where: { ([$0.name] + $0.handles).contains { key($0) == said } }) { return c }
        let firsts = contacts.filter { key($0.name).split(separator: " ").first.map(String.init) == said }
        return firsts.count == 1 ? firsts.first : nil
    }

    static func titled(_ name: String) -> String {
        name.split(separator: " ").map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
    }

    static let untilClock = HandsPattern(#"\buntil\s+(\d{1,2})(?::(\d{2}))?\s*(am|pm|a\.m\.|p\.m\.)?(?!\d)"#)
    static let untilWord = HandsPattern(#"\buntil\s+(noon|midday|midnight)\b"#)
    static let today = HandsPattern(#"\b(today|tonight|this evening|for the rest of the day|for now)\b"#)

    /// When an order ends, by its own words: "until 5" (the next 5 o'clock, morning or evening, after `now`),
    /// "until noon", "today" or "tonight" (the end of the day); nil when it names no end.
    public static func ends(_ words: String, now: Date, calendar: Calendar) -> Date? {
        let low = MemoryRules.straight(words).lowercased()
        func next(_ hour: Int, _ minute: Int) -> Date? {
            guard (0...23).contains(hour), (0...59).contains(minute) else { return nil }
            let day = calendar.startOfDay(for: now)
            for offset in 0...1 {
                guard let d = calendar.date(byAdding: .day, value: offset, to: day),
                      let t = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: d) else { continue }
                if t > now { return t }
            }
            return nil
        }
        if let m = untilClock.search(low), let h = m.group(1).flatMap({ Int($0) }) {
            let minute = m.group(2).flatMap { Int($0) } ?? 0
            switch m.group(3)?.replacingOccurrences(of: ".", with: "") {
            case "am": return next(h == 12 ? 0 : h, minute)
            case "pm": return next(h == 12 ? 12 : h + 12, minute)
            default:
                guard (1...12).contains(h) else { return next(h, minute) }
                let candidates = [next(h == 12 ? 0 : h, minute), next(h == 12 ? 12 : h + 12, minute)].compactMap { $0 }
                return candidates.min()
            }
        }
        if let m = untilWord.search(low), let word = m.group(1) {
            if word == "midnight" { return calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) }
            return next(12, 0)
        }
        if today.search(low) != nil { return calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) }
        return nil
    }

    /// "5 PM", "12:30 AM", "the end of today": an order's end as she says it.
    public static func said(_ date: Date, now: Date, calendar: Calendar) -> String {
        if let endOfDay = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)), date == endOfDay {
            return "the end of today"
        }
        let c = calendar.dateComponents([.hour, .minute], from: date)
        let hour = c.hour ?? 0, minute = c.minute ?? 0
        let h12 = hour % 12 == 0 ? 12 : hour % 12
        let clock = minute == 0 ? "\(h12)" : String(format: "%d:%02d", h12, minute)
        let day = calendar.isDate(date, inSameDayAs: now) ? "" : " tomorrow"
        return clock + (hour < 12 ? " AM" : " PM") + day
    }
}

extension HerMessages.State {
    /// Carries out the person's order and gives her line for it.
    public mutating func take(_ command: HerMessages.Command, now: Date, calendar: Calendar) -> String {
        for id in threads.keys { threads[id]?.prune(now: now) }
        let off = settings.enabled ? "" : " Reply for Me is off: turn it on in Settings, Reply for Me, for me to answer anyone."
        func untilLine(_ date: Date?) -> String {
            date.map { " until " + HerMessages.said($0, now: now, calendar: calendar) } ?? ""
        }
        switch command {
        case .order(let id, let name, let text, let until):
            threads[id, default: HerMessages.Conversation()].add(HerMessages.Order(text: text, given: now, until: until))
            var line = "Okay. When \(name) writes, I'll go by this\(untilLine(until)): \"\(text)\"."
            if text.hasPrefix("Tell them ") { line += " To text them right now, say \"text \(name) …\"." }
            if let c = settings.contacts.first(where: { $0.id == id }), !c.answered(at: now) {
                line += " I'm not answering \(name) right now: say \"reply to \(name) for me\" to start again."
            }
            return line + off
        case .answer(let name, let until):
            if let i = settings.contacts.firstIndex(where: { HerMessages.contact(named: name, in: [$0]) != nil }) {
                // "today" never shortens a person she answers with no end
                if !settings.contacts[i].answered(at: now) || settings.contacts[i].until != nil { settings.contacts[i].until = until }
                let shown = settings.contacts[i].until
                return "I'm answering \(settings.contacts[i].name) for you\(untilLine(shown))." + off
            }
            settings.contacts.append(HerMessages.Contact(name: name, until: until))
            return "I'll answer \(name) for you\(untilLine(until)). Add \(name) to your Reply for Me automation in Shortcuts if they aren't in it yet." + off
        case .stop(let id, let name):
            if let i = settings.contacts.firstIndex(where: { $0.id == id }) { settings.contacts[i].until = now }
            return "Okay, I've stopped answering \(name). What they wrote and what I sent stay in Settings, Reply for Me, until you forget them."
        case .clearOrders(let id, let name):
            threads[id]?.orders = []
            return "Okay, I've cleared your orders for \(name)."
        case .notChosen(let name):
            return "I don't answer \(name) for you yet. Say \"reply to \(name) for me\", or add them in Settings, Reply for Me."
        }
    }

    /// The person typed an order on a person's screen in Settings.
    public mutating func addOrder(_ text: String, contact id: String, now: Date, calendar: Calendar) {
        guard settings.contacts.contains(where: { $0.id == id }) else { return }
        threads[id, default: HerMessages.Conversation()].add(
            HerMessages.Order(text: text, given: now, until: HerMessages.ends(text, now: now, calendar: calendar)))
    }

    public mutating func removeOrder(_ orderId: String, contact id: String) {
        threads[id]?.orders.removeAll { $0.id == orderId }
    }
}
