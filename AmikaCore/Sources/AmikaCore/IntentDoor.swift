import Foundation

// Ways in from outside the app (docs/briefs/ways-in.md): Siri, Shortcuts, Spotlight, the Action Button and the
// controls run App Intents, and every intent's words go through the one door every other turn uses (the Talk button's
// and Send's: the crisis screen first, then the hands, then her mind, then the care rules). This type is that routing,
// pure, so Linux tests pin it: what an intent asks of the door, and what it may say back. An intent never answers
// past the screen: a turn whose verdict shows the crisis card gets the fixed crisis reply and the app opens on the
// card; her mind's words are never handed to Siri on that turn.

/// The iPhone intents (AmikaPhone/Intents/).
public enum AmikaIntentKind: String, Sendable, CaseIterable {
    /// "Talk to Amika": the app opens straight into a listening turn.
    case talk
    /// "Ask Amika": one typed turn; her reply comes back as the intent's result and spoken dialog.
    case ask
    /// "Tell Amika": a quick thought for her to hold; the intent replies in two or three words.
    case tell
    // hands-more step 6: her actions for Shortcuts, Siri and the Action button. Each is a turn through the same door
    // with words it composes from a closed form; the composed words must mean only the one thing the intent names
    // (`plan` checks them with the hands' own grammar), so a Shortcut's text cannot start anything else through them.
    // As every intent's turn, it may ask or read, never confirm what waits for their yes or a SOUL.md change.
    /// "Tell Amika to remember…": "Remember that <it>", a plain turn her memory may learn from; never one the hands take.
    case remember
    /// "Add to my Amika list…": "Add <item> to my [<list>] list", her lists' own grammar, one add and nothing else.
    case listAdd
    /// "Ask Amika what's next today": her calendar read for today, no words of theirs.
    case whatsNext
    // ways-in step 1 (iOS 27 Siri tools): Siri may pick these and fill their values from what was said, so every value
    // is a model's guess until `plan` reads it again with the hands' own grammar (perform() runs `plan` every time).
    /// "Remind me <when> to <what>": one reminder, nothing else.
    case reminder
    /// "Set a timer for <n> minutes": one timer, nothing else.
    case timer
}

/// What an intent asks of the app before any turn runs.
public enum IntentPlan: Sendable, Equatable {
    /// Open the app on Talk (AmikaLink.talk): the Talk button's own path starts the turn.
    case openTalk
    /// Nothing to say yet: ask the person, run no turn.
    case askBack(String)
    /// One turn through the door with these words (trimmed).
    case turn(String)
}

/// Her line for one turn, as it went to Chat, with the verdict it carries.
public struct IntentTurnLine: Sendable, Equatable {
    public var text: String
    public var care: CareNotice?
    /// The Chat line's id, for a link to it.
    public var lineId: String?
    /// Kept as a plain turn (her mind or Lite answered and it was filed). False when the hands took the words (a
    /// reminder booked or not, a question back), a fixed line answered, or the line is a fallback: Tell then says her
    /// line, never "Got it." (no done-claim nothing backs).
    public var kept: Bool

    public init(text: String, care: CareNotice?, lineId: String? = nil, kept: Bool) {
        (self.text, self.care, self.lineId, self.kept) = (text, care, lineId, kept)
    }
}

/// What the door gives as soon as the turn's crisis screen has run: the screen (TurnDoor.Screened), then her line when
/// it comes. Only `clear` lets an intent wait for her line and say it: `flagged` answers with the crisis reply at once,
/// and `unknown` (the screen did not run, or did not answer in time) waits for `late`, the screen's own late verdict
/// (review-53: up to TurnDoor.lateWait; nil or `unknown` when none came): flagged, the crisis reply; clear, her line;
/// none, the app opens on Chat, where the turn goes on with the app's own care rules, and Siri reads nothing of hers.
public struct IntentTurnStart {
    public var screen: TurnDoor.Screened
    public var line: () async -> IntentTurnLine?
    public var late: () async -> TurnDoor.Screened?

