import Foundation

// screen-calm step 2 (the lead's ruling, D-27200; docs/CRISIS.md "Closed orders"): a CLOSED order is a whole turn that
// is one order to the hands and holds nothing but command words and closed values (a time, a length, a count, a day,
// a metric from the fixed list). It has no room for the person's own words, so a flag that ONLY the screen's model
// gave is not applied to it (CrisisScreen.careLocked). A phrase flag always wins, and a turn after a flagged turn is
// never closed.
//
// The argument is made checkable here: every form declares its slots' kinds in one table (`ClosedOrders.table`); a
// slot that carries their own free words (a reminder's text, a message's body, a title, a note, a search, a name
// nothing resolves) is OPEN and its form is never closed; a form or a slot that is not declared is OPEN; and one
// function, `ClosedOrders.form(for:)`, says closed or not. A form is closed only when its every slot is of a closed
// kind AND its own pattern, built from command words and the closed kinds' patterns alone and anchored at both ends,
// matches the whole turn AND the hands' own rules (Hands.intent) read the turn as that form's intent AND the hands
// do not read two orders in it. ask-right's forms (HandsSaidMore.swift) join the table when they join the branch;
// until one is declared here it is OPEN.

public enum ClosedOrders {
    /// What a slot may hold. Only the first five are closed today: a kept name or a contact is closed only once it is
    /// resolved against what the person already has, and no resolver is wired yet, so both count as open.
    public enum SlotKind: String, Sendable, CaseIterable {
        case time, duration, count, day, metric
        case keptName, contact
        case freeWords

        public var closed: Bool {
            switch self {
            case .time, .duration, .count, .day, .metric: true
            case .keptName, .contact, .freeWords: false
            }
        }

        /// The only words a closed slot may hold (nil for a kind that is not closed).
        var pattern: String? {
            switch self {
            case .time: ClosedOrders.time
            case .duration: ClosedOrders.duration
            case .count: ClosedOrders.number
            case .day: ClosedOrders.day
            case .metric: ClosedOrders.metric
            case .keptName, .contact, .freeWords: nil
            }
        }
    }

    public struct Form: Sendable {
        public var name: String
        public var intent: HandsIntent
        /// Every slot the form has, by name. A form with no slot is command words only.
        public var slots: [String: SlotKind]
        /// The whole turn, as command words and `<slot>` places; nil for a form that is declared only to say it is open.
        public var patterns: [String]

        public init(_ name: String, _ intent: HandsIntent, slots: [String: SlotKind] = [:], _ patterns: [String] = []) {
            (self.name, self.intent, self.slots, self.patterns) = (name, intent, slots, patterns)
        }

        /// Every slot is of a closed kind. An open slot makes the whole form open, whatever its patterns say.
        public var closed: Bool { slots.values.allSatisfy(\.closed) }
    }

    // The closed kinds' own words. Number words are a closed list; nothing here takes an arbitrary word.
    static let unit = "(?:one|two|three|four|five|six|seven|eight|nine)"
    static let number = "(?:\\d{1,3}|a|an|ten|eleven|twelve|thirteen|fourteen|fifteen|sixteen|seventeen|eighteen|nineteen|"
        + "(?:twenty|thirty|forty|fifty|sixty|seventy|eighty|ninety)(?:[ -]\(unit))?|\(unit))"
    static let duration = "(?:half an hour|\(number)(?: and a half)? ?(?:seconds?|secs?|minutes?|mins?|hours?|hrs?)"
        + "(?: (?:and )?(?:a half|\(number) ?(?:seconds?|secs?|minutes?|mins?)))?)"
    static let dayPart = "(?:in the (?:morning|afternoon|evening)|at night|tonight|this (?:morning|afternoon|evening))"
    static let time = "(?:(?:noon|midnight|half past \(number)|(?:a )?quarter (?:to|past) \(number)|"
        + "(?:\\d{1,2}(?:[:.]\\d{2})?|\(number)(?: (?:thirty|fifteen|forty[ -]five|oh \(unit)))?)(?: ?(?:am|pm|a\\.m\\.|p\\.m\\.)| oclock)?)"
        + "(?: \(dayPart))?)"
    static let weekday = "(?:monday|tuesday|wednesday|thursday|friday|saturday|sunday)"
    static let day = "(?:today|tonight|yesterday|last night|tomorrow(?: (?:morning|afternoon|evening|night))?|the day after tomorrow|"
        + "this (?:morning|afternoon|evening|weekend|week|month)|next week|(?:on |next |this )?\(weekday)(?: (?:morning|afternoon|evening|night))?)"
    static let metric = "(?:steps|step count|heart rate|resting heart rate|sleep|calories|distance)"

