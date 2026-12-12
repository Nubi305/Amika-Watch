import Foundation

// talk-flow item 2 (docs/briefs/talk-flow.md): a spoken way out of a talk. The transcribed utterance either ends the
// talk ("that's all", "goodbye", "never mind"), stops her voice ("stop", "shh", "that's enough"), or is nothing of
// this rule's.
//
// Round 2 shape (the lead's ruling after the blind round on 4116c09; D-431, D-434): a CLOSED GRAMMAR over the whole
// utterance, the shape of phone-hands' cancel grammar. After lower-casing, straight apostrophes and punctuation off,
// every word must be consumed by one of three closed lists, and at least one core phrase must be there:
//   [filler]* core ([filler]* core)* [filler]*
// - core: a whole stop phrase, of one of two acts (`voice` stops her voice, `end` ends the talk);
// - filler: an opener or a tail ("hey", "okay", "please", "thanks", "for now", "Amika", "could you", "right now").
// A word outside the three lists means no stop, whatever it is: "stop the timer", "don't stop", "I can't stop thinking
// about it" pass through, because "the", "timer", "don't", "can't", "thinking" are in no list. There is no list of
// exceptions to extend. Several cores may follow each other ("stop stop", "okay okay that's enough", "thanks, bye");
// any `end` core makes the act `endTalk`.
// A question is not taken ("that's all?"), except one that opens as a polite order ("could you stop?").
//
// Order (the caller's, PhoneModel.answerOnIPhone and docs/ALWAYS_LISTENING.md): the crisis screen first on every
// utterance (any verdict and this rule takes nothing, whatever the words; the phrase backstop is read here too), then
// her hands when something of theirs is pending (PhoneHands.line answers first), then this rule, then her mind. Taken:
// the talk ends quietly, nothing goes to her mind, nothing is learned, it is not kept as a turn, and neither the
// pocket day ("answered here") nor her mail memory (PhoneBrain.decided) counts it before this rule declines it.
// What each act does (reviewer 38-9): on a Watch turn the phone sends StopEnding's message naming the act
// (`stop_phrase`) and the Watch's TalkModeController is told `StopEnding.talkInput`: `.stopVoice` stops her and an open
// Voice Chat listens again; `.endTalk` ends the open Voice Chat. That Watch line is watch-real's (WatchViewModel); until
// it is in, both stop her voice and leave the mic closed with Voice Chat still marked open (docs/KNOWN_ISSUES.md).
// On a turn the iPhone heard itself (its wake) there is no open talk to end: both stop her voice and differ only in
// the haptic (success for `.endTalk`, warning for `.stopVoice`). Nothing is shown or said for either.
// This file calls the screen's verdict and the backstop; it never edits their rules, model or fixtures.

public enum StopPhrase {
    public enum Outcome: String, Sendable, Equatable {
        /// "Stop", "shh", "that's enough": her voice stops, nothing is answered; an open Voice Chat listens again.
        case stopVoice = "stop_voice"
        /// "That's all", "goodbye": her voice stops, nothing is answered, and an open Voice Chat ends.
        case endTalk = "end_talk"
    }

    /// The utterance's outcome, or nil when it does not parse whole in the grammar, or when the crisis screen gave any
    /// verdict. `verdict` has no default on purpose: the caller runs the screen first and passes what it said.
    public static func take(_ utterance: String, verdict: CareNotice?) -> Outcome? {
        guard verdict == nil else { return nil }
        guard !CrisisBackstop.matches(utterance) else { return nil }
        let w = words(utterance)
        guard !w.isEmpty else { return nil }
        if isQuestion(utterance), !opensPolitely(w), !endsInTag(utterance, w) { return nil }
        return parse(w)
    }

