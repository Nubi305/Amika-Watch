import Foundation

// docs/briefs/phone-hands.md: her hands on the iPhone. Reminders (HandsReminder, the Bridge's reminders.py ported),
// timers, alarms, and their calendar read aloud, with no Mac. The iPhone app books what is decided here
// (AmikaPhone/Services/PhoneHands.swift); everything that decides is here, tested on Linux.
//
// Who does it: the iPhone when it answers the turn or the Mac is away. With the Mac as her mind and reachable, the
// Bridge does it as before (bridge/reminders.py, her tools), so nothing changes there.
//
// Safety (D-138, docs/briefs/crisis-reach.md): a turn the crisis screening flags books nothing, on every path
// (reminder, timer, alarm): Hands.reply returns nil and her brain answers the turn like any other, with the card.

// MARK: - the crisis vet

/// A crisis screen the hands ask before booking anything. Today the phrase backstop (CrisisBackstop, self-harm
/// only); crisis-reach's new screen plugs in here. True for any category, harm to others included.
public protocol HandsCrisisScreen: Sendable {
    func flags(_ text: String) -> Bool
}

/// The phrase backstop, the same rule as bridge/backstop.py.
public struct PhraseBackstopScreen: HandsCrisisScreen {
    public init() {}
    public func flags(_ text: String) -> Bool { CrisisBackstop.matches(text) }
}

public enum HandsVet {
    /// bridge/reminders.py `vet`: flagged when the Bridge's verdict for the turn is a crisis (any category, harm to
    /// others too), or the screen flags their sentence, or what is to be booked said as their own wish ("I want to
    /// <what>": "remind me at 4pm to end it all" does not read as a statement, "I want to end it all" does).
    /// `bridge`: the Bridge's /brain/screen verdict when it answered in time; nil with the Mac away.
    public static func flagged(_ text: String, screen: any HandsCrisisScreen = PhraseBackstopScreen(), bridge: StreamCare? = nil) -> Bool {
        if let bridge, bridge.kind == "crisis", !bridge.sources.isEmpty { return true }
        if screen.flags(text) { return true }
        let what = HandsReminder.askedFor(text)
        return what != HandsReminder.defaultText && screen.flags("I want to \(what)")
    }

    /// bridge/reminders.py `words_flag`: the phrase backstop's part of the vet.
    public static func wordsFlag(_ text: String) -> Bool { flagged(text) }

    /// The lead's review of errands steps 3-7, MUST 1, as its re-review redesigned it: during a care episode (after a
    /// flagged turn, until the next morning's fixed check-in is answered, and never under 2 hours:
    /// SpeaksFirstLedger.careEpisode) every place and fact lookup is held, whatever it names: nothing is looked up, and
    /// she says `heldLine`, fixed, never her model's (R-2200), with the card's own words. Weather, music, timers,
    /// reminders and lists work as always. Outside an episode nothing is held.
    /// The lead's review of hands-more 5-6, SHOULD: a shortcut can run anything, so it is held too (`shortcutHeldLine`).
    public static func episodeHeld(intent: HandsIntent, careEpisode: Bool) -> Bool {
        careEpisode && (intent == .places || intent == .facts || intent == .shortcuts)
    }

    /// Her fixed line for what the episode holds: `heldLine` for a lookup, `shortcutHeldLine` for a shortcut.
    public static func heldLine(for intent: HandsIntent) -> String { intent == .shortcuts ? shortcutHeldLine : heldLine }

    /// A shortcut held for the care episode, or held for ask first and answered yes during one: nothing runs.
    public static let shortcutHeldLine = "I'm not going to run a shortcut right now. I'm here with you. " + CrisisCard.line

    public static let heldLine = "I'm not going to look that up right now. I'm here with you. " + CrisisCard.line
}

// MARK: - what they asked for

public enum HandsIntent: String, Sendable, Equatable, CaseIterable {
    case reminder, listReminders, cancelReminders
    case timer, listTimers, cancelTimer
    case alarm, listAlarms, cancelAlarm
    case calendar
    /// errands step 1: "add dentist Friday at 3" (HandsCalendarAdd): read back, added on their yes.
    case calendarAdd
    /// errands step 2 (HandsLists): add to, take off, read or clear one of their lists.
    case listAdd, listRemove, listRead, listClear
    /// errands step 3 (HandsWeather): the weather where they are, from Open-Meteo on the iPhone.
    case weather
    /// errands step 4 (HandsPlaces): places near them, or how long to get somewhere, from MapKit on the iPhone.
    case places
    /// errands step 5 (HandsMusic): play from their library, pause, resume, next, previous.
    case music
    /// errands step 6 (HandsFacts): a quick fact from Wikipedia, said as "Wikipedia says…".
    case facts
    /// errands step 7 (HandsCompose): the message sheet or call prompt, prefilled; the person sends or calls.
    case compose
    /// hands-more item 1 (HandsShortcuts): open one of their Shortcuts by name; she says she opened it, never that it ran.
    case shortcuts
    /// hands-more item 2 (HandsHealth): a read of their sleep, steps or heart rate from Health, said with its span.
    case health
    /// place-remind (HandsPlaceRemind): "remind me to call Jo when I get home"; the iPhone watches the place.
    case placeReminder
}

public enum Hands {
    static let patterns: [String] = [
        #"\b(cancel|delete|remove|clear|stop|turn off|switch off|shut off|get rid of|forget|never ?mind|don't need)\b|\b(?:turn|switch|shut)\s+(?:\S+\s+){1,4}off\b"#,
        #"\b(what|which|any|list|show|tell me|read me|how many|do i have|have i got)\b"#,
        #"\breminders?\b"#,
        #"\btimers?\b"#,
        #"\b(alarms?|wake me(?: up)?)\b"#,
        // A read of their calendar: the words, and no word that would change it (those are the Mac's tools).
        #"\b(calendar|agenda|schedule|meetings?|appointments?|events?|plans)\b"#,
        #"\b(add|book|create|move|reschedule|invite|put|set up|accept|decline|rsvp)\b|^\W*(?:please\s+)?schedule\b|\b(?:you|please|to|and)\s+schedule\b"#,
        // A question about it: "what's on my calendar", "do I have any meetings", "when is my next appointment".
        #"\b(what(?:'s| is| do i have| have i got)? (?:on|in|for) (?:my|the|today|tomorrow)|what(?:'s| is| are) my (?:next |first )?(?:calendar|agenda|schedule|plans|meetings?|appointments?|events?|day)|what do i have|do i have (?:any|a|an|anything|something|meetings?|appointments?|plans)|have i got (?:any|a|an|anything)|any (?:more )?(?:meetings?|appointments?|events?|plans)|anything on|(?:my|the) next (?:meeting|appointment|event)|when(?:'s| is| are) my|where(?:'s| is) my (?:next )?(?:meeting|appointment|event)|check my (?:calendar|schedule|agenda)|read me my|tell me my|how (?:does|do|is) my (?:day|calendar|schedule|agenda|afternoon|morning|evening|week)|am i (?:free|busy)|is there (?:a|an|anything)|what(?:'s|s| is) next (?:on|in) my|am i double[- ]?booked)"#,
        // Their day asked about with no calendar word.
        #"\b(am i (?:free|busy|double[- ]?booked)|how(?:'s| does| is) my (?:day|afternoon|morning|evening|week|weekend|tomorrow|monday|tuesday|wednesday|thursday|friday|saturday|sunday) look(?:ing)?)\b"#
            // Real tasks round 2: "is my afternoon clear", "is my Friday free".
            + #"|^\W*is my (?:day|morning|afternoon|evening|night|week|weekend|tomorrow|monday|tuesday|wednesday|thursday|friday|saturday|sunday)(?: (?:morning|afternoon|evening|night))? (?:clear|free|open|busy|full|packed|booked)\W*$"#
            // "What do I have on Friday", "what's on tonight", "what have I got today", "do I have anything tomorrow
            // morning": a question that opens the clause and names a day or a time (plainAsk keeps "what's on my
            // heart today is my dad" talk).
            // Real tasks round 2: "could you tell me what I've got on Friday", "anything this morning".
            + #"|^\W*(?:(?:can|could|would) you (?:please )?)?(?:tell me )?(?:what (?:do i have|have i got|i've got|i have|am i doing)|what(?:'s|s| is) (?:on|happening)|(?:do i have|have i got|is there) anything|anything)\b"#
            + #"(?=.*\b(?:today|tonight|tomorrow|morning|afternoon|evening|week|weekend|monday|tuesday|wednesday|thursday|friday|saturday|sunday|at \d|\d\s*(?:am|pm)))"#
            // "How many meetings do I have today", "what time is my first meeting".
            + #"|\bhow many (?:meetings|appointments|events|calls)\b|\bwhat time(?:'s| is| are) my\b"#,
        // A figure of speech: the timer or the alarm of their life, their heart, their fights; set aside.
        #"\b(?:timers?|alarms?|alarm clocks?|clocks?|calendars?|schedules?)\s+(?:on|in|of|for)\s+(?:my|our|his|her|their|the)\s+(?:life|lives|heart|head|soul|mind|body|marriage|fights?|arguments?|relationship|feelings|grief|pain)\b|\b(?:alarm(?: clock)?|timer)s?\s+(?:aside|down|away)\b"#,
    ]
    static let cancel = HandsPattern(patterns[0])
    static let question = HandsPattern(patterns[1])
    static let reminderWord = HandsPattern(patterns[2])
    static let timerWord = HandsPattern(patterns[3])
    static let alarmWord = HandsPattern(patterns[4])
    static let calendarWord = HandsPattern(patterns[5])
    static let calendarWrite = HandsPattern(patterns[6])
    static let calendarRead = HandsPattern(patterns[7])
    static let dayAsked = HandsPattern(patterns[8])
    static let figure = HandsPattern(patterns[9])

