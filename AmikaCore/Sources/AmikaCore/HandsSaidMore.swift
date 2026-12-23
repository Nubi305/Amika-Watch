import Foundation

// ask-right step 3 (docs/briefs/ask-right.md, the lead's message of 2026-12-23): more whole turns said the way people
// say them, read as the plain order the hands' rules already know, as HandsSaidOrders does (it calls this when none of
// its own forms fit). Rules only: no model call. Each form is anchored to the whole turn and closed, so talk that
// only mentions a timer or the weather is left as said; every slot in the plain order is the person's own words, moved.
// What reads the plain order (and vets it, and asks first where AGENT.md says so) is unchanged. Swift only: the Bridge
// has no port of HandsSaidOrders, and its own hands (bridge/reminders.py) are not changed here.

enum HandsSaidMore {
    static let lead = HandsSaidOrders.lead
    static let asking = HandsSaidOrders.asking
    static let length = HandsSaidOrders.length
    static let end = #"(?:\s+(?:please|pls|plz|for\s+me|thanks|thank\s+you))*\W*$"#
    static let clock = #"(\d{1,2}(?::\d{2})?\s*(?:am|pm|a\.m\.|p\.m\.))"#
    static let dayWord = "(?:today|tonight|tomorrow|monday|tuesday|wednesday|thursday|friday|saturday|sunday)"
    static let day = "(" + dayWord + ")"
    static let dayPart = "((?:this\\s+)?(?:morning|afternoon|evening)|tonight|" + dayWord + #"(?:\s+(?:morning|afternoon|evening|night))?)"#
    static let want = #"(?:(?:can|could)\s+i\s+(?:get|have)|let\s+me\s+(?:get|have)|lemme\s+(?:get|have)|give\s+me|i\s+need|i\s+want|i'd\s+like|i\s+would\s+like|need)"#
    static let name = HandsSaidOrders.notName + "([a-z]+)"
    static let listName = #"((?:shopping|grocery|groceries|packing|to-?do)(?:\s+list)?|[a-z]+\s+list)"#
    static let person = "([A-Z][a-z]+)"