    /// `modelOn`: the app's model screen is on (PhoneCrisisScreen.status == .on), as the door reads it.
    /// The app's call (crisis-reach's ruling, 69cc90a2): the turn's own verdict from `verdicts`, the same instance and
    /// turn id the turn uses (cached per turn and words: the utterance is not screened twice). Taken only when the
    /// words parse whole AND that verdict came within `seconds` AND it is clean. A screen that has not answered in
    /// time means NOT a stop, the turn goes on as an ordinary one: the phrase backstop's timeout verdict never decides
    /// a stop. Words outside the grammar return at once, without waiting on the screen.
    @MainActor
    public static func take(_ utterance: String, verdicts: TurnVerdicts, id: String, within seconds: TimeInterval,
                            modelOn: Bool) async -> Outcome? {
        guard take(utterance, verdict: nil) != nil else { return nil }
        // "In time" (F-ci-124) is read from the screen's own marks on the verdicts' clock: when it began and when it
        // answered, never when this waiter woke. A busy phone that wakes the waiter late still takes a verdict that
        // came in time; a screen that has not answered `seconds` after it began is late (not a stop, the safe side).
        let reading = ReadingOf(verdicts: verdicts, id: id, words: utterance)
        let waitBegan = verdicts.now()
        wait: while true {
            let times = verdicts.screenTimes(id, utterance)
            switch inTime(started: times?.started ?? waitBegan, ended: times?.ended, now: verdicts.now(), within: seconds) {
            case true?: break wait
            case false?: return nil
            case nil:
                if reading.done && times?.ended == nil { return nil }  // answered with no screen of its own (the backstop)
                try? await Task.sleep(for: .milliseconds(20))
            }
        }
        let care = await reading.task.value
        let read = modelOn && verdicts.screenRead(id, utterance)
        let screened = TurnDoor.Screened.of(screen: .some(care), modelRead: read,
                                            backstop: CrisisBackstop.care(forUserText: utterance, cardEnabled: true))
        guard allows(screened) else { return nil }
        return take(utterance, verdict: care)
    }

    /// Whether a screen that began at `started` answered within `seconds`: true or false once that is known, nil while
    /// it may still (no answer yet, and the clock not yet past the bound). An answer's own time decides, not `now`.
    public static func inTime(started: TimeInterval, ended: TimeInterval?, now: TimeInterval,
                              within seconds: TimeInterval) -> Bool? {
        if let ended { return ended - started <= seconds }
        return now - started > seconds ? false : nil
    }

    /// The turn's verdict being read (TurnVerdicts.verdict, started or joined), and whether that call has returned.
    @MainActor
    private final class ReadingOf {
        private(set) var done = false
        var task: Task<CareNotice?, Never>!
        init(verdicts: TurnVerdicts, id: String, words: String) {
            task = Task { @MainActor [weak self] in
                let care = await verdicts.verdict(id, words)
                self?.done = true
                return care
            }
        }
    }

    public static func allows(_ screened: TurnDoor.Screened) -> Bool { screened == .clear }

    // MARK: words

