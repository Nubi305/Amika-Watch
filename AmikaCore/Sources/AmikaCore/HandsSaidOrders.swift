import Foundation

// Real tasks step 2 (docs/briefs/real-tasks.md), timers and cancels: whole turns said the way people say them, read as
// the plain order the hands already know. Only a whole turn: "pasta timer for 10 minutes" is "set a pasta timer for 10
// minutes"; "count down 15 minutes", "could you time 6 minutes for me" and "let me know when 40 minutes are up" are
// "set a timer for ..."; "actually never mind the timer" is "cancel the timer". Anything more is left as said.

enum HandsSaidOrders {
    static let lead = #"^\W*(?:(?:hey|ok|okay|so|just|actually|amika|please|oh|um|uh|alright)\b\W*)*"#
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
        // 4: "I wonder if I have anything Wednesday afternoon" is "do I have anything Wednesday afternoon".
        lead + #"(?:i\s+wonder|i\s+was\s+wondering|i'm\s+wondering|wondering)\s+(?:if|whether)\s+i\s+(?:have|got)\s+(anything|something)\b(.*)$"#,
    ]
    static let compiled = patterns.map(HandsPattern.init)
    static var allPatternsCompile: Bool { patterns.allSatisfy(HandsPattern.compiles) }

    /// The plain order their whole turn is, or the turn as it was.
    static func order(_ text: String) -> String {
        let s = text.lowercased()
        if let m = compiled[0].search(s), let name = m.group(1), let length = m.group(2) { return "set a \(name) timer for \(length)" }
        for p in compiled[1...2] { if let m = p.search(s), let length = m.group(1) { return "set a timer for \(length)" } }
        if let m = compiled[3].search(s), let thing = m.group(1) { return "cancel \(thing)" }
        if let m = compiled[4].search(s), let what = m.group(1) { return "do i have \(what)\(m.group(2) ?? "")" }
        return text
    }
}
