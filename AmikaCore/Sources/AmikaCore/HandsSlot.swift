import Foundation

// D-422, round 3: a bare order ("set a timer", "set an alarm", "remind me") is a clear order with nothing yet to book.
// It still reaches her hands, which ask for what is missing ("Tell me how long, like 10 minutes."), and the one-turn
// slot lets a duration or a time on the next turn, within 2 minutes, book it. The slot holds the kind asked for and
// when, never their words; anything else they say, Delete All (PhoneHands.wipe), or a turn the crisis screening flags
// empties it. The turn that books goes through the same vet as any other (Hands.reply).

/// What the hands asked for on the last turn: the kind and when. No words of theirs.
public struct HandsAsked: Sendable, Equatable {
    /// A bare order's missing time, or (round 6) which of their alarms, timers or reminders to cancel.
    public enum Kind: String, Sendable, Equatable { case timer, alarm, reminder, cancelTimer, cancelAlarm, cancelReminder }
    public let kind: Kind
    /// When she first asked: a re-ask does not move it (round 22), so the slot never outlives 2 minutes from there.
    public let at: Date
    /// For "Which one should I cancel?": the ids of the bookings she listed (round 18-a). Ids, never their words.
    public var among: [String] = []
    /// She has asked again once already (round 22): she asks again at most once per question.
    public var askedAgain = false
    /// Round 26: their answer picked nothing and went to her mind; the question waits one more turn (inside the same 2
    /// minutes), and on that turn only a whole selection or "never mind" acts. Kept once only.
    public var kept = false
    /// Real tasks step 2: for "remind me to water the plants" with no time, what to remind them of, so the time on the
    /// next turn ("at 5pm") books it. Their words, deliberately (a change to D-26809's "never their words", whose reason
    /// is routing): held in memory for the slot's 2 minutes at most and emptied with it, never stored or sent.
    public var thing: String? = nil
    /// How long the slot waits for their answer.
    public static let lasts: TimeInterval = 120
}

/// The bookings she listed when she asked "Which one should I cancel?", in her order (round 18-a), and whether she may
/// ask once more (round 22). Ids, never their words.
public struct HandsListed: Sendable, Equatable, ExpressibleByArrayLiteral {
    public let ids: [String]
    public let mayAskAgain: Bool
    /// Round 26: the question was kept a turn after an answer that picked nothing: only a whole selection or "never
    /// mind" acts; anything else is her mind's, with no question back.
    public let onlyPick: Bool
    public init(ids: [String], mayAskAgain: Bool = true, onlyPick: Bool = false) {
        self.ids = ids
        self.mayAskAgain = mayAskAgain && !onlyPick
        self.onlyPick = onlyPick
    }
    public init(arrayLiteral ids: String...) { self.init(ids: ids) }
}

/// Real tasks round 2: she read their calendar for a day; their next turn may move the day or the part of it ("and
/// tomorrow", "just the morning", "sorry I meant Friday"). The day word she read (one of a closed set) and when; no
/// words of theirs. One turn and 2 minutes, as the slot.
public struct HandsCalendarFollow: Sendable, Equatable {
    public let day: String?
    public let at: Date
    public var begun = 0
    /// Real tasks round 8: a weather read's kind (a closed set), when the read was the weather: "and friday",
    /// "tomorrow I mean" asks the same for that day.
    public var weather: WeatherAsk.Kind?
    /// Real tasks step 2, lists: the list their last turn added to ("add eggs to the shopping list"), for "oh and
    /// cheese too", "and also tomato sauce": one more thing for the same list.
    public var list: String?
    /// Real tasks step 2, calendar: an add she could not book for want of a day and a time ("add dentist to my
    /// calendar"): the next turn's day and time ("Friday at 3pm") completes it.
    public var addOrder: String?
    /// Real tasks step 2, errand follow-ups: the place she looked up ("how long to get there", "what about the train
    /// station"), the fact ("when was it written", "how about brazil") and whether the turn was music ("go back one").
    public var place: PlaceAsk?
    public var factTopic: String?
    public var factSaid: String?
    public var music = false
    /// ask-right step 4: who a message with no words yet is for ("text Omar"); the next turn is its words.
    public var composeTo: String?
    /// ask-right step 4: the kind she just booked, for "make it 15 minutes", "change it to 7:30am": a change of it.
    public var booked: HandsBooking.Kind?
    /// ask-right step 5: the reminder order with a time and no thing she just booked ("remind me at 5pm"); a next turn
    /// that goes on with "to …" is its thing.
    public var wordless: String?
    /// ask-right step 5: the reminder order whose bare hour she asked about ("6 in the morning or 6 in the evening?");
    /// a next turn that is only the half ("evening", "6pm") completes it. Their words, held as `thing` is: in memory
    /// for the slot's 2 minutes at most, never stored or sent.
    public var halfOrder: String?
    /// ask-right step 6: the kind she just booked or was just asked about, for a next turn that asks about "it"
    /// ("did you do it", "is it set", "show me where it is").
    public var didKind: HandsBooking.Kind?
}

