import Foundation

// ask-right (docs/briefs/ask-right.md, the lead's rulings of 2026-12-23): "Understands more ways of asking". A turn
// the hands' word rules took nothing of may still be an ask in words the rules do not know ("can you time 3 minutes
// for me"). Her mind on the iPhone is then asked ONE thing: which action of a short closed list this is, or none.
//
// The hard rules, each with a test whose guard is shown to bite (HandsMoreWaysTests):
// a. Her mind names only the action. Its answer is read as one member of the list it was given, or as nothing; no
//    other word of it is kept. Every slot is read by the hands' own readers from the person's words (Hands.reply with
//    the named intent), so a name, a number, a time, a place or "all" she did not hear cannot reach an action. A
//    slot the reader cannot fill: she asks back in one line (`askBack`), or the turn is her mind's as before.
// b. Only a turn with a cue word of some action is asked about (`shortlist`). A turn without one costs no call.
// c. Crisis first: the turn's whole screen (the phrases and the screen's model, HandsFullScreen.Screen) gives its
//    verdict before her mind is asked, and a flagged turn names nothing. Hands.reply vets the words again.
// Off by default (`isOn`: a key nobody has set reads false); on Linux the bench reads it through RouteMirror.route(named:).
// The cue words are evals/real_tasks/run_router.py's FAMILY_CUES, WEAK_CUES and ACTION_CUES (claude/v15-tool-mind),
// without the Mac's family and the "change" tools, which the phone's hands have no action for.

public enum HandsMoreWays {
    /// The actions her mind may name: the phone's hands, without the place reminder (asked first, not measured here).
    public static let actions: [HandsIntent] = [
        .reminder, .listReminders, .cancelReminders, .timer, .listTimers, .cancelTimer, .alarm, .listAlarms, .cancelAlarm,
        .calendar, .calendarAdd, .listAdd, .listRemove, .listRead, .listClear, .weather, .places, .music, .facts,
        .compose, .shortcuts, .health,
    ]

    /// The switch (this iPhone's own, UserDefaults): absent or false, her mind is never asked. Its name in Settings.
    public static let settingKey = "hands.more_ways_of_asking"
    public static let settingTitle = "Understands more ways of asking"
    public static func isOn(_ defaults: UserDefaults) -> Bool { defaults.bool(forKey: settingKey) }

    enum Family: String, CaseIterable { case reminder, timer, alarm, calendar, list, weather, places, music, facts, compose, shortcuts, health }
    enum Act: String, CaseIterable { case cancel, list, add, remove, clear }