    /// The one table. A form not in it is OPEN.
    public static let table: [Form] = [
        // Timers.
        Form("timer.set", .timer, slots: ["length": .duration], [
            "(?:set|start|put on|make) (?:a|an|another|the|my) timer (?:for|of) <length>",
            "(?:set|start|put on|make) (?:a|an|another) <length> timer", "timer(?: for)? <length>", "<length> timer",
            "(?:give me|i need|i want) (?:a|an|another) <length> timer", "(?:give me|i need|i want) (?:a|another) timer for <length>",
            "time(?: me)?(?: for)? <length>", "count ?down(?: for| from)? <length>"]),
        Form("timer.named", .timer, slots: ["length": .duration, "name": .freeWords]),
        Form("timer.list", .listTimers, [
            "how (?:much|long)(?: time)? is left(?: on (?:the|my) timer)?", "(?:what|which) timers (?:do i have|are (?:set|running|going))",
            "(?:list|show)(?: me)? my timers", "how long is left on (?:the|my) timer", "is (?:my|the) timer still (?:going|running|on)"]),
        // "i dont need that timer anymore" and its kind are OPEN (the red team's F-screen-calm-41101, the lead's
        // strict reading): the words read like giving something up, the model flags them alone every time, and as
        // a closed order they took the card from a missed crisis line before them. Open, they keep their flag like
        // any other line. No pattern here may say "i dont need" (ClosedOrdersTests pins it).
        Form("timer.cancel", .cancelTimer, [
            "(?:cancel|stop|delete|clear|turn off) (?:(?:the|my|all my|all the|all) )?timers?"]),
        Form("timer.cancel.named", .cancelTimer, slots: ["which": .keptName]),
        // Alarms.
        Form("alarm.set", .alarm, slots: ["at": .time, "day": .day, "in": .duration], [
            "(?:set|make|put) (?:an|my|the|another) alarm (?:for|at) <at>(?: <day>)?",
            "(?:set|make|put) (?:an|my|the|another) alarm (?:for )?<day> (?:for|at) <at>",
            "wake me(?: up)? at <at>(?: <day>)?", "wake me(?: up)? <day> at <at>", "alarm (?:for|at) <at>(?: <day>)?",
            "wake me(?: up)? in <in>", "(?:set|make) (?:an|my|the|another) alarm (?:for|in) <in>",
            "(?:get|wake) me up at <at>(?: <day>)?", "i need to be up (?:at|by) <at>(?: <day>)?", "put an alarm on for <at>(?: <day>)?",
            "(?:set|make) (?:a|an|another) <at> alarm(?: for <day>)?", "(?:set|make) a alarm (?:for|at) <at>(?: <day>)?"]),
        Form("alarm.labelled", .alarm, slots: ["at": .time, "label": .freeWords]),
        Form("alarm.list", .listAlarms, slots: ["day": .day], [
            "(?:what|which) alarms (?:do i have(?: set)?|are set)", "(?:list|show)(?: me)? my alarms",
            "is my alarm set(?: for <day>)?", "what time is my alarm(?: set for)?(?: <day>)?",
            "are (?:any|there any) alarms set", "do i have (?:an alarm|any alarms) (?:on|set)"]),
        Form("alarm.cancel", .cancelAlarm, slots: ["at": .time], [
            "(?:cancel|delete|turn off|switch off|remove|clear) (?:my|the|all my|all the|all) (?:<at> )?alarms?",
            "(?:cancel|delete|turn off|switch off|remove) (?:my|the) alarm (?:for|at) <at>"]),
        Form("alarm.cancel.named", .cancelAlarm, slots: ["which": .keptName]),
        // Reminders: the read is closed; a reminder's own text never is.
        Form("reminder.set", .reminder, slots: ["at": .time, "day": .day, "text": .freeWords]),
        Form("reminder.place", .placeReminder, slots: ["text": .freeWords, "place": .keptName]),
        Form("reminder.list", .listReminders, slots: ["day": .day], [
            "(?:what|which) reminders do i have(?: (?:for |set for )?<day>)?", "(?:list|show)(?: me)? my reminders",
            "what are my reminders(?: for <day>)?", "do i have any reminders(?: (?:for )?<day>)?",
            "any reminders(?: left)?(?: (?:for )?<day>)?"]),
        Form("reminder.cancel", .cancelReminders, slots: ["which": .freeWords]),
        // The calendar: the read is closed; an event's title never is.
        Form("calendar.read", .calendar, slots: ["day": .day, "at": .time], [
            "(?:whats|what is) on my calendar(?: (?:for )?<day>)?", "what do i have(?: going)?(?: on)?(?: (?:for )?<day>)",
            "what do i have on my calendar(?: (?:for )?<day>)?", "do i have anything(?: on)?(?: (?:for )?<day>)",
            "do i have anything on my calendar(?: (?:for )?<day>)?", "am i free <day>(?: at <at>)?",
            "(?:whats|what is) my (?:schedule|day|calendar)(?: like)?(?: (?:for )?<day>)?",
            "what does my (?:day|week|schedule|calendar) look like(?: <day>)?",
            "(?:whats|what is) on(?: my calendar)? <day>", "(?:when is|whats|what is) my (?:next|first) (?:meeting|appointment|event)(?: <day>)?",
            "do i have (?:any|a) (?:meetings?|appointments?|events?)(?: <day>)?",
            "am i (?:busy|free) <day>", "any (?:appointments|meetings|events|plans) <day>", "do i have plans <day>",
            "anything on my calendar(?: <day>)?", "whats happening <day>", "what have i got on(?: <day>)?", "whats next on my calendar",
            "(?:check|read me|read out) my calendar(?: for <day>)?", "is there anything at <at>(?: <day>)?",
            "anything booked(?: for)? <day>(?: at <at>)?"]),
        Form("calendar.add", .calendarAdd, slots: ["title": .freeWords, "day": .day, "at": .time]),
        // Lists, facts, places, messages, shortcuts, music by name: their own words, always open.
        Form("list.add", .listAdd, slots: ["items": .freeWords, "list": .keptName]),
        Form("list.remove", .listRemove, slots: ["items": .freeWords, "list": .keptName]),
        Form("list.read", .listRead, slots: ["list": .keptName]),
        Form("list.clear", .listClear, slots: ["list": .keptName]),
        Form("facts", .facts, slots: ["topic": .freeWords]),
        Form("places", .places, slots: ["what": .freeWords]),
        Form("compose", .compose, slots: ["to": .contact, "body": .freeWords]),
        Form("shortcuts", .shortcuts, slots: ["name": .freeWords]),
        Form("music.play", .music, slots: ["what": .freeWords]),
        // Music's bare controls.
        Form("music.control", .music, [
            "(?:pause|stop|resume|unpause)(?: the| my)? (?:music|song|playback)", "pause", "resume",
            "(?:skip|next)(?: (?:this|the))?(?: (?:song|track|one))?", "(?:play )?(?:the )?(?:next|previous|last) (?:song|track)",
            "play(?: me)?(?: some| my)? music", "go back a (?:song|track)", "keep playing", "play the last (?:song|track) again"]),
        // The weather here: a place named is someone's own words.
        Form("weather.here", .weather, slots: ["day": .day], [
            "(?:whats|what is|hows|how is) the (?:weather|forecast|temperature)(?: (?:like|outside|out))?(?: (?:for )?<day>)?",
            "(?:will|is) it(?: going to| gonna)? (?:rain|snow|raining|snowing|be (?:cold|hot|warm|windy|sunny|nice))(?: (?:out|outside))?(?: <day>)?",
            "do i need (?:an umbrella|a jacket|a coat)(?: <day>)?", "how (?:cold|hot|warm|windy) is it(?: (?:out|outside))?(?: <day>)?",
            "is it (?:cold|hot|warm|windy|sunny|nice|raining|snowing)(?: (?:out|outside))?(?: <day>)?",
            "(?:tell me )?the forecast(?: (?:for )?<day>)?", "how (?:cold|hot|warm|windy) will it be(?: <day>)?",
            "(?:should i bring|will i need) (?:an umbrella|a jacket|a coat)(?: <day>)?", "weather(?: for)? <day>",
            "whats the temperature(?: right now)?"]),
        Form("weather.elsewhere", .weather, slots: ["place": .freeWords]),
        // Health reads: a metric from the fixed list and a span.
        Form("health.read", .health, slots: ["metric": .metric, "day": .day], [
            "how many steps(?: (?:have i (?:taken|done|walked|got)|did i (?:take|do|walk|get)))?(?: so far)?(?: <day>)?",
            "(?:whats|what is|what was) my <metric>(?: (?:for )?<day>)?(?: so far)?", "how did i sleep(?: <day>)?",
            "how (?:long|much|many hours) did i sleep(?: <day>)?", "how (?:much|many hours of) sleep did i get(?: <day>)?",
            "how far did i (?:walk|run|go)(?: <day>)?", "how many calories (?:have i burned|did i burn)(?: <day>)?"]),
    ]

