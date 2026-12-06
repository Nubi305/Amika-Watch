import Foundation

// Ways in from outside the app (docs/briefs/ways-in.md): Siri, Shortcuts, Spotlight, the Action Button and the
// controls run App Intents, and every intent's words go through the one door every other turn uses (the Talk button's
// and Send's: the crisis screen first, then the hands, then her mind, then the care rules). This type is that routing,
// pure, so Linux tests pin it: what an intent asks of the door, and what it may say back. An intent never answers
// past the screen: a turn whose verdict shows the crisis card gets the fixed crisis reply and the app opens on the
// card; her mind's words are never handed to Siri on that turn.

/// The three iPhone intents (AmikaPhone/Intents/).
public enum AmikaIntentKind: String, Sendable, CaseIterable {
    /// "Talk to Amika": the app opens straight into a listening turn.
    case talk
    /// "Ask Amika": one typed turn; her reply comes back as the intent's result and spoken dialog.
    case ask
    /// "Tell Amika": a quick thought for her to hold; the intent replies in two or three words.
    case tell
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

/// What the door handed back for one turn: her line as it went to Chat, with the turn's crisis verdict.
public struct IntentTurnReply: Sendable, Equatable {
    public var text: String
    public var care: CareNotice?
    /// The Chat line's id, for a link to it.
    public var lineId: String?

    public init(text: String, care: CareNotice?, lineId: String? = nil) {
        (self.text, self.care, self.lineId) = (text, care, lineId)
    }
}

/// What the intent says and does.
public struct IntentAnswer: Sendable, Equatable {
    /// Siri's spoken dialog and the Shortcuts result.
    public var spoken: String
    /// Where the app opens after, nil to stay closed.
    public var open: AmikaLink?
    /// The turn's verdict showed the crisis card: `spoken` is the fixed crisis reply.
    public var flagged: Bool

    public init(spoken: String, open: AmikaLink?, flagged: Bool) {
        (self.spoken, self.open, self.flagged) = (spoken, open, flagged)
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
    /// Words longer than this are cut: a dictated paragraph is one turn, not a document.
    public static let maxWords = 2000

    /// The plan for an intent's words. Talk ignores words: it opens the listening turn.
    public static func plan(_ kind: AmikaIntentKind, words: String?) -> IntentPlan {
        if kind == .talk { return .openTalk }
        let clean = (words ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return .askBack(kind == .ask ? askQuestion : tellQuestion) }
        return .turn(String(clean.prefix(maxWords)))
    }

    /// What the intent says once the door answered. `card`: the crisis card the app would show for this verdict
    /// (CrisisCard.forReply with the person's settings), so the spoken help names the same numbers.
    public static func answer(_ kind: AmikaIntentKind, reply: IntentTurnReply?, card: CrisisCard?) -> IntentAnswer {
        if reply?.care?.showsCard == true {
            // Flagged: never her mind's words, card on or off. Off, the reply names no number (the person chose no card).
            return IntentAnswer(spoken: crisisReply(card), open: card == nil ? .chat(reply: reply?.lineId) : .crisis, flagged: true)
        }
        guard let reply, !reply.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return IntentAnswer(spoken: noReply, open: .chat(reply: nil), flagged: false)
        }
        switch kind {
        case .tell: return IntentAnswer(spoken: tellReply, open: nil, flagged: false)
        case .ask, .talk: return IntentAnswer(spoken: reply.text, open: nil, flagged: false)
        }
    }

    /// The whole route: plan, the one door, the answer. `door` is the app's turn entry (the one Send and the Talk
    /// button use); `card` turns the turn's verdict into the card the app shows (nil when the card is off).
    /// It runs on its caller's executor (nonisolated(nonsending)): the app calls it on the main actor with closures
    /// that hold its model there.
    nonisolated(nonsending)
    public static func run(_ kind: AmikaIntentKind, words: String?, door: (String) async -> IntentTurnReply?,
                           card: (CareNotice) -> CrisisCard?) async -> IntentAnswer {
        switch plan(kind, words: words) {
        case .openTalk: return IntentAnswer(spoken: "", open: .talk, flagged: false)
        case .askBack(let question): return IntentAnswer(spoken: question, open: nil, flagged: false)
        case .turn(let text):
            let reply = await door(text)
            return answer(kind, reply: reply, card: reply?.care.flatMap(card))  // the door never runs twice
        }
    }

    /// Fixed words (never generated), from the card the app shows: its title, its line, the first number, and that
    /// the app is open on the card.
    /// Without a card (the person turned it off): the card's fixed title and line, no numbers.
    public static func crisisReply(_ card: CrisisCard?) -> String {
        guard let card else { return [CrisisCard.title + ".", CrisisCard.line, "I've opened Amika."].joined(separator: " ") }
        var parts = [card.title + "."] + card.lines
        if let first = card.compactRows.first { parts.append("\(first.title), \(first.detail).") }
        parts.append("I've opened Amika with the numbers.")
        return parts.joined(separator: " ")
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
