import Foundation

// docs/briefs/reach.md step 2: the asks about calls, messages and places the made-up day showed she read as nothing or
// did wrongly (evals/reach/table.md). New rules only, in this file: HandsCompose, HandsPlaces and her-messages' readers
// are as they were, and what they already read they still read. The iPhone runs `Reach.read` ahead of her-messages'
// command (PhoneHands.line) behind the same guards: the crisis screen first (R-022), never an App Intent's turn.
// A closed grammar, as theirs are (D-431/D-434): the whole utterance is one of the forms below, or it is talk.
// What iOS lets an app know of a call is in docs/KNOWN_ISSUES.md ("Calls"): that one started and ended, never who.

/// What a reach ask is.
public enum ReachAsk: Sendable, Equatable {
    public enum Side: String, Sendable { case them, her }
    public enum Mode: String, Sendable { case drive, walk, transit }
    public enum CallFact: String, Sendable { case who, missed, control }

    /// A call HandsCompose's form does not read: "call Rowan back", "call the dentist", "cal Rowan", "call Rowan and
    /// tell them I'm late". `also`: words they wanted said, which she cannot say on a call. Dialed only when the name
    /// is one of their contacts (`Reach.known`); otherwise it is talk.
    case call(ComposeOrder, also: String?)
    /// "call them back": she cannot know who called.
    case callBack
    /// "who just called me", "did I miss a call", "hang up": the honest line.
    case callFact(CallFact)
    /// "what did Rowan say", "any new messages" (who nil), "what did you tell Rowan".
    case read(who: String?, side: Side)
    /// "what did Sam text me" about someone she does not answer for them.
    case readNotChosen(String)
    /// "answer that", "reply to that": her held draft, read back, sent on their yes.
    case answerThat
    /// "tell Rowan I'm ten minutes out", "Reply to Teo: sounds good": a text now, in their words.
    case tell(who: String, body: String)
    /// "tell Rowan when I'll be there": the time from Maps, and she asks before it goes.
    case arrival(who: String)
    case pause, resume, status
    /// "take me there" (target nil), "take me to the airport", "directions to the hospital": Maps opens with the route.
    case go(String?, Mode)
    /// "what's around here".
    case around
    /// A time HandsPlaces does not read: by transit, or to home or work (a saved place).
    case route(String, Mode)
    /// "nearest pharmcy": a kind of place, misspelled.
    case near(String)
    case park(note: String?), parked, unpark
}

public enum Reach {
    static let lead = HandsCompose.lead
    static let name = #"((?:my\s+)?[\p{L}][\p{L}'.-]*(?:\s+[\p{L}][\p{L}'.-]*){0,2})"#

    static func said(_ text: String) -> String {
        var s = MemoryRules.straight(text).trimmingCharacters(in: .whitespacesAndNewlines)
        while let last = s.last, "?.!".contains(last) { s.removeLast() }
        return s.trimmingCharacters(in: .whitespaces)
    }

    // MARK: calls