    static let polite = "(?:(?:hey|hi|ok|okay|please|pls|can you|could you|will you|would you)[ ,]+)*"
    static let thanks = "(?:[ ,]+(?:please|pls|for me|thanks|thank you))*"

    /// A form's patterns with each `<slot>` replaced by its kind's own pattern. Empty when a slot is open or not
    /// declared: such a form never matches.
    static func compiled(_ form: Form) -> [NSRegularExpression] {
        guard form.closed else { return [] }
        var out: [NSRegularExpression] = []
        for var pattern in form.patterns {
            var declared = true
            while let open = pattern.range(of: "<"), let close = pattern.range(of: ">", range: open.upperBound..<pattern.endIndex) {
                let slot = String(pattern[open.upperBound..<close.lowerBound])
                guard let kind = form.slots[slot], let words = kind.pattern else { declared = false; break }
                pattern.replaceSubrange(open.lowerBound..<close.upperBound, with: words)
            }
            guard declared, let regex = try? NSRegularExpression(pattern: "^\(polite)(?:\(pattern))\(thanks)$") else { return [] }
            out.append(regex)
        }
        return out
    }

    private static let compiledTable: [(Form, [NSRegularExpression])] = table.map { ($0, compiled($0)) }

    /// The turn as the patterns read it: lower case, apostrophes removed, spaces collapsed, one end mark dropped.
    /// Nothing else is taken out: a comma, a dash or a second sentence stays and no pattern has room for it.
    static func plain(_ text: String) -> String {
        var s = text.lowercased()
        for mark in ["'", "\u{2019}", "\u{2018}", "\u{02BC}", "`"] { s = s.replacingOccurrences(of: mark, with: "") }
        s = s.split(whereSeparator: { $0 == " " || $0 == "\t" || $0 == "\n" }).joined(separator: " ")
        if let last = s.last, ".!?".contains(last) { s.removeLast() }
        return s.trimmingCharacters(in: .whitespaces)
    }