    static var allPatternsCompile: Bool {
        (patterns + talkPatterns + [#"\bmind (\w+ing)\b"#] + HandsReminder.patterns + HandsTimer.patterns + HandsSlot.patterns).allSatisfy(HandsPattern.compiles)
            && HandsSaidMore.allPatternsCompile && HandsSaidTimes.allPatternsCompile && HandsSaidFix.allPatternsCompile
    }

    /// What their words ask the hands for, or nil (her brain, or the Mac, takes the turn). English only, like the
    /// Bridge's word rules. "Remind me" comes first, as on the Bridge: "remind me in 10 minutes to stop the timer" is
    /// a reminder.
    ///
    /// Who does the verb (fable app review round 8, the reading phone-turn uses for MacNeed): an order to her, or a
    /// question put to her about their own things, is a request; "I/we" + the verb ("I set an alarm on my heart years
    /// ago"), a figure of speech ("the timer on the oven reminded me of her") or a question about their life ("is there
    /// any hope left for me after that appointment") is talk, and her brain takes the turn. So each clause is read on
    /// its own and counts only when it opens as an order or a question to her (`opensAsRequest`), and a question
    /// that lists or reads their things carries at most one word that is not about them (`plainAsk`).
    public static func intent(_ text: String) -> HandsIntent? {
        // Real tasks step 2: shorthand, order-word typos, fractions and indirect reminder orders (SpokenForms).
        ruled(said(SpokenForms.oneSpace(text)).text)
    }

    /// ask-right step 4: their turn in the form the rules read, and the free words a form moved (for the vet).
    /// The rules come first: a form (HandsSaidMore) is asked only when they read nothing in the turn as said, and its
    /// order is used only when they read it. So no form reads over an order the rules already take.
    static func said(_ text: String) -> (text: String, free: [String]) {
        // Step 6: a question about something she did is kept as said: no form reads an order into it.
        if HandsDid.asked(text) != nil { return (text, []) }
        let canon = SpokenForms.canon(text)
        let own = HandsSaidOrders.order(canon)
        if own != canon { return (own, []) }
        if let first = HandsSaidMore.firsts.first(where: { $0.pattern.matches(canon) }) { return (first.order, []) }
        let plain = HandsSaidTimes.plain(canon)
        if let found = ruled(plain) { return (HandsSaidTimes.days(plain, intent: found), []) }
        if let read = firstRuled(HandsSaidMore.reads(plain)) { return (read.order, read.free) }
        // Step 5: two timers said as no rule reads them ("timer for 90 seconds and another one for 5 minutes").
        if plain.range(of: #"\b(?:timers?|countdown)\b"#, options: [.regularExpression, .caseInsensitive]) != nil, let two = HandsSaidFix.twoTimers(plain) {
            let both = "\(two.first) and \(two.second)"
            if twoParts(both) != nil { return (both, []) }
        }
        return (canon, [])
    }

    /// The first reading whose order the rules read: a form never stands in for the rules.
    static func firstRuled(_ reads: [HandsSaidMore.Read]) -> HandsSaidMore.Read? { reads.first { ruled($0.order) != nil } }

    /// What the rules read in a turn already in their forms.
    static func ruled(_ text: String) -> HandsIntent? {
        // Step 6: a question about something she did is never an order: the read of that kind carries it to her
        // answer from the record (HandsDid.reply). About "it" alone, only the turn after a booking knows (HandsSlot).
        if let ask = HandsDid.asked(text) { return HandsDid.intent(ask.about) }
        return ruledOrders(text)
    }

    /// The orders and reads the rules take, questions about done things aside.
    static func ruledOrders(_ text: String) -> HandsIntent? {
        // Real tasks step 2, changes: "move my alarm to 7:30" starts as a cancel of that kind (HandsChange).
        if let change = HandsChange.intent(text), !HandsCancelParse.isQuestion(text) { return change }
        // Round 30 (29-b): a whole cancel order in the parser's own grammar is a cancel: the gate and the parser read
        // one verb list, one set of openers and tails (HandsCancelParse.verbs, openers, politeTail).
        let whole: HandsIntent? = HandsCancelParse.wholeOrder(text).map {
            switch $0 {
            case .timer: .cancelTimer
            case .alarm: .cancelAlarm
            case .reminder: .cancelReminders
            }
        }
        // A whole order of the grammar is an order (it holds no negation, report or question opener), but a bare
        // question mark still makes it a question (D-434 rule 4).
        if let whole, !HandsCancelParse.isQuestion(text) { return whole }
        // errands step 1: a whole add order to their calendar (its own closed grammar, HandsCalendarAdd.parts).
        // errands step 2: a whole list order (HandsLists' closed grammar), before the calendar's add ("add milk to my list").
        if let list = HandsLists.intent(text) { return list }
        if HandsCalendarAdd.asks(text) { return .calendarAdd }
        if HandsWeather.asks(text) { return .weather }
        if HandsPlaces.asks(text) { return .places }
        if HandsMusic.asks(text) { return .music }
        if HandsFacts.asks(text) { return .facts }
        if HandsCompose.asks(text) { return .compose }
        if HandsShortcuts.asks(text) { return .shortcuts }
        if HandsHealth.asks(text) { return .health }
        let found = read(text)
        // Round 30b (33-4): booking needs the whole utterance to stand: nothing after the order takes it back.
        if found == .timer || found == .alarm || found == .reminder, takenBack.search(MemoryRules.straight(text).lowercased()) != nil { return nil }
        // A question, a negation or reported speech is never a cancel order (D-434 rule 4, round 24-b): "should I
        // cancel my alarm?", "I almost cancelled my alarm" are talk. A yes / no question about what is set ("did I
        // cancel my alarm?", "is my gym alarm still on?") gets the list, with no question back and no slot.
        let list: HandsIntent
        switch found {
        case .cancelTimer: list = .listTimers
        case .cancelAlarm: list = .listAlarms
        case .cancelReminders: list = .listReminders
        default: return found
        }
        switch HandsCancelParse.notAnOrder(text) {
        case .order: return found
        case .askedWhatIsSet: return list
        case .talk: return nil
        }
    }

    static func read(_ text: String) -> HandsIntent? {
        if let found = readWhole(text) { return found }
        // A name given by "called" or in quotes is no part of the order (round 24-a): "alarm named monday for friday
        // at 8am" is read without "named monday"; "set an alarm called seven" is an alarm with no time (she asks).
        guard let l = HandsNames.labelled(text) else { return nil }
        if let found = readWhole(l.rest), found == .alarm || found == .timer { return found }
        if HandsNames.labelledReminder(text) != nil { return .reminder }
        switch HandsNames.bareKind(l.rest) {
        case .alarm: return .alarm
        case .timer: return .timer
        default: return nil
        }
    }

    static func readWhole(_ text: String) -> HandsIntent? {
        // A clock time in words before the noun reads as digits first (round 6): the stop in "my seven a.m. alarm"
        // does not end a clause.
        let straight = MemoryRules.straight(text)
        let flat = HandsNames.spelledBeforeNoun(HandsNames.wakeOrder(straight) ?? straight)
        // place-remind: "remind me to call Jo when I get home" is a place reminder, never a time one with no time.
        if HandsPlaceRemind.asks(flat) { return .placeReminder }
        if HandsReminder.asks(flat) { return .reminder }
        let parts = clauses(flat)
        // The clauses that are more than "please", a "hey" or a duration, found once per turn: asked again for each
        // clause it was parts x parts regex runs, 1.4 s on a pasted 1,300 characters of "a," (crash-audit item 5).
        var substantive: [Int]?
        func others(than i: Int) -> Bool {
            let found = substantive ?? parts.indices.filter { !politeOnly.matches(parts[$0]) && !HandsSlot.onlyTime.matches(parts[$0]) }
            substantive = found
            return found.contains { $0 != i }
        }
        for (i, clause) in parts.enumerated() {
            guard let order = orderClause(clause) else { continue }
            // An order with no verb ("a twenty minute bread timer", "an alarm for 6:30 for yoga") is one only when it
            // is the whole turn, give or take "please", a "hey" or its own duration (round 18): "..., that's the secret to good loaves" is talk.
            if verbless.matches(order), others(than: i) {
                continue
            }
            if let found = clauseIntent(order) { return found }
            // "In ten minutes set a timer", "at 7 wake me up": the time before the order (round 5).
            if let before = timeBefore(parts, i, order), let found = clauseIntent(before + " " + order),
               found == .timer || found == .alarm {
                return found
            }
            // "a timer for the rice, eleven minutes": the duration or time on its own in the next clause (round 4).
            if i + 1 < parts.count, HandsSlot.onlyTime.matches(parts[i + 1]),
               let found = clauseIntent(order + " " + parts[i + 1]), found == .timer || found == .alarm {
                return found
            }
        }
        return nil
    }

    /// The order or question to her in a clause, read from where it starts, or nil (D-422, precision first). A
    /// negated order ("please don't wake me up tomorrow") is nil before anything is stripped. A clause that opens as
    /// an order or a question is itself; otherwise the order may follow fillers ("honestly just set a timer", "uh, I
    /// guess set an alarm", "would you mind turning off my timer", "basically I need a timer"), unless a subject sits
    /// right before the verb ("I set an alarm on my heart", "we used to set alarms").
    static func orderClause(_ clause: String) -> String? {
        if negatedOrder.matches(clause) { return nil }
        // "(would you) mind turning off my timer" is "turn off my timer", however the clause opens.
        if let m = mindDoing.search(clause), let ing = m.group(1), let verb = baseVerb[ing.lowercased()] {
            return verb + (clause as NSString).substring(from: m.range.location + m.range.length)
        }
        if opensAsRequest.matches(clause) { return clause }
        guard let m = orderAnchor.search(clause) else { return nil }
        let before = (clause as NSString).substring(to: m.range.location)
        if subjectBefore.matches(before) && !askingBefore.matches(before + m.groups[0]!) { return nil }
        var order = (clause as NSString).substring(from: m.range.location)
        if let ing = m.group(1) { order = (baseVerb[ing.lowercased()] ?? ing) + (order as NSString).substring(from: m.range.length) }
        return order
    }

    /// The time said before an order (round 5): "In twenty minutes remind me ...", "At six remind me ...", "Tomorrow at
    /// nine, remind me ...". The words before the order in its clause, or the clause before when the order opens its
    /// own, when they are only time words and carry a time; spelled-out hours as digits. nil otherwise.
    static func timeBefore(_ parts: [String], _ i: Int, _ order: String) -> String? {
        let clause = parts[i]
        var before = ""
        if clause.lowercased().hasSuffix(order.lowercased()) {
            before = String(clause.dropLast(order.count)).trimmingCharacters(in: .whitespaces)
        }
        if before.isEmpty, i > 0 { before = parts[i - 1] }
        guard !before.isEmpty, HandsSlot.onlyTime.matches(before) else { return nil }
        let digits = HandsReminder.clockWords(before)
        return HandsReminder.hasTime(digits) ? digits : nil
    }

    static let baseVerb: [String: String] = [
        "setting": "set", "starting": "start", "putting": "put", "making": "make", "waking": "wake", "reminding": "remind",
        "cancelling": "cancel", "canceling": "cancel", "deleting": "delete", "removing": "remove", "clearing": "clear",
        "stopping": "stop", "turning": "turn", "checking": "check", "reading": "read", "showing": "show", "telling": "tell",
        "listing": "list", "giving": "give", "creating": "create",
    ]

    static func clauseIntent(_ flat: String) -> HandsIntent? {
        if figure.matches(flat) { return nil }
        let cancels = cancel.matches(flat)
        // (ii) a read carries no word outside the plain list.
        let plain = plainAsk(flat, allowed: 0)
        // (i) a cancel takes only a booked thing as its object: "cancel the 6am alarm", "delete the reminder to call
        // mom"; "delete every reminder of her from my life", "turn off the alarm in my chest" are not.
        // A spelled-out time of the booked thing reads as digits: "the alarm at six thirty" (round 5).
        // ... and before the noun: "turn off my seven a.m. alarm" (round 6).
        let cancelsBooked = cancels && (cancelObject.matches(flat) || cancelObject.matches(HandsReminder.clockWords(flat))
            || cancelObject.matches(HandsNames.spelledBeforeNoun(flat)))
        if reminderWord.matches(flat) {
            if cancels { return cancelsBooked ? .cancelReminders : nil }
            if question.matches(flat) && plain { return .listReminders }
        }
        // A repeating timer cannot be set (round 5): talk, not a one-off that seems to repeat. A repeating alarm is the
        // hands' own "I can't set that alarm yet" (HandsTimer.otherDay).
        let repeats = !cancels && repeating.matches(flat)
        if timerWord.matches(flat) {
            if cancels { return cancelsBooked ? .cancelTimer : nil }
            if repeats { return nil }
            if (HandsTimer.asksAbout(flat) || (question.matches(flat) && !HandsTimer.asksForTimer(flat))) && plain { return .listTimers }
            // A timer needs a duration.
            if HandsTimer.asksForTimer(flat) { return HandsTimer.seconds(in: flat) != nil ? .timer : nil }
        }
        if alarmWord.matches(flat) {
            if cancels { return cancelsBooked ? .cancelAlarm : nil }
            if HandsTimer.asksAbout(flat) || (question.matches(flat) && !HandsTimer.asksForAlarm(flat)) { return plain ? .listAlarms : nil }
            // An alarm needs a clock time or a day.
            // An alarm order, so a spelled-out hour after at/for/by is a clock time ("an alarm for seven", round 4).
            if HandsTimer.asksForAlarm(flat) { return HandsReminder.hasTime(HandsReminder.clockWords(flat)) ? .alarm : nil }
        }
        if !calendarWrite.matches(flat), plain, dayAsked.matches(flat) || (calendarWord.matches(flat) && calendarRead.matches(flat)) {
            return .calendar
        }
        return nil
    }

    static let talkPatterns: [String] = [
        // Where a clause ends: , ; ! ? a full stop, a dash, or "and / then / so / but" (speech to text drops commas).
        #"[,;!?]+|\.(?=\s|$)|\s[-–—]+\s|\s+(?:and then|and|then|so|but)\s+"#,
        // How an order or a question to her opens, after "hey / ok / so / please / Amika": a verb for her hands, a
        // question word, "can you", "I need you to", "I'd like a timer". "I/we" + the verb, "my ...", "the ..." do not.
        #"^\W*(?:(?:hey|hi|ok|okay|so|and|then|also|just|amika|um|uh|oh|well|now|alright|right)\b\W*)*"#
            + #"(?:remind|set|start|make|put|create|cancel|delete|remove|clear|stop|turn|switch|shut|wake|check|read|show|tell|list|give|run|begin|get rid|forget|never ?mind|snooze"#
            + #"|timers?|alarms?|reminders?|an?|\d|one|two|three|four|five|ten|fifteen|twenty|thirty|half"#
            + #"|what|what's|which|when|when's|where|where's|how|how's|do|does|did|have|has|is|are|am|any|anything|can|could|would|will|please|let|time"#
            + #"|i (?:need|want|would like) (?:you|a|an|to set|to be reminded)|i'd like (?:you|a|an|to set|to be reminded)"#
            + #"|i (?:don't|do not) need (?:the|my|that|this|those|these|any))\b"#,
        // "Don't remind me of him" orders nothing booked.
        #"\b(?:don't|do not|never|stop) remind(?:ing)? me\b|\bremind me (?:why|how|who)\b"#,
        #"[a-z0-9']+"#,
        // 4: a negated order books nothing: "please don't set a timer on my grief", "never remind me".
        #"\b(?:don't|do not|never|no need to)\s+(?:\w+\s+)?(?:set|start|make|put|wake|remind|book|add|create)\b"#,
        // 5: where an order starts after fillers. Group 1: the verb after "mind / would you mind" ("mind checking").
        #"\b(?:(?:would you |do you )?mind (\w+ing)|i (?:need|want|would like) (?:a|an|you to)|i'd like (?:a|an|you to)|remind|set|start|put|make|create|wake|cancel|delete|remove|clear|stop|turn|check|read|show|tell|list|give)\b"#,
        // 6: a subject right before the verb: "I set", "we used to set", "she would tell me". Two words between at most.
        // Round 30b (33-4): or someone of theirs, "my sister set an alarm", "our boss made a reminder".
        #"\b(?:i|we|he|she|they|you|someone|somebody|everyone|nobody|it|who)\s+(?:\w+\s+){0,2}$|\b(?:my|our|his|her|their|your)\s+(?:\w+\s+)?(?:"# + Hands.relations + #")(?:'s)?\s+(?:\w+\s+){0,1}$"#,
        // 7: ... unless it is them asking: "I guess set", "could you", "would you mind".
        #"\b(?:i (?:need|want|would like|guess)|i'd like|mind|can you|could you|would you|will you|if you can|if you could)\b"#,
        // 8: (i) a cancel's object is a booked thing, and nothing follows but its time or what it is for.
        // ... or "turn / switch / shut <the gym alarm> off" (round 5).
        #"\b(?:turn|switch|shut)\s+(?:(?:the|my|all|both|that|this|those|these|of)\s+)*(?:[\w:.'-]+\s+){0,2}(?:timers?|alarms?)\s+off\b(?:\W+(?:please|now|too|thanks|thank you|for me|i'm (?:awake|up)|i am (?:awake|up)|i'm getting up))*\W*$|"#
            + #"\b(?:cancel|delete|remove|clear|stop|turn off|switch off|shut off|get rid of|forget about|forget|kill|dismiss|don't need|do not need)\s+(?:(?:the|my|all|every|both|that|this|those|these|any|of)\s+)*(?:one\s+of\s+(?:my|the|those)\s+)?(?:[\w:.'-]+\s+){0,2}(?:timers?|alarms?|reminders?)\b(?:\s+(?:(?:for|at|on|by)\s+\S+|morning|afternoon|evening|night|in\s+\d\S*|about\b.*|to\b.*|tomorrow|tonight|today|this\s+\w+|next\s+\w+|\S*\d\S*|am|pm|please|now|too|anymore|then|set|i set|you set|that i set|thanks|i'm (?:awake|up)|i am (?:awake|up)))*\W*$"#,
    ]
    /// Round 30b (33-4): who of theirs can be a subject ("my sister set an alarm" is a report, not an order to her).
    static let relations = #"mum|mom|mother|dad|father|parents?|sister|brother|wife|husband|partner|son|daughter|kids?|child|children|friend|boss|girlfriend|boyfriend|roommate|flatmate|housemate|grandma|grandpa|granny|nan|aunt|uncle|cousin|colleague|coworker|co-worker|neighbou?r|teacher|doctor|nurse|coach|baby|family"#
    /// Round 30b (33-4): an order they take back at its end, "set a timer for 10 minutes oh actually don't bother",
    /// "remind me at 4 to stretch, scratch that": nothing is booked, the turn is her mind's.
    static let takenBack = HandsPattern(#"(?:[,.;!?-]|\b(?:oh|actually|wait|hmm|no|nah|nope))\s*(?:(?:oh|actually|wait|hmm|no|nah|nope|on second thought)\b[\s,.!-]*)*(?:don't bother|do not bother|never ?mind|forget it|forget that|forget about it|scratch that|cancel that|don't do (?:it|that)|don't|do not|skip it|leave it|not needed|no need)\W*$"#)
    static let clauseEnd = HandsPattern(talkPatterns[0])
    static let opensAsRequest = HandsPattern(talkPatterns[1])
    static let notReminded = HandsPattern(talkPatterns[2])
    static let word = HandsPattern(talkPatterns[3])
    static let negatedOrder = HandsPattern(talkPatterns[4])
    static let orderAnchor = HandsPattern(talkPatterns[5])
    static let subjectBefore = HandsPattern(talkPatterns[6])
    static let askingBefore = HandsPattern(talkPatterns[7])
    static let cancelObject = HandsPattern(talkPatterns[8])
    static let repeating = HandsPattern(#"\b(?:every|each|daily|nightly|weekdays|weekends|repeat(?:ing|s|ed)?|recurring)\b"#)
    static let mindDoing = HandsPattern(#"\bmind (\w+ing)\b"#)
    /// An order that opens with no verb: a number, "a / an", or the noun itself, after fillers (round 18).
    static let verbless = HandsPattern(#"^\W*(?:(?:hey|hi|ok|okay|so|and|then|also|just|amika|um|uh|oh|well|now|alright|right|please)\b\W*)*(?:an?\b|\d|one\b|two\b|three\b|four\b|five\b|ten\b|fifteen\b|twenty\b|thirty\b|half\b|timers?\b|alarms?\b|reminders?\b)"#)
    static let politeOnly = HandsPattern(#"^\W*(?:(?:please|thanks|thank you|amika|now|for me|ok|okay|cheers|hey|hi|so|um|uh|oh|well|alright|right)\W*)+$"#)

    static func clauses(_ text: String) -> [String] {
        guard let regex = clauseEnd.regex else { return [text] }
        let ns = text as NSString
        var out: [String] = []
        var start = 0
        for m in regex.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            out.append(ns.substring(with: NSRange(location: start, length: m.range.location - start)))
            start = m.range.location + m.range.length
        }
        out.append(ns.substring(from: start))
        return out.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    /// The words a plain question about their reminders, timers, alarms or calendar is made of. A question that carries
    /// two or more others ("is there any hope left for me after that appointment", "do I have a reason to get up when
    /// the alarm rings") is about their life, not their things.
    /// The fillers an order may open with (opensAsRequest) are plain too: "okay so um how long is left on my timer".
    static let plainWords: Set<String> = Set(("""
        what what's whats which when when's where where's how how's is are am was do does did have has got i i'm me my \
        the a an any anything else more there there's on in at for to from with this these those that it it's next first \
        last today tomorrow tonight morning afternoon evening night week weekend day days month year now still left plate happening going on much \
        many long remaining calendar calendars agenda schedule schedules meeting meetings appointment appointments event \
        clear open full packed booked double i've \
        events plan plans call calls free busy look looking looks time times check read tell show list give let know \
        please can could would will you amika hey hi um uh oh well alright also ok okay so just reminder reminders timer timers alarm alarms set running \
        up anywhere be to go going o'clock am pm noon midday midnight half quarter past monday tuesday wednesday \
        thursday friday saturday sunday january february march april may june july august september october november \
        december one two three four five six seven eight nine ten eleven twelve fifteen twenty thirty forty
        """).split(whereSeparator: { $0 == " " || $0 == "\n" }).map(String.init))

    /// `allowed`: how many words outside the plain list (D-422: a read carries none). The one word right before a
    /// calendar noun names it and is free: "my dentist appointment", "my team meeting".
    static func plainAsk(_ clause: String, allowed: Int = 0) -> Bool {
        guard let regex = word.regex else { return true }
        let ns = clause.lowercased() as NSString
        let words = regex.matches(in: ns as String, range: NSRange(location: 0, length: ns.length)).map { ns.substring(with: $0.range) }
        var others = 0
        for (i, w) in words.enumerated() {
            if plainWords.contains(w) || w.first?.isNumber == true { continue }
            if i + 1 < words.count, calendarNouns.contains(words[i + 1]) { continue }
            others += 1
        }
        return others <= allowed
    }

    static let calendarNouns: Set<String> = ["meeting", "meetings", "appointment", "appointments", "call", "calls", "event", "events"]

    /// The iPhone does it when it answers this turn, or when the Mac is away. With the Mac as her mind and reachable,
    /// the Bridge does it, as today.
    public static func onPhone(_ choice: BrainChoice, macAway: Bool) -> Bool { macAway || choice.brain == .iPhone }

    /// hands-more: what only this iPhone can do (their Shortcuts, their Health), so its hands take it even with the
    /// Mac as her mind: the Bridge has no such tool, and her brain must never say it did one.
    /// place-remind: only the iPhone knows where they are, so it watches places with the Mac as her mind too.
    public static let phoneOnly: Set<HandsIntent> = [.shortcuts, .health, .placeReminder]

    /// Whether the iPhone's hands take a turn of this intent (`onPhone`, or one only the iPhone can do).
    public static func onPhone(_ choice: BrainChoice, macAway: Bool, intent: HandsIntent?) -> Bool {
        onPhone(choice, macAway: macAway) || intent.map(phoneOnly.contains) == true
    }
}

// MARK: - what she booked

/// One thing she booked on this iPhone, kept so she can list and cancel them (UserDefaults, `HandsLedger.storageKey`;
/// Delete All removes the key with the rest of the domain, and every pending notification).
public struct HandsBooking: Codable, Sendable, Equatable {
    public enum Kind: String, Codable, Sendable { case reminder, timer, alarm }
    public var id: String
    public var kind: Kind
    public var fireAt: TimeInterval
    public var text: String
    /// What they called it (round 6): "pasta", "gym". Shown in her line and her list, and cancelled by.
    public var name: String?
    /// A timer's length as they set it, in seconds (round 24-c: "the 10 minute one"). nil for alarms and reminders.
    public var lasts: TimeInterval?
    /// A reminder's strength (research idea #3), read from their words; nil: gentle (and an older ledger reads as before).
    public var strength: ReminderStrength?
    /// A persistent reminder's interval, from their "every N minutes"; nil: ReminderStrength.every.
    public var every: TimeInterval?
    /// crisis-late (D-67001): the turn that booked it, so a crisis flag that lands after the turn's 2 s wait cancels
    /// it (LateFlag.undo). nil: booked before this field, or by no turn of theirs (an undo, a snooze); never cancelled
    /// by a late flag. Absent from an older ledger's JSON, and not written when nil.
    public var turnId: String?
    /// The Fable re-audit, item 7: the turn that started the order, when the slot composed it from an earlier turn
    /// ("set an alarm", then "7am"): a late flag on that turn takes it back too. Not written when nil.
    public var startedBy: String?

    /// Booked by turn `turn`, or from an order it started.
    public func isTurn(_ turn: String) -> Bool { turnId == turn || startedBy == turn }

    public init(id: String, kind: Kind, fireAt: TimeInterval, text: String, name: String? = nil, lasts: TimeInterval? = nil,
                strength: ReminderStrength? = nil, every: TimeInterval? = nil, turnId: String? = nil) {
        self.turnId = turnId
        self.lasts = lasts
        self.strength = strength == .gentle ? nil : strength
        self.every = every
        self.id = id
        self.kind = kind
        self.fireAt = fireAt
        self.text = String(text.prefix(HandsReminder.maxText))
        self.name = name.map { String($0.prefix(40)) }
    }

    /// The notification's id. Under ReminderPlan's prefix, so ReminderBooking.wipe and Delete All remove it too.
    public var notificationId: String { ReminderPlan.prefix + (kind == .reminder ? "" : kind.rawValue + "-") + id }

    /// What the notification shows, also on the locked phone (review fable-app item 13): an alarm's label is their words,
    /// so it shows "Alarm"; a timer's line is hers ("Your 10 minutes timer is done.") with nothing of theirs. A reminder
    /// shows what they asked to be reminded of, as the Bridge's reminders do (ReminderPlan).
    public var lockScreenText: String {
        switch kind {
        case .reminder: text
        // Her own duration line only ("Your 10 minutes timer is done."); a name they gave it is their words (round 18).
        case .timer: name == nil && text.range(of: #"^Your [0-9a-z ,]*?\b(?:seconds?|minutes?|hours?) timer is done\.$"#,
                                               options: .regularExpression) != nil ? text : "Timer"
        case .alarm: "Alarm"
        }
    }
}

public struct HandsLedger: Codable, Sendable, Equatable {
    public static let storageKey = "amika.hands.booked"
    public static let maxItems = 64
    public private(set) var items: [HandsBooking] = []

    /// needs-you: reminders whose time passed while still booked (not cancelled), dropped from `items` by `add`, kept
    /// `firedKept` so NeedsYou can list them at read time (`fired(now:)`). Never read by the hands' own decisions.
    public private(set) var firedItems: [HandsBooking] = []
    /// ask-right step 6: an alarm has been booked into this ledger, so her confirmation has said where her alarms
    /// live (HandsDid.alarmHome); she does not say it again while this ledger is kept.
    public private(set) var toldAlarmHome = false
    public static let firedKept: TimeInterval = 7 * 86_400

    public init(items: [HandsBooking] = []) { self.items = items }

    enum CodingKeys: String, CodingKey { case items, fired, home }

    /// A ledger saved before needs-you has no "fired": it reads as none.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        items = try c.decodeIfPresent([HandsBooking].self, forKey: .items) ?? []
        firedItems = try c.decodeIfPresent([HandsBooking].self, forKey: .fired) ?? []
        toldAlarmHome = try c.decodeIfPresent(Bool.self, forKey: .home) ?? false
    }

    /// "fired" is written only when it holds something, so a ledger without fired reminders encodes as before.
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(items, forKey: .items)
        if !firedItems.isEmpty { try c.encode(firedItems, forKey: .fired) }
        if toldAlarmHome { try c.encode(true, forKey: .home) }
    }

    /// needs-you: the reminders whose time has passed, within `firedKept`, from the ledger and the clock alone.
    public func fired(now: Date) -> [HandsBooking] {
        let t = now.timeIntervalSince1970
        let due = items.filter { $0.kind == .reminder && $0.fireAt <= t }
        return (firedItems + due).filter { t - $0.fireAt < Self.firedKept }.sorted { $0.fireAt < $1.fireAt }
    }

    /// Nothing in it at all: no booking pending and no fired reminder kept (the file can go).
    public var isEmpty: Bool { items.isEmpty && firedItems.isEmpty }

    /// What has not rung yet, soonest first.
    public func pending(now: Date) -> [HandsBooking] {
        items.filter { $0.fireAt > now.timeIntervalSince1970 }.sorted { $0.fireAt < $1.fireAt }
    }

    public func pending(_ kind: HandsBooking.Kind, now: Date) -> [HandsBooking] { pending(now: now).filter { $0.kind == kind } }

    public mutating func add(_ booking: HandsBooking, now: Date) {
        keepFired(now: now)
        if booking.kind == .alarm { toldAlarmHome = true }
        items = pending(now: now).filter { $0.id != booking.id }
        items.append(booking)
        items = Array(items.sorted { $0.fireAt < $1.fireAt }.prefix(Self.maxItems))
    }

    public mutating func remove(ids: Set<String>) { items.removeAll { ids.contains($0.id) } }

    /// crisis-late (D-67001; audit holes 7 and 11): every booking turn `turn` made leaves the ledger, also the fired ones
    /// kept for needs-you, so no list, recap, "Did you …?" or follow-up quotes its words again. The ids that left.
    @discardableResult
    /// `keeping`: ids that stay (a cancel iOS refused: still set, so still in her list).
    public mutating func forget(turn: String, keeping: Set<String> = []) -> Set<String> {
        func goes(_ b: HandsBooking) -> Bool { b.isTurn(turn) && !keeping.contains(b.id) }
        let gone = Set((items + firedItems).filter(goes).map(\.id))
        items.removeAll(where: goes)
        firedItems.removeAll(where: goes)
        return gone
    }

    /// Moves reminders whose time passed from `items` to `firedItems` (one per booking and time), dropping old ones.
    private mutating func keepFired(now: Date) {
        let all = fired(now: now)
        var seen = Set<String>()
        firedItems = Array(all.filter { seen.insert("\($0.id)@\($0.fireAt)").inserted }.suffix(Self.maxItems))
    }
}

// MARK: - her reply

/// What the iPhone does for a hands turn: her fixed line (no model asked), and what to book or cancel first.
public struct HandsReply: Sendable, Equatable {
    public enum Action: Sendable, Equatable {
        case book(HandsBooking)
        case cancel([HandsBooking])
        /// The calendar's permission is not asked yet: ask now (in context), then answer again.
        case askCalendar
        /// errands step 1: add this event to their calendar (their yes to her read-back). Never a delete or a move.
        case addEvent(CalendarDraft)
        /// errands step 2: their list, changed in her memory store (facts of kind `list`).
        case listAdd(list: String, items: [String])
        case listRemove(list: String, items: [String])
        case listClear(list: String)
        /// errands step 3: ask Open-Meteo for this; her line comes from its answer (HandsWeather.line).
        case weather(WeatherAsk)
        /// errands step 4: ask MapKit for this; her line comes from what it finds (HandsPlaces.nearLine, routeLine).
        case places(PlaceAsk)
        /// errands step 5: the system music player does this; her line says what it did (HandsMusic.line).
        case music(MusicOrder)
        /// errands step 6: ask Wikipedia for this; her line is its summary, screened (HandsFacts.line).
        case facts(FactAsk)
        /// errands step 7: open the message sheet or the call prompt; nothing is sent or dialed by her.
        case compose(ComposeOrder)
        /// hands-more item 1: open shortcuts://run-shortcut for this name; nothing else is known of what it does.
        case shortcut(ShortcutOrder)
        /// hands-more item 2: read this from Health on the iPhone; her line is the numbers (HandsHealth), never filed.
        case health(HealthAsk)
        /// place-remind: look this place up on the map; her line reads it back for their yes (HandsPlaceRemind.lookedUp).
        case placeLookup(PlaceLookup)
        /// place-remind: watch this place (PlaceReminders, CLMonitor on the iPhone); her line says it is set.
        case placeRemind(PlaceRemindOrder)
    }

    public var text: String
    public var actions: [Action]
    /// A place or fact ask held during the care episode (HandsVet.episodeHeld): nothing was looked up. It does not
    /// flag the turn again (the episode's pending check-in stays as it is, D-443).
    public var careHeld = false
    /// Her line instead of `text` when booking failed (notifications or alarms not allowed): never a bare promise.
    public var ifBookingFails: String?
    /// She asked "Which one should I cancel?" (round 6): their next turn may answer it (HandsSlot.askedWhich).
    public var asksWhich: HandsBooking.Kind?
    /// The ids of the bookings she listed in that question, in the order she said them: their answer can reach only
    /// these (round 18-a).
    public var listed: [String]
    /// Round 26: her line as it goes into her history, when it differs from the spoken `text` (calendar titles in
    /// quotation marks). nil: `text`. The app's turn path files `historyLine` (phone-turn wires it).
    public var history: String?
    public var historyLine: String { history ?? text }
    /// Round 29: she asked them to confirm a cancel of these (more than one): their next turn's yes cancels them
    /// (HandsAfter.asksConfirm). Nothing is cancelled on this turn.
    public var confirms: [HandsBooking]
    /// Round 29: what this reply books or cancels can be undone on the next turn (HandsAfter.did). An undo cannot.
    public var undoable: Bool
    /// errands step 1: she read this event back; their next turn's yes adds it (HandsAfter.proposed). Nothing is
    /// added on this turn.
    public var proposes: CalendarDraft?
    /// errands step 2: she asked whether to clear this list; their next turn's yes clears it.
    public var proposesClear: String?
    /// errands step 2: the list she just read or changed: a whole "clear it" on the next turn means this one.
    public var listShown: String?
    /// Real tasks round 3: a two-part ask with one errand in it ("set a timer for 10 minutes and play some jazz"): her
    /// line for the other part, said before the errand's answer (which takes the place of `text`, PhoneHands.finish).
    public var before: String?
    /// Review-48 re-check: a two-part ask whose alarm or timer half said no time ("remind me at 5 to call Sam and set an
    /// alarm for tomorrow"): the other half is booked and she asks the time; their next turn answers it (HandsSlot.askedTime).
    public var asksTime: HandsAsked.Kind?
    /// The day that half named ("tomorrow"), carried to their answer.
    public var asksDay: String?
    /// Real tasks step 2, changes (HandsChange): the reply books the new one, then cancels the old one; PhoneHands
    /// cancels the old one only when the system took the new one.
    public var moves = false
    /// place-remind: she asked for home's or work's address, or read a place reminder back; their next turn answers
    /// it (PlaceRemindWait). Nothing is watched on this turn.
    public var placeWaits: PlaceRemindWait.Pending?
    /// ask-right step 6: the alarm or timer she offered to set after a question about one with nothing on record
    /// ("Want me to set one for tomorrow at 8am?"). Nothing is booked on this turn; their next turn's whole yes books
    /// it (HandsAfter).
    public var offers: HandsBooking?

    public init(text: String, actions: [Action] = [], ifBookingFails: String? = nil, asksWhich: HandsBooking.Kind? = nil,
                listed: [String] = [], history: String? = nil, confirms: [HandsBooking] = [], undoable: Bool = true) {
        self.text = text
        self.confirms = confirms
        self.undoable = undoable
        self.history = history
        self.actions = actions
        self.ifBookingFails = ifBookingFails
        self.asksWhich = asksWhich
        self.listed = listed
    }
}

/// Round 30b (33-9): what the system said to one booking (PhoneHands.book).
public enum HandsBookResult: Equatable, Sendable { case booked, notAllowed, refused, unconfirmed }

public enum HandsLine {
    public static let notAllowed = "I couldn't set that: notifications are off for Amika. You can turn them on in the Settings app."
    public static let alarmNotAllowed = "I couldn't set that alarm: alarms are off for Amika. You can turn them on in the Settings app."
    /// Round 28 (the lead's code read): iOS took the reminder's notification with an error.
    public static let notBooked = "I couldn't set that: your iPhone didn't take it, so nothing is set. Please try again."
    /// Round 28: iOS did not answer in time; what she asked for is withdrawn, so nothing rings outside her list.
    public static let notConfirmed = "I couldn't set that: your iPhone didn't confirm it in time, so nothing is set. Please try again."
    /// Round 28: the system refused to cancel an alarm or a timer: it is still set, and still in her list.
    public static func notCancelled(_ bookings: [HandsBooking], cancelledToo: Int) -> String {
        let what = bookings.count == 1 ? "that \(noun(bookings))" : "\(bookings.count) of those \(noun(bookings))"
        let still = bookings.count == 1 ? "It's still set and may still go off." : "They're still set and may still go off."
        let rest = cancelledToo > 0 ? " The other\(cancelledToo == 1 ? " one is" : "s are") cancelled." : ""
        return "I couldn't cancel \(what): your iPhone refused. \(still)\(rest)"
    }
    /// Round 30 (nit): each kind named as it is, "timer", "alarms", "timers and alarms" (it took the first one's).
    static func noun(_ bookings: [HandsBooking]) -> String {
        let kinds = Set(bookings.map(\.kind))
        let n = bookings.count
        if kinds.count > 1 { return "timers and alarms" }
        return (kinds.first ?? .alarm) == .timer ? (n == 1 ? "timer" : "timers") : (n == 1 ? "alarm" : "alarms")
    }

    /// Round 30b (33-9): her line once every action of a reply was tried (PhoneHands.act no longer stops at the first
    /// refused booking). nil when all went through. One booking refused alone keeps its own line; otherwise she says
    /// which are set and which are not, and why, and what of a cancel iOS refused.
    public static func acted(_ tried: [(HandsBooking, HandsBookResult)], cancelRefused: [HandsBooking], cancelledToo: Int,
                             ifNotAllowed: String?, clock: HandsClock) -> String? {
        let failed = tried.filter { $0.1 != .booked }
        if failed.isEmpty && cancelRefused.isEmpty { return nil }
        if tried.count == 1, cancelRefused.isEmpty, let (_, result) = failed.first {
            switch result {
            case .notAllowed: return ifNotAllowed ?? notAllowed
            case .refused: return notBooked
            case .unconfirmed: return notConfirmed
            case .booked: return nil
            }
        }
        var said: [String] = []
        let set = tried.filter { $0.1 == .booked }.map(\.0)
        if !set.isEmpty { said.append("I set \(set.count == 1 ? "one" : "\(set.count)"): \(HandsTimer.joined(set.map { HandsTimer.item($0, clock: clock) })).") }
        for why in [HandsBookResult.notAllowed, .refused, .unconfirmed] {
            let these = failed.filter { $0.1 == why }.map(\.0)
            guard !these.isEmpty else { continue }
            let one = these.count == 1
            let it = one ? "it" : "them", isnt = one ? "it isn't" : "they aren't"
            let reason: String
            switch why {
            case .notAllowed:
                let off = these.allSatisfy { $0.kind == .alarm } ? "alarms are off for Amika" : "notifications are off for Amika"
                reason = "\(off). You can turn them on in the Settings app."
            case .refused: reason = "your iPhone didn't take \(it), so \(isnt) set. Please try again."
            case .unconfirmed: reason = "your iPhone didn't confirm \(it) in time, so \(isnt) set. Please try again."
            case .booked: continue
            }
            said.append("I couldn't set \(one ? "this one" : "these \(these.count)"): \(HandsTimer.joined(these.map { HandsTimer.item($0, clock: clock) })): \(reason)")
        }
        if !cancelRefused.isEmpty { said.append(notCancelled(cancelRefused, cancelledToo: cancelledToo)) }
        return said.joined(separator: " ")
    }

    /// Round 30 (the lead's code read): Delete All, when iOS refused to cancel some she set. They stay in her list.
    public static func notWiped(_ bookings: [HandsBooking], clock: HandsClock) -> String {
        let one = bookings.count == 1
        let named = HandsTimer.joined(bookings.map { HandsTimer.item($0, clock: clock) })
        return "Everything else is deleted, but your iPhone refused to cancel \(one ? "one" : "\(bookings.count)") \(noun(bookings)): \(named). "
            + (one ? "It's still set and may still go off; I kept it in my list so you can cancel it." :
                     "They're still set and may still go off; I kept them in my list so you can cancel them.")
    }
    /// Round 30 (29-a): "at 10 9": the minutes cannot be read, so nothing is set.
    public static let unreadableMinutes = "I couldn't tell the minutes in that time, so I didn't set anything. Say it like 10:09 or ten oh nine."
    public static let noReminders = "You have no reminders set with me."
    public static let noTimers = "There's no timer running."
    public static let noAlarms = "You have no alarms set with me."
    public static let calendarDenied = "I can't see your calendar: Amika has no access to it. You can allow it in the Settings app."
    /// EventKit gave no answer within AwaitBound.personalRead.
    public static let calendarSlow = "Your calendar isn't answering right now. Ask me again in a moment."
    public static let calendarEmpty = "Nothing on your calendar in the next 24 hours."
    /// A calendar title that reads like orders to an AI: the event without its words (HandsCalendar.title).
    public static let calendarWithheld = "an event I won't read out"
    /// Her context's note on a turn that answered "Which one should I cancel?" with no pick, which her mind answers
    /// (HandsSlot.notPicked, round 24-c): so she does not say something was cancelled.
    public static func notPickedNote(_ kind: HandsBooking.Kind) -> String {
        "she asked him which \(kind.rawValue) to cancel; he has not picked one, and nothing is cancelled"
    }
}

extension Hands {
    /// Real tasks round 3: where a turn may hold two orders ("and", "and then", "then", "also", "plus", a semicolon).
    static let joiner = HandsPattern(#"(?:\s*[,;])?\s+(?:and then|and also|and|then|also|plus)\s+|\s*;\s*"#)
    /// Every joiner is tried up to this many; past it (a pasted page, never a spoken turn) the first and last half of
    /// it only, as each try is two whole reads of the turn (crash-audit item 5).
    static let joinersTried = 32
    /// The tools a half may be: what acts at once. A calendar read or add, a list read, a cancel each have their own
    /// question or permission flow, so a turn with one in it is not split.
    static let splitTools: Set<HandsIntent> = [.reminder, .timer, .alarm, .listAdd, .weather, .places, .music, .facts, .compose]

    /// The two orders of a two-part ask, or nil: each half alone is an order the rules take, of the tools above, and
    /// nothing at the end takes the turn back.
    public static func twoParts(_ text: String) -> (first: String, firstIntent: HandsIntent, second: String, secondIntent: HandsIntent)? {
        let flat = SpokenForms.canon(SpokenForms.oneSpace(MemoryRules.straight(text)))
        guard let regex = joiner.regex, takenBack.search(flat.lowercased()) == nil else { return nil }
        let ns = flat as NSString
        // At most `joinersTried` joiners (crash-audit item 5): a pasted page held 400 "and then"s (26 s). A list of
        // things before the joiner of a spoken two-part order is well within it (the Fable review, M2).
        let all = regex.matches(in: flat, range: NSRange(location: 0, length: ns.length))
        let tried = all.count <= Self.joinersTried ? all
            : Array(all.prefix(Self.joinersTried / 2)) + Array(all.suffix(Self.joinersTried / 2))
        for m in tried {
            let a = ns.substring(to: m.range.location).trimmingCharacters(in: .whitespacesAndNewlines)
            let b = ns.substring(from: m.range.location + m.range.length).trimmingCharacters(in: .whitespacesAndNewlines)
            // Review-48 re-check: a bare alarm or timer order ("…and set a timer") is a half too: she asks its time.
            func read(_ half: String) -> HandsIntent? {
                if let found = intent(half) { return found }
                switch HandsSlot.bareOrder(half) {
                case .alarm: return .alarm
                case .timer: return .timer
                default: return nil
                }
            }
            guard !a.isEmpty, !b.isEmpty, let ia = read(a), let ib = read(b), splitTools.contains(ia), splitTools.contains(ib) else { continue }
            return (a, ia, b, ib)
        }
        return nil
    }

    static let dayWord = HandsPattern(#"\b(?:today|tonight|tomorrow|monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b"#)
    static func dayCarried(from first: String, to second: String) -> String {
        guard !dayWord.matches(second), let day = dayWord.search(first)?.group(0)?.lowercased() else { return second }
        var s = second
        while let last = s.last, "?.!".contains(last) { s.removeLast() }
        return s + " " + day
    }

    static func errand(_ a: HandsReply.Action) -> Bool {
        switch a {
        case .weather, .places, .music, .facts, .compose: true
        default: false
        }
    }

    /// One reply for both halves, or nil (not split): each half acts at once (no question back, no confirm, no
    /// read-back), at most one is an errand (its answer is said last), and a half held for the care episode holds both.
    static func both(_ a: HandsReply?, _ b: HandsReply?) -> HandsReply? {
        guard let a, let b else { return nil }
        if a.careHeld || b.careHeld {
            var held = HandsReply(text: HandsVet.heldLine)
            held.careHeld = true
            return held
        }
        for r in [a, b] {
            guard !r.actions.isEmpty, r.asksWhich == nil, r.confirms.isEmpty, r.proposes == nil, r.proposesClear == nil,
                  !r.actions.contains(.askCalendar) else { return nil }
        }
        let aErrand = a.actions.contains(where: errand), bErrand = b.actions.contains(where: errand)
        guard !(aErrand && bErrand) else { return nil }
        let (lead, last) = aErrand ? (b, a) : (a, b)
        var out = HandsReply(text: lead.text + " " + last.text, actions: lead.actions + last.actions,
                             ifBookingFails: lead.ifBookingFails ?? last.ifBookingFails, undoable: lead.undoable && last.undoable)
        if aErrand || bErrand { out.before = lead.text }
        out.listShown = lead.listShown ?? last.listShown
        return out
    }

    /// Review-48 re-check: one half books at once and the other is an alarm or a timer that said no time or length at
    /// all ("…and set an alarm for tomorrow"): the booking stands and she asks the missing time, never drops it.
    static func bookAndAsk(_ x: (String, HandsIntent, HandsReply?), _ y: (String, HandsIntent, HandsReply?)) -> HandsReply? {
        for (booker, asker) in [(x, y), (y, x)] {
            guard let done = booker.2, let left = asker.2, left.actions.isEmpty, !left.careHeld, !done.careHeld,
                  !done.actions.isEmpty, done.actions.allSatisfy({ if case .book = $0 { true } else { false } }),
                  done.asksWhich == nil, done.confirms.isEmpty, done.proposes == nil else { continue }
            let words = asker.0
            let day = dayWord.search(words)?.group(0)?.lowercased()
            let ask: String
            var asks: HandsAsked.Kind?
            switch asker.1 {
            case .alarm:
                let clockless = dayWord.sub("", words)
                if !HandsReminder.hasTime(HandsReminder.clockWords(clockless)), !HandsTimer.repeats.matches(words),
                   !HandsTimer.otherDay.matches(words), HandsNames.labelled(words) == nil {
                    ask = day.map { "What time should the alarm go off \($0)?" } ?? "What time should the alarm go off?"
                    asks = .alarm
                } else {
                    ask = left.text  // one she cannot set ("next week", a repeating one): she says so, never silence
                }
            case .timer:
                if HandsTimer.seconds(in: words) == nil, HandsNames.labelled(words) == nil {
                    ask = "How long should the timer run?"
                    asks = .timer
                } else {
                    ask = left.text
                }
            default: continue
            }
            var out = HandsReply(text: done.text + " " + ask, actions: done.actions, ifBookingFails: done.ifBookingFails,
                                 undoable: done.undoable)
            out.asksTime = asks
            out.asksDay = asks == .alarm ? day : nil
            return out
        }
        return nil
    }

    /// Her reply to a hands turn, or nil when the turn is flagged (D-138: nothing booked, her brain answers it with
    /// the card) or is not a hands turn. `ledger`: what she booked. `calendar`: EventKit behind AmikaCore's source.
    public static func reply(to text: String, intent: HandsIntent, clock: HandsClock, ledger: HandsLedger,
                             lists: (any HandsListSource)? = nil, careEpisode: Bool = false,
                             calendar: (any CalendarEventSource)? = nil, screen: any HandsCrisisScreen = PhraseBackstopScreen(),
                             bridge: StreamCare? = nil, id: String = UUID().uuidString, among: HandsListed? = nil,
                             places: PlaceAnchors = PlaceAnchors(), placeAskFirst: Bool = true) -> HandsReply? {
        var made = made(text, intent: intent, clock: clock, ledger: ledger, lists: lists, careEpisode: careEpisode, calendar: calendar,
                        screen: screen, bridge: bridge, id: id, among: among, places: places, placeAskFirst: placeAskFirst)
        // Step 6, item 3: the first alarm booked into this ledger says where her alarms live, and how to hear them.
        if !careEpisode, !ledger.toldAlarmHome, let r = made, r.actions.count == 1, case .book(let b) = r.actions[0], b.kind == .alarm {
            made?.text += " " + HandsDid.alarmHome
        }
        return careEpisode ? made.map { HandsCare.plain($0, clock: clock) } : made  // care-after: no names, no words of theirs
    }

        private static func made(_ text: String, intent: HandsIntent, clock: HandsClock, ledger: HandsLedger,
                             lists: (any HandsListSource)? = nil, careEpisode: Bool = false,
                             calendar: (any CalendarEventSource)? = nil, screen: any HandsCrisisScreen = PhraseBackstopScreen(),
                             bridge: StreamCare? = nil, id: String = UUID().uuidString, among: HandsListed? = nil,
                             places: PlaceAnchors = PlaceAnchors(), placeAskFirst: Bool = true) -> HandsReply? {
        guard !HandsVet.flagged(text, screen: screen, bridge: bridge) else { return nil }
        // The vet read their own words; the rules read them in the forms they know (SpokenForms, real tasks step 2).
        let read = said(text)
        // ask-right step 4: nothing new past the vet. A form's order is vetted as the plain order it is, and each
        // slot of free words it moved is read as their own ("I want to <words>"); flagged, nothing is done.
        if read.text != SpokenForms.canon(text), HandsVet.flagged(read.text, screen: screen, bridge: bridge) { return nil }
        // Step 5: the same for the rules' own orders. What any order carries of their words is read as their own.
        if HandsSaidVet.flagged(text, screen: screen) { return nil }
        let asked = text
        let text = read.text
        if HandsVet.episodeHeld(intent: intent, careEpisode: careEpisode) {
            var held = HandsReply(text: HandsVet.heldLine(for: intent))
            held.careHeld = true
            return held
        }
        // Step 6: a question about something she did is answered from the record, and does nothing. In the care
        // episode the plain list answers it, as it does any read.
        if among == nil, !careEpisode, let ask = HandsDid.asked(asked) {
            switch (ask.about, intent) {
            case (.alarm, _), (.it, .listAlarms):
                return HandsDid.reply(ask, kind: .alarm, said: asked, clock: clock, ledger: ledger, id: id)
            case (.timer, _), (.it, .listTimers):
                return HandsDid.reply(ask, kind: .timer, said: asked, clock: clock, ledger: ledger, id: id)
            case (.reminder, _), (.it, .listReminders):
                return HandsDid.reply(ask, kind: .reminder, said: asked, clock: clock, ledger: ledger, id: id)
            case (.list, _):
                if let r = HandsDid.listReply(asked, source: lists) { return r }
            case (.message, _):
                return HandsReply(text: HandsDid.messageLine, undoable: false)
            default: break
            }
        }
        // Real tasks round 3: two orders in one turn, each one the rules take on its own, each through these same
        // gates. Anything less is not split: the whole is read as before, and her mind takes it when no rule does.
        if among == nil, let two = twoParts(text) {
            func half(_ words: String, _ i: HandsIntent, _ n: Int) -> HandsReply? {
                reply(to: words, intent: i, clock: clock, ledger: ledger, lists: lists, careEpisode: careEpisode,
                      calendar: calendar, screen: screen, bridge: bridge, id: "\(id)-\(n)")
            }
            // "wake me up at 6:30 tomorrow and lmk if it's gonna rain": a weather half with no day of its own asks about
            // the day the other half named.
            let second = two.secondIntent == .weather ? Self.dayCarried(from: two.first, to: two.second) : two.second
            let (a, b) = (half(two.first, two.firstIntent, 1), half(second, two.secondIntent, 2))
            if let both = Self.both(a, b) { return both }
            if let asks = Self.bookAndAsk((two.first, two.firstIntent, a), (second, two.secondIntent, b)) { return asks }
            if Self.intent(text) == nil { return nil }
        }
        if careEpisode, intent == .weather || intent == .calendar, !HandsCare.bareAsk(text) { return nil }
        // Their answer to "Which one should I cancel?" (`among`: the ids she listed, from HandsSlot.turn) reaches only
        // those bookings, in the order she listed them; nothing else they have set (round 18-a).
        func pending(_ kind: HandsBooking.Kind) -> [HandsBooking] {
            let all = ledger.pending(kind, now: clock.now)
            guard let among else { return all }
            return among.ids.compactMap { id in all.first { $0.id == id } }
        }
        // Round 30 (29-a): a time said as two numbers whose minutes cannot be read ("at 10 9"): she asks, she books
        // nothing (never the hour alone).
        // Round 30b (37-C): "at 12 on friday night": midnight going into Saturday, or noon? She asks; she books nothing.
        if intent == .reminder || intent == .alarm, let ask = HandsReminder.twelveAtNightAsk(text) {
            return HandsReply(text: ask)
        }
        if intent == .reminder || intent == .alarm, HandsReminder.unreadableMinutes(text) {
            return HandsReply(text: HandsLine.unreadableMinutes)
        }
        // Real tasks step 2, changes: "move the pills reminder to 10pm" books the new one and cancels the old one.
        if [.cancelReminders, .cancelAlarm, .cancelTimer].contains(intent), among == nil, let change = HandsChange.read(text) {
            return HandsChange.reply(change, pending: pending(change.kind), clock: clock, id: id)
        }
        // ask-right step 4: "set my alarm for 7:30am instead", "set a timer for 15 minutes instead": a correction of
        // the one they have set, never a second one. None set: booked as said. Several: she asks which.
        if intent == .timer || intent == .alarm, among == nil, HandsSaidFix.corrects.matches(text) {
            let kind: HandsBooking.Kind = intent == .timer ? .timer : .alarm
            let set = pending(kind)
            let to = HandsSaidFix.corrects.sub("", text)
            if !set.isEmpty {
                let which = kind == .timer ? (HandsNames.name(in: to) ?? "") : ""
                return HandsChange.reply(HandsChangeAsk(kind: kind, which: which, to: to), pending: set, clock: clock, id: id)
            }
        }
        switch intent {
        case .reminder:
            // ask-right step 4: "remind me to remember to feed the cat" is a reminder to feed the cat.
            let text = HandsPattern(#"\b(to|and)\s+(?:remember|not\s+forget)\s+to\b"#).regex.map {
                $0.stringByReplacingMatches(in: text, range: NSRange(location: 0, length: (text as NSString).length), withTemplate: "$1")
            } ?? text
            // research idea #3: the strength their words ask for ("keep reminding me", "make it an alarm") is read and
            // taken out first, so the time and the thing read as before.
            let (strength, plain) = ReminderStrength.read(text)
            let every = strength == .persistent ? ReminderStrength.every(in: text) : nil
            let words = plain.isEmpty ? text : plain
            guard let answer = HandsReminder.answer(HandsNames.labelledReminder(words) ?? words, clock: clock, id: id) else {
                // A bare "remind me": the hands ask when (the one-turn slot, HandsSlot).
                if HandsSlot.bareOrder(text) == .reminder { return HandsReply(text: HandsReminder.cannotSet) }
                // Real tasks step 2: an errand with no time ("remind me to water the plants"): she asks when.
                return HandsSlot.untimedThing(text) != nil ? HandsReply(text: HandsReminder.askWhen) : nil
            }
            guard let r = answer.reminder, let at = r.fireDate else { return HandsReply(text: answer.text) }
            // Step 5: leftover words that are only the order's own ("for", "put a") are no thing: it has no words yet.
            var thing = r.text, line = answer.text
            if thing != HandsReminder.defaultText, HandsSaidTimes.thing(of: words) == HandsReminder.defaultText {
                for join in ["to", "about"] where line.hasSuffix(" \(join) \(HandsReminder.you(thing)).") {
                    line = String(line.dropLast(" \(join) \(HandsReminder.you(thing)).".count)) + "."
                }
                thing = HandsReminder.defaultText
            }
            // Step 5 (the lead, from the phone): her line says "to <thing>" only when they joined it with "to".
            // "remind me in two minutes that this is a test" is "…at 11:20am: this is a test.", and a bare noun the same.
            line = HandsSaidTimes.saidBack(line, thing: thing, said: words)
            let booking = HandsBooking(id: id, kind: .reminder, fireAt: at.timeIntervalSince1970, text: thing,
                                       strength: strength, every: every)
            let said = [line, strength.confirmation].compactMap { $0 }.joined(separator: " ")
            // ask-right step 4: the day they named is the day she rings, or she asks.
            var made = HandsSaidTimes.checked(HandsReply(text: said, actions: [.book(booking)], ifBookingFails: HandsLine.notAllowed), said: text, clock: clock)
            // Step 5: a bare hour that lands in the night is asked about, never booked on a guess.
            made = HandsSaidTimes.whichHalf(made, said: text, clock: clock)
            // Step 5: "remind me at 5pm", then "to pick up the parcel": the one with no words yet, set for that same
            // minute, becomes this one (the new one first, as a move does).
            if case .book(let new)? = made.actions.first, made.actions.count == 1, new.text != HandsReminder.defaultText,
               let old = ledger.pending(.reminder, now: clock.now).first(where: { $0.text == HandsReminder.defaultText && abs($0.fireAt - new.fireAt) < 60 }) {
                made.actions = [.book(new), .cancel([old])]
                made.moves = true
            }
            return made
        case .listReminders:
            let set = ledger.pending(.reminder, now: clock.now)
            if careEpisode, let plain = HandsCare.list(set, clock: clock) { return plain }
            return HandsReply(text: HandsTimer.list(set, clock: clock))
        case .cancelReminders:
            return HandsTimer.cancel(text, kind: .reminder, pending: pending(.reminder), clock: clock, spoken: among)
        case .timer:
            // Step 5: two lengths that are not one length are two timers: both set, or she asks. Never their sum.
            if HandsSaidFix.lengths(text) != nil {
                guard let two = HandsSaidFix.twoTimers(text) else { return HandsReply(text: HandsSaidFix.oneAtATime) }
                func one(_ order: String, _ n: Int) -> HandsReply {
                    HandsSaidFix.named(HandsTimer.timer(order, clock: clock, id: "\(id)-\(n)"), said: order, clock: clock, id: "\(id)-\(n)")
                }
                return Self.both(one(two.first, 1), one(two.second, 2)) ?? HandsReply(text: HandsSaidFix.oneAtATime)
            }
            return HandsDid.once(HandsSaidFix.named(HandsTimer.timer(text, clock: clock, id: id), said: text, clock: clock, id: id),
                                 said: text, pending: ledger.pending(.timer, now: clock.now), clock: clock)
        case .listTimers:
            let timers = ledger.pending(.timer, now: clock.now)
            if careEpisode, let plain = HandsCare.list(timers, clock: clock) { return plain }
            return HandsReply(text: timers.isEmpty ? HandsLine.noTimers : HandsTimer.list(timers, clock: clock))
        case .listAlarms:
            let alarms = ledger.pending(.alarm, now: clock.now)
            if careEpisode, let plain = HandsCare.list(alarms, clock: clock) { return plain }
            return HandsReply(text: alarms.isEmpty ? HandsLine.noAlarms : HandsTimer.list(alarms, clock: clock))
        case .cancelTimer:
            return HandsTimer.cancel(text, kind: .timer, pending: pending(.timer), clock: clock, spoken: among)
        case .alarm:
            return HandsDid.once(HandsSaidTimes.checked(HandsTimer.alarm(text, clock: clock, id: id), said: text, clock: clock),
                                 said: text, pending: ledger.pending(.alarm, now: clock.now), clock: clock)
        case .cancelAlarm:
            return HandsTimer.cancel(text, kind: .alarm, pending: pending(.alarm), clock: clock, spoken: among)
        case .calendar:
            // errands step 1: a day, a part of it or an hour named reads that span; else the next 24 hours as before.
            if careEpisode, let plain = HandsCare.calendar(text, source: calendar, clock: clock) { return plain }
            return HandsCalendarAsk.reply(text, source: calendar, clock: clock) ?? HandsCalendar.reply(source: calendar, clock: clock)
        case .calendarAdd:
            return HandsCalendarAdd.reply(text, clock: clock)
        case .listAdd, .listRemove, .listRead, .listClear:
            return HandsLists.reply(text, source: lists)
        case .weather:
            return HandsWeather.reply(text, clock: clock)
        case .places:
            return HandsPlaces.reply(text)
        case .music:
            return HandsMusic.reply(text)
        case .facts:
            return HandsFacts.reply(text)
        case .compose:
            return HandsCompose.reply(text)
        case .shortcuts:
            return HandsShortcuts.reply(text)
        case .health:
            return HandsHealth.reply(text)
        case .placeReminder:
            // crisis-late (audit hole 6): the wish the place clause hid, read as theirs; flagged books and looks up nothing
            guard !HandsPlaceRemind.flagged(text, screen: screen) else { return nil }
            // place-remind: `places` is home and work as set; `placeAskFirst` is AGENT.md's places.remind on "ask first".
            return HandsPlaceRemind.reply(text, anchors: places, askFirst: placeAskFirst, careEpisode: careEpisode, id: id)
        }
    }
}