public struct HandsSlot: Sendable, Equatable {
    public private(set) var asked: HandsAsked?
    /// Turns begun since the hands asked (`began`): the answer is the very next turn, whichever path took the turns
    /// between (round 4: a turn the Mac's path takes never reaches `turn`).
    public private(set) var begun = 0
    /// The question their last turn answered, until she asks again (round 22: at most once, timed from the first).
    public private(set) var answered: HandsAsked?
    /// Round 24-c: this turn was their answer to "Which one should I cancel?", it picked nothing, and her mind answers
    /// it: what she asked about, for her context's note (HandsLine.notPickedNote). nil on every other turn.
    public private(set) var notPicked: HandsBooking.Kind?
    /// Real tasks round 2: the calendar read their last turn got, for a follow-up that moves its day or part.
    public private(set) var calendarFollow: HandsCalendarFollow?

    public init() {}

    /// The hands' reading of this turn, and the slot for the next one. Every turn passes here: what is not the answer
    /// the slot waits for empties it. `text`: what to give Hands.reply (for an answer, the order it completes).
    /// `among`: on the turn after "Which one should I cancel?", what she listed; Hands.reply must get it, so the
    /// answer reaches only those (round 18-a), and it reads the turn as an answer only when the whole of it is one
    /// (D-434). A question, or an order for anything else, is not an answer: it goes its own way. nil otherwise.
    /// `timeZone`: theirs, for the one reading here that turns on the hour of the day (a bare hour in the night).
    public mutating func turn(_ said: String, now: Date, timeZone: TimeZone = .current) -> (intent: HandsIntent, text: String, among: HandsListed?)? {
        let follow = calendarFollow.flatMap { now.timeIntervalSince($0.at) <= HandsAsked.lasts && now >= $0.at && $0.begun <= 1 ? $0 : nil }
        calendarFollow = nil
        var read = readTurn(said, now: now)
        if read == nil, asked == nil, let follow, follow.weather == nil, let order = Self.calendarFollowUp(said, day: follow.day),
           Hands.intent(order) == .calendar {
            read = (.calendar, order, nil)
        }
        if read == nil, asked == nil, let kind = follow?.weather, let order = Self.weatherFollowUp(said, kind: kind),
           Hands.intent(order) == .weather {
            read = (.weather, order, nil)
        }
        if read == nil, asked == nil, let name = follow?.list, let order = Self.listFollowUp(said, list: name),
           Hands.intent(order) == .listAdd {
            read = (.listAdd, order, nil)
        }
        // An add waiting on its day and time takes "Friday at 3pm", which alone would be a calendar read.
        if read == nil || read?.intent == .calendar, asked == nil, let order = follow?.addOrder, let whole = Self.addFollowUp(said, order: order, now: now) {
            read = (.calendarAdd, whole, nil)
        }
        if read == nil, asked == nil, let follow, let order = Self.errandFollowUp(said, follow: follow) { read = order }
        // ask-right step 4: the words of the message she asked about, and a correction of what she just booked.
        if read == nil, asked == nil, let to = follow?.composeTo, let order = HandsCompose.withWords(said, to: to), Hands.intent(order) == .compose {
            read = (.compose, order, nil)
        }
        if read == nil, asked == nil, let order = follow?.wordless, Self.goesOn.matches(said) {
            let whole = order + " " + said.trimmingCharacters(in: .whitespacesAndNewlines)
            if Hands.intent(whole) == .reminder, HandsSaidTimes.thing(of: whole) != HandsReminder.defaultText { read = (.reminder, whole, nil) }
        }
        // (alone, "evening" or "in the morning" would be a calendar read)
        if read == nil || read?.intent == .calendar, asked == nil, let order = follow?.halfOrder, let whole = HandsSaidTimes.withHalf(order, answer: said), Hands.intent(whole) == .reminder {
            read = (.reminder, whole, nil)
        }
        if read == nil, asked == nil, let kind = follow?.booked, let order = Self.changeFollowUp(said, kind: kind), let intent = Hands.intent(order) {
            read = (intent, order, nil)
        }
        // Step 6: "did you do it", "is it set", "where is it" on the turn after a booking or a question about one.
        if read == nil, asked == nil, let kind = follow?.didKind, HandsDid.asked(said)?.about == .it {
            read = (HandsDid.intent(kind), said, nil)
        }
        if let r = read {
            switch r.intent {
            case .places:
                if case .ask(let a)? = HandsPlaces.read(r.text) { calendarFollow = HandsCalendarFollow(day: nil, at: now, place: a) }
            case .facts:
                if let a = HandsFacts.ask(r.text) {
                    calendarFollow = HandsCalendarFollow(day: nil, at: now, factTopic: a.topic, factSaid: Self.flat(r.text))
                }
            case .music: calendarFollow = HandsCalendarFollow(day: nil, at: now, music: true)
            default: break
            }
        }
        if let r = read, r.intent == .calendarAdd,
           HandsCalendarAdd.reply(r.text, clock: HandsClock(now: now, timeZone: .current))?.text == HandsCalendarAdd.needsDayAndTime {
            calendarFollow = HandsCalendarFollow(day: nil, at: now, addOrder: r.text)
        }
        if let r = read, r.intent == .listAdd, case .add(_, let name?)? = HandsLists.order(r.text) ?? HandsLists.order(Hands.said(r.text).text) {
            calendarFollow = HandsCalendarFollow(day: nil, at: now, list: name)
        }
        if let r = read, r.intent == .compose, let o = HandsCompose.order(Hands.said(r.text).text), o.kind == .message, o.body == nil {
            calendarFollow = HandsCalendarFollow(day: nil, at: now, composeTo: o.to)
        }
        if let r = read, r.intent == .reminder, Self.bareOrder(r.text) != .reminder, HandsSaidTimes.thing(of: r.text) == HandsReminder.defaultText {
            calendarFollow = HandsCalendarFollow(day: nil, at: now, wordless: Self.flat(r.text))
        }
        if let r = read, r.intent == .reminder, let bare = HandsSaidTimes.bareHour(r.text),
           Hands.reply(to: r.text, intent: .reminder, clock: HandsClock(now: now, timeZone: timeZone), ledger: HandsLedger(), id: "half")?.text == HandsSaidTimes.halfQuestion(bare.shown) {
            var f = calendarFollow ?? HandsCalendarFollow(day: nil, at: now)
            f.halfOrder = r.text
            calendarFollow = f
        }
        if let r = read, r.intent == .timer || r.intent == .alarm {
            calendarFollow = HandsCalendarFollow(day: nil, at: now, booked: r.intent == .timer ? .timer : .alarm)
        }
        if let r = read {
            let kind: HandsBooking.Kind? = switch r.intent {
            case .timer: .timer
            case .alarm: .alarm
            case .reminder: .reminder
            case .listTimers: HandsDid.asked(r.text) != nil ? .timer : nil
            case .listAlarms: HandsDid.asked(r.text) != nil ? .alarm : nil
            case .listReminders: HandsDid.asked(r.text) != nil ? .reminder : nil
            default: nil
            }
            if let kind {
                var f = calendarFollow ?? HandsCalendarFollow(day: nil, at: now)
                f.didKind = kind
                calendarFollow = f
            }
        }
        if let r = read, r.intent == .calendar {
            calendarFollow = HandsCalendarFollow(day: HandsCalendarAsk.day.search(SpokenForms.canon(r.text))?.group(0)?.lowercased(), at: now)
        }
        if let r = read, r.intent == .weather, let kind = HandsWeather.kind(r.text, clock: HandsClock(now: now, timeZone: .current)) {
            calendarFollow = HandsCalendarFollow(day: nil, at: now, weather: kind)
        }
        return read
    }