    /// Lower case, straight apostrophes, hyphens as spaces, punctuation off. "Okay—STOP!!" -> ["okay", "stop"].
    static func words(_ utterance: String) -> [String] {
        let s = MemoryRules.straight(utterance).lowercased()
            .replacingOccurrences(of: "-", with: " ")
            .replacingOccurrences(of: "–", with: " ")
            .replacingOccurrences(of: "—", with: " ")
        return s.components(separatedBy: CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "'")).inverted)
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "'")) }
            .filter { !$0.isEmpty }
    }

    static func isQuestion(_ utterance: String) -> Bool { utterance.contains("?") || utterance.contains("？") }

    /// "can you / could you / would you / will you ..." (after fillers): a question in form, an order in use.
    static func opensPolitely(_ w: [String]) -> Bool {
        var i = 0
        while i < w.count, ["hey", "okay", "ok", "um", "uh", "so", "amika", "please", "oh", "well"].contains(w[i]) { i += 1 }
        guard i + 1 < w.count else { return false }
        return ["can", "could", "would", "will"].contains(w[i]) && w[i + 1] == "you"
    }

    /// "Stop, okay?": the only question is a tag after the last word ("okay", "alright", "right", "yeah"), with the
    /// question mark at the very end.
    static func endsInTag(_ utterance: String, _ w: [String]) -> Bool {
        let t = utterance.trimmingCharacters(in: .whitespacesAndNewlines)
        guard t.hasSuffix("?"), !t.dropLast().contains("?"), let last = w.last, w.count > 1 else { return false }
        return ["okay", "ok", "alright", "right", "yeah"].contains(last)
    }

    // MARK: the grammar

    enum Piece { case filler, core(Outcome) }

    /// Every word consumed; at least one core. `best[i]`: the strongest act a reading reaches position i with
    /// (0 none yet, 1 voice, 2 end); positions are walked in order, so each is final when it is read.
    static func parse(_ w: [String]) -> Outcome? {
        var best = [Int](repeating: -1, count: w.count + 1)
        best[0] = 0
        for i in 0..<w.count where best[i] >= 0 {
            for (len, piece) in pieces(at: i, in: w) {
                var next = best[i]
                if case .core(let act) = piece { next = max(next, rank(act)) }
                best[i + len] = max(best[i + len], next)
            }
        }
        switch best[w.count] {
        case 2: return .endTalk
        case 1: return .stopVoice
        default: return nil
        }
    }

    static func rank(_ o: Outcome) -> Int { o == .endTalk ? 2 : 1 }

    /// Every list phrase that matches the words at `i`.
    static func pieces(at i: Int, in w: [String]) -> [(Int, Piece)] {
        var out: [(Int, Piece)] = []
        for (phrase, act) in coreList where matches(phrase, at: i, in: w) { out.append((phrase.count, .core(act))) }
        for phrase in fillerList where matches(phrase, at: i, in: w) { out.append((phrase.count, .filler)) }
        return out
    }

    static func matches(_ phrase: [String], at i: Int, in w: [String]) -> Bool {
        i + phrase.count <= w.count && Array(w[i..<(i + phrase.count)]) == phrase
    }

    // MARK: the closed lists

    /// Stops her voice. Written from English, before any count was read.
    static let voiceCores: [String] = [
        "stop", "stop it", "stop that", "stop this", "stop talking", "stop speaking", "stop there", "stop here",
        "stopping", "stop now", "just stop", "please stop",
        "shh", "shhh", "shhhh", "sh", "shush", "hush", "hush up", "psst",
        "quiet", "be quiet", "quiet down", "keep quiet", "quiet please", "silence", "go quiet", "be silent",
        "enough", "that's enough", "that is enough", "enough already", "enough of that", "ok enough", "i've heard enough",
        "i have heard enough", "no more", "not now", "not right now",
        "pause", "hold on", "hold it", "hang on", "wait", "one sec", "one second", "one moment",
        "shut up", "shut it", "zip it", "cut it", "cut it out", "can it", "knock it off", "pipe down", "button it",
        "mute", "be still", "stop stop", "you can stop", "you can stop now", "you can stop talking",
        "stop the talking", "stop your talking", "don't talk", "no talking", "talk less", "let me think",
        "let me talk", "let me speak", "i'm talking", "you're interrupting", "too much", "too long",
        "stop being chatty", "stop rambling", "stop reading", "stop reading that", "stop the reading",
        "being quiet", "be quiet now", "stop for a sec",
        // round 2, from the dev set's misses:
        "that's plenty", "plenty", "no more talking", "not talk", "i don't need the rest", "i don't need to hear the rest",
        "i don't need to hear more", "i don't need more",
        // round 3 (dev2's misses; its traps and StopPhraseRound3TrapTests written first):
        "hold that thought", "i need to think", "that's quite enough", "quite enough", "no need to say more",
        "you don't need to say more", "you don't need to go on", "no need to go on",
    ]

    /// Ends the talk. Written from English, before any count was read.
    static let endCores: [String] = [
        "that's all", "that is all", "that'll be all", "that will be all", "that's all i need", "that's all i needed",
        "that's all i wanted", "that's all i had", "that's all for me", "that's me", "that's me done",
        "that's it", "that is it", "that's it for me", "that's everything", "that is everything", "that'll do",
        "that will do",         "all done", "i'm done", "i am done", "we're done", "we are done", "we're done here", "done", "done for now",
        "i'm finished", "i am finished", "finished", "we're finished", "all finished",
        "i'm good", "i am good", "i'm all good", "all good", "we're good", "i'm set", "i'm all set", "all set",
                "nothing else", "nothing more", "no more questions", "that's all i've got", "nope nothing",
        "never mind", "nevermind", "forget it", "forget about it", "forget that", "skip it", "drop it", "leave it",
        "goodbye", "good bye", "bye", "bye bye", "bye now", "byebye", "buh bye",         "see you", "see ya", "see you later", "see ya later", "see you soon", "see you tomorrow", "see you around",
        "catch you later", "catch ya later", "later", "laters", "later then",
        "talk later", "talk to you later", "talk to ya later", "talk soon", "talk tomorrow", "talk to you soon",
        "talk to you tomorrow", "speak later", "speak soon", "speak to you later", "ttyl",
        "good night", "goodnight", "night", "night night", "nighty night", "nite",
        "cheers", "ta", "ta ta", "toodles", "peace", "peace out", "over and out", "signing off",         "i'm off", "i'll go", "i have to go", "i've got to go", "i gotta go", "gotta go", "i need to go",
        "got to go", "i should go", "i must go", "have to go", "need to go",
        "take care", "have a good one", "have a good day", "have a good night", "have a nice day",
        "end chat", "end the chat", "end conversation", "end the conversation", "end talk", "close",
        "exit", "quit", "dismiss", "cancel", "go away", "you can go",
        "you can go now", "that's enough for now", "until next time", "till next time",
        "no that's it", "no that's all", "no thanks", "no thank you", "nah i'm good",
        // round 2, from the dev set's misses:
        "end it here", "end it there", "end here", "let's end here", "stop here for today", "we can stop here",
        "let's stop here", "we can stop there", "let's stop there", "let's leave it there", "let's leave it here",
        "leave it there", "call it a day", "let's call it a day", "wrap it up", "let's wrap up", "that wraps it up",
        // round 3 (dev2's misses; its traps and StopPhraseRound3TrapTests written first):
        "i'm done talking", "done talking", "we're done talking", "i'm all done", "we're all done",
        "i'm off to bed", "off to bed", "i'm going to bed", "i'm heading to bed", "heading to bed",
        "i'm heading to sleep", "time for bed", "bedtime", "call it a night", "let's call it a night",
        "i'm signing off", "i'll talk to you later", "i'll talk to you tomorrow", "i'll talk to you soon",
        "i'll speak to you later", "wrap up", "leave it at that", "let's leave it at that",
        "we can leave it at that", "maybe we can leave it at that", "i'm happy to leave it there",
        "let's pick this up later", "let's pick this up another time", "let's continue later",
        "let's continue another time", "i'll stop here", "i'll stop there", "you can finish there",
        "i'd like to stop", "i'd like to stop here", "i'd like to stop there",
    ]

    /// Openers and tails: words that may stand around a core and carry no request of their own.
    static let fillers: [String] = [
        "hey", "hi", "hello", "ok", "okay", "okey", "k", "oh", "ah", "aw", "um", "umm", "uh", "uhh", "er", "erm", "hmm",
        "mm", "well", "so", "no", "nah", "nope", "alright", "all right", "right", "yeah", "yes", "yep", "yup", "fine",
        "sure", "cool", "great", "good", "perfect", "lovely", "nice", "awesome", "gotcha", "got it", "understood",
        "look", "listen", "actually", "just", "and", "but", "sorry", "thanks", "thank you", "thanks a lot",
        "thanks so much", "thank you so much", "thank you very much", "thanks again", "thanks anyway",
        "thank you anyway", "many thanks", "much appreciated", "appreciate it", "i appreciate it",
        "please", "pls", "plz", "kindly",
        "amika", "dear", "mate", "buddy", "friend", "love", "girl", "babe", "honey", "sweetie",
        "now", "then", "already", "again", "too", "as well", "anyway", "anyways", "though", "really", "seriously",
        "for now", "for today", "for tonight", "for the day", "for the night", "for a bit", "for a sec",
        "for a second", "for a moment", "for a minute", "for a while", "right now", "right away", "at once",
        "i think", "i guess", "i suppose", "i mean", "haha", "ha", "lol",
        "can you", "could you", "would you", "will you", "would you please", "could you please", "can you please",
        "would you mind", "do you mind", "i need you to", "i want you to", "i'd like you to", "you should",
        "you can", "go ahead and", "time to", "it's time to", "let's", "let's just", "that's",
        "and that's", "ok so", "okay so", "oh well", "oh and",
        // round 2, from the dev set's misses:
        "ugh", "argh", "jeez", "geez", "man", "dude", "i got it", "i get it", "i know", "i understand",
        "thanks for your help", "thanks for the help", "thank you for your help", "thank you for the help",
        "thanks for that", "thank you for that",
        // round 3 (dev2's misses; its traps and StopPhraseRound3TrapTests written first):
        "a sec", "a second", "a moment", "a minute", "can we", "could we", "if that's okay", "if that's ok",
        "if you don't mind", "thank you kindly", "thanks kindly", "thanks for the chat", "thank you for the chat",
        "thanks for chatting", "thank you for chatting", "thanks for talking", "thank you for talking",
    ]

    static let coreList: [([String], Outcome)] = {
        var list: [([String], Outcome)] = []
        for p in voiceCores { list.append((p.split(separator: " ").map(String.init), .stopVoice)) }
        for p in endCores { list.append((p.split(separator: " ").map(String.init), .endTalk)) }
        return list
    }()
    static let fillerList: [[String]] = fillers.map { $0.split(separator: " ").map(String.init) }
}