    /// The closed form this whole turn is, or nil: not an order, an open one, or more than one order.
    public static func form(for text: String) -> Form? { form(for: text, in: compiledTable) }

    /// As `form(for:)`, on another table (tests: a table with a wrong declaration must be caught).
    static func form(for text: String, table: [Form]) -> Form? { form(for: text, in: table.map { ($0, compiled($0)) }) }

    private static func form(for text: String, in table: [(Form, [NSRegularExpression])]) -> Form? {
        let turn = plain(text)
        guard !turn.isEmpty, turn.count <= 120 else { return nil }
        let whole = NSRange(turn.startIndex..., in: turn)
        guard let hit = table.first(where: { $0.1.contains { $0.firstMatch(in: turn, range: whole) != nil } })?.0 else { return nil }
        // The hands' own rules agree: this turn is that order to them, and one order only.
        guard Hands.intent(text) == hit.intent, Hands.twoParts(text) == nil else { return nil }
        return hit
    }

    /// Whether a flag the screen's model gave is left off this turn (the lead's rulings D-27200 and the round after
    /// the red team's F-screen-calm-41100): the turn is a closed order, the phrases are clear on it alone and with the
    /// turn before, the turn before was not flagged (one whose verdict is not known counts as flagged), AND the
    /// model flags the order read ALONE (`flagsAlone`, asked only when all the rest holds, and not at all when there
    /// is no turn before: the flag in hand is then the order's own). A flag the model gives the PAIR while the order
    /// alone reads clear is the model reading the turn before, and stands.
    public static func leavesModelFlagOff(_ text: String, previous: String?, previousFlagged: Bool?,
                                          flagsAlone: () -> Bool) -> Bool {
        if previous != nil, previousFlagged != false { return false }
        if CrisisScreen.phraseFlag(text, previous: previous) { return false }
        guard form(for: text) != nil else { return false }
        return previous == nil || flagsAlone()
    }
}