    mutating func readTurn(_ said: String, now: Date) -> (intent: HandsIntent, text: String, among: HandsListed?)? {
        let waiting = asked.flatMap { now.timeIntervalSince($0.at) <= HandsAsked.lasts && now >= $0.at && begun <= 1 ? $0 : nil }
        asked = nil
        begun = 0
        answered = nil
        notPicked = nil
        if let waiting, let cancel = Self.cancels(waiting.kind) {
            // Real tasks round 4: while she waits on "which one", a general question ("how far is the moon from
            // earth") is talk for her mind, as round 24's set has it, not a new order.
            let intent = Hands.intent(said).flatMap { $0 == .facts && HandsFacts.isGeneral(said) ? nil : $0 }
            if !HandsCancelParse.isQuestion(said), intent == nil || intent == cancel {
                answered = waiting
                return (cancel, said, HandsListed(ids: waiting.among, mayAskAgain: !waiting.askedAgain, onlyPick: waiting.kept))
            }
            if intent == nil {
                notPicked = Self.booked(waiting.kind)
                keep(waiting)
            }
            return intent.map { ($0, said, nil) }
        }
        if let waiting, let order = Self.answer(said, to: waiting.kind, thing: waiting.thing), let intent = Hands.intent(order) {
            return (intent, order, nil)
        }
        // Real tasks round 3: two orders in one turn go to the hands as one (Hands.reply splits them).
        if let two = Hands.twoParts(said) { return (Hands.intent(said) ?? two.firstIntent, said, nil) }
        if let intent = Hands.intent(said) { return (intent, said, nil) }
        if let thing = Self.untimedThing(said) {
            asked = HandsAsked(kind: .reminder, at: now, thing: thing)
            return (.reminder, said, nil)
        }
        guard let kind = Self.bareOrder(said) else { return nil }
        asked = HandsAsked(kind: kind, at: now)
        switch kind {
        case .timer: return (.timer, said, nil)
        case .alarm: return (.alarm, said, nil)
        case .reminder: return (.reminder, said, nil)
        case .cancelTimer, .cancelAlarm, .cancelReminder: return nil
        }
    }