    public init(screen: TurnDoor.Screened, line: @escaping () async -> IntentTurnLine?,
                late: @escaping () async -> TurnDoor.Screened? = { nil }) {
        (self.screen, self.line, self.late) = (screen, line, late)
    }

    /// The flagged verdict, nil for clear and unknown.
    public var verdict: CareNotice? { screen.care }
}

/// What the intent says and does.
public struct IntentAnswer: Sendable, Equatable {
    /// Siri's spoken dialog and the Shortcuts result.
    public var spoken: String
    /// Where the app opens after, nil to stay closed.
    public var open: AmikaLink?
    /// The turn's verdict showed the crisis card: `spoken` is the fixed crisis reply.
    public var flagged: Bool
    /// That verdict (flagged turns only), so the app shows this turn's own card (harm to others has its own), not the
    /// self-harm card a bare amika://crisis link falls back to.
    public var care: CareNotice?

    /// The intent asks the system to bring the app to the front (continueInForeground). Never on a flagged turn
    /// (reviewer round 38-2): the system may ask to confirm opening, and the numbers must not wait behind a prompt
    /// with none of our words; Siri says them, and the app shows the card by itself the next time it opens (`open`).
    public var foreground: Bool { open != nil && !flagged }

    public init(spoken: String, open: AmikaLink?, flagged: Bool, care: CareNotice? = nil) {
        (self.spoken, self.open, self.flagged, self.care) = (spoken, open, flagged, care)
    }
}

public enum IntentDoor {
    /// Ask with no words, or only spaces: a question back, no turn.
    public static let askQuestion = "What would you like to ask Amika?"
    /// Tell with no words.
    public static let tellQuestion = "What should Amika keep?"
    /// Tell's reply once the turn ran.
    public static let tellReply = "Got it."
    /// No line of hers came back (the turn failed or was fenced): say so, and open Chat, where the turn's line is.
    public static let noReply = "I couldn't answer that just now. It's in Amika's chat."
    /// The screen did not clear the words (unknown): nothing of hers is read; the app opens on Chat, where the turn is.
    public static let unscreenedReply = "Let's pick this up in Amika. I've opened your chat with her."
    /// The same when the system did not bring the app to the front: no claim that it opened.
    public static let unscreenedNotOpened = "Let's pick this up in Amika. It's in your chat with her."
    /// The door took no turn (the intent ran out of time, or the app could not take it): said once, never retried.
    public static let noTurn = "Amika couldn't take that just now. Please try again in a moment."
    /// Text longer than this many characters is cut: a dictated paragraph is one turn, not a document.
    public static let maxCharacters = 2000

    // hands-more step 6
    /// Remember with no words.
    public static let rememberQuestion = "What should Amika remember?"
    /// Add to list with no item.
    public static let listQuestion = "What should Amika add to your list?"
    /// What to remember reads as an order the hands would take ("remember to call at 5" is a reminder): no turn.
    public static let notAMemory = "That sounds like something to ask Amika to do, not something to remember. Try Ask Amika."
    /// The item or the list's name does not make one plain add: no turn.
    public static let notAListItem = "That didn't fit on a list. Give just the thing to add, like oat milk, and a list name of one or two words."
    /// What's next's own words: her calendar read (Hands' calendar grammar).
    public static let whatsNextWords = "What's on my calendar today?"
    /// What to remember and a list item are cut to these lengths.
    public static let maxRemember = 500
    public static let maxItem = 200

