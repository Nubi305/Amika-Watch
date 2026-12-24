import Foundation

// Real tasks step 2 (docs/briefs/real-tasks.md), timers and cancels: whole turns said the way people say them, read as
// the plain order the hands already know. Only a whole turn: "pasta timer for 10 minutes" is "set a pasta timer for 10
// minutes"; "count down 15 minutes", "could you time 6 minutes for me" and "let me know when 40 minutes are up" are
// "set a timer for ..."; "actually never mind the timer" is "cancel the timer". Anything more is left as said.

enum HandsSaidOrders {
    static let lead = #"^\W*(?:(?:hey|ok|okay|so|just|actually|amika|please|oh|um|uh|alright|now)\b\W*)*"#
    static let asking = #"(?:(?:can|could|would|will)\s+you\s+(?:please\s+)?)?"#
    static let number = #"(?:\d+(?:\.\d+)?|an?|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|thirteen|fourteen|fifteen|sixteen|seventeen|eighteen|nineteen|twenty(?:[ -](?:one|two|three|four|five|six|seven|eight|nine))?|thirty(?:[ -]five)?|forty(?:[ -]five)?|fifty|sixty|ninety|half an?)"#
    static let length = "(" + number + #"\s*(?:-\s*)?(?:seconds?|secs?|minutes?|mins?|hours?|hrs?)(?:\s+and\s+a\s+half)?)"#
    static let tail = #"(?:\s+for\s+me)?(?:\s+please)?\W*$"#
    static let notName = #"(?!(?:a|an|the|my|this|that|your|set|start|new|another|kitchen\s+timer\b)\b)"#
    static let patterns: [String] = [
        // 0: "pasta timer for 10 minutes", "a tea timer of 4 minutes".
        lead + #"(?:an?\s+)?"# + notName + #"([a-z]+)\s+timer\s+(?:for|of)\s+"# + length + tail,
        // 1: "count down 15 minutes", "could you time 6 minutes for me".
        lead + asking + #"(?:count\s*down|time)\s+(?:from\s+)?"# + length + tail,
        // 2: "let me know when 40 minutes are up", "tell me when ten minutes have passed".
        lead + asking + #"(?:let\s+me\s+know|tell\s+me|ping\s+me|buzz\s+me)\s+when\s+"# + length
            + #"\s+(?:is|are|has|have)\s+(?:up|passed|gone\s+by|over|done)"# + tail,
        // 3: "actually never mind the timer", "never mind that reminder", "forget the 7am alarm".
        lead + #"(?:never\s*mind|forget)\s+((?:the|that|this|my)\s+(?:[\w:.'-]+\s+){0,2}(?:timer|alarm|reminder))"# + #"(?:\s+please)?\W*$"#,
        // 4: "I've got to be up at 5:30am tomorrow", "I have to get up early tomorrow, like 5", "i gotta be up at 5
        //    tomorrow set an alarm": a wake-up, when the rest is only its time and day.
        lead + #"(?:i've\s+got\s+to|i\s+have\s+to|i\s+gotta|i\s+got\s+to|i\s+need\s+to|gotta)\s+(?:be\s+up|get\s+up|wake\s+up)(?:\s+early)?\s+(.+?)(?:\W+(?:so\s+)?(?:set|make)\s+(?:an|my|the|me\s+an)\s+alarm(?:\s+for\s+me)?)?(?:\s+please)?\W*$"#,
        // 5: "i dont need the saturday alarm anymore": a cancel of it.
        lead + #"i\s+(?:dont|don't|do\s+not)\s+need\s+((?:the|my|that|this)\s+(?:[\w:.'-]+\s+){0,2}(?:alarm|timer|reminder))(?:\s+any\s*more|\s+now)?\W*$"#,
        // 6: "turn off the six thirty one": the alarm at that time.
        lead + #"(?:turn|switch|shut)\s+off\s+(?:the|my)\s+((?:\d{1,2}(?::\d{2})?\s*(?:am|pm)?|(?:one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve)(?:\s+(?:o'clock|fifteen|thirty|forty[ -]five))?(?:\s*(?:am|pm|a\.m\.|p\.m\.))?))\s+one\W*$"#,
        // 7: "I wonder if I have anything Wednesday afternoon" is "do I have anything Wednesday afternoon".
        lead + #"(?:i\s+wonder|i\s+was\s+wondering|i'm\s+wondering|wondering)\s+(?:if|whether)\s+i\s+(?:have|got)\s+(anything|something)\b(.*)$"#,
        // 8 (ask-right step 6): "could you make an alarm for 7:15am tomorrow", "create a new timer for 5 minutes": a
        //    new one, made; never a change of one they have ("make" alone reads as a move).
        lead + #"(?:(?:can|could|would|will)\s+you\s+(?:please\s+)?|please\s+)?(?:make|create)\s+(?:me\s+)?(an?|another|a\s+new|a\s+second|one\s+more)\s+((?:alarm|timer)\s+(?:for|at|of)\s+\S.*)$"#,
    ]
    static let compiled = patterns.map(HandsPattern.init)
    static var allPatternsCompile: Bool { patterns.allSatisfy(HandsPattern.compiles) && wakeWords.regex != nil }

    /// Only a time and a day, with "like / around / at / by" before the time: "at 5:30am tomorrow", "tomorrow, like 5".
    static let wakeWords = HandsPattern(#"^(?:(?:at|by|like|around|about|for|tomorrow|today|tonight|monday|tuesday|wednesday|thursday|friday|saturday|sunday|morning|in the morning|\d{1,2}(?::\d{2})?\s*(?:am|pm|a\.m\.|p\.m\.)?|o'clock)\b\W*)+$"#)
    static func wakeTime(_ rest: String) -> String? {
        let flat = HandsReminder.clockWords(rest).lowercased()
        guard wakeWords.matches(flat), let time = HandsPattern(#"\d{1,2}(?::\d{2})?\s*(?:am|pm|a\.m\.|p\.m\.)?"#).search(flat)?.group(0) else { return nil }
        let day = HandsPattern(#"\b(?:tomorrow|today|monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b"#).search(flat)?.group(0)
        return "at \(time.trimmingCharacters(in: .whitespaces))" + (day.map { " \($0)" } ?? "")
    }

    /// The plain order their whole turn is, or the turn as it was.
    static func order(_ text: String) -> String {
        let s = text.lowercased()
        if let m = compiled[0].search(s), let name = m.group(1), let length = m.group(2) { return "set a \(name) timer for \(length)" }
        for p in compiled[1...2] { if let m = p.search(s), let length = m.group(1) { return "set a timer for \(length)" } }
        if let m = compiled[3].search(s), let thing = m.group(1) { return "cancel \(thing)" }
        if let m = compiled[7].search(s), let what = m.group(1) { return "do i have \(what)\(m.group(2) ?? "")" }
        if let m = compiled[4].search(s), let rest = m.group(1), let when = wakeTime(rest) { return "wake me up \(when)" }
        if let m = compiled[5].search(s), let thing = m.group(1) { return "cancel \(thing)" }
        if let m = compiled[6].search(s), let time = m.group(1) { return "turn off the \(time) alarm" }
        if let m = compiled[8].search(s), let det = m.group(1), let rest = m.group(2) {
            return "set \(["a", "an"].contains(det) ? det : "another") \(rest)"
        }
        return text
    }
}