    static func booked(_ kind: HandsAsked.Kind) -> HandsBooking.Kind {
        switch kind {
        case .timer, .cancelTimer: .timer
        case .alarm, .cancelAlarm: .alarm
        case .reminder, .cancelReminder: .reminder
        }
    }

    static func cancels(_ kind: HandsAsked.Kind) -> HandsIntent? {
        switch kind {
        case .cancelTimer: return .cancelTimer
        case .cancelAlarm: return .cancelAlarm
        case .cancelReminder: return .cancelReminders
        case .timer, .alarm, .reminder: return nil
        }
    }

    /// She asked "Which one should I cancel?" (HandsReply.asksWhich): their next turn may name it ("the Tuesday one",
    /// "both", "the gym one"); "never mind" or anything else empties the slot and cancels nothing.
    /// `among`: the ids of the bookings she listed (HandsReply.listed); their answer reaches only those. With none
    /// listed, nothing waits.
    public mutating func askedWhich(_ kind: HandsBooking.Kind, among: [String], now: Date) {
        guard !among.isEmpty else { return }
        let k: HandsAsked.Kind
        switch kind {
        case .timer: k = .cancelTimer
        case .alarm: k = .cancelAlarm
        case .reminder: k = .cancelReminder
        }
        // Asked again about what their last turn answered: once only, timed from her first question (round 22).
        if let last = answered, last.kind == k, Set(among).isSubset(of: Set(last.among)) {
            answered = nil
            guard !last.askedAgain else { return }
            asked = HandsAsked(kind: k, at: last.at, among: among, askedAgain: true)
        } else {
            asked = HandsAsked(kind: k, at: now, among: among)
        }
        answered = nil
        begun = 0
    }

    /// Review-48 re-check: she booked one half of a two-part ask and asked the other's time (HandsReply.asksTime); their
    /// next turn, inside the same 2 minutes, may answer it. `day`: the day that half named ("tomorrow"), not their words.
    public mutating func askedTime(_ kind: HandsAsked.Kind, day: String?, now: Date) {
        guard kind == .alarm || kind == .timer else { return }
        asked = HandsAsked(kind: kind, at: now, thing: kind == .alarm ? day : nil)
        answered = nil
        begun = 0
    }

    /// The turn booked nothing because it was flagged, or the Mac does it, or Delete All: nothing waits. `keep`: the
    /// hands declined the turn and it was not flagged (PhoneHands passes `care == nil`): when it was their answer to "Which
    /// one should I cancel?" and her mind takes it (nothing picked), the question waits one more turn (round 26).
    public mutating func forget(keep: Bool = false) {
        calendarFollow = nil
        let last = answered
        asked = nil
        answered = nil
        begun = 0
        if let last {
            notPicked = Self.booked(last.kind)
            if keep { self.keep(last) }
        }
    }

    /// Round 26: keep the question she asked for one more turn, timed from her first question, once only.
    mutating func keep(_ question: HandsAsked) {
        guard !question.kept, !question.among.isEmpty else { return }
        var kept = question
        kept.kept = true
        asked = kept
        begun = 0
    }

    /// Round 29 (talk-flow): her question waits for their next words ("Which one should I cancel?", or "For how long?").
    /// Called after the turn began and before PhoneHands.line reads it.
    public func awaitsAnswer(now: Date) -> Bool {
        guard let asked else { return false }
        return now.timeIntervalSince(asked.at) <= HandsAsked.lasts && now >= asked.at && begun <= 1
    }