    /// Day names cut short before a time or a part of the day ("thurs at 4pm", "sat morning"): read in full.
    static let shortDays: [(HandsPattern, String)] = [
        ("mon", "monday"), ("tues?", "tuesday"), ("weds?", "wednesday"), ("thurs?", "thursday"), ("fri", "friday"),
        ("sat", "saturday"), ("sun", "sunday"),
    ].map { (HandsPattern(#"\b"# + $0.0 + #"\b(?=\s+(?:at\s+\d|\d{1,2}(?::\d{2})?\s*(?:am|pm)|morning|afternoon|evening|night))"#), $0.1) }

    /// (the whole turn, the plain order with $1…$3 for what they said).
    static let forms: [(String, String)] = [
        // timers
        (lead + "(?:an?\\s+)?" + name + #"\s+timer\s+"# + length + end, "set a $1 timer for $2"),
        (lead + asking + "(?:" + want + #"\s+)?(?:an?\s+)?"# + length + #"\s+timer"# + end, "set a timer for $1"),
        (lead + asking + #"put\s+"# + length + #"\s+on\s+the\s+(?:clock|timer)"# + end, "set a timer for $1"),
        (lead + asking + #"time\s+me\s+for\s+"# + length + end, "set a timer for $1"),
        (lead + #"how(?:'?s|\s+is)\s+(?:the|my)\s+timer\s+(?:doing|going|looking)"# + end, "how long is left on the timer"),
        (lead + #"(?:are\s+there\s+)?any\s+timers\s+(?:on|going|running|set)(?:\s+right\s+now|\s+now)?"# + end, "what timers are running"),
        (lead + asking + #"(?:reset|set|make)\s+(?:the|my)\s+((?:[a-z]+\s+)?timer)\s+(?:to\s+)?"# + length + #"(?:\s+instead)?"# + end,
         "change the $1 to $2"),
        // reminders
        (lead + #"reminder\s+(at\s+"# + clock + #")\s+(?:to\s+)?(.+?)"# + end, "remind me $1 to $3"),
        (lead + #"(?:which|what)\s+reminders\s+(?:are|r)\s+(?:coming\s+up|set|left|on)"# + end, "what reminders do i have"),
        (lead + #"what\s+have\s+i\s+asked\s+you\s+to\s+remind\s+me\s+(?:about|of)"# + end, "what reminders do i have"),
        (lead + asking + #"read\s+(?:out\s+)?my\s+reminders"# + end, "what reminders do i have"),
        (lead + #"do\s+i\s+(?:still\s+)?have\s+(?:any\s+)?reminders(?:\s+set)?"# + end, "what reminders do i have"),
        // alarms
        (lead + #"alarm\s+(?:for\s+|at\s+)?"# + clock + #"(?:\s+(?:on\s+)?"# + day + ")?" + end, "set an alarm for $1 $2"),
        (lead + "(?:" + want + #"\s+)?an\s+alarm\s+(?:at|for)\s+"# + clock + #"(?:\s+(?:on\s+)?"# + day + ")?" + end, "set an alarm for $1 $2"),
        (lead + asking + #"set\s+an?\s+"# + clock + #"\s+alarm\s+(?:for|on)\s+"# + day + end, "set an alarm for $1 $2"),
        (lead + #"i\s+(?:want|wanna|would\s+like|'d\s+like)\s+(?:to\s+)?(?:wake\s+up|get\s+up|be\s+up)\s+at\s+"# + clock + #"(?:\s+(?:on\s+)?"# + day + ")?" + end,
         "set an alarm for $1 $2"),
        (lead + #"when\s+is\s+my\s+alarm\s+(?:going\s+off|set\s+for)"# + end, "what alarms do i have"),
        (lead + #"what\s+time\s+am\s+i\s+(?:waking|getting)\s+up"# + end, "what alarms do i have"),
        (lead + asking + #"(?:get\s+rid\s+of|cancel|delete|remove|kill)\s+(?:the|my)\s+"# + clock + #"\s+one"# + end, "turn off the $1 alarm"),
        (lead + asking + #"(?:push|set|move)\s+(?:the|my)\s+alarm\s+(?:back\s+|forward\s+)?to\s+"# + clock + #"(?:\s+instead)?"# + end, "move my alarm to $1"),
        // calendar
        (lead + #"what\s+does\s+my\s+day\s+look\s+like"# + end, "what do i have going on today"),
        (lead + #"(?:have\s+i\s+got|do\s+i\s+have|got)\s+(?:any\s+)?meetings\s+"# + dayPart + end, "do i have anything $1"),
        (lead + #"how\s+(?:does|is)\s+"# + dayPart + #"\s+look(?:ing)?"# + end, "do i have anything $1"),
        (lead + #"new\s+event:?\s+(.+?\s+at\s+"# + clock + ")" + end, "add $1 to my calendar"),
        (lead + #"calendar\s+add:?\s+(.+?\s+at\s+"# + clock + ")" + end, "add $1 to my calendar"),
        // lists
        (lead + listName + #"\s+add:?\s+(.+?)"# + end, "add $2 to my $1"),
        (lead + #"i\s+need\s+(.+?)\s+on\s+(?:the|my)\s+"# + listName + end, "add $1 to my $2"),
        (lead + asking + #"add\s+(.+?)\s+to\s+(shopping|groceries|packing)"# + end, "add $1 to my $2 list"),
        (lead + #"what\s+all\s+is\s+on\s+(?:the|my)\s+"# + listName + end, "whats on my $1"),
        (lead + #"(?:what'?s|what\s+is)\s+left\s+on\s+(?:the|my)\s+"# + listName + end, "whats on my $1"),
        (lead + asking + #"(?:delete|remove|clear)\s+everything\s+(?:on|from|off)\s+(?:the|my)\s+"# + listName + end, "clear the $1"),
        (lead + asking + #"start\s+(?:the|my)\s+"# + listName + #"\s+over"# + end, "clear the $1"),
        // weather
        (lead + #"any\s+(rain|snow)\s+"# + dayPart + end, "is it going to $1 $2"),
        (lead + #"(rain|snow)\s+"# + dayPart + end, "is it going to $1 $2"),
        (lead + #"will\s+it\s+(rain|snow)\s+this\s+weekend"# + end, "is it going to $1 saturday"),
        (lead + #"is\s+it\s+(?:going\s+to|gonna)\s+be\s+wet\s+(?:on\s+)?"# + dayPart + end, "is it going to rain $1"),
        (lead + #"(?:what'?s|what\s+is|how'?s|how\s+is)\s+it\s+(?:like|looking)\s+(?:outside|out|out\s+there)"# + end, "hows the weather today"),
        (lead + #"what\s+will\s+the\s+weather\s+be\s+like\s+(?:on\s+)?"# + dayPart + end, "whats the forecast for $1"),
        // places
        (lead + asking + #"find\s+me\s+an?\s+(.+?)\s+place"# + end, "find a $1 place near me"),
        // music
        (lead + asking + #"pause\s+(?:this|that|it|the\s+song)"# + end, "pause the music"),
        (lead + asking + #"(?:carry\s+on\s+with|unpause|keep\s+playing|continue)\s+the\s+music"# + end, "resume the music"),
        (lead + #"i\s+(?:want|wanna|would\s+like|'d\s+like)\s+to\s+(?:hear|listen\s+to)\s+some\s+([a-z]+)"# + end, "play some $1"),
        // facts
        (lead + #"how\s+many\s+([a-z]+)\s+in\s+an?\s+([a-z]+)"# + end, "how many $1 are in a $2"),
        // messages and calls
        (lead + asking + #"give\s+"# + person + #"\s+a\s+(?:call|ring)"# + end, "call $1"),
        (lead + asking + #"call\s+"# + person + #"\s+on\s+facetime"# + end, "facetime $1"),
        (lead + asking + #"(?:drop|shoot)\s+"# + person + #"\s+a\s+(?:message|text)\s+saying\s+(.+?)"# + #"\W*$"#, "send $1 a message saying $2"),
        // health
        (lead + #"(?:what'?s|what\s+is)\s+my\s+(?:heart\s+rate|pulse)(?:\s+right\s+now|\s+now)?"# + end, "what is my heart rate today"),
        (lead + asking + #"check\s+my\s+(?:pulse|heart\s+rate)"# + end, "what is my heart rate today"),
        (lead + #"(?:my\s+)?step\s+count(?:\s+so\s+far|\s+today)?"# + end, "how many steps today"),
        (lead + #"did\s+i\s+sleep\s+(?:well|ok|okay|alright)(?:\s+last\s+night)?"# + end, "how did i sleep last night"),
    ]
    /// Names keep their capitals: these forms are matched as typed (`person` is case-sensitive).
    static let compiled: [(pattern: HandsPattern, cased: NSRegularExpression?, order: String)] = forms.map {
        (HandsPattern($0.0), $0.0.contains(person) ? try? NSRegularExpression(pattern: $0.0.replacingOccurrences(of: person, with: "(?-i:" + person + ")"),
                                                                              options: [.caseInsensitive]) : nil, $0.1)
    }
    static var allPatternsCompile: Bool {
        compiled.allSatisfy { $0.pattern.regex != nil } && shortDays.allSatisfy { $0.0.regex != nil }
            && forms.allSatisfy { !$0.0.contains(person) } == compiled.allSatisfy { $0.cased == nil }
    }

    /// The plain order their whole turn is, or the turn as it was.
    static func order(_ text: String) -> String {
        var said = text
        for (short, full) in shortDays {
            guard let regex = short.regex else { continue }
            said = regex.stringByReplacingMatches(in: said, range: NSRange(location: 0, length: (said as NSString).length), withTemplate: full)
        }
        for form in compiled {
            let found: HandsPattern.Match?
            if let cased = form.cased { found = HandsPattern(regex: cased).search(said) } else { found = form.pattern.search(said) }
            guard let m = found else { continue }
            var out = form.order
            for i in 1...3 { out = out.replacingOccurrences(of: "$\(i)", with: (m.group(i) ?? "").trimmingCharacters(in: .whitespaces)) }
            return SpokenForms.oneSpace(out).trimmingCharacters(in: .whitespaces)
        }
        return said == text ? text : said
    }
}