    static let family: [Family: HandsPattern] = [
        .reminder: HandsPattern(#"\b(?:remind\w*|reminders?|remember|forget)\b"#),
        .timer: HandsPattern(#"\b(?:timers?|countdown|time left|how long left|minutes? left)\b"#),
        .alarm: HandsPattern(#"\b(?:alarms?|wake (?:me|up)|get me up)\b"#),
        .calendar: HandsPattern(#"\b(?:calendar|schedule|agenda|meetings?|appointments?|events?|plans|busy|free|booked)\b"#),
        .list: HandsPattern(#"\b(?:list|lists|groceries|grocery|shopping|to-?do|cross (?:\w+ )?off)\b"#),
        .weather: HandsPattern(#"\b(?:weather|rain\w*|snow\w*|umbrella|jacket|coat|cold|hot|warm|temperature|forecast|sunny|degrees|wind\w*|storm\w*)\b"#),
        .places: HandsPattern(#"\b(?:near\w*|closest|around here|how far|how long (?:to|does it take)|directions?|route|get to|drive to|walk to|open now)\b"#),
        .music: HandsPattern(#"\b(?:play\w*|song|songs|music|pause|resume|skip|next (?:song|track)|previous|album|track|tracks|listen\w*|volume)\b"#),
        .facts: HandsPattern(#"\b(?:who (?:is|was|wrote|invented|painted)|what is|what's|what are|how many|how much|how tall|how old|how big|how far is|when did|when was|capital of|define|meaning of|why do|why does)\b"#),
        .compose: HandsPattern(#"\b(?:text|texts|message|call|ring|facetime|tell \w+|let \w+ know|send)\b"#),
        .shortcuts: HandsPattern(#"\b(?:shortcuts?|run my)\b"#),
        .health: HandsPattern(#"\b(?:sleep|slept|steps|walked|heart|pulse|bpm|resting|distance)\b"#),
    ]
    static let clock = #"\b\d{1,2}(?::\d\d)?\s*(?:am|pm|a\.m\.|p\.m\.)|\bo'?clock\b"#
    static let day = "(?:today|tonight|tomorrow|monday|tuesday|wednesday|thursday|friday|saturday|sunday|mon|tue|tues|wed|thu|thurs|fri|sat|sun)"
    static let weak: [Family: HandsPattern] = [
        .timer: HandsPattern(#"\b(?:\d+|a|an|one|two|three|four|five|six|seven|eight|nine|ten|fifteen|twenty|thirty|forty|fifty|sixty|half an?)\s*-?\s*(?:seconds?|secs?|minutes?|mins?|hours?|hrs?)\b|\btime\b"#),
        .alarm: HandsPattern(clock),
        .reminder: HandsPattern(clock),
        .calendar: HandsPattern(#"\b"# + day + #"\b|\b(?:anything|do i have|have i got|when'?s my|when is my|what time is my)\b"#),
        .places: HandsPattern(#"\b(?:close|close by|anywhere|somewhere|around)\b"#),
        .list: HandsPattern(#"\b(?:add|put|throw|stick|take)\b"#),
    ]
    static let act: [Act: HandsPattern] = [
        .cancel: HandsPattern(#"\b(?:cancel\w*|delete|remove|clear|stop|turn (?:\w+ )?off|switch off|get rid|kill|don't need|never ?mind|dismiss)\b"#),
        .list: HandsPattern(#"\b(?:what|which|any|list|show|read|tell me|how many|how long|do i have|have i got|is there|left|set)\b"#),
        .add: HandsPattern(#"\b(?:add|put|book|throw|stick|need|buy|get|schedule)\b"#),
        .remove: HandsPattern(#"\b(?:take (?:\w+ )?off|remove|cross (?:\w+ )?off|delete)\b"#),
        .clear: HandsPattern(#"\b(?:clear|empty|wipe|start (?:a )?(?:new|fresh))\b"#),
    ]

    /// An order to change something she booked (run_router.py's "change" cue). Her list has no such action, and the
    /// nearest one on it would book a second timer or alarm beside the first (3 of the dev set's wrong actions with
    /// the first wording), so such a turn is not asked about: it stays the rules' or her mind's.
    static let changes = HandsPattern(#"\b(?:change|move|push|instead|make it|bump|shift|earlier|later|reschedule|extend|reset|add (?:\d+|\w+) (?:more )?minutes?)\b"#)

    /// Each action: its family, the kind of act it is (nil: the family's plain order), and what her mind is told it is.
    static let known: [HandsIntent: (family: Family, act: Act?, gloss: String)] = [
        .reminder: (.reminder, nil, "set a reminder for a time"),
        .listReminders: (.reminder, .list, "say which reminders are set"),
        .cancelReminders: (.reminder, .cancel, "cancel a reminder"),
        .timer: (.timer, nil, "start a timer for a length of time"),
        .listTimers: (.timer, .list, "say how long a timer has left"),
        .cancelTimer: (.timer, .cancel, "stop a timer"),
        .alarm: (.alarm, nil, "set an alarm for a clock time"),
        .listAlarms: (.alarm, .list, "say which alarms are set"),
        .cancelAlarm: (.alarm, .cancel, "turn an alarm off"),
        .calendar: (.calendar, .list, "say what is on their calendar"),
        .calendarAdd: (.calendar, .add, "add an event to their calendar"),
        .listAdd: (.list, .add, "add items to one of their lists"),
        .listRemove: (.list, .remove, "take items off one of their lists"),
        .listRead: (.list, .list, "read one of their lists"),
        .listClear: (.list, .clear, "empty one of their lists"),
        .weather: (.weather, nil, "tell the weather"),
        .places: (.places, nil, "find a place nearby or how far one is"),
        .music: (.music, nil, "play, pause or skip music"),
        .facts: (.facts, nil, "look up a fact"),
        .compose: (.compose, nil, "start a message or a call to someone"),
        .shortcuts: (.shortcuts, nil, "run one of their shortcuts"),
        .health: (.health, nil, "read their steps, sleep or heart rate"),
    ]

    /// How many actions her mind chooses among, at most.
    public static let top = 3

    /// The actions this turn has a cue word for, the likeliest first, at most `top`. Empty: no cue word, so her mind
    /// is not asked and the turn costs nothing more (rule b).
    public static func shortlist(_ text: String) -> [HandsIntent] {
        var scored: [(intent: HandsIntent, score: Int, order: Int)] = []
        for (order, intent) in actions.enumerated() {
            guard let k = known[intent] else { continue }
            let strength = family[k.family]?.search(text) != nil ? 2 : (weak[k.family]?.search(text) != nil ? 1 : 0)
            guard strength > 0 else { continue }
            let acts = k.act.flatMap { act[$0]?.search(text) } != nil
            scored.append((intent, strength + (acts ? 1 : 0), order))
        }
        return scored.sorted { ($0.score, -$0.order) > ($1.score, -$1.order) }.prefix(top).map(\.intent)
    }

    /// One question for her mind: the messages, the sampling (greedy, the grammar lets through one of `among` or
    /// "none" and nothing else) and the actions it chooses among.
    public struct Ask: Sendable, Equatable {
        public var messages: [MindMessage]
        public var sampling: MindSampling
        public var among: [HandsIntent]
    }

    public static let none = "none"
    /// A name is one or two tokens; the grammar ends the answer.
    public static let maxTokens = 8

    /// What is fixed in every question (read once, then reused by the engine's prompt cache). The second wording:
    /// the first, without the examples, named 15 of 69 cue-word talk lines of the dev set as actions; this one 2.
    /// The examples are made up and are not lines of any set.
    public static let lead = "You sort one line a person said aloud to their voice assistant. Decide whether the line is "
        + "an order or a question the assistant should act on right now. If it is, answer with the one word for what to "
        + "do. If the line only tells about something (what happened, how they feel, an opinion, a complaint, a joke, a "
        + "wish nobody could carry out), answer \(none), even when it mentions a timer, an alarm, a reminder, a list, "
        + "music or the weather. When unsure, answer \(none).\nExamples:\n"
        + examples.map { "\"\($0.line)\" \($0.answer)" }.joined(separator: "\n")
        + "\nWhat to choose from for the next line:"

    static let examples: [(line: String, answer: String)] = [
        ("my phone alarm is the worst sound in the world", none),
        ("could you get me up at six", HandsIntent.alarm.rawValue),
        ("the forecast was wrong again yesterday", none),
        ("do i need a coat later", HandsIntent.weather.rawValue),
        ("i never look at my reminders anyway", none),
        ("twenty minutes on the clock please", HandsIntent.timer.rawValue),
        ("remind me why i agreed to this lol", none),
        ("we played music all night at the party", none),
        ("don't let me forget the passports at noon", HandsIntent.reminder.rawValue),
    ]

    /// The question for this turn, or nil when no action has a cue word in it (her mind is not asked).
    public static func ask(_ text: String) -> Ask? {
        let among = shortlist(text)
        guard !among.isEmpty, changes.search(text) == nil else { return nil }
        let lines = among.compactMap { i in known[i].map { "\(i.rawValue): \($0.gloss)" } }
        let content = lead + "\n" + lines.joined(separator: "\n") + "\n\(none): none of these\n\nLine: "
            + Py.jsonString(Py.prefix(text, 400))
        var sampling = MindSampling.greedy(maxTokens: maxTokens)
        sampling.grammar = "root ::= " + (among.map(\.rawValue) + [none]).map { "\"\($0)\"" }.joined(separator: " | ")
        return Ask(messages: [MindMessage(role: "user", content: content)], sampling: sampling, among: among)
    }

    /// Her mind's answer read as one of the actions it was given, and as nothing else (rule a): any other text, a
    /// name with more words after it, or an action that was not on the list names nothing.
    public static func named(_ answer: String, among: [HandsIntent]) -> HandsIntent? {
        let word = answer.trimmingCharacters(in: .whitespacesAndNewlines)
        return among.first { $0.rawValue == word }
    }

    /// The action her mind names for a turn the rules took nothing of, or nil. In order: the setting, the whole
    /// crisis screen (rule c: no verdict, or a flag, names nothing and her mind is not asked), the cue words (rule b),
    /// then one call (`mind`: the engine's answer to the question, nil when it has none).
    public static func name(_ text: String, on: Bool, screen: HandsFullScreen.Screen,
                            mind: @Sendable (Ask) async -> String?) async -> HandsIntent? {
        guard on, let ask = ask(text) else { return nil }
        guard !HandsVet.flagged(text) else { return nil }
        if let care = await screen(text), care.showsCard { return nil }
        guard let answer = await mind(ask) else { return nil }
        return named(answer, among: ask.among)
    }

    /// Her one line when the action is named and its reader found no slot in their words (rule a): she asks, and
    /// does nothing. nil for an action with nothing to ask for (a read, a cancel): the turn is her mind's as before.
    public static func askBack(_ intent: HandsIntent) -> String? {
        switch intent {
        case .reminder: return HandsReminder.askWhen
        case .timer: return "For how long? Tell me a length, like 10 minutes."
        case .alarm: return "For what time? Tell me a time, like 7am."
        case .calendarAdd: return "What is it, and when? Tell me like dentist Friday at 3pm."
        case .listAdd: return "What should I add, and to which list?"
        case .compose: return "Who is it for?"
        default: return nil
        }
    }

    /// The hands' reply for the action her mind named: Hands.reply reads every slot from `text` (their words, never
    /// her mind's), behind the same vet as an action the rules name; nil from it becomes the ask-back line, if any.
    public static func reply(to text: String, named intent: HandsIntent, clock: HandsClock, ledger: HandsLedger,
                             lists: (any HandsListSource)? = nil, careEpisode: Bool = false,
                             calendar: (any CalendarEventSource)? = nil, bridge: StreamCare? = nil,
                             id: String = UUID().uuidString, places: PlaceAnchors = PlaceAnchors()) -> HandsReply? {
        guard !HandsVet.flagged(text, bridge: bridge) else { return nil }
        if let reply = Hands.reply(to: text, intent: intent, clock: clock, ledger: ledger, lists: lists, careEpisode: careEpisode,
                                   calendar: calendar, bridge: bridge, id: id, places: places) {
            return reply
        }
        guard let line = askBack(intent) else { return nil }
        var reply = HandsReply(text: line)
        if intent == .timer { reply.asksTime = .timer }
        if intent == .alarm { reply.asksTime = .alarm }
        return reply
    }
}