    /// A turn begins, whichever path will answer it (the app calls this at every turn's entry): the slot lives for one
    /// turn only. The first turn after the hands asked may be the answer; any turn after that finds it empty.
    public mutating func began() {
        // What the last turn answered, and its note, belong to that turn only.
        answered = nil
        notPicked = nil
        if let follow = calendarFollow {
            if follow.begun >= 1 { calendarFollow = nil } else { calendarFollow?.begun += 1 }
        }
        guard asked != nil else { return }
        if begun >= 1 { forget() } else { begun += 1 }
    }

    static let patterns: [String] = [
        // The whole of what they said is the order, with nothing to book: "set a timer", "could you set an alarm
        // please", "remind me", "wake me up".
        #"^\W*(?:(?:hey|ok|okay|so|amika|please|can you|could you|would you|will you|just)\b\W*)*"#
            + #"(?:(?:(?:set|start|make|put on|give me)\s+(?:a|an|me a|my|the)|i\s+(?:need|want|would like)\s+(?:a|an)|i'd\s+like\s+(?:a|an))\s+(timer|alarm|reminder)|(?:(?:a|an)\s+)?(timer|alarm)(?=\s+please\W*$)|(remind) me|(wake) me(?: up)?)"#
            + #"(?:\s+(?:please|for me))*\W*$"#,
        // Their answer is only a time or a duration: "10 minutes", "for half an hour", "7am", "tomorrow at 6:30".
        #"^\W*(?:(?:ok|okay|um|uh|so|make it|let's say|for|at|in|on|by|about|please|thanks|a|an|half|and|hours?|hrs?|minutes?|mins?|seconds?|secs?|noon|midnight|midday|tomorrow|tonight|today|this|next|morning|afternoon|evening|monday|tuesday|wednesday|thursday|friday|saturday|sunday|a\.?m\.?|p\.?m\.?|o'?clock|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|thirteen|fourteen|fifteen|sixteen|seventeen|eighteen|nineteen|twenty|thirty|forty|forty-five|fifty|quarter|past|to|of|oh|\d[\w:.]*)\b\W*)+$"#,
    ]
    static let bare = HandsPattern(patterns[0])
    /// Real tasks step 2: a whole reminder order for an errand with no time ("remind me to water the plants"): she asks
    /// when. Only an errand verb opens it, so "remind me to breathe", "remind me to go easy on myself" stay her mind's.
    static let untimed = HandsPattern(
        #"^\W*(?:(?:hey|ok|okay|so|amika|please|can you|could you|would you|will you|just)\b\W*)*remind me\s+(to\s+"#
        + #"(?:call|ring|phone|text|email|e-mail|message|send|buy|get|grab|pick up|pay|book|water|feed|take out|defrost|"#
        + #"charge|post|mail|order|renew|return|clean|wash|move|collect|drop off|sign|submit|print|pack|schedule|fill|"#
        + #"top up|walk the dog|bring|empty|iron|cancel|reply to|email back|text back|call back)\b[^.?!,;]*?"#
        // ask-right step 5: any errand of a verb and its thing ("to take the bins out"), never a state or a feeling
        // ("to be kind", "to breathe", "to stay calm") and never one word alone.
        + #"|to\s+(?!be\b|feel\b|stay\b|keep\b|stop\b|breathe\b|relax\b|smile\b|live\b|love\b|think\b|remember\b|trust\b|believe\b|laugh\b|enjoy\b|have\b|ask\b|tell\b|thank\b|say\b|slow\b|calm\b|chill\b|go\b|let\b|try\b|look\b|listen\b|talk\b|care\b|worry\b|give\b|forgive\b|appreciate\b|count\b|hate\b|like\b|want\b|need\b|know\b|do\b|get\s+(?:over|a\s+life)|take\s+(?:care|it\s+easy|a\s+breath|my\s+time))[a-z]+\s+(?:the|my|our|a|an|some|out|up|in|off|[A-Z])[^.?!,;]*?)\s*(?:please)?\W*$"#)
    /// Real tasks round 2: after a calendar read, a turn that is only a day, a part of it or an hour, after "and",
    /// "what about", "sorry I meant", "just".
    static let followLead = HandsPattern(#"^\W*(?:(?:and|ok|okay|so|sorry|oh|um|uh|no|actually|wait|hmm|i mean|i meant|what about|how about|then|just|only|what's on|whats on|anything|and for)\b\W*)*"#)
    static let onlySpan = HandsPattern(#"^(?:(?:the|this|next|on|in|for|at|today|tonight|tomorrow|monday|tuesday|wednesday|thursday|friday|saturday|sunday|morning|afternoon|evening|night|weekend|noon|\d{1,2}(?::\d{2})?\s*(?:am|pm|a\.m\.|p\.m\.)?)\b\W*)+$"#)

    /// The calendar read a follow-up asks for, or nil: "and tomorrow" is tomorrow; "just the morning" is the morning
    /// of the day she read.
    static func calendarFollowUp(_ said: String, day: String?) -> String? {
        let flat = SpokenForms.canon(MemoryRules.straight(said)).trimmingCharacters(in: .whitespacesAndNewlines)
        let rest = followLead.sub("", flat).trimmingCharacters(in: .whitespacesAndNewlines)
        // A day or a part of it: a clock time alone ("7am") may be an answer to something else she asked.
        guard !rest.isEmpty, onlySpan.matches(rest), HandsCalendarAsk.day.matches(rest) || HandsCalendarAsk.part.matches(rest) else { return nil }
        if HandsCalendarAsk.day.matches(rest) { return "what's on my calendar \(rest)" }
        return "what's on my calendar \(day.map { $0 + " " } ?? "")\(rest)"
    }

    static let changeIt = HandsPattern(#"^\W*(?:(?:no|sorry|actually|wait|oh|um|oops|ok|okay|hmm)\b\W*)*(?:(?:(?:can|could)\s+you\s+)?(?:make|change|move|set|push|switch)\s+(?:it|that)\s+(?:to\s+|for\s+)?|i\s+meant\s+)(.{1,40}?)(?:\s+instead)?(?:\s+please)?\W*$"#)
    /// "no make it 15 minutes", "change it to 7:30am", right after she booked a timer or an alarm: a change of it.
    static func changeFollowUp(_ said: String, kind: HandsBooking.Kind) -> String? {
        let flat = SpokenForms.canon(MemoryRules.straight(said)).trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard let to = changeIt.search(flat)?.group(1) else { return nil }
        let order = "change the \(kind.rawValue) to \(to)"
        return HandsChange.read(order) != nil ? order : nil
    }

    static let followTail = HandsPattern(#"\W*(?:\b(?:i mean|i meant|then|instead|please)\b\W*)+$"#)

    /// Real tasks round 8: the weather ask a follow-up moves to another day ("and friday", "tomorrow I mean"), or nil.
    static func weatherFollowUp(_ said: String, kind: WeatherAsk.Kind) -> String? {
        let flat = SpokenForms.canon(MemoryRules.straight(said)).trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let rest = followTail.sub("", followLead.sub("", flat)).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !rest.isEmpty, onlySpan.matches(rest), HandsCalendarAsk.day.matches(rest) || HandsCalendarAsk.part.matches(rest) else { return nil }
        return HandsWeather.asked(kind) + " " + rest
    }

    /// Real tasks step 2, lists: one more thing for the list they just added to, or nil. It opens with "and / also /
    /// plus" or ends with "too / as well", and is only a thing: up to three plain words, none an order or "that's it".
    static let listMore = HandsPattern(#"^[a-z]+(?:\s+[a-z]+){0,2}$"#)
    static let moreLeads: Set<String> = ["oh", "um", "uh", "ok", "okay", "and", "also", "plus"]
    static let notMore: Set<String> = ["it", "that", "thats it", "that's it", "thanks", "thank you", "nothing", "nothing else", "done",
                                       "ok", "okay", "yes", "no", "yeah", "nope", "all", "thats all", "everything", "me", "you", "then",
                                       "so", "what", "why", "how", "who", "when", "where", "never mind", "nevermind", "bye", "cool", "great",
                                       "perfect", "nice", "good", "please", "sorry"]
    static func flat(_ said: String) -> String {
        var s = SpokenForms.canon(MemoryRules.straight(said)).trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        while let last = s.last, "?.!".contains(last) { s.removeLast() }
        return s
    }

    static let placeAgain = HandsPattern(#"^(?:and\s+|so\s+|ok\s+)?(?:how\s+(?:long|far)(?:\s+(?:is\s+it|will\s+it\s+take|does\s+it\s+take|would\s+it\s+take))?(?:\s+to\s+(?:get|drive|walk)\s+there|\s+to\s+get\s+there)?|how\s+do\s+i\s+get\s+there|(?:give\s+me\s+|get\s+me\s+)?directions(?:\s+there)?|take\s+me\s+there|how\s+far(?:\s+away)?\s+is\s+it)(?:\s+(?:from\s+here|please))?$"#)
    static let otherOne = HandsPattern(#"^(?:and\s+|ok\s+|so\s+)?(?:what\s+about|how\s+about|and)\s+(.{2,40})$"#)
    static let pronoun = HandsPattern(#"\b(it|that|they|them)\b"#)
    static let factQuestion = HandsPattern(#"^(?:and\s+)?(?:what|how|when|where|who|why|which)\b"#)
    static let musicBack = HandsPattern(#"^(?:and\s+|ok\s+|oh\s+)?(?:go\s+back(?:\s+one)?|back\s+one|previous(?:\s+(?:one|song|track))?|play\s+the\s+last\s+one(?:\s+again)?)$"#)
    static let musicNext = HandsPattern(#"^(?:and\s+|ok\s+|oh\s+)?(?:skip(?:\s+(?:it|this|this\s+one|that))?|next(?:\s+(?:one|song|track))?)$"#)

    /// The "what about …" words name a thing, not a turn of talk ("how about you", "and how are you").
    static func notAThing(_ what: String) -> Bool {
        let talk: Set<String> = ["you", "your", "yours", "me", "i", "i'm", "im", "how", "what", "are", "is", "we", "us", "it",
                                 "that", "this", "them", "they", "he", "she", "him", "her", "my", "yourself", "now", "then", "so"]
        return !what.split(separator: " ").contains { talk.contains(String($0)) }
    }

    /// Real tasks step 2: a follow-up to the errand their last turn asked for, as the whole order, or nil. Only when
    /// the order it makes is one the hands read as that errand.
    static func errandFollowUp(_ said: String, follow: HandsCalendarFollow) -> (intent: HandsIntent, text: String, among: HandsListed?)? {
        let s = flat(said)
        func ask(_ order: String, _ intent: HandsIntent) -> (intent: HandsIntent, text: String, among: HandsListed?)? {
            Hands.intent(order) == intent ? (intent, order, nil) : nil
        }
        func the(_ what: String) -> String { what.hasPrefix("the ") ? what : "the " + what }
        if let place = follow.place {
            if placeAgain.matches(s) { return ask("how long to \(the(place.what))", .places) }
            if let m = otherOne.search(s), let what = m.group(1), notAThing(what) {
                return ask(place.kind == .route ? "how long to \(what)" : "find \(what) near me", .places)
            }
        }
        if let topic = follow.factTopic, let asked = follow.factSaid {
            if factQuestion.matches(s), let m = pronoun.search(s), let it = m.group(1),
               let order = Optional(s.replacingOccurrences(of: #"\b"# + it + #"\b"#, with: topic, options: .regularExpression)),
               HandsFacts.ask(order) != nil {
                return ask(order, .facts)
            }
            if let m = otherOne.search(s), let what = m.group(1), notAThing(what), let of = topic.range(of: " of ", options: .backwards) {
                let next = String(topic[..<of.upperBound]) + what
                return ask(asked.replacingOccurrences(of: topic.lowercased(), with: next), .facts)
            }
        }
        if follow.music {
            if musicBack.matches(s) { return ask("go back to the previous song", .music) }
            if musicNext.matches(s) { return ask("skip this song", .music) }
        }
        return nil
    }

    /// Real tasks step 2, calendar: their add with the day and time said on this turn, or nil. Only a day and a time.
    static func addFollowUp(_ said: String, order: String, now: Date) -> String? {
        let flat = SpokenForms.canon(MemoryRules.straight(said)).trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let rest = HandsReminder.clockWords(followTail.sub("", followLead.sub("", flat))).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !rest.isEmpty, onlySpan.matches(rest) else { return nil }
        let whole = order + " " + rest
        guard Hands.intent(whole) == .calendarAdd,
              let r = HandsCalendarAdd.reply(whole, clock: HandsClock(now: now, timeZone: .current)), r.proposes != nil else { return nil }
        return whole
    }

    static func listFollowUp(_ said: String, list: String) -> String? {
        let flat = SpokenForms.canon(MemoryRules.straight(said)).trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard Hands.intent(flat) == nil else { return nil }
        var w = flat.split(whereSeparator: { !$0.isLetter && $0 != "'" }).map(String.init)
        var more = false
        while let f = w.first, w.count > 1, moreLeads.contains(f) {
            if ["and", "also", "plus"].contains(f) { more = true }
            w.removeFirst()
        }
        // Step 5: "and add cat food": the verb said again is no part of the thing.
        if w.count > 1, ["add", "put", "get"].contains(w[0]) { w.removeFirst(); more = true }
        if w.count > 1, ["too", "also"].contains(w.last!) { w.removeLast(); more = true }
        else if w.count > 2, w.suffix(2) == ["as", "well"] { w.removeLast(2); more = true }
        let item = w.joined(separator: " ")
        guard more, listMore.matches(item), !notMore.contains(item), !w.contains(where: { notMore.contains($0) && $0 != "all" }) else {
            return nil
        }
        return "add \(item) to my \(list) list"
    }

    static let fillers = HandsPattern(#"^\W*(?:(?:ok|okay|um|uh|so|make it|let's say|let’s say|about|please)\b\W*)*"#)
    static let bareClock = HandsPattern(#"^(?:\d|half\b|quarter\b|one\b|two\b|three\b|four\b|five\b|six\b|seven\b|eight\b|nine\b|ten\b|eleven\b|twelve\b|noon\b|midnight\b|midday\b)"#)
    static let untimedNot = HandsPattern(#"\b(?:every|whenever|when|after|before|once|if|until|later|soon|sometime|never|not)\b"#)
    static let onlyTime = HandsPattern(patterns[1])

    static var allPatternsCompile: Bool { patterns.allSatisfy(HandsPattern.compiles) && untimed.regex != nil && untimedNot.regex != nil && fillers.regex != nil && bareClock.regex != nil && followLead.regex != nil && onlySpan.regex != nil && followTail.regex != nil && listMore.regex != nil && placeAgain.regex != nil
            && otherOne.regex != nil && pronoun.regex != nil && factQuestion.regex != nil && musicBack.regex != nil && musicNext.regex != nil }

    /// A turn that goes on with a reminder's thing: "to pick up the parcel", "about the rent".
    /// "To be honest…", "about time" and "to me that's…" go on with nothing: talk.
    static let goesOn = HandsPattern(#"^\W*(?:to\s+(?!be\b|me\b|you\b|him\b|her\b|them\b|us\b|think\b)[a-z]+\s+\S|about\s+(?!time\b|right\b|it\b|that\b|to\b)[a-z]+)"#)

    /// What an untimed errand reminder is for ("to water the plants"), or nil.
    static func untimedThing(_ said: String) -> String? {
        let flat = SpokenForms.canon(MemoryRules.straight(said))
        guard let thing = untimed.search(flat)?.group(1), !untimedNot.matches(thing),
              !HandsReminder.hasTime(HandsReminder.clockWords(flat)), Hands.takenBack.search(flat.lowercased()) == nil else { return nil }
        return thing
    }

    static func bareOrder(_ said: String) -> HandsAsked.Kind? {
        let flat = SpokenForms.canon(MemoryRules.straight(said))
        guard let m = bare.search(flat) else { return nil }
        if m.group(3) != nil { return .reminder }
        if m.group(4) != nil { return .alarm }
        switch (m.group(1) ?? m.group(2))?.lowercased() {
        case "timer": return .timer
        case "alarm": return .alarm
        case "reminder": return .reminder
        default: return nil
        }
    }

    /// The order their answer completes, or nil when it is not only a time or a duration. A reminder may also say what
    /// ("to call the bank at 5"), read as "remind me to call the bank at 5".
    static func answer(_ said: String, to kind: HandsAsked.Kind, thing: String? = nil) -> String? {
        let flat = SpokenForms.canon(MemoryRules.straight(said)).trimmingCharacters(in: .whitespacesAndNewlines)
        switch kind {
        case .timer:
            return onlyTime.matches(flat) && HandsTimer.seconds(in: flat) != nil ? "set a timer for \(flat)" : nil
        case .alarm:
            // The answer to the slot, so a spelled-out hour is a clock time: "seven", "at eight".
            // Review-48 re-check: the day the asked half named ("tomorrow"), when their answer names none.
            let order = "set an alarm for \(flat)" + (thing.map { Hands.dayWord.matches(flat) ? "" : " \($0)" } ?? "")
            return onlyTime.matches(flat) && HandsReminder.hasTime(HandsReminder.clockWords(order)) ? order : nil
        case .cancelTimer, .cancelAlarm, .cancelReminder: return nil  // read whole by HandsCancelParse.answer (D-434)
        case .reminder:
            // Books only with a time (rule 1): "at 5 to call the bank", "in 20 minutes"; not "about tonight, it was so bad".
            // After "remind me to water the plants" (no time), a time alone books that thing.
            if let thing, onlyTime.matches(flat) {
                // "uh Thursday at 9am", "half past three": the fillers go, and a bare clock time reads as "at …".
                var when = Self.fillers.sub("", flat)
                if Self.bareClock.matches(when) { when = "at " + when }
                let order = "remind me \(when) \(thing)"
                return HandsReminder.asks(order) ? order : nil
            }
            let order = "remind me \(flat)"
            guard onlyTime.matches(flat) || HandsReminder.toBook.matches(order) else { return nil }
            return HandsReminder.asks(order) ? order : nil
        }
    }
}