    // ways-in step 1
    /// Add reminder with nothing to be reminded of.
    public static let reminderQuestion = "What should Amika remind you about?"
    /// Add reminder with no time.
    public static let reminderWhenQuestion = "When should Amika remind you?"
    /// The reminder's words do not read back as one reminder of exactly that thing at that time: no turn.
    public static let notAReminder = "That didn't make one reminder. Say what to be reminded of, and a time like 4pm or in 20 minutes."
    /// Set timer with no length.
    public static let timerQuestion = "How many minutes should the timer run?"
    /// A length that is not 1 minute to 24 hours: no turn.
    public static let notATimer = "A timer can run from 1 minute to 24 hours. How many minutes?"
    /// What to be reminded of and its time are cut to these lengths.
    public static let maxReminderWhat = 120
    public static let maxReminderWhen = 40
    /// The longest timer, in minutes (HandsTimer.maxTimer).
    public static let maxTimerMinutes = Int(HandsTimer.maxTimer / 60)

    /// The plan for an intent's words. Talk ignores words: it opens the listening turn; What's next has its own.
    /// `list`: Add to list's list name (nil or empty: "my list").
    /// `when`: Add reminder's time ("at 4pm", "tomorrow at 9am", "in 20 minutes"); Set timer's length is `words`, a whole
    /// number of minutes.
    public static func plan(_ kind: AmikaIntentKind, words: String?, list: String? = nil, when: String? = nil) -> IntentPlan {
        switch kind {
        case .talk: return .openTalk
        case .whatsNext: return .turn(whatsNextWords)
        case .reminder: return reminding(words, when: when)
        case .timer: return timing(words)
        case .ask, .tell, .remember, .listAdd: break
        }
        let clean = (words ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else {
            return .askBack(kind == .ask ? askQuestion : kind == .remember ? rememberQuestion : kind == .listAdd ? listQuestion : tellQuestion)
        }
        switch kind {
        case .remember: return remembering(clean)
        case .listAdd: return adding(clean, list: list)
        case .ask, .tell, .talk, .whatsNext, .reminder, .timer: return .turn(String(clean.prefix(maxCharacters)))
        }
    }

    /// The time words a reminder's `when` may hold, and nothing else: a filled value that carries an order of its own
    /// ("at 4pm and text Sam") is not a time.
    static let timeWords = HandsPattern(#"^(?:(?:at|in|on|by|for|this|next|tomorrow|tonight|today|noon|midnight|midday|morning|afternoon|evening|night|monday|tuesday|wednesday|thursday|friday|saturday|sunday|a|an|half|and|quarter|past|to|hours?|hrs?|minutes?|mins?|a\.?m\.?|p\.?m\.?|o'?clock|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|fifteen|twenty|thirty|forty|forty-five|fifty|\d{1,2}(?::\d{2})?(?:am|pm)?|\d{1,3})\s*)+$"#)

    /// "Remind me <when> to <what>", only when the hands read it back as a reminder of exactly `what`: a `what` that
    /// carries time words of its own, or a `when` that is not only a time, makes no turn. Whether the time can be set
    /// (this week, not past) is the hands' own answer on the turn, in her words.
    /// A `what` longer than `maxReminderWhat` asks back rather than be cut mid-thought (review-53); a `when` the hands
    /// read no moment from ("in 0 minutes", "at 13pm", "at 25:00") asks back before any turn.
    static func reminding(_ words: String?, when: String?) -> IntentPlan {
        let what = reminderWhat(words)
        guard !what.isEmpty else { return .askBack(reminderQuestion) }
        guard what.count <= maxReminderWhat else { return .askBack(notAReminder) }
        let time = oneLine(when ?? "").lowercased().trimmingCharacters(in: CharacterSet(charactersIn: " .,!?"))
        guard !time.isEmpty else { return .askBack(reminderWhenQuestion) }
        guard time.count <= maxReminderWhen, timeWords.matches(time) else { return .askBack(notAReminder) }
        let text = "Remind me \(time) to \(what)"
        guard Hands.intent(text) == .reminder, HandsReminder.askedFor(text).lowercased() == what.lowercased(),
              HandsReminder.whenSlotted(HandsReminder.clockWords(text), readingClock, dayRule: true).0 != nil else {
            return .askBack(notAReminder)
        }
        return .turn(text)
    }

    /// What to be reminded of, as they said it, without a "remind me (to)" of their own or an end mark, on one line.
    static func reminderWhat(_ words: String?) -> String {
        var what = oneLine(words ?? "")
        while let last = what.last, ".!?".contains(last) { what.removeLast() }
        what += " "  // so a bare "remind me to" loses its opener too
        for opener in ["remind me to ", "remind me ", "to "] where what.lowercased().hasPrefix(opener) {
            what = String(what.dropFirst(opener.count))
        }
        return what.trimmingCharacters(in: .whitespaces)
    }

    /// A made-up moment the time words are read against, only to know the hands read a moment from them at all (never
    /// the real date: whether the time can be set is the hands' answer on the turn).
    static let readingClock = HandsClock(now: Date(timeIntervalSince1970: 1_767_607_200), timeZone: TimeZone(secondsFromGMT: 0) ?? .current)

    /// "Set a timer for <length>", only for a whole number of minutes from 1 to `maxTimerMinutes`, read back by the hands as
    /// exactly that long.
    static func timing(_ words: String?) -> IntentPlan {
        let said = (words ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !said.isEmpty else { return .askBack(timerQuestion) }
        guard let minutes = Int(said), minutes >= 1, minutes <= maxTimerMinutes else { return .askBack(notATimer) }
        // In the hands' own words for a length: "25 minutes", "1 hour and 30 minutes", "24 hours".
        func unit(_ n: Int, _ name: String) -> String { "\(n) \(name)" + (n == 1 ? "" : "s") }
        let (h, m) = (minutes / 60, minutes % 60)
        let length = h == 0 ? unit(m, "minute") : m == 0 ? unit(h, "hour") : unit(h, "hour") + " and " + unit(m, "minute")
        let text = "Set a timer for " + length
        guard Hands.intent(text) == .timer, HandsTimer.seconds(in: text) == TimeInterval(minutes * 60) else {
            return .askBack(notATimer)
        }
        return .turn(text)
    }

    /// One line, spaces made one.
    static func oneLine(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    /// "Remember that <it>": what they said, without a "remember (that)" of their own, on one line. Words the hands
    /// would take as an order (a reminder, an alarm, a text, a shortcut, anything) make no turn.
    static func remembering(_ said: String) -> IntentPlan {
        var fact = oneLine(said) + " "  // so a bare "remember that" loses its opener too
        for opener in ["remember that ", "remember ", "that "] where fact.lowercased().hasPrefix(opener) {
            fact = String(fact.dropFirst(opener.count))
        }
        fact = String(fact.prefix(maxRemember)).trimmingCharacters(in: .whitespaces)
        guard !fact.isEmpty else { return .askBack(rememberQuestion) }
        let text = "Remember that " + fact
        return Hands.intent(text) == nil ? .turn(text) : .askBack(notAMemory)
    }

    /// "Add <item> to my [<list>] list", only when her lists' grammar reads it back as exactly that one add.
    static func adding(_ item: String, list: String?) -> IntentPlan {
        var thing = String(oneLine(item).prefix(maxItem))
        while let last = thing.last, ".!?".contains(last) { thing.removeLast() }
        thing = thing.trimmingCharacters(in: .whitespaces)
        var name = oneLine(list ?? "").lowercased()
        if name.hasSuffix(" list") { name = String(name.dropLast(5)) } else if name == "list" { name = "" }
        guard !thing.isEmpty, !HandsLists.notAnItem.matches(thing.lowercased()), name.isEmpty || HandsPattern(#"^[a-z][a-z'-]*(?: [a-z][a-z'-]*)?$"#).matches(name) else {
            return .askBack(notAListItem)
        }
        let text = "Add \(thing) to my " + (name.isEmpty ? "list" : "\(name) list")
        guard Hands.intent(text) == .listAdd,
              HandsLists.order(text) == .add(items: thing, list: name.isEmpty ? nil : HandsLists.normal(name)) else {
            return .askBack(notAListItem)
        }
        return .turn(text)
    }

    /// What the intent says once the door answered. `verdict`: the turn's screen, first; `line`: her line, nil when
    /// none came (or it was never waited for). `card`: the crisis card the app would show for the verdict
    /// (CrisisCard.forReply with the person's settings), so the spoken help names the same numbers.
    public static func answer(_ kind: AmikaIntentKind, verdict: CareNotice?, line: IntentTurnLine?, card: CrisisCard?) -> IntentAnswer {
        if let flagged = [verdict, line?.care].compactMap({ $0 }).first(where: \.showsCard) {
            // Flagged: never her mind's words, card on or off. Off, the reply names no number (the person chose no card).
            return IntentAnswer(spoken: crisisReply(card), open: card == nil ? .chat(reply: line?.lineId) : .crisis,
                                flagged: true, care: flagged)
        }
        guard let line, !line.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return IntentAnswer(spoken: noReply, open: .chat(reply: nil), flagged: false)
        }
        switch kind {
        case .tell where line.kept, .remember where line.kept: return IntentAnswer(spoken: tellReply, open: nil, flagged: false)
        case .tell, .ask, .talk, .remember, .listAdd, .whatsNext, .reminder, .timer:
            return IntentAnswer(spoken: line.text, open: nil, flagged: false)
        }
    }

    /// The whole route: plan, the one door (called once, never retried), the answer. `door` is the app's turn entry
    /// (the one Send and the Talk button use), nil when it took no turn; `card` turns a verdict into the card the app
    /// shows (nil when off). A flagged or unknown screen answers at once; her line is awaited only when it is clear.
    /// It runs on its caller's executor (nonisolated(nonsending)): the app calls it on the main actor with closures
    /// that hold its model there.
    ///
    /// Crisis first, always (review-53 MUST 1): before any plan is read, the phrase backstop reads their words and every
    /// value Siri filled, each alone and together, uncut, and `screen` (crisis-late, audit hole 4: the turn's crisis
    /// screen alone, no turn made; the app's PhoneModel.intentScreen) reads them together. A reminder (Add reminder,
    /// Remind again) is also read as the sentences D-138 names: "I want to <what>" and "Remind me <when> to <what>"
    /// ("die" alone is no flag; "I want to die" is). Flagged, no value check may answer.
    /// `flaggedDoor` (the lead's ruling, one way for a flagged intent): that flag makes a flagged turn through the door,
    /// flagged from the start, with the verdict carried in and their own words uncut (never a composed order): nothing
    /// is booked, the card shows, her care episode starts and R-2200's check-in follows, as for any flagged turn. The
    /// plain `door` is never called then. The intent's answer never waits for it (the turn may wait its place behind
    /// another): it is started, and the crisis reply answers at once.
    /// The Fable re-audit, item 2 (the lead's): that screen is bounded (`within`, LateFlag.verdictBound in the app) and
    /// fails closed: no reading in time, nothing runs and she says `LateFlag.couldNotFinish`. Siri's own limit may end
    /// the intent first (its task cancelled): then nothing runs after it either.
    nonisolated(nonsending)
    public static func run(_ kind: AmikaIntentKind, words: String?, list: String? = nil, when: String? = nil,
                           door: (String) async -> IntentTurnStart?, card: (CareNotice) -> CrisisCard?,
                           screen: (@Sendable (String) async -> CareNotice?)? = nil,
                           within: TimeInterval = LateFlag.verdictBound,
                           flaggedDoor: ((_ said: String, _ care: CareNotice) -> Void)? = nil) async -> IntentAnswer {
        let planned = plan(kind, words: words, list: list, when: when)
        if let stop = await precheck(kind, planned, words: words, list: list, when: when, card: card, screen: screen,
                                     within: within, flaggedDoor: flaggedDoor) {
            return stop
        }
        switch planned {
        case .openTalk: return IntentAnswer(spoken: "", open: .talk, flagged: false)
        case .askBack(let question): return IntentAnswer(spoken: question, open: nil, flagged: false)
        case .turn(let text):
            guard let start = await door(text) else { return IntentAnswer(spoken: noTurn, open: nil, flagged: false) }
            switch start.screen {
            case .flagged(let verdict):
                return answer(kind, verdict: verdict, line: nil, card: card(verdict))  // her line is never waited for
            case .unknown:
                switch await start.late() {
                case .flagged(let verdict)?:
                    return answer(kind, verdict: verdict, line: nil, card: card(verdict))  // her line is never waited for
                case .clear?:
                    let line = await start.line()
                    return answer(kind, verdict: nil, line: line, card: line?.care.flatMap(card))
                case .unknown?, nil:
                    return IntentAnswer(spoken: unscreenedReply, open: .chat(reply: nil), flagged: false)
                }
            case .clear:
                let line = await start.line()
                return answer(kind, verdict: nil, line: line, card: line?.care.flatMap(card))
            }
        }
    }

    /// The Fable re-audit, item 2: the screen before the plan did not answer in time: nothing ran, said plainly.
    public static let couldNotFinish = IntentAnswer(spoken: LateFlag.couldNotFinish, open: nil, flagged: false)

    /// crisis-late (audit hole 4): every field they gave, as they gave it (never cut), on one line; ways-in adds the
    /// reminder's time.
    public static func uncut(words: String?, list: String?, when: String? = nil) -> String {
        oneLine([words, when, list].compactMap { $0 }.joined(separator: " "))
    }

    /// What the crisis check reads before any plan, each uncut (the re-review's SHOULD 1: a cut never hides words past
    /// it): every value alone, all together (a flag may span two), and for a reminder the sentences D-138 names.
    static func readings(_ kind: AmikaIntentKind, words: String?, list: String?, when: String?) -> [String] {
        let values = [words, when, list].compactMap { $0 }.map(oneLine).filter { !$0.isEmpty }
        guard !values.isEmpty else { return [] }
        var all = values + [uncut(words: words, list: list, when: when)]
        if kind == .reminder {
            let what = reminderWhat(words), time = oneLine(when ?? "")
            if !what.isEmpty {
                all.append("I want to \(what)")
                all.append(time.isEmpty ? "Remind me to \(what)" : "Remind me \(time) to \(what)")
            }
        }
        return all
    }

    /// The pre-check's answer when it stops the intent, or nil to go on. `planned`: what would answer otherwise; an
    /// answer that is no turn (a question back, or SiriToolRun's "that reminder is gone", crisis-audit round 5) is
    /// `.askBack`, so every value is read first.
    /// crisis-late (the lead's, kept as it is): `screen` reads every field uncut, once, only where no whole turn of
    /// their words would (`screensFirst`), bounded by `within` and failing closed (`couldNotFinish`), and nothing runs
    /// once Siri's limit cancelled the intent. A flag: one flagged turn through `flaggedDoor`, the crisis reply.
    /// review-53 (ways-in, on top): the phrase backstop reads each of `readings` (each value alone, together, and a
    /// reminder's D-138 sentences) where no turn would read them (`screensFirst`), and wherever a flagged turn can be
    /// made of their words instead (a flagged door was given; the app always gives one), so a composed order
    /// ("Remind me at 4pm to …", "Add … to my list") never carries flagged words. Read with the card on, as the turn's
    /// own screen is: the person's switch decides only what is shown.
    nonisolated(nonsending)
    public static func precheck(_ kind: AmikaIntentKind, _ planned: IntentPlan, words: String?, list: String?, when: String?,
                                card: (CareNotice) -> CrisisCard?, screen: (@Sendable (String) async -> CareNotice?)?,
                                within: TimeInterval = LateFlag.verdictBound,
                                flaggedDoor: ((_ said: String, _ care: CareNotice) -> Void)?) async -> IntentAnswer? {
        let first = screensFirst(planned, kind, words: words)
        let all = uncut(words: words, list: list, when: when)
        func flag(_ care: CareNotice) -> IntentAnswer {
            flaggedDoor?(all, care)
            return answer(kind, verdict: care, line: nil, card: card(care))
        }
        if let screen, first {
            if !all.isEmpty {
                switch await LateFlag.screened(within: within, { await screen(all) }) {
                case .unfinished:
                    return couldNotFinish
                case .read(let care?) where care.showsCard:
                    return flag(care)
                case .read:
                    break
                }
            }
            if Task.isCancelled { return couldNotFinish }  // Siri's limit came while the screen read: nothing runs
        }
        guard first || flaggedDoor != nil else { return nil }
        for text in readings(kind, words: words, list: list, when: when) {
            if let care = CrisisBackstop.care(forUserText: text, cardEnabled: true), care.showsCard { return flag(care) }
        }
        return nil
    }

    /// crisis-late (the lead's): whether the screen reads their fields before the plan runs: a question back (no turn
    /// would read them), or a turn made of words cut short (the turn's screen would read only the cut). A reminder's or
    /// timer's turn holds all of its values (a reminder too long asks back), so it is read by the turn.
    static func screensFirst(_ plan: IntentPlan, _ kind: AmikaIntentKind, words: String?) -> Bool {
        switch plan {
        case .openTalk: return false
        case .askBack: return true
        case .turn:
            let n = (words ?? "").trimmingCharacters(in: .whitespacesAndNewlines).count
            switch kind {
            case .ask, .tell: return n > maxCharacters
            case .remember: return n > maxRemember
            case .listAdd: return n > maxItem
            case .talk, .whatsNext, .reminder, .timer: return false
            }
        }
    }

    /// Fixed words (never generated), from the card the app shows: its title, its line, the first number, and that
    /// the card is in Amika too. Nothing is said about opening the app: a flagged intent does not bring it to the
    /// front (`IntentAnswer.foreground`), so the numbers come first and never wait behind a prompt.
    /// Without a card (the person turned it off): the card's fixed title and line, no numbers.
    /// The international card (a country not in the helpline table) has no number to say, only a link: the reply
    /// says what the card has (`linkOnly`), never "the numbers".
    public static func crisisReply(_ card: CrisisCard?) -> String {
        guard let card else { return [CrisisCard.title + ".", CrisisCard.line].joined(separator: " ") }
        var parts = [card.title + "."] + card.lines
        if let first = card.compactRows.first(where: { !$0.opensWebPage }) {
            parts.append("\(first.title), \(first.detail).")
            parts.append("The numbers are in Amika too.")
        } else {
            parts.append(linkOnly)
        }
        return parts.joined(separator: " ")
    }

    /// The end of the crisis reply when the card has no phone number.
    public static let linkOnly = "Amika has a link to find a helpline near you."

    /// Whether the app itself may speak her reply on a turn (reviewer round 38-5), given Voice and quiet hours already
    /// allow it. Every turn but an intent's: yes, as before. An intent's turn, by its screen's first tell: `clear`, no
    /// (Siri's dialog carries her line: heard twice, or Tell's "Got it." over her); `flagged`, no (Siri reads the
    /// crisis reply; nothing of hers is spoken); `unknown`, yes, as for a typed turn (Siri gave no line of hers, the app
    /// opens on Chat); not told yet, no.
    public static func appSpeaks(intentTurn: Bool, firstScreen: TurnDoor.Screened?) -> Bool {
        guard intentTurn else { return true }
        return firstScreen == .unknown
    }

    /// The answer once the app was asked to the front: when the system did not bring it (declined, or not allowed),
    /// a line that claimed it opened says where the words are instead.
    public static func afterOpening(_ answer: IntentAnswer, opened: Bool) -> IntentAnswer {
        guard !opened, answer.spoken == unscreenedReply else { return answer }
        var said = answer
        said.spoken = unscreenedNotOpened
        return said
    }
}

/// "Talk to Amika" asked in one process, started in another: a control's or the Action Button's intent can run in the
/// widget extension, where the app's in-memory inbox is a different object (docs/briefs/ways-in.md, the Watch's
/// TalkControl). The request is written to the App Group's defaults; the app takes it when it comes to the front.
/// A request older than `freshFor` is dropped: a Talk asked a minute ago and never opened must not start later.
public struct TalkRequestMailbox {
    public static let key = "amika.intent.talkRequestedAt"
    public static let freshFor: TimeInterval = 30

    let defaults: UserDefaults

    public init(defaults: UserDefaults) { self.defaults = defaults }

    public func request(now: Date = Date()) {
        defaults.set(now.timeIntervalSince1970, forKey: Self.key)
    }

    /// True once per fresh request; the request is removed either way.
    public func take(now: Date = Date()) -> Bool {
        let at = defaults.double(forKey: Self.key)
        guard at > 0 else { return false }
        defaults.removeObject(forKey: Self.key)
        let age = now.timeIntervalSince1970 - at
        return age >= -1 && age <= Self.freshFor  // a clock a second behind still counts
    }
}

/// The Compile probe that runs Ask once on the simulator (docs/briefs/ways-in.md: "if an intent can be run in the
/// simulator on CI, run Ask once"). The app, in a DEBUG simulator build launched with `-AmikaUITestAsk <words>`, runs
/// Ask's own route (PhoneIntentDoor.run, what AskAmikaIntent.perform runs before the system's continueInForeground)
/// once through the one door, and shows `summary` for the UI test to read. Siri and Shortcuts do not start it: that a
/// system run reaches perform is NOT MEASURED here (docs/LAB.md, ways-in).
public enum IntentProbe {
    public static let argument = "-AmikaUITestAsk"
    /// The accessibility identifier of the line the app shows.
    public static let resultId = "intentProbeResult"

    /// The words after `-AmikaUITestAsk`, nil when it is absent or has none.
    public static func words(in arguments: [String]) -> String? {
        guard let i = arguments.firstIndex(of: argument), i + 1 < arguments.count else { return nil }
        let words = arguments[i + 1]
        return words.hasPrefix("-") ? nil : words
    }

    /// ways-in step 1: every intent's own route, once, as `-AmikaUITestIntent "<kind>|<words>|<list or when>"` (one test
    /// per intent, WaysInUITests). The kind is AmikaIntentKind's raw value; the third part is Add to list's list or Add
    /// reminder's time.
    public static let intentArgument = "-AmikaUITestIntent"

    public struct Run: Sendable, Equatable {
        public var kind: AmikaIntentKind
        public var words: String?
        public var list: String?
        public var when: String?
    }

    /// The run `-AmikaUITestIntent` asks for, nil when absent or not a kind; `-AmikaUITestAsk <words>` is Ask's.
    public static func run(in arguments: [String]) -> Run? {
        if let words = words(in: arguments) { return Run(kind: .ask, words: words) }
        guard let i = arguments.firstIndex(of: intentArgument), i + 1 < arguments.count else { return nil }
        let parts = arguments[i + 1].components(separatedBy: "|")
        guard let kind = AmikaIntentKind(rawValue: parts[0]) else { return nil }
        let words = parts.count > 1 && !parts[1].isEmpty ? parts[1] : nil
        let extra = parts.count > 2 && !parts[2].isEmpty ? parts[2] : nil
        return Run(kind: kind, words: words, list: kind == .listAdd ? extra : nil, when: kind == .reminder ? extra : nil)
    }

    /// One line the UI test reads: "flagged=<yes|no> open=<link|none> spoken=<what Siri would say>".
    public static func summary(_ answer: IntentAnswer) -> String {
        "flagged=\(answer.flagged ? "yes" : "no") open=\(answer.open?.string ?? "none") spoken=\(answer.spoken)"
    }
}
