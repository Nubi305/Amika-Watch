import Foundation

// ask-right steps 3 and 4 (docs/briefs/ask-right.md): more whole turns said the way people say them, read as the plain
// order the hands' rules already know. Rules only: no model call. Step 4 rebuilt it by structure: for each hand, small
// sets of verbs, object words and slot shapes that combine, so a phrasing nobody listed is still read.
//
// What keeps it from doing harm (each has a test that fails with it off, HandsSaidMoreTests):
// - It is asked only when the rules read nothing in the turn as said (Hands.said): no form reads over an order the
//   rules already take.
// - Every form is anchored to the whole turn, so talk that only mentions a timer or the weather is left as said.
// - A form's order is used only when the rules read it (Hands.said checks).
// - A slot that carries the person's free words (a reminder's thing, a message, a list item, an event's title) is
//   named in `free`; Hands.made acts only after the phrase screen is clear of each one, said as their own.
// - Their words are moved, never rewritten: only a day name cut short in a day slot ("fri") is read in full.
// Swift only: the Bridge has no port of HandsSaidOrders, and its own hands (bridge/reminders.py) are not changed here.

enum HandsSaidMore {
    struct Form {
        let pattern: String
        let order: String
        /// The groups that carry the person's free words.
        var free: [Int] = []
        /// The groups that are a day slot.
        var days: [Int] = []
    }
    struct Read: Equatable {
        let order: String
        let free: [String]
    }

    static let lead = HandsSaidOrders.lead
    /// An order put to her.
    static let ask = #"(?:(?:(?:can|could|would|will)\s+you|i\s+need\s+you\s+to|i\s+want\s+you\s+to|i'd\s+like\s+you\s+to|go\s+ahead\s+and|please)\s+(?:please\s+)?(?:just\s+)?)?"#
    /// A wish said to her.
    /// The ask said, never left out: "tell Dana the joke was bad" is talk, "can you tell Dana I'm late" is an order.
    static let asked = String(ask.dropLast())
    static let want = #"(?:(?:can|could|may)\s+i\s+(?:get|have)|let\s+me\s+(?:get|have)|lemme\s+(?:get|have)|give\s+me|get\s+me|gimme|i\s+need|i\s+want|i'd\s+like|i\s+would\s+like|i'll\s+need|we\s+need|need)"#
    static let end = #"(?:[\s,]+(?:please|pls|plz|for\s+me|thanks|thank\s+you|real\s+quick|quickly|now|right\s+now))*\W*$"#
    static let length = HandsSaidOrders.length
    /// A clock time they can only mean one way: am or pm is said.
    static let clockNC = #"\d{1,2}(?::\d{2})?\s*(?:am|pm|a\.m\.|p\.m\.)"#
    static let clock = "(" + clockNC + ")"
    static let shortDay = "(?:mon|tues?|weds?|thurs?|fri|sat|sun)"
    static let dayNC = "(?:today|tonight|tomorrow|monday|tuesday|wednesday|thursday|friday|saturday|sunday|" + shortDay + ")"
    static let day = "(" + dayNC + ")"
    static let partNC = "(?:morning|afternoon|evening|night)"
    static let dayPart = "((?:this\\s+)?" + partNC + "|tonight|" + dayNC + #"(?:\s+"# + partNC + ")?)"
    /// A timer's name: one word that is no part of the order itself.
    static let name = #"(?!(?:a|an|the|my|this|that|your|new|another|one|quick|set|start|run|make|begin|do|create|get|have|give|gimme|need|want|like|me|up|on|off|kick|fire|put|throw|stick|pop|please|timer|countdown|for|of|to|at|i|can|could|would|will|you)\b)([a-z]+)"#
    static let listName = #"((?:shopping|grocery|groceries|packing|to-?do|todo)(?:\s+list)?|[a-z]+\s+list)"#
    /// Who: a name as typed, with its capital, or "my sister".
    static let person = #"((?-i:[A-Z][a-z]+(?:\s[A-Z][a-z]+)?)|my\s+[a-z]+)"#

    // MARK: timers