    static let callVerb = #"(call|cal|calll|caal|cll|clal|phone|ring|dial|facetime)"#
    static let callForm = HandsPattern(lead + callVerb + #"\s+(.{1,80})$"#)
    static let alsoTail = HandsPattern(#"^(.{1,40}?)\s+(?:and|to)\s+(?:tell|let|say to|ask)\s+(?:them|him|her)\s+(?:know\s+)?(?:that\s+)?(.{1,200})$"#)
    static let backTail = HandsPattern(#"^(.{1,40}?)\s+back(?:\s+(?:now|please|for me))?$"#)
    static let roleHead = HandsPattern(#"^the\s+([\p{L}][\p{L}'-]*(?:\s+[\p{L}][\p{L}'-]*)?)$"#)
    static let personName = HandsPattern(#"^(?:my\s+)?[\p{L}][\p{L}'.-]*(?:\s+[\p{L}][\p{L}'.-]*){0,2}$"#)
    static let callBackForm = HandsPattern(lead
        + #"(?:(?:call|ring|phone|text)\s+(?:them|him|her|that number|that person|whoever (?:just )?(?:called|rang)|the last (?:caller|number|call))\s+back|call back|return (?:the|that|their|my) (?:missed )?call|call (?:the|that|my) (?:last|missed) (?:call|caller|number)(?: back)?)$"#)
    static let whoForm = HandsPattern(lead
        + #"(?:who (?:just |last )?(?:called|rang|phoned)(?: me)?(?: just now| earlier| last| today)?|who was (?:that|it|calling|on the phone)(?: on the phone| calling| just now)?|who(?:'s| is) (?:calling|ringing)(?: me)?|who is (?:this|that) calling|whose call was that|who did i (?:just )?miss)$"#)
    static let missedForm = HandsPattern(lead
        + #"(?:did (?:i|we) (?:just )?miss (?:a|any|the|that) calls?|(?:do i have |have i got |are there |any )?(?:any )?missed calls?|did (?:anyone|anybody|someone|somebody) (?:call|ring|phone)(?: me)?(?: today| earlier| while i was (?:out|away|asleep|busy))?|(?:show|read)(?: me)? my (?:missed calls|call log|recent calls|recents)|how many (?:missed )?calls (?:did i (?:get|miss)|do i have))$"#)
    static let controlForm = HandsPattern(lead
        + #"(?:hang up|hang up (?:the|this|my) (?:call|phone)|end (?:the|this|my) call|(?:decline|reject|ignore|answer|pick up|take|mute|unmute|hold) (?:the|this|that|my) (?:call|phone)|pick up|pick it up|put (?:them|it|the call|me) on (?:speaker|hold|mute)|send (?:it|them|that call) to voicemail)$"#)

    public static let whoCalled = "I can't see who calls you: iOS tells an app only that a call began and ended, never who it was. The Phone app's Recents has it."
    public static let missedCalls = "I can't see your missed calls: iOS doesn't show an app who rang or what you missed. Recents in the Phone app has them."
    public static let callControl = "I can't answer, end or mute a call: only you can, on the call screen."
    public static let whoToCall = "iOS doesn't show me who called. Who should I call?"
    /// With "call Rowan and tell them I'm late": she dials (they confirm) and says what is theirs to say.
    public static let cannotSpeakOnCalls = "I can't speak on a call, so that part is yours to say."
    public static func fact(_ fact: ReachAsk.CallFact) -> String {
        switch fact {
        case .who: whoCalled
        case .missed: missedCalls
        case .control: callControl
        }
    }

    static func call(_ s: String) -> ReachAsk? {
        let low = s.lowercased()
        if callBackForm.matches(low) { return .callBack }
        if whoForm.matches(low) { return .callFact(.who) }
        if missedForm.matches(low) { return .callFact(.missed) }
        if controlForm.matches(low) { return .callFact(.control) }
        guard let m = callForm.search(low), let verb = m.group(1), var who = m.group(2) else { return nil }
        var changed = !["call", "phone", "ring", "dial", "facetime"].contains(verb)
        var also: String?
        if let t = alsoTail.search(who), let head = t.group(1), let words = t.group(2) {
            who = head
            also = original(words, in: s)
            changed = true
        }
        if let t = backTail.search(who), let head = t.group(1) { (who, changed) = (head, true) }
        if let t = roleHead.search(who), let role = t.group(1) { (who, changed) = (role, true) }
        who = who.trimmingCharacters(in: CharacterSet(charactersIn: " ,."))
        // What HandsCompose reads as it stands is HandsCompose's.
        guard changed, personName.matches(who), !HandsCompose.notAName.matches(who) else { return nil }
        return .call(ComposeOrder(kind: verb == "facetime" ? .facetime : .call, to: original(who, in: s)), also: also)
    }

    /// Whether a name read by `call` is one of their contacts: only then is anything dialed ("call the shots" is talk).
    public static func known(_ match: HandsCompose.Match) -> Bool {
        switch match {
        case .one, .several, .number: true
        case .none: false
        }
    }

    static func original(_ part: String, in s: String) -> String {
        let r = (s.lowercased() as NSString).range(of: part, options: .backwards)
        return r.location == NSNotFound || r.location + r.length > (s as NSString).length ? part : (s as NSString).substring(with: r)
    }

    // MARK: messages

    static let pronoun: Set<String> = ["i", "you", "he", "she", "they", "we", "it", "that", "this", "who", "anyone", "anybody",
                                       "someone", "somebody", "everyone", "people", "the", "a", "my", "your", "one", "nobody"]
    static let readThem = [
        HandsPattern(lead + #"what(?:'d| did| has| have)\s+"# + name + #"\s+(say|said|text|texted|send|sent|write|written|wrote|want|message|messaged|reply|replied|answer)(?:\s+(?:to\s+)?me)?(?:\s+back)?(?:\s+(?:today|just now|earlier|last))?$"#),
        HandsPattern(lead + #"(?:read|show|play)(?:\s+me)?\s+"# + name + #"'s\s+(?:last\s+|latest\s+|new\s+)?(text|message)s?$"#),
        HandsPattern(lead + #"(?:read(?:\s+me)?|show(?:\s+me)?|what's|what is|what was)\s+(?:the\s+|my\s+)?(?:last|latest|new|newest)\s+(text|message)\s+from\s+"# + name + "$"),
        HandsPattern(lead + #"(?:did|has|have)\s+"# + name + #"\s+(text|texted|reply|replied|answer|answered|write|written|message|messaged)(?:\s+me)?(?:\s+back)?(?:\s+yet)?(?:\s+today)?$"#),
        HandsPattern(lead + #"(?:anything|any (?:texts?|messages?|word))\s+from\s+"# + name + #"(?:\s+(?:today|yet))?$"#),
    ]
    static let readAll = HandsPattern(lead
        + #"(?:(?:any|do i have(?: any)?|have i got(?: any)?|are there(?: any)?|got any|check(?: for)?(?: my)?|read(?: me)?(?: my)?|show(?: me)?(?: my)?|what are my)\s+(?:new\s+|unread\s+)?(?:messages|texts)(?:\s+(?:for me|today|yet))?|did (?:anyone|anybody|someone|somebody) (?:text|message|write)(?: me)?(?: today| back)?|who (?:texted|messaged|wrote)(?: me)?(?: today)?)$"#)
    static let readHer = HandsPattern(lead
        + #"what (?:did|have) you (?:tell|told|say to|said to|text|texted|send|sent|reply to|replied to|answer|answered|write to|written to|write|wrote)\s+"# + name + #"(?:\s+back)?(?:\s+(?:today|for me))?$"#)
    static let answerForm = HandsPattern(lead
        + #"(?:(?:answer|reply to|respond to|text back|write back to)\s+(?:that|it|them|him|her|that one|that text|that message|the last one|the last text)(?:\s+for me)?|(?:send|approve)\s+(?:that|the|her|your)\s+(?:reply|draft|answer))$"#)
    static let replyForm = HandsPattern(lead
        + #"(?:reply|respond|answer|write back|text back)\s+(?:to\s+)?"# + name + #"\s*(?::|,|\s+with|\s+saying|\s+that)\s+(.{1,300})$"#)
    /// "Write to Rowan that I'm late": a text only for someone she answers (to anyone else "write to" may be mail).
    static let writeForm = HandsPattern(lead + #"(?:write to|write|drop a line to|send word to)\s+"# + name + #"\s*(?::|,|\s+saying|\s+that)\s+(.{1,300})$"#)
    static let tellForm = HandsPattern(lead + #"(tell|let)\s+(.{1,300})$"#)
    static let arrivalForms = [
        HandsPattern(lead + #"(?:tell|text|message|let)\s+"# + name + #"\s+(?:know\s+)?(?:when|what time)\s+(?:i'll|i will|ill|i|i'd|we'll|we)\s+(?:be there|get there|arrive|be arriving|be home|get home|get in|land|be back)$"#),
        HandsPattern(lead + #"(?:send|share|text|give)\s+"# + name + #"\s+my\s+(?:eta|arrival time)$"#),
        HandsPattern(lead + #"(?:send|share|text)\s+my\s+(?:eta|arrival time)\s+(?:to|with)\s+"# + name + "$"),
    ]
    static let pauseForm = HandsPattern(lead
        + #"(?:(?:pause|hold|stop)\s+(?:all\s+)?(?:replies|replying|answering|reply for me|texting for me|answering (?:my |all )?(?:texts|messages)|replying to (?:everyone|everybody|my texts|texts))(?:\s+for (?:now|me))?|stop answering (?:for me|everyone|everybody))$"#)
    static let resumeForm = HandsPattern(lead
        + #"(?:(?:resume|unpause|restart|start|turn on|continue)\s+(?:replies|replying|answering|reply for me|answering (?:my )?(?:texts|messages))(?:\s+again)?|start answering (?:for me )?again|you can (?:reply|answer) again)$"#)
    static let statusForm = HandsPattern(lead
        + #"(?:is (?:reply for me|replying for me|her messages|answering (?:my )?texts|your texting) (?:working|on|running|set up|paused|off)|are you (?:still )?(?:answering|replying to|reading) (?:my )?(?:texts|messages)(?: right now| for me)?|reply for me status|(?:check|test) reply for me)$"#)
    /// "tell Rowan to …", "tell Rowan whenever …": how she is to answer them from now on (her-messages' standing order).
    static let standing = HandsPattern(#"^(?:to|not to|never|always|whenever|when|if|anything|nothing|everything)\b"#)

    static func person(_ raw: String?, _ contacts: [HerMessages.Contact]) -> HerMessages.Contact? {
        raw.flatMap { HerMessages.contact(named: $0, in: contacts) }
    }

    static func messages(_ s: String, contacts: [HerMessages.Contact], now: Date, calendar: Calendar) -> ReachAsk? {
        let low = s.lowercased()
        if pauseForm.matches(low) { return .pause }
        if resumeForm.matches(low) { return .resume }
        if statusForm.matches(low) { return .status }
        if answerForm.matches(low) { return .answerThat }
        if readAll.matches(low) { return .read(who: nil, side: .them) }
        if let m = readHer.search(low), let raw = m.group(1), let c = person(raw, contacts) { return .read(who: c.name, side: .her) }
        for (i, form) in readThem.enumerated() {
            guard let m = form.search(low) else { continue }
            let (raw, verb) = [1, 2].contains(i) ? (m.group(i == 1 ? 1 : 2), m.group(i == 1 ? 2 : 1)) : (m.group(1), m.group(2))
            guard let raw, let first = raw.split(separator: " ").first, !pronoun.contains(String(first)) || raw.hasPrefix("my ") else { return nil }
            if let c = person(raw, contacts) { return .read(who: c.name, side: .them) }
            // "what did Sam say" about anyone else may be about a talk they had: only a text is surely a text.
            let texty = i != 0 || ["text", "texted", "send", "sent", "message", "messaged"].contains(verb ?? "")
            return texty && !pronoun.contains(String(first)) ? .readNotChosen(original(raw, in: s)) : nil
        }
        for form in arrivalForms {
            if let m = form.search(low), let raw = m.group(1), !HandsCompose.notAName.matches(raw) { return .arrival(who: original(raw, in: s)) }
        }
        if let m = replyForm.search(low), let raw = m.group(1), let body = m.group(2), !HandsCompose.notAName.matches(raw),
           !body.hasPrefix("for me") {
            return .tell(who: person(raw, contacts)?.name ?? original(raw, in: s), body: original(body, in: s))
        }
        if let m = writeForm.search(low), let raw = m.group(1), let body = m.group(2), let chosen = person(raw, contacts) {
            return .tell(who: chosen.name, body: original(body, in: s))
        }
        if let m = tellForm.search(low), let verb = m.group(1), let rest = m.group(2) {
            // The longest name she answers that opens the rest, as her-messages' own tell form reads it.
            let words = rest.split(separator: " ").map(String.init)
            for count in stride(from: min(3, words.count - 1), through: 1, by: -1) {
                guard let c = person(words.prefix(count).joined(separator: " "), contacts) else { continue }
                var body = Array(words.dropFirst(count))
                if verb == "let" {
                    guard body.first == "know" else { return nil }
                    body.removeFirst()
                }
                if body.first == "that" { body.removeFirst() }
                let what = body.joined(separator: " ")
                // An order for how she answers them from now on, or one with an end ("until 5"), stays her-messages'.
                guard !what.isEmpty, !standing.matches(what), HerMessages.ends(what, now: now, calendar: calendar) == nil else { return nil }
                return .tell(who: c.name, body: original(what, in: s))
            }
        }
        return nil
    }

    // MARK: places

    static let place = #"([\p{L}0-9][\p{L}0-9' .&,-]{1,60})"#
    /// Group 1: the verb ("walk"); 2: "walking "; 3: "there" or "home"; 4: the place, after "to".
    static let goForm = HandsPattern(lead + #"(?:(take|get|drive|bring|walk|guide|lead|direct|route) me|(?:give me |get me |show me |i need |i want |gimme |pull up |open )?(?:the )?(walking )?directions|navigate|start (?:navigation|navigating|the route|directions)|open (?:maps|the route|navigation)|show me (?:the way|how to get))\s+(?:(?:back\s+)?(?:to\s+)?(there|home)|to\s+"# + place + #")(?:\s+(?:please|now))?$"#)
    static let goThere = HandsPattern(lead + #"(?:how do i get there|open (?:it|that|this|the route) in maps|show (?:it|that|me) (?:on|in) (?:the )?maps?|start the route|route me there)$"#)
    static let aroundForm = HandsPattern(lead
        + #"(?:(?:what's|what is|whats|what's good|anything(?: good| fun| interesting)?|what is there(?: to do)?|what's there(?: to do)?|show me what's|what can i do|things to do) (?:around|near|nearby|close to|close by)(?: (?:here|me|by))?|what's nearby|what is nearby|explore (?:nearby|around here)|what's close(?: by)?)$"#)
    static let transitTail = HandsPattern(#"^(.{4,90}?)\s+(?:by|on|via|taking|using|with)\s+(?:public\s+)?(?:the\s+)?(?:transit|transport|transportation|bus|train|subway|metro|tube|tram|rail)$"#)
    static let transitHead = HandsPattern(lead + #"how long (?:is |would be |will be )?(?:the |a )?(?:transit|bus|train|subway|metro)(?: ride| trip)? to\s+"# + place + "$")
    static let anchorForm = HandsPattern(lead
        + #"(?:how long (?:will it take (?:me )?|does it take (?:me )?|would it take (?:me )?|is it )?(?:to )?(get|drive|walk)?\s*(?:to )?(?:my )?(home|work|the office|my office)|how far (?:am i from|is it to|is|to) (?:my )?()(home|work|the office|my office)|how long is (?:the|my) ()(?:drive|commute|trip|way) (?:to )?(?:my )?(home|work|the office)|when (?:will|would|do) i ()(?:get|be) (home|to work|at work))(?:\s+from here)?$"#)
    static let nearTypo = HandsPattern(lead
        + #"(?:(?:where's|where is|wheres|find(?: me)?|show me)\s+)?(?:(?:the|a|an)\s+)?(?:nearest|closest)\s+([a-z][a-z' -]{3,24}?)(?:\s+(?:near me|nearby|please))?$"#)
    static let parkSave = [
        HandsPattern(lead + #"(?:remember|save|mark|note|pin|keep|store)\s+(?:where|that|this is where)\s+(?:i|i've|we|we've|i have)\s+(?:just\s+)?parked(?:\s+(?:the|my|our)\s+car)?(?:\s+here)?(?:\s+(?:[:,-]\s*)?((?:on|in|at|by|near|next to|outside|behind|across from|level|row|floor|spot|space)\b.{1,80}))?$"#),
        HandsPattern(lead + #"(?:remember|save|mark|pin|drop a pin (?:at|on))\s+(?:my|the|this|our)\s+(?:parking\s+(?:spot|space|place)|car's (?:spot|location)|car)()$"#),
        HandsPattern(lead + #"(?:i|we)(?:'m| am|'ve| have| just)?\s+parked\s+(?:the car\s+|my car\s+)?(here|(?:on|in|at|by|near|next to|outside|behind|across from)\b.{1,80})$"#),
        HandsPattern(lead + #"(?:the|my|our) car(?:'s| is) (?:parked )?((?:on|in|at|by|near|next to|outside|behind|across from)\b.{1,80})$"#),
    ]
    static let parkRead = HandsPattern(lead
        + #"(?:where(?:'d| did| have)? (?:i|we) (?:park|parked)(?: the car| my car)?|where(?:'s| is) (?:my|the|our) (?:car|parking spot)(?: parked)?|where am i parked|find my car|where i parked)$"#)
    static let parkGo = HandsPattern(lead
        + #"(?:(?:take|get|guide|walk) me (?:back )?to (?:my|the|our) car|(?:directions|navigate) (?:back )?to (?:my|the|our) car|take me to where i parked)$"#)
    static let parkForget = HandsPattern(lead + #"(?:forget|clear|delete|remove) (?:where (?:i|we) parked|(?:my|the) parking (?:spot|space))$"#)
    /// Never a place to route to: "take me to bed", "go to sleep", "take me back to when", "navigate to settings".
    static let notAPlace = HandsPattern(#"^(?:bed|sleep|back|you|your|yours|me|him|her|them|us|it|that|this|when|where|heaven|hell|church$|the moon|the top|the end|the next|the last|the start|the beginning|the point|a better|another|settings|my (?:happy|notes|reminders|calendar|settings|messages)|work on|do|be|see|know|a place where|somewhere|anywhere|nowhere)\b"#)
    static let anchors: [String: String] = ["home": "home", "work": "work", "the office": "work", "my office": "work", "to work": "work", "at work": "work"]

    static func places(_ s: String, text: String) -> ReachAsk? {
        let low = s.lowercased()
        if parkForget.matches(low) { return .unpark }
        if parkGo.matches(low) { return .go("my car", .walk) }
        if parkRead.matches(low) { return .parked }
        for form in parkSave {
            guard let m = form.search(low) else { continue }
            let note = m.group(1).map { original($0, in: s) }.flatMap { $0.isEmpty || $0.lowercased() == "here" ? nil : $0 }
            return .park(note: note.map { String(BrainSanitize.cleanUntrusted($0, limit: 80)) })
        }
        if aroundForm.matches(low) { return .around }
        if let m = anchorForm.search(low) {
            let groups = (1...8).map { m.group($0) }
            guard let where_ = [groups[1], groups[3], groups[5], groups[7]].compactMap({ $0 }).first, let anchor = anchors[where_] else { return nil }
            return .route(anchor, groups[0] == "walk" ? .walk : .drive)
        }
        if let m = transitHead.search(low), let target = m.group(1), !notAPlace.matches(target) { return .route(target, .transit) }
        if let m = transitTail.search(low), let head = m.group(1) {
            // The rest is one of HandsPlaces' own route forms: "how long to the airport", "how far is it to 12 Alder Street".
            if case .ask(let ask)? = HandsPlaces.read(head), ask.kind == .route { return .route(ask.what, .transit) }
            if let a = anchorForm.search(head), let w = [a.group(2), a.group(4), a.group(6), a.group(8)].compactMap({ $0 }).first, let anchor = anchors[w] {
                return .route(anchor, .transit)
            }
            return nil
        }
        if goThere.matches(low) { return .go(nil, .drive) }
        if let m = goForm.search(low) {
            let mode: ReachAsk.Mode = m.group(1) == "walk" || m.group(2) != nil ? .walk : .drive
            if let word = m.group(3) { return .go(word == "home" ? "home" : nil, mode) }
            guard var target = m.group(4)?.trimmingCharacters(in: CharacterSet(charactersIn: " ,.")) else { return nil }
            for tail in [" please", " now", " from here"] where target.hasSuffix(tail) { target = String(target.dropLast(tail.count)) }
            if let anchor = anchors[target] ?? anchors[target.replacingOccurrences(of: "my ", with: "")] { return .go(anchor, mode) }
            guard target.count >= 3, !notAPlace.matches(target), target.split(separator: " ").count <= 7,
                  !BrainSanitize.looksLikeOrders(target, target) else { return nil }
            return .go(target, mode)
        }
        // A misspelled kind of place, when HandsPlaces itself reads nothing: "nearest pharmcy".
        if HandsPlaces.read(text) == nil, let m = nearTypo.search(low), let word = m.group(1), let kind = kind(near: word) { return .near(kind) }
        return nil
    }

    /// The kinds HandsPlaces names, for a misspelling one or two letters off (two only for a long word).
    static let kinds = ["coffee shop", "cafe", "pharmacy", "drugstore", "atm", "gas station", "petrol station", "parking garage",
                        "restaurant", "supermarket", "grocery store", "bank", "hospital", "urgent care", "hotel", "gym", "bakery",
                        "post office", "laundromat", "library", "train station", "bus station", "bus stop", "subway station",
                        "charging station", "car wash", "hardware store", "restroom", "airport", "museum", "police station"]
    static func kind(near word: String) -> String? {
        let w = word.trimmingCharacters(in: .whitespaces)
        guard w.count >= 5 else { return nil }
        let allowed = w.count >= 8 ? 2 : 1
        let scored = kinds.map { ($0, distance(w, $0)) }.filter { $0.1 > 0 && $0.1 <= allowed }.sorted { $0.1 < $1.1 }
        // one nearest kind, or none: two kinds equally near is a guess
        guard let best = scored.first, scored.dropFirst().first.map({ $0.1 > best.1 }) ?? true else { return nil }
        return best.0
    }

    static func distance(_ a: String, _ b: String) -> Int {
        let x = Array(a), y = Array(b)
        if abs(x.count - y.count) > 2 { return 9 }
        var row = Array(0...y.count)
        for i in 1...max(1, x.count) where !x.isEmpty {
            var last = row[0]
            row[0] = i
            for j in 1...max(1, y.count) where !y.isEmpty {
                let keep = row[j]
                row[j] = min(row[j] + 1, row[j - 1] + 1, last + (x[i - 1] == y[j - 1] ? 0 : 1))
                last = keep
            }
        }
        return row[y.count]
    }

    // MARK: the reader

    /// The reach ask in the person's words, or nil: every other reader goes on as before. A question about what to do
    /// ("should I call Rowan?") is none of the forms.
    public static func read(_ text: String, contacts: [HerMessages.Contact], now: Date, calendar: Calendar) -> ReachAsk? {
        let s = said(text)
        guard !s.isEmpty, s.count <= 320 else { return nil }
        return call(s) ?? messages(s, contacts: contacts, now: now, calendar: calendar) ?? places(s, text: text)
    }

    static var allFormsCompile: Bool {
        ([callForm, alsoTail, backTail, roleHead, personName, callBackForm, whoForm, missedForm, controlForm, readAll, readHer, answerForm,
          replyForm, writeForm, tellForm, pauseForm, resumeForm, statusForm, standing, aroundForm, transitTail, transitHead, anchorForm, nearTypo,
          parkRead, parkGo, parkForget, notAPlace, goForm, goThere] + readThem + arrivalForms + parkSave).allSatisfy { $0.regex != nil }
    }
}