    static let det = #"(?:(?:an?|the|my|another|one|a\s+new|a\s+quick)\s+)?"#
    static let timerVerb = #"(?:(?:set|start|run|make|begin|do|create|kick\s+off|fire\s+up|put\s+on|throw\s+on|stick\s+on|pop\s+on|get|have|let'?s\s+(?:do|have|get|start|set))(?:\s+me)?(?:\s+up)?|"# + want + ")"
    static let timerAsk = ask + "(?:" + timerVerb + #"\s+)?"#
    static let timerWord = "(?:timer|countdown)"
    static let timerPrep = #"(?:\s+(?:for|of|to|at|lasting|that's|thats)|:|,)?"#
    static let timers: [Form] = [
        // verb × timer × length: "start a pasta timer 10 minutes", "countdown for 5 minutes"
        Form(pattern: lead + timerAsk + det + name + #"\s+"# + timerWord + timerPrep + #"\s+"# + length + end, order: "set a $1 timer for $2"),
        Form(pattern: lead + timerAsk + det + timerWord + timerPrep + #"\s+"# + length + end, order: "set a timer for $1"),
        // verb × length × timer: "give me a 10 minute egg timer", "i need a 3 minute timer"
        Form(pattern: lead + timerAsk + det + length + #"\s+"# + name + #"\s+"# + timerWord + end, order: "set a $2 timer for $1"),
        Form(pattern: lead + timerAsk + det + length + #"\s+"# + timerWord + end, order: "set a timer for $1"),
        // the name after "for": "a 10 minute timer for the eggs", "timer for the laundry, 40 minutes"
        Form(pattern: lead + timerAsk + det + length + #"\s+"# + timerWord + #"\s+(?:for|on)\s+(?:the\s+|my\s+)?"# + name + end, order: "set a $2 timer for $1"),
        Form(pattern: lead + timerAsk + det + timerWord + #"\s+(?:for|on)\s+(?:the\s+|my\s+)?"# + name + #"(?:,|\s+for|\s+of)?\s+"# + length + end, order: "set a $1 timer for $2"),
        // "timer, 12 minutes, for the pasta"
        Form(pattern: lead + timerAsk + det + timerWord + timerPrep + #"\s+"# + length + #",?\s+(?:for|on)\s+(?:the\s+|my\s+)?"# + name + end, order: "set a $2 timer for $1"),
        // length on the clock: "put 10 minutes on the clock", "stick 5 minutes on the timer for the eggs"
        Form(pattern: lead + ask + "(?:(?:put|stick|pop|throw|set)|" + want + #")\s+"# + length + #"\s+on\s+(?:the|a|my)\s+(?:clock|timer)\s+for\s+(?:the\s+|my\s+)?"# + name + end,
             order: "set a $2 timer for $1"),
        Form(pattern: lead + ask + "(?:(?:put|stick|pop|throw|set)|" + want + #")\s+"# + length + #"\s+on\s+(?:the|a|my)\s+(?:clock|timer)"# + end, order: "set a timer for $1"),
        Form(pattern: lead + ask + #"(?:time|count)\s+me\s+(?:down\s+)?(?:for\s+|from\s+)?"# + length + end, order: "set a timer for $1"),
        Form(pattern: lead + ask + #"(?:start\s+)?(?:count(?:ing)?\s*down|time)\s+(?:from\s+)?"# + length + #"\s+(?:for|on)\s+(?:the\s+|my\s+)?"# + name + end, order: "set a $2 timer for $1"),
        Form(pattern: lead + ask + #"start\s+(?:counting|timing)\s+(?:down\s+)?(?:from\s+)?"# + length + end, order: "set a timer for $1"),
        // reads
        Form(pattern: lead + #"how\s+(?:much\s+)?(?:long|time|longer)(?:'s|\s+is|\s+do\s+i\s+have|\s+have\s+i\s+got)?\s+(?:left|remaining|to\s+go)\s+(?:on|for|with)\s+(?:the|my)\s+timer"# + end,
             order: "how long is left on the timer"),
        Form(pattern: lead + #"how\s+(?:long|much\s+time|much\s+longer|many\s+minutes)\s+(?:is\s+there\s+|do\s+i\s+have\s+|have\s+i\s+got\s+|are\s+)?(?:left\s+)?(?:on|until|till|before)\s+(?:the|my)\s+(?:[a-z]+\s+)?timer(?:\s+(?:goes\s+off|is\s+done|ends|finishes|is\s+up|rings))?"# + end,
             order: "how long is left on the timer"),
        Form(pattern: lead + #"how(?:'?s|\s+is)\s+(?:the|my)\s+timer\s+(?:doing|going|looking|coming\s+along)"# + end, order: "how long is left on the timer"),
        Form(pattern: lead + #"(?:(?:are\s+there|do\s+i\s+have|have\s+i\s+got|got)\s+)?any\s+timers?\s+(?:on|going|running|set|left|active)(?:\s+right\s+now|\s+now)?"# + end,
             order: "what timers are running"),
        Form(pattern: lead + #"(?:is|are)\s+(?:there\s+)?(?:a|my|the)\s+timers?\s+(?:still\s+)?(?:on|going|running|set|active)"# + end, order: "what timers are running"),
        Form(pattern: lead + #"(?:which|what)\s+timers\s+(?:are|do\s+i\s+have|have\s+i\s+got)(?:\s+(?:on|going|running|set|active))?(?:\s+right\s+now|\s+now)?"# + end,
             order: "what timers are running"),
        // cancels
        Form(pattern: lead + ask + #"(?:kill|end|scrap|ditch|drop|lose|get\s+rid\s+of|shut\s+off|switch\s+off|dismiss|clear|stop|cancel)\s+(?:the|my|that)\s+((?:[a-z]+\s+)?timer)"# + end,
             order: "cancel the $1"),
        Form(pattern: lead + #"(?:you\s+can\s+)?"# + ask + #"(?:kill|end|scrap|stop|cancel|turn\s+off)\s+(?:the|my|that)\s+countdown"# + end, order: "cancel the timer"),
        // the timer named, then "cancel it": "this timer is too long, cancel it"
        Form(pattern: lead + #"(?:this|that|the|my)\s+(timer|alarm)\b[^,.;!?]{0,40}[,.;!]\s*"# + ask + #"(?:cancel|stop|kill|end|scrap|turn\s+off|switch\s+off|get\s+rid\s+of)\s+it"# + end, order: "cancel the $1"),
    ]

    // MARK: reminders

    static let remindWord = #"(?:an?|another|a\s+second|a\s+new|one\s+more)\s+(?:quick\s+)?reminder"#
    static let remindHead = #"(?:(?:set|make|create|add|save|put\s+in|put|schedule|leave|get|have)(?:\s+me)?(?:\s+up)?\s+"# + remindWord
        + #"|reminder|nudge\s+me|ping\s+me|give\s+me\s+a\s+(?:nudge|shout|heads\s+up)|don'?t\s+let\s+me\s+forget|make\s+sure\s+i\s+(?:remember|don'?t\s+forget)|help\s+me\s+remember)"#
    /// A wish for one ("i need a reminder …") is an order only with its when: "i need a reminder that things get
    /// better" is talk.
    static let remindWish = want + #"\s+"# + remindWord
    static let remindWhen = #"(?:at|for|by|around|in|on|this|tomorrow|tonight|today|"# + dayNC + #")\b[^,]{0,40}?"#
    /// What follows the head: an optional when, then "to / about / that" and the thing. Talk has no such join
    /// ("reminder at 5pm went off while i was driving").
    static let remindRest = #"((?:(?:at|for|by|around|in|on|this|tomorrow|tonight|today|"# + dayNC + #")\b[^,]{0,40}?\s+)?(?:to|about|that)\s+.+?)"#
    static let forgetHead = #"(?:don'?t\s+let\s+me\s+forget|make\s+sure\s+i\s+(?:remember|don'?t\s+forget)|help\s+me\s+remember)"#
    /// A when said whole at the turn's end: a day or a part of it with its hour, or a clock with am or pm.
    static let whenTail = #"(?:(?:tonight|today|tomorrow|this\s+(?:morning|afternoon|evening)|"# + dayNC + #")(?:\s+"# + partNC + #")?\s+at\s+\d{1,2}(?::\d{2})?(?:\s*(?:am|pm))?|at\s+"# + clockNC + #"(?:\s+"# + dayNC + ")?)"
    static let reminders: [Form] = [
        Form(pattern: lead + ask + remindHead + #":?\s+"# + remindRest + end, order: "remind me $1", free: [1]),
        // the thing first, its when at the end: "don't let me forget the cake tin tonight at 8"
        Form(pattern: lead + ask + forgetHead + #"\s+(?!to\b|about\b|that\b)(.+?)\s+("# + whenTail + ")" + end, order: "remind me $2 about $1", free: [1]),
        Form(pattern: lead + remindWish + #":?\s+("# + remindWhen + #"\s+(?:to|about|that)\s+.+?)"# + end, order: "remind me $1", free: [1]),
        Form(pattern: lead + remindWish + #"\s+("# + remindWhen + #"):\s*(.+?)"# + end, order: "remind me $1 to $2", free: [2]),
        Form(pattern: lead + ask + remindHead + #"\s+((?:at|for|by|around|in|on|this|tomorrow|tonight|today|"# + dayNC + #")\b[^,:]{0,40}?):\s*(.+?)"# + end, order: "remind me $1 to $2", free: [2]),
        // the when with its hour, then a comma or a dash, then the thing: "set a reminder for 5, ring the vet"
        Form(pattern: lead + ask + remindHead + #"\s+((?:at|for|by|around|on|this|tomorrow|tonight|today|"# + dayNC + #")\b(?=[^,:]*\d)[^,:]{0,40}?)(?:,\s+|\s+[-–]\s+)(?!and\b|but\b|so\b|or\b)(.+?)"# + end, order: "remind me $1 to $2", free: [2]),
        Form(pattern: lead + #"((?:at|in|on|this|tomorrow|tonight|today|"# + dayNC + #")\b[^,]{0,40}?),?\s+"# + ask + #"remind\s+me\s+((?:to|about|that)\s+.+?)"# + end, order: "remind me $1 $2", free: [2]),
        Form(pattern: lead + #"(?:which|what)\s+reminders\s+(?:are|r|do\s+i\s+have|have\s+i\s+got)(?:\s+(?:coming\s+up|set|left|on|today|tomorrow))?"# + end, order: "what reminders do i have"),
        Form(pattern: lead + #"what\s+have\s+i\s+asked\s+you\s+to\s+remind\s+me\s+(?:about|of)"# + end, order: "what reminders do i have"),
        Form(pattern: lead + #"what\s+are\s+you\s+(?:reminding\s+me|supposed\s+to\s+remind\s+me)\s+(?:about|of)"# + end, order: "what reminders do i have"),
        Form(pattern: lead + ask + #"(?:read|list|show|tell)\s+(?:me\s+)?(?:out\s+)?(?:my|the)\s+reminders"# + end, order: "what reminders do i have"),
        Form(pattern: lead + #"(?:do\s+i|have\s+i)\s+(?:still\s+)?(?:have|got)\s+(?:any\s+)?reminders(?:\s+(?:set|left|coming\s+up|today))?"# + end, order: "what reminders do i have"),
        Form(pattern: lead + #"any\s+reminders\s+(?:set|left|coming\s+up|today|for\s+today)"# + end, order: "what reminders do i have"),
    ]

    // MARK: alarms

    static let alarmVerb = #"(?:(?:set|make|create|add|put\s+on|put\s+in|schedule|start|get|have|do)(?:\s+me)?(?:\s+up)?|"# + want + ")"
    static let alarmAsk = ask + "(?:" + alarmVerb + #"\s+)?"#
    static let alarmDet = #"(?:(?:an?|the|my|another|one|a\s+new)\s+)?"#
    static let atClock = #"(?:(?:at|for|by|around)\s+)?"# + clock
    static let onDay = #"(?:(?:on|for|this)\s+)?"# + day + #"(?:\s+"# + partNC + ")?"
    static let wake = #"(?:wake\s+me(?:\s+up)?|get\s+me\s+up|i\s+(?:want|wanna|need|would\s+like|'d\s+like)\s+(?:to\s+)?(?:wake\s+up|get\s+up|be\s+up|be\s+awake)|make\s+sure\s+i(?:'m|\s+am)\s+(?:up|awake)|make\s+sure\s+i\s+(?:wake\s+up|get\s+up))"#
    static let alarms: [Form] = [
        // verb × alarm × clock × day, in the orders the language allows
        Form(pattern: lead + alarmAsk + alarmDet + #"alarm\s+"# + atClock + #",?\s+"# + onDay + end, order: "set an alarm for $1 $2", days: [2]),
        Form(pattern: lead + alarmAsk + alarmDet + #"alarm\s+"# + onDay + #",?\s+"# + atClock + end, order: "set an alarm for $2 $1", days: [1]),
        Form(pattern: lead + alarmAsk + alarmDet + #"alarm\s+"# + atClock + end, order: "set an alarm for $1"),
        Form(pattern: lead + alarmAsk + alarmDet + clock + #"\s+alarm(?:,?\s+"# + onDay + ")?" + end, order: "set an alarm for $1 $2", days: [2]),
        Form(pattern: lead + alarmAsk + alarmDet + day + #"\s+alarm\s+"# + atClock + end, order: "set an alarm for $2 $1", days: [1]),
        Form(pattern: lead + day + #",?\s+"# + clock + #"\s+alarm"# + end, order: "set an alarm for $2 $1", days: [1]),
        // a wake-up
        Form(pattern: lead + ask + wake + #"\s+"# + atClock + #"(?:,?\s+"# + onDay + ")?" + end, order: "set an alarm for $1 $2", days: [2]),
        Form(pattern: lead + ask + wake + #"\s+"# + onDay + #",?\s+"# + atClock + end, order: "set an alarm for $2 $1", days: [1]),
        // reads
        Form(pattern: lead + #"(?:when|what\s+time)(?:'s|\s+is|\s+does)\s+my\s+(?:next\s+)?alarm(?:\s+(?:going\s+off|go\s+off|set\s+for|set|at|ring|ringing))?"# + end, order: "what alarms do i have"),
        Form(pattern: lead + #"what\s+time\s+am\s+i\s+(?:waking|getting)\s+up(?:\s+tomorrow)?"# + end, order: "what alarms do i have"),
        Form(pattern: lead + #"(?:what|which)\s+alarms\s+(?:do\s+i\s+have|have\s+i\s+got|are)(?:\s+(?:set|on|going|active))?(?:\s+right\s+now|\s+now)?"# + end, order: "what alarms do i have"),
        Form(pattern: lead + #"(?:do\s+i\s+have|have\s+i\s+got|did\s+i\s+set|is\s+there|are\s+there)\s+(?:an|any|my)\s+alarms?(?:\s+(?:set|on))?(?:\s+for\s+"# + dayNC + #"(?:\s+"# + partNC + ")?)?" + end,
             order: "what alarms do i have"),
        Form(pattern: lead + ask + #"(?:show|list|read|tell)\s+(?:me\s+)?(?:out\s+)?(?:my|the)\s+alarms"# + end, order: "what alarms do i have"),
        // cancels
        Form(pattern: lead + ask + #"(?:kill|scrap|ditch|drop|lose|get\s+rid\s+of|dismiss|clear|remove|delete|stop)\s+(?:the|my|that)\s+((?:"# + clockNC + #"\s+|"# + dayNC + #"\s+)?alarm)"# + end,
             order: "cancel the $1"),
    ]

    // MARK: calendar

    static let calVerb = #"(?:put|add|stick|pop|throw|schedule|book|pencil(?:\s+in)?|create|make|set\s+up|log|note|mark|block(?:\s+out)?|slot(?:\s+in)?)"#
    static let calWord = "(?:calendar|schedule|diary|agenda|planner)"
    /// A day or a clock time somewhere in what follows: an add names when.
    static let hasWhen = #"(?=.*\b(?:"# + clockNC + "|" + dayNC + #")\b)"#
    static let calendar: [Form] = [
        // adds: verb × thing × "on my calendar" × when
        Form(pattern: lead + ask + calVerb + #"\s+(.+?)\s+(?:on|in|into|to|onto|down\s+in|down\s+on)\s+(?:my|the|our)\s+"# + calWord + #"(?:\s+(.+?))?"# + end,
             order: "add $1 $2 to my calendar", free: [1, 2]),
        Form(pattern: lead + ask + #"(?:new|create|add|make|schedule|set\s+up)\s+(?:an?\s+)?(?:new\s+)?(?:calendar\s+)?(?:event|appointment|meeting|entry)(?:\s+(?:for|called|named|titled))?:?\s+"# + hasWhen + "(.+?)" + end,
             order: "add $1 to my calendar", free: [1]),
        Form(pattern: lead + #"i(?:'ve|\s+have)\s+(?:got\s+)?(?:an?\s+|the\s+)?"# + hasWhen + #"(.+?),?\s+(?:so\s+)?(?:can\s+you\s+)?(?:put|add|stick|pop)\s+(?:it|that)\s+(?:on|in|to)\s+(?:my|the|our)\s+"# + calWord + end,
             order: "add $1 to my calendar", free: [1]),
        Form(pattern: lead + #"calendar\s+(?:entry|event)\s+(?:for\s+)?"# + hasWhen + "(.+?)" + end, order: "add $1 to my calendar", free: [1]),
        Form(pattern: lead + #"calendar(?:(?:\s+add|\s+entry|\s+event)?:\s*|\s+add\s+)"# + hasWhen + "(.+?)" + end, order: "add $1 to my calendar", free: [1]),
        Form(pattern: lead + ask + #"(?:block\s+off|block\s+out|keep|hold)\s+((?:"# + clockNC + "|" + dayNC + #")(?:\s+(?:on|at|this)?\s*(?:"# + clockNC + "|" + dayNC + #"))?)(?:\s+free)?\s+for\s+(.+?)"# + end,
             order: "add $2 $1 to my calendar", free: [2]),
        Form(pattern: lead + ask + #"(?:schedule|pencil\s+in|block\s+out|block\s+off|slot\s+in|book)\s+"# + hasWhen + "(.+?)" + end, order: "add $1 to my calendar", free: [1]),
        // reads: question × calendar word × day
        Form(pattern: lead + #"what(?:'?s|\s+is)\s+(?:on|in)\s+(?:my|the)\s+(?:calendar|schedule|diary|agenda|planner|plate)(?:\s+(?:for|on|like))?(?:\s+"# + dayPart + ")?" + end,
             order: "what's on my calendar $1", days: [1]),
        Form(pattern: lead + #"what\s+(?:do\s+i\s+have|have\s+i\s+got|am\s+i\s+doing|i\s+got)(?:\s+(?:on|going\s+on|planned|scheduled|lined\s+up|booked|coming\s+up))?(?:\s+(?:for|on))?\s+"# + dayPart + end,
             order: "what's on my calendar $1", days: [1]),
        Form(pattern: lead + #"(?:do\s+i\s+have|have\s+i\s+got|got|is\s+there|are\s+there|i\s+got)\s+(?:anything|something|any\s+(?:meetings|appointments|plans|events|calls))(?:\s+(?:on|planned|scheduled|booked|going\s+on|in\s+(?:my|the)\s+(?:calendar|diary)))?(?:\s+(?:for|on))?\s+"# + dayPart + end,
             order: "what's on my calendar $1", days: [1]),
        Form(pattern: lead + #"am\s+i\s+(?:free|busy|booked|booked\s+up|doing\s+anything)\s+(?:on\s+)?"# + dayPart + end, order: "what's on my calendar $1", days: [1]),
        Form(pattern: lead + #"how\s+(?:busy|booked|full|packed)\s+(?:am\s+i|is\s+my\s+day|is\s+my\s+calendar)\s+(?:on\s+)?"# + dayPart + end, order: "what's on my calendar $1", days: [1]),
        Form(pattern: lead + #"how(?:\s+does|\s+is|'s)\s+(?:my\s+)?"# + dayPart + #"\s+look(?:ing)?"# + end, order: "what's on my calendar $1", days: [1]),
        Form(pattern: lead + #"what\s+does\s+(?:my\s+)?"# + dayPart + #"\s+look\s+like"# + end, order: "what's on my calendar $1", days: [1]),
        Form(pattern: lead + ask + #"(?:(?:tell|show)\s+me\s+)?what\s+(?:my\s+)?"# + dayPart + #"\s+looks\s+like"# + end, order: "what's on my calendar $1", days: [1]),
        Form(pattern: lead + #"what(?:'?s|\s+is)\s+(?:my\s+)?"# + dayPart + #"\s+looking\s+like"# + end, order: "what's on my calendar $1", days: [1]),
        Form(pattern: lead + #"what\s+(?:do\s+i\s+have|have\s+i\s+got|am\s+i\s+doing|i\s+got)(?:\s+(?:on|going\s+on|planned|scheduled|lined\s+up|booked|coming\s+up))?\s+(?:later|later\s+on|later\s+today|for\s+the\s+rest\s+of\s+(?:the|my)\s+day)"# + end,
             order: "what's on my calendar today"),
        Form(pattern: lead + #"anything\s+(?:on|planned|happening|going\s+on|booked)\s+(?:for\s+|on\s+)?"# + dayPart + end, order: "what's on my calendar $1", days: [1]),
        Form(pattern: lead + #"what(?:'?s|\s+is)\s+(?:happening|going\s+on|planned|coming\s+up|on)\s+(?:for\s+|on\s+)?"# + dayPart + end, order: "what's on my calendar $1", days: [1]),
        Form(pattern: lead + ask + #"(?:show|read|tell|give)\s+(?:me\s+)?(?:my|the)\s+(?:calendar|schedule|agenda|diary)(?:\s+for)?(?:\s+"# + dayPart + ")?" + end,
             order: "what's on my calendar $1", days: [1]),
    ]

    // MARK: lists

    static let listPut = "(?:add|put|stick|pop|throw|chuck|jot|write|note|get|whack|bung|toss)"
    static let listOwner = #"(?:the|my|our)\s+"#
    static let lists: [Form] = [
        Form(pattern: lead + ask + listPut + #"\s+(.+?)\s+(?:on|onto|to|in|into|down\s+on|on\s+to)\s+"# + listOwner + listName + end, order: "add $1 to my $2", free: [1]),
        Form(pattern: lead + ask + listPut + #"\s+(.+?)\s+(?:on|to)\s+(shopping|groceries|packing)"# + end, order: "add $1 to my $2 list", free: [1]),
        Form(pattern: lead + listName + #"(?:\s+add:?\s+|:\s*(?:add\s+)?|\s+needs\s+)(.+?)"# + end, order: "add $2 to my $1", free: [2]),
        Form(pattern: lead + #"(?:i|we)\s+need\s+(.+?)\s+(?:on|for)\s+"# + listOwner + listName + end, order: "add $1 to my $2", free: [1]),
        Form(pattern: lead + #"(?:(?:i|we)(?:'re|\s+are|'m|\s+am)\s+(?:out\s+of|low\s+on|running\s+low\s+on)|(?:i|we)\s+need(?:\s+(?:more|some))?)\s+(.+?),?\s+(?:so\s+)?(?:add|put|stick)\s+(?:it|that|them|some)\s+(?:on|to)\s+"# + listOwner + listName + end,
             order: "add $1 to my $2", free: [1]),
        Form(pattern: lead + #"(?:what(?:'?s|\s+is)|what\s+all\s+is|what\s+do\s+i\s+have|what\s+have\s+i\s+got|what\s+did\s+i\s+put|what\s+do\s+i\s+still\s+have)\s+(?:left\s+)?(?:on|in)\s+"# + listOwner + listName + end,
             order: "whats on my $1"),
        Form(pattern: lead + ask + #"(?:read|show|tell|give)\s+(?:me\s+)?(?:out\s+)?"# + listOwner + listName + end, order: "whats on my $1"),
        Form(pattern: lead + #"what\s+do\s+(?:i|we)\s+(?:still\s+)?need\s+(?:from|on|for)\s+"# + listOwner + listName + end, order: "whats on my $1"),
        Form(pattern: lead + ask + #"(?:take|remove|cross|scratch|strike|delete|drop|knock|tick|check)\s+(.+?)\s+(?:off|from|off\s+of)\s+"# + listOwner + listName + end,
             order: "take $1 off my $2", free: [1]),
        Form(pattern: lead + ask + #"(?:clear|empty|wipe|erase|reset|scrap|bin)\s+(?:out\s+)?"# + listOwner + listName + end, order: "clear the $1"),
        Form(pattern: lead + ask + #"(?:delete|remove|clear|wipe)\s+everything\s+(?:on|from|off)\s+"# + listOwner + listName + end, order: "clear the $1"),
        Form(pattern: lead + ask + #"start\s+"# + listOwner + listName + #"\s+over"# + end, order: "clear the $1"),
    ]

    // MARK: weather

    static let weatherAsk = #"(?:is\s+it\s+going\s+to|is\s+it\s+gonna|is\s+it\s+supposed\s+to|is\s+it\s+meant\s+to|is\s+it|will\s+it|it\s+gonna|does\s+it\s+look\s+like|(?:do\s+you\s+)?think\s+it(?:'ll|\s+will)|are\s+we\s+(?:getting|expecting|due)(?:\s+any)?|should\s+i\s+expect(?:\s+any)?|any\s+chance\s+of|chance\s+of|any|is\s+there(?:\s+going\s+to\s+be)?(?:\s+any)?|will\s+there\s+be(?:\s+any)?|we\s+getting(?:\s+any)?)"#
    static let weatherDay = #"(?:\s+(?:on|for|in\s+the|later|expected|coming))*(?:\s+"# + dayPart + ")?"
    /// A weather question after "um" or "oh" is talk on its way somewhere (HandsRound22Tests, HandsRound24Tests):
    /// only a plain start is read.
    static let plainLead = #"^\W*(?:(?:hey|ok|okay|amika|please)\b\W*)*"#
    static let weather: [Form] = [
        // question × rain or snow × day (never the bare "snow tomorrow")
        Form(pattern: plainLead + weatherAsk + #"\s+(?:be\s+)?(rain|snow)(?:ing|y)?"# + weatherDay + end, order: "is it going to $1 $2", days: [2]),
        Form(pattern: plainLead + #"(?:what(?:'?s|\s+is)|how(?:'?s|\s+is)|what\s+will|how\s+will)\s+(?:the\s+)?(?:weather|forecast)(?:\s+(?:be|like|looking|look|doing|going\s+to\s+be|gonna\s+be|saying|say))*(?:\s+(?:outside|out\s+there|out))?(?:\s+(?:for|on))?\s+"# + dayPart + end,
             order: "whats the forecast for $1", days: [1]),
        Form(pattern: plainLead + #"(?:what(?:'?s|\s+is)|how(?:'?s|\s+is))\s+(?:the\s+)?(?:weather|forecast)(?:\s+(?:like|looking|doing|saying))*(?:\s+(?:outside|out\s+there|out))?(?:\s+right\s+now|\s+now)?"# + end,
             order: "hows the weather today"),
        Form(pattern: plainLead + #"(?:what(?:'?s|\s+is)|how(?:'?s|\s+is))\s+it\s+(?:like|looking)\s+(?:outside|out\s+there|out)(?:\s+right\s+now|\s+now|\s+today)?"# + end, order: "hows the weather today"),
        Form(pattern: plainLead + #"(?:weather|forecast)(?:\s+report)?(?:\s+(?:for|on))?\s+"# + dayPart + end, order: "whats the forecast for $1", days: [1]),
        Form(pattern: plainLead + #"is\s+"# + day + #"\s+(?:supposed\s+to|meant\s+to|going\s+to|gonna)\s+be\s+(rain|snow)y"# + end, order: "is it going to $2 $1", days: [1]),
        Form(pattern: plainLead + ask + #"(?:tell\s+me|give\s+me|show\s+me|what(?:'?s|\s+is)|how(?:'?s|\s+is))\s+"# + day + #"'?s\s+(?:weather|forecast)(?:\s+(?:like|looking))?"# + end, order: "whats the forecast for $1", days: [1]),
        Form(pattern: plainLead + #"(?:what(?:'?s|\s+is)|what\s+will)\s+the\s+temp(?:erature)?(?:\s+(?:be|like|going\s+to\s+be|gonna\s+be|looking\s+like))*(?:\s+(?:for|on))?\s+"# + dayPart + end, order: "whats the temperature $1", days: [1]),
        Form(pattern: plainLead + #"how\s+(?:cold|hot|warm|chilly)\s+(?:will\s+it\s+(?:be|get)|is\s+it\s+going\s+to\s+(?:be|get)|is\s+it\s+gonna\s+(?:be|get)|does\s+it\s+get)(?:\s+(?:on|for))?\s+"# + dayPart + end, order: "whats the temperature $1", days: [1]),
        Form(pattern: plainLead + #"(?:do\s+i|will\s+i|am\s+i\s+going\s+to|should\s+i)\s+(?:need|want|take|bring|pack|carry)\s+(?:an?\s+|my\s+)?(?:umbrella|brolly)(?:\s+(?:for|on))?(?:\s+"# + dayPart + ")?" + end,
             order: "do i need an umbrella $1", days: [1]),
        Form(pattern: plainLead + #"(?:what(?:'?s|\s+is)|how(?:'?s|\s+is))\s+the\s+temp(?:erature)?(?:\s+(?:like|looking|outside|out\s+there|out|right\s+now|now))*"# + end, order: "whats the temperature outside"),
        Form(pattern: plainLead + #"how\s+(?:cold|hot|warm|chilly)\s+is\s+it(?:\s+(?:outside|out\s+there|out|right\s+now|now|today))*"# + end, order: "whats the temperature outside"),
    ]

    // MARK: music

    static let musicWord = "(?:music|songs|tunes|stuff)"
    /// What the music is for, said after it: "while I cook", "for dinner", "in the background". Short, and only
    /// after a play verb and a known mood.
    static let musicFor = #"(?:\s+on)?(?:\s+(?:while|for|in|as|during)\s+[a-z' ]{1,30}?)?"#
    static let musicThing = "(?:music|song|track|tune|tunes|playlist|album|audio)"
    /// The moods and genres the music reader knows (HandsMusic.moodWords): a closed set, so "put on some weight" and
    /// "play some football" are read by no form.
    static let mood = "(" + HandsMusic.moodAlternatives + ")"
    static let playVerb = #"(?:play|put\s+on|throw\s+on|stick\s+on|pop\s+on|queue\s+up|cue\s+up|spin|blast|let'?s\s+(?:hear|have)|(?:can|could)\s+(?:we|i)\s+(?:have|hear)|i\s+(?:want|wanna|would\s+like|'d\s+like)\s+to\s+(?:hear|listen\s+to))"#
    static let music: [Form] = [
        // play verb × some / something × a known mood × what it is for
        Form(pattern: lead + ask + playVerb + #"\s+(?:me\s+)?(?:some|a\s+bit\s+of|a\s+little)\s+"# + mood + #"(?:\s+"# + musicWord + ")?" + musicFor + end, order: "play some $1 music"),
        Form(pattern: lead + ask + playVerb + #"\s+(?:me\s+)?something\s+"# + mood + musicFor + end, order: "play something $1"),
        Form(pattern: lead + ask + playVerb + #"\s+(?:me\s+)?"# + mood + #"\s+"# + musicWord + musicFor + end, order: "play some $1 music"),
        Form(pattern: lead + ask + #"(?:put|stick|throw|pop|get)\s+(?:some\s+|a\s+bit\s+of\s+)?"# + mood + #"\s+"# + musicWord + #"\s+on"# + musicFor + end, order: "play some $1 music"),
        Form(pattern: lead + #"(?:(?:have\s+you\s+)?got|do\s+you\s+have)\s+any\s+"# + mood + #"\s+"# + musicWord + musicFor + end, order: "play some $1 music"),
        // a wish × a known mood × "music"
        Form(pattern: lead + "(?:" + want + #"|i'?d\s+love|i'?m\s+in\s+the\s+mood\s+for|i\s+fancy|how\s+about|start)\s+(?:some\s+|a\s+bit\s+of\s+|a\s+little\s+)?"# + mood + #"\s+"# + musicWord + musicFor + end, order: "play some $1 music"),
        // no mood, what it is to do: "play something to drown out the humming" ("something for the kids" stays talk)
        Form(pattern: lead + ask + playVerb + #"\s+(?:me\s+)?(?:something|anything|some\s+"# + musicWord + #")\s+to\s+[a-z' ]{1,40}"# + end, order: "play some music"),
        // controls: verb × the music (a bare "pause", "stop", "next" or "skip" is never read)
        Form(pattern: lead + ask + #"(?:stop|pause|halt|kill|cut|hold|turn\s+off|shut\s+off|switch\s+off)\s+(?:the|this|that|my)\s+"# + musicThing + end, order: "pause the music"),
        Form(pattern: lead + ask + #"turn\s+(?:the|this|that|my)\s+"# + musicThing + #"\s+off"# + end, order: "pause the music"),
        Form(pattern: lead + ask + #"pause\s+(?:this|that|it)"# + end, order: "pause the music"),
        Form(pattern: lead + ask + #"(?:resume|unpause|continue|carry\s+on\s+with|carry\s+on|keep\s+playing|restart)\s+(?:the|my|that|this)\s+"# + musicThing + #"(?:\s+again|\s+back\s+up)?"# + end,
             order: "resume the music"),
        Form(pattern: lead + ask + #"(?:play\s+(?:the|my)\s+music\s+again|turn\s+the\s+music\s+back\s+on|start\s+the\s+music\s+(?:again|back\s+up))"# + end, order: "resume the music"),
        Form(pattern: lead + ask + #"(?:skip|change)\s+(?:this|the|that)\s+(?:song|track|tune|one)"# + end, order: "next song"),
        Form(pattern: lead + ask + #"(?:play|go\s+to|skip\s+to|put\s+on)\s+(?:the\s+)?next\s+(?:song|track|tune|one)"# + end, order: "next song"),
        Form(pattern: lead + ask + #"next\s+(?:track|tune)"# + end, order: "next song"),
        Form(pattern: lead + ask + #"(?:go\s+back\s+(?:a|one)\s+(?:song|track)|(?:play|go\s+back\s+to|go\s+to|put\s+on)\s+(?:the\s+)?(?:previous|last)\s+(?:song|track|tune|one)(?:\s+again)?|previous\s+(?:track|tune))"# + end,
             order: "previous song"),
    ]

    // MARK: messages and calls

    static let msgWord = "(?:text|txt|message|msg|imessage|note|line)"
    static let msgJoin = #"(?:\s+saying|\s+that\s+says|\s+to\s+say|\s+that|\s+(?:telling|to\s+tell|and\s+tell)\s+(?:him|her|them)(?:\s+that)?|\s+and\s+say|\s+(?:to|and)\s+let\s+(?:him|her|them)\s+know(?:\s+that)?|:)\s+"#
    /// After "a message to Ines", a comma also opens the words.
    static let msgJoinOrComma = "(?:" + msgJoin + #"|,\s+)"#
    static let msgSize = #"(?:an?\s+)?(?:quick\s+|short\s+)?"#
    static let compose: [Form] = [
        // send verb × who × a message × join × their words
        Form(pattern: lead + ask + #"(?:send|shoot|drop|fire|write|give|ping)\s+"# + person + #"\s+"# + msgSize + msgWord + msgJoin + "(.+?)" + #"\W*$"#,
             order: "send $1 a message saying $2", free: [2]),
        Form(pattern: lead + ask + #"(?:send|shoot|fire\s+off|write|drop|type)\s+"# + msgSize + msgWord + #"\s+to\s+"# + person + msgJoinOrComma + "(.+?)" + #"\W*$"#,
             order: "send $1 a message saying $2", free: [2]),
        Form(pattern: lead + ask + #"(?:text|txt|message|msg|ping|imessage)\s+"# + person + msgJoin + "(.+?)" + #"\W*$"#, order: "send $1 a message saying $2", free: [2]),
        Form(pattern: lead + asked + #"tell\s+"# + person + #"\s+(?:that\s+)?(.+?)"# + #"\W*$"#, order: "send $1 a message saying $2", free: [2]),
        // no words yet: she asks what it should say
        Form(pattern: lead + ask + #"(?:send|shoot|drop|write|fire\s+off)\s+"# + person + #"\s+"# + msgSize + msgWord + end, order: "text $1"),
        Form(pattern: lead + ask + #"(?:send|shoot|drop|write|fire\s+off|type)\s+"# + msgSize + msgWord + #"\s+to\s+"# + person + end, order: "text $1"),
        // "can you message Ravi for me?" is asked; with no ask a question mark makes it a question ("text Sam?")
        Form(pattern: lead + asked + #"(?:text|txt|message|msg)\s+"# + person + end, order: "text $1"),
        Form(pattern: lead + #"(?:text|txt|message|msg)\s+"# + person + #"(?:[\s,]+(?:please|pls|for\s+me|now|real\s+quick))+[\s.!]*$"#, order: "text $1"),
        // a wish to write to someone, with no words: she asks what it should say and opens nothing
        Form(pattern: lead + #"(?:i\s+(?:want|need|wanna|gotta|have)\s+to|i\s+(?:'d|would)\s+like\s+to|i'd\s+like\s+to|let'?s|let\s+me)\s+(?:text|txt|message|msg|(?:send|write)\s+"# + msgSize + msgWord + #"\s+to)\s+"# + person + end, order: "text $1"),
        Form(pattern: lead + #"(?:new|a)\s+"# + msgWord + #"\s+(?:to|for)\s+"# + person + end, order: "text $1"),
        // calls
        Form(pattern: lead + ask + #"give\s+"# + person + #"\s+a\s+(?:quick\s+)?(?:call|ring|bell|buzz|phone\s+call)"# + end, order: "call $1"),
        Form(pattern: lead + ask + #"(?:call|ring|phone)\s+"# + person + #"\s+up"# + end, order: "call $1"),
        Form(pattern: lead + ask + #"(?:call|ring)\s+up\s+"# + person + end, order: "call $1"),
        Form(pattern: lead + ask + #"get\s+"# + person + #"\s+on\s+the\s+(?:phone|line)"# + end, order: "call $1"),
        Form(pattern: lead + ask + #"(?:make|start|place)\s+a\s+(?:phone\s+)?call\s+(?:to|with)\s+"# + person + end, order: "call $1"),
        Form(pattern: lead + ask + #"(?:call|ring|phone)\s+"# + person + #"\s+(?:on|via|with|over|using)\s+facetime"# + end, order: "facetime $1"),
        Form(pattern: lead + ask + #"(?:start|make|do)\s+a\s+(?:facetime|video\s+call|facetime\s+call)\s+(?:to|with)\s+"# + person + end, order: "facetime $1"),
        Form(pattern: lead + ask + #"(?:video\s*call|facetime\s+with)\s+"# + person + end, order: "facetime $1"),
    ]

    // MARK: health

    static let showMy = #"(?:what\s+was|how\s+was|what(?:'?s|\s+is|\s+are)|how(?:'?s|\s+is)|show\s+me|check|tell\s+me|give\s+me|read\s+me|pull\s+up)\s+my\s+"#
    static let health: [Form] = [
        Form(pattern: lead + ask + #"(?:how\s+(?:well\s+|much\s+|long\s+|many\s+hours\s+)?did\s+i\s+(?:sleep|rest)|how\s+(?:much|many\s+hours\s+of)\s+sleep\s+did\s+i\s+get|how\s+many\s+hours\s+did\s+i\s+(?:sleep|get)|did\s+i\s+(?:sleep\s+(?:well|ok|okay|alright|enough|badly)|get\s+(?:enough|much|any)\s+sleep)|"#
             + showMy + #"sleep(?:\s+(?:like|score|data|stats|report|numbers))?|(?:show\s+me|check|tell\s+me|give\s+me|how\s+was|what\s+was)\s+last\s+night'?s\s+sleep|sleep\s+(?:report|stats|score|data))(?:\s+last\s+night)?"# + end, order: "how did i sleep last night"),
        Form(pattern: lead + ask + #"(?:how\s+many\s+steps(?:\s+(?:have\s+i|did\s+i|i've|ive))?(?:\s+(?:done|taken|got|walked|gotten|made|take|do|get|walk))?|how\s+far\s+have\s+i\s+walked|"#
             + showMy + #"(?:step\s+count|steps)|(?:my\s+)?(?:step\s+count|steps)|how\s+am\s+i\s+doing\s+(?:on|for)\s+steps)(?:\s+(?:so\s+far\s+today|so\s+far|today|for\s+today))?"# + end, order: "how many steps today"),
        Form(pattern: lead + ask + "(?:" + showMy + #"|measure\s+my\s+|take\s+my\s+)(?:heart\s*rate|pulse|heartbeat|bpm)(?:\s+(?:right\s+now|now|today|at\s+the\s+moment|doing|like|looking|at))*"# + end,
             order: "what is my heart rate today"),
        Form(pattern: lead + #"is\s+my\s+(?:heart\s*rate|pulse)\s+(?:normal|ok|okay|high|low|fine|up|elevated)(?:\s+(?:right\s+now|now|today|at\s+the\s+moment))?"# + end, order: "what is my heart rate today"),
    ]

    // MARK: places and facts

    static let food = "(?:pizza|sushi|coffee|thai|indian|chinese|mexican|italian|burger|brunch|breakfast|lunch|dinner|ramen|taco|vegan|vegetarian|sandwich|noodle|curry|kebab|bagel|ice\\s+cream)"
    static let other: [Form] = [
        // a kind of food only: "find me a high place" is not for Maps
        Form(pattern: lead + ask + #"find\s+(?:me\s+)?(?:an?|some)\s+("# + food + #")\s+(?:place|spot|joint|restaurant|shop)(?:\s+(?:near\s+me|nearby|around\s+here|close\s+by|near\s+here))?"# + end,
             order: "find a $1 place near me"),
        Form(pattern: lead + #"how\s+many\s+([a-z]+)\s+in\s+an?\s+([a-z]+)"# + end, order: "how many $1 are in a $2"),
    ]

    /// Turns the rules read, but not as said: "unpause the music" holds "pause the music", and "what does my day look
    /// like" is today, not the next 24 hours. Read before them.
    static let firsts: [(pattern: HandsPattern, order: String)] = [
        (HandsPattern(lead + ask + #"unpause\s+(?:the|my|that|this)\s+"# + musicThing + end), "resume the music"),
        (HandsPattern(lead + #"(?:(?:(?:tell|show)\s+me\s+)?what\s+my\s+day\s+looks\s+like|what\s+does\s+my\s+day\s+look\s+like|what(?:'?s|\s+is)\s+my\s+day\s+looking\s+like|how\s+does\s+my\s+day\s+look|how(?:'?s|\s+is)\s+my\s+day\s+looking)(?:\s+today)?"# + end), "what's on my calendar today"),
    ]

    static let forms: [Form] = timers + reminders + alarms + calendar + lists + weather + music + compose + health + other
    static let compiled: [(pattern: HandsPattern, form: Form)] = forms.map { (HandsPattern($0.pattern), $0) }
    static let shortDays: [(HandsPattern, String)] = [
        ("mon", "monday"), ("tues?", "tuesday"), ("weds?", "wednesday"), ("thurs?", "thursday"), ("fri", "friday"),
        ("sat", "saturday"), ("sun", "sunday"),
    ].map { (HandsPattern(#"\b"# + $0.0 + #"\b"#), $0.1) }
    static var allPatternsCompile: Bool { compiled.allSatisfy { $0.pattern.regex != nil } && firsts.allSatisfy { $0.pattern.regex != nil } && shortDays.allSatisfy { $0.0.regex != nil } }

    /// A day slot's short name in full: "fri" is "friday". Only ever given a day slot's words.
    static func fullDay(_ said: String) -> String {
        shortDays.reduce(said) { $1.0.sub($1.1, $0) }
    }

    /// The longest turn a form reads: an order is short, and a pasted page is never matched against every form.
    static let longest = 200

    /// The plain orders their whole turn may be, in the forms' order, each with the free words it carries.
    static func reads(_ text: String) -> [Read] {
        guard text.count <= longest else { return [] }
        var out: [Read] = []
        for (pattern, form) in compiled {
            guard let m = pattern.search(text) else { continue }
            var order = form.order
            var free: [String] = []
            for i in (1...5).reversed() {
                var said = (m.group(i) ?? "").trimmingCharacters(in: .whitespaces)
                if form.days.contains(i) { said = fullDay(said.lowercased()) }
                if form.free.contains(i), !said.isEmpty { free.append(said) }
                order = order.replacingOccurrences(of: "$\(i)", with: said)
            }
            out.append(Read(order: SpokenForms.oneSpace(order).trimmingCharacters(in: .whitespaces), free: free))
        }
        return out
    }
}
