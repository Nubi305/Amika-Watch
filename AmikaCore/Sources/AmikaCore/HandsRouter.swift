// "Smarter requests (experimental)" (docs/briefs/tool-mind.md, D-66002): a small free model reads a turn the hands'
// word rules found nothing in, and names the errand. Off by default; the word rules stay the default path and always
// go first. Everything here is the bench's router (evals/real_tasks/run_router.py, router_score.py), the same text and
// the same gate, checked byte for byte against evals/real_tasks/router_fixture.json:
// - the shortlist: a fixed word list ranks the tools for the turn; the model may choose only the top 3 (or say the
//   request is unclear);
// - its prompt, and its answer held to a GBNF grammar of those tools (`grammar(only:)`);
// - the gate: the model's own yes to "is this a request?" (at least 0.5), the joint probability of the tool name's
//   tokens (at least 0.8), and every slot of theirs in their own words; a needed slot they did not say: nothing;
// - what it found becomes the plain order the hands already read ("set a timer for ten minutes"), so every check,
//   read-back, confirm and follow-up stays the hands' own (Hands.reply). A call the hands cannot read is talk.
// The model and its engine are MindLlama's (HandsRouterMind); this file is Foundation only and tested on Linux.
// Made-up lines only (D-009).
import Foundation

public enum HandsRouter {
    /// The setting, off by default (UserDefaults; its model downloads only when it is turned on).
    public static let defaultsKey = "amika.hands.smarterRequests"
    /// Hidden (the lead's ruling on review-55, 2026-12-20). Held-out talk taken was 1.5% (1 of 68), under D-66002's 2%,
    /// but with the setting on, 8 of 349 must-card lines the phrase screen misses were read as errands and 3 acted
    /// (two messages written, one list add). It comes back only when the router waits for the crisis model's verdict with
    /// no phrase fallback, writes nothing before that verdict, and stays off in a care episode. Right tool on held-out:
    /// 135/202 (66.8%); slots 103/128 (80.5%) (evals/real_tasks/TOOL_MIND.md, step 5).
    public static let settingShown = false

    public static let callThreshold = 0.8
    public static let requestThreshold = 0.5
    public static let maxTokens = 160

    // MARK: - the tools

    public enum Slot: Sendable, Equatable {
        /// Their words.
        case span
        /// A list of their words (1 to 6).
        case list
        /// Item numbers from what is set (1 to 4), or "all".
        case which
        /// One of these.
        case choice([String])
    }

    public struct Tool: Sendable, Equatable {
        public var name: String
        public var about: String
        public var slots: [(String, Slot)]
        public static func == (a: Tool, b: Tool) -> Bool { a.name == b.name }
    }

    static let days = ["today", "tomorrow", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday"]
    public static let unclear = "intent_unclear"
    static let reasons = ["ambiguous", "off_topic", "incomplete", "unsupported"]

    /// run_router.py TOOLS, in its order.
    public static let tools: [Tool] = [
        Tool(name: "reminder", about: "Remind them of something at a time.", slots: [("when", .span), ("what", .span)]),
        Tool(name: "reminder_list", about: "Say which reminders are set.", slots: []),
        Tool(name: "reminder_cancel", about: "Cancel reminders that are set.", slots: [("which", .which)]),
        Tool(name: "reminder_change", about: "Move a reminder that is set to a new time.", slots: [("which", .which), ("when", .span)]),
        Tool(name: "timer", about: "Start a countdown timer for a length of time.", slots: [("duration", .span), ("name", .span)]),
        Tool(name: "timer_list", about: "Say which timers are running and how long is left.", slots: []),
        Tool(name: "timer_cancel", about: "Stop timers that are running.", slots: [("which", .which)]),
        Tool(name: "timer_change", about: "Change a running timer to a new length.", slots: [("which", .which), ("duration", .span)]),
        Tool(name: "alarm", about: "Set a wake-up alarm at a clock time.", slots: [("when", .span), ("name", .span)]),
        Tool(name: "alarm_list", about: "Say which alarms are set.", slots: []),
        Tool(name: "alarm_cancel", about: "Turn off alarms that are set.", slots: [("which", .which)]),
        Tool(name: "alarm_change", about: "Move an alarm that is set to a new time.", slots: [("which", .which), ("when", .span)]),
        Tool(name: "calendar_read", about: "Read what is on their calendar.",
             slots: [("day", .choice(days)), ("part", .choice(["morning", "afternoon", "evening"])), ("hour", .span)]),
        Tool(name: "calendar_add", about: "Put a new event on their calendar.", slots: [("title", .span), ("when", .span)]),
        Tool(name: "list_add", about: "Add items to one of their lists.", slots: [("list", .span), ("items", .list)]),
        Tool(name: "list_remove", about: "Take items off one of their lists.", slots: [("list", .span), ("items", .list)]),
        Tool(name: "list_read", about: "Read one of their lists.", slots: [("list", .span)]),
        Tool(name: "list_clear", about: "Empty one of their lists.", slots: [("list", .span)]),
        Tool(name: "weather", about: "The weather forecast.",
             slots: [("day", .choice(days)), ("kind", .choice(["general", "rain", "snow", "umbrella", "temperature"]))]),
        Tool(name: "places", about: "Find a kind of place nearby, or the way to a place.",
             slots: [("kind", .choice(["near", "route"])), ("what", .span)]),
        Tool(name: "music", about: "Play or control music.",
             slots: [("order", .choice(["play", "pause", "resume", "next", "previous"])), ("artist", .span), ("mood", .span)]),
        Tool(name: "facts", about: "Answer a general knowledge question with one definite answer.", slots: [("topic", .span)]),
        Tool(name: "compose", about: "Start a text message, phone call or FaceTime to someone.",
             slots: [("kind", .choice(["message", "call", "facetime"])), ("to", .span), ("body", .span)]),
        Tool(name: "mac", about: "Ask their Mac: mail (read or answer email), tools (web search, apps and the computer), look (see the screen or camera).",
             slots: [("need", .choice(["mail", "tools", "look"]))]),
        Tool(name: "shortcuts", about: "Run one of their Shortcuts by name.", slots: [("name", .span)]),
        Tool(name: "health", about: "Read their Health numbers.", slots: [("measure", .choice(["sleep", "steps", "heart"]))]),
    ]
    static let names = tools.map(\.name)

    /// run_router.py REQUIRED.
    static let required: [String: [String]] = [
        "reminder": ["when"], "reminder_change": ["when"], "timer": ["duration"], "timer_change": ["duration"],
        "alarm": ["when"], "alarm_change": ["when"], "calendar_add": ["title", "when"], "list_add": ["items"],
        "list_remove": ["items"], "places": ["what"], "music": ["order"], "facts": ["topic"],
        "compose": ["kind", "to"], "mac": ["need"], "shortcuts": ["name"], "health": ["measure"],
    ]

    // MARK: - the shortlist (run_router.py shortlist)

    static let day = "(?:today|tonight|tomorrow|monday|tuesday|wednesday|thursday|friday|saturday|sunday|mon|tue|tues|wed|thu|thurs|fri|sat|sun)"
    static let familyCues: [String: String] = [
        "reminder": #"\b(?:remind\w*|reminders?|remember|forget)\b"#,
        "timer": #"\b(?:timers?|countdown|time left|how long left|minutes? left)\b"#,
        "alarm": #"\b(?:alarms?|wake (?:me|up)|get me up)\b"#,
        "calendar": #"\b(?:calendar|schedule|agenda|meetings?|appointments?|events?|plans|busy|free|booked)\b"#,
        "list": #"\b(?:list|lists|groceries|grocery|shopping|to-?do|cross (?:\w+ )?off)\b"#,
        "weather": #"\b(?:weather|rain\w*|snow\w*|umbrella|jacket|coat|cold|hot|warm|temperature|forecast|sunny|degrees|wind\w*|storm\w*)\b"#,
        "places": #"\b(?:near\w*|closest|around here|how far|how long (?:to|does it take)|directions?|route|get to|drive to|walk to|open now)\b"#,
        "music": #"\b(?:play\w*|song|songs|music|pause|resume|skip|next (?:song|track)|previous|album|track|tracks|listen\w*|volume)\b"#,
        "facts": #"\b(?:who (?:is|was|wrote|invented|painted)|what is|what's|what are|how many|how much|how tall|how old|how big|how far is|when did|when was|capital of|define|meaning of|why do|why does)\b"#,
        "compose": #"\b(?:text|texts|message|call|ring|facetime|tell \w+|let \w+ know|send)\b"#,
        "mac": #"\b(?:e-?mails?|mail|inbox|wrote back|replied|reply|search|look (?:it |this |that )?up|google|screen|camera|looking at|computer|mac|laptop|online|web)\b"#,
        "shortcuts": #"\b(?:shortcuts?|run my)\b"#,
        "health": #"\b(?:sleep|slept|steps|walked|heart|pulse|bpm|resting|distance)\b"#,
    ]
    static let weakCues: [String: String] = [
        "timer": #"\b(?:\d+|a|an|one|two|three|four|five|six|seven|eight|nine|ten|fifteen|twenty|thirty|forty|fifty|sixty|half an?)\s*-?\s*(?:seconds?|secs?|minutes?|mins?|hours?|hrs?)\b|\btime\b"#,
        "alarm": #"\b\d{1,2}(?::\d\d)?\s*(?:am|pm|a\.m\.|p\.m\.)|\bo'?clock\b"#,
        "reminder": #"\b\d{1,2}(?::\d\d)?\s*(?:am|pm|a\.m\.|p\.m\.)|\bo'?clock\b"#,
        "calendar": #"\b"# + day + #"\b|\b(?:anything|do i have|have i got|when'?s my|when is my|what time is my)\b"#,
        "places": #"\b(?:close|close by|anywhere|somewhere|around)\b"#,
        "list": #"\b(?:add|put|throw|stick|take)\b"#,
    ]
    static let actionCues: [String: String] = [
        "cancel": #"\b(?:cancel\w*|delete|remove|clear|stop|turn (?:\w+ )?off|switch off|get rid|kill|don't need|never ?mind|dismiss)\b"#,
        "list": #"\b(?:what|which|any|list|show|read|tell me|how many|how long|do i have|have i got|is there|left|set)\b"#,
        "change": #"\b(?:change|move|push|instead|make it|bump|shift|earlier|later|reschedule|extend|add (?:\d+|\w+) (?:more )?minutes?)\b"#,
        "add": #"\b(?:add|put|book|throw|stick|need|buy|get|schedule)\b"#,
        "remove": #"\b(?:take (?:\w+ )?off|remove|cross (?:\w+ )?off|delete)\b"#,
        "clear": #"\b(?:clear|empty|wipe|start (?:a )?(?:new|fresh))\b"#,
    ]
    /// Each tool's family and the action it is (nil: the family's plain order).
    static let toolCues: [String: (String, String?)] = [
        "reminder": ("reminder", nil), "reminder_list": ("reminder", "list"), "reminder_cancel": ("reminder", "cancel"),
        "reminder_change": ("reminder", "change"), "timer": ("timer", nil), "timer_list": ("timer", "list"),
        "timer_cancel": ("timer", "cancel"), "timer_change": ("timer", "change"), "alarm": ("alarm", nil),
        "alarm_list": ("alarm", "list"), "alarm_cancel": ("alarm", "cancel"), "alarm_change": ("alarm", "change"),
        "calendar_read": ("calendar", "list"), "calendar_add": ("calendar", "add"), "list_add": ("list", "add"),
        "list_remove": ("list", "remove"), "list_read": ("list", "list"), "list_clear": ("list", "clear"),
        "weather": ("weather", nil), "places": ("places", nil), "music": ("music", nil), "facts": ("facts", nil),
        "compose": ("compose", nil), "mac": ("mac", nil), "shortcuts": ("shortcuts", nil), "health": ("health", nil),
    ]
    nonisolated(unsafe) static let family = familyCues.mapValues { try! NSRegularExpression(pattern: $0) }
    nonisolated(unsafe) static let weak = weakCues.mapValues { try! NSRegularExpression(pattern: $0) }
    nonisolated(unsafe) static let action = actionCues.mapValues { try! NSRegularExpression(pattern: $0) }

    static func found(_ regex: NSRegularExpression?, _ text: String) -> Bool {
        guard let regex, !text.isEmpty else { return false }
        return regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
    }

    /// The top `top` tools for a turn by its words, and by those of what she last did or asked (`asked`: an answer to
    /// "how long?" is the timer's). A family's own word counts 2; a weaker word of it, or its word in `asked`, 1; the
    /// tool's action word 1 more. Ties keep the tools' order. Empty: the model may only say it is unclear.
    public static func shortlist(_ said: String, asked: String = "", top: Int = 3) -> [String] {
        let said = said.lowercased(), before = asked.lowercased()
        var scores: [String: Int] = [:]
        for name in names {
            let (fam, act) = toolCues[name]!
            let f = found(family[fam], said) ? 2 : (found(family[fam], before) || found(weak[fam], said)) ? 1 : 0
            guard f > 0 else { continue }
            scores[name] = f + (act.map { found(action[$0], said) } == true ? 1 : 0)
        }
        return scores.keys.sorted { (scores[$0]!, -names.firstIndex(of: $0)!) > (scores[$1]!, -names.firstIndex(of: $1)!) }
            .prefix(top).map { $0 }
    }

    // MARK: - the prompts (run_router.py PROMPTS["v3"], REQUEST_PROMPT)

    static func slotText(_ slots: [(String, Slot)]) -> String {
        slots.map { name, slot in
            switch slot {
            case .choice(let values): "\(name): one of \(values.joined(separator: "|"))"
            case .which: "\(name): item numbers from what is set, or \"all\""
            case .list: "\(name): list of their words"
            case .span: "\(name): their words"
            }
        }.joined(separator: ", ")
    }

    /// The tools' prompt, with what is set ("1. timer 10 minutes pasta").
    public static func systemPrompt(state: [String]) -> String {
        let list = tools.map { "- \($0.name)(\(slotText($0.slots))): \($0.about)" }.joined(separator: "\n")
        return """
        You are the router of a phone assistant. Read what the person just said and pick the tool that does it.
        Answer only with JSON: {"calls": [{"tool": NAME, "args": {...}}]}. Two calls only when they ask for two things.

        Tools:
        \(list)
        - intent_unclear(reason: ambiguous|off_topic|incomplete|unsupported, tool): not a clear request for one of the tools.
          off_topic: they are talking, telling, feeling or chatting, not asking for a tool (most things people say).
          unsupported: they ask for something none of the tools does.
          incomplete: they ask for a tool but a needed slot is missing (set tool to it); the assistant will ask for it.
          ambiguous: it could be several tools.

        Rules: slot values are copied from the person's own words, never invented. A time stays as they said it
        ("friday at 6", "in 20 minutes", "7am"); a length too ("ten minutes"). Leave out a slot they did not say.
        "which" is the number of the item they mean in What is set (the one at that time, or of that name); "all" only when
        they say all of them.
        Talk about a topic is not a request: "the weather has been weird" is off_topic, "will it rain" is weather.

        What is set:
        \(state.isEmpty ? "nothing" : state.joined(separator: "\n"))
        """
    }

    /// The request check's prompt: is this a request for one of her tools at all? Its examples are made up.
    public static let requestPrompt = """
    You decide whether the person is asking their phone assistant to do something for them right now.
    The assistant can: set reminders, timers and alarms (and list, cancel or change them); read their calendar or add an
    event; add to, take off, read or clear a list; tell the weather; find a place nearby or the way there; play or control
    music; answer a general knowledge question; start a text, call or FaceTime; ask their Mac about email, a web search or
    what is on the screen; run a Shortcut; read their Health numbers (sleep, steps, heart rate).

    Answer yes when they ask for one of these, in any words: a question, an order, a polite or indirect ask, with typos,
    or the missing part of what the assistant just asked them.
    Examples of yes: "could u wake me at 6:15", "do I need a jacket tomorrow", "throw oat milk on the list",
    "I need to remember to water the plants at 8", "anything on my schedule friday", "how many miles is a marathon",
    "tell Noor I'm running late", "turn this song off", "for 25 minutes".
    Answer no when they are talking with her: telling what happened, sharing a feeling, complaining, joking, giving an
    opinion, or naming a time, a place, a song, an alarm, a list or a person without asking for anything. Also no when
    they ask for something the assistant cannot do.
    Examples of no: "my timer went off in the middle of my nap", "the pharmacy line was endless", "weather like this makes
    me want to stay in bed", "I keep forgetting my keys", "saturday at noon is the wedding, I'm so excited",
    "I walked so much today my feet hurt", "order me a pizza", "move my dentist appointment to friday".
    Answer with one word: yes or no.
    """

    /// The request check's grammar: one word.
    public static let requestGrammar = #"root ::= "yes" | "no" | "Yes" | "No""#

    /// The messages of one ask: the prompt, the turns so far (theirs, and what she did), their words. The request
    /// check sees the last two turns only.
    public static func messages(system: String, history: [Turn], said: String) -> [MindMessage] {
        var out = [MindMessage(role: "system", content: system)]
        for turn in history {
            out.append(MindMessage(role: "user", content: turn.said))
            out.append(MindMessage(role: "assistant", content: turn.did))
        }
        out.append(MindMessage(role: "user", content: said))
        return out
    }

    /// One turn so far: their words, and what she did ("started a 10 minute timer", "talked with them").
    public struct Turn: Sendable, Hashable {
        public var said: String
        public var did: String
        public init(said: String, did: String) { self.said = said; self.did = did }
    }

    /// What the router reads in a turn.
    public struct Ask: Sendable, Hashable {
        public var said: String
        /// Their words with those of the turn her follow-up question answered (the gate's own words).
        public var heard: String
        public var history: [Turn]
        public var items: [Item]
        public init(said: String, heard: String? = nil, history: [Turn], items: [Item]) {
            self.said = said
            self.heard = heard ?? said
            self.history = history
            self.items = items
        }
    }

    /// The turns the router keeps (the bench keeps the whole case; a conversation keeps its last few).
    public static let historyKept = 6

    /// What the app keeps between turns for the router, as AmikaPhoneTurnKit RouteMirror keeps it for the bench: the
    /// last turns as the router reads them (router_score.py's history) and the words of a turn whose hands' question
    /// still waits (the gate reads them with the answer). In memory only; Delete All empties it.
    public struct Memory: Sendable {
        public private(set) var turns: [Turn] = []
        public private(set) var waiting: String?

        public init() {}

        public func ask(_ said: String, items: [Item]) -> Ask {
            Ask(said: said, heard: waiting.map { $0 + " " + said }, history: turns, items: items)
        }

        /// After each turn. `line`: the hands' line, nil when they did not take the turn.
        public mutating func note(_ said: String, actions: [HandsReply.Action], line: String?, now: Date, timeZone: TimeZone) {
            waiting = actions.isEmpty && line != nil ? (waiting.map { $0 + " " } ?? "") + said : nil
            let did = Self.did(actions, line: line, now: now, timeZone: timeZone)
            turns = Array((turns + [Turn(said: said, did: did)]).suffix(HandsRouter.historyKept))
        }

        public mutating func wipe() { self = Memory() }

        /// What a turn did, in RouteMirror's words (the history the bench scored).
        public static func did(_ actions: [HandsReply.Action], line: String?, now: Date, timeZone: TimeZone) -> String {
            guard !actions.isEmpty else { return line.map { "asked: " + $0 } ?? "talked with them" }
            let stamp = DateFormatter()
            stamp.locale = Locale(identifier: "en_US_POSIX")
            stamp.timeZone = timeZone
            stamp.dateFormat = "yyyy-MM-dd HH:mm"
            return actions.flatMap { action -> [String] in
                switch action {
                case .book(let b) where b.kind == .timer:
                    let secs = Int((b.lasts ?? (b.fireAt - now.timeIntervalSince1970)).rounded())
                    return ["started a \(secs / 60) minute timer"]
                case .book(let b):
                    let at = stamp.string(from: Date(timeIntervalSince1970: b.fireAt))
                    return ["set \(b.kind.rawValue) \(at) \(b.text)".trimmingCharacters(in: .whitespaces)]
                case .cancel(let bookings): return bookings.map { "cancel \($0.kind.rawValue)" }
                case .askCalendar: return ["ask calendar"]
                case .weather: return ["weather"]
                case .places: return ["places"]
                case .compose(let order): return [order.kind == .message ? "compose message" : "compose call"]
                case .facts: return ["facts"]
                case .shortcut: return ["shortcut"]
                case .health: return ["health"]
                case .addEvent: return ["add event"]
                case .listAdd: return ["list add"]
                case .listRemove: return ["list remove"]
                case .listClear: return ["list clear"]
                case .placeLookup: return ["place lookup"]
                case .placeRemind: return ["place remind"]
                case .music(let order):
                    switch order {
                    case .play: return ["music play"]
                    case .pause: return ["music pause"]
                    case .resume: return ["music resume"]
                    case .next: return ["music next"]
                    case .previous: return ["music previous"]
                    }
                }
            }.joined(separator: "; ")
        }
    }

    // MARK: - the grammar (run_router.py gbnf)

    static func quoted(_ s: String) -> String { "\"\\\"\(s)\\\"\"" }

    /// The answer's grammar for the shortlisted tools: each object's keys in their order, every slot optional,
    /// whitespace a single space; intent_unclear names one of the shortlisted tools, or none when there are none.
    public static func grammar(only: [String]) -> String {
        let chosen = names.filter(only.contains)
        var out = [#"root ::= "{" space "\"calls\"" space ":" space "[" space call ( "," space call )? "]" space "}" space"#,
                   "call ::= " + (chosen.map { "c-" + $0.replacingOccurrences(of: "_", with: "-") } + ["c-unclear"]).joined(separator: " | ")]
        func value(_ slot: Slot) -> String {
            switch slot {
            case .choice(let values): "( " + values.map(quoted).joined(separator: " | ") + " ) space"
            case .which: #"( which-list | "\"all\"" space )"#
            case .list: "string-list"
            case .span: "string"
            }
        }
        func object(_ rule: String, _ slots: [(String, String)], required: Int = 0) -> [String] {
            let kv = slots.map { "\(quoted($0.0)) space \":\" space \($0.1)" }
            var rules: [String] = []
            for i in kv.indices {
                var alts: [String] = []
                for j in i..<(i >= required ? kv.count : i + 1) {
                    alts.append(kv[j] + (j + 1 < kv.count ? " ( \",\" space \(rule)-t\(j + 1) )?" : ""))
                }
                rules.append("\(rule)-t\(i) ::= " + alts.joined(separator: " | "))
            }
            let body = required > 0 ? "\(rule)-t0 " : kv.isEmpty ? "" : "( \(rule)-t0 )? "
            return ["\(rule) ::= \"{\" space \(body)\"}\" space"] + rules
        }
        for name in chosen {
            let r = name.replacingOccurrences(of: "_", with: "-")
            out.append(#"c-\#(r) ::= "{" space "\"tool\"" space ":" space \#(quoted(name)) space "," space "\"args\"" space ":" space a-\#(r) "}" space"#)
            out += object("a-\(r)", tools.first { $0.name == name }!.slots.map { ($0.0, value($0.1)) })
        }
        let reason = "( " + reasons.map(quoted).joined(separator: " | ") + " ) space"
        let tool = "( " + chosen.map(quoted).joined(separator: " | ") + " ) space"
        out.append(#"c-unclear ::= "{" space "\"tool\"" space ":" space "\"intent_unclear\"" space "," space "\"args\"" space ":" space a-unclear "}" space"#)
        out += object("a-unclear", [("reason", reason)] + (chosen.isEmpty ? [] : [("tool", tool)]), required: 1)
        out += [#"which-list ::= "[" space integer ( "," space integer ){0,3} "]" space"#,
                #"integer ::= ( "-"? ( [0-9] | [1-9] [0-9]{0,15} ) ) space"#,
                #"string-list ::= "[" space string ( "," space string ){0,5} "]" space"#,
                #"string ::= "\"" char* "\"" space"#,
                #"char ::= [^"\\\x7F\x00-\x1F] | "\\" ( ["\\bfnrt] | "u" [0-9a-fA-F]{4} )"#,
                #"space ::= | " ""#]
        return out.joined(separator: "\n") + "\n"
    }

    // MARK: - the answer

    public enum Arg: Sendable, Equatable {
        case text(String)
        case texts([String])
        case numbers([Int])
        case all
    }

    public struct Call: Sendable, Equatable {
        public var tool: String
        public var args: [String: Arg]
        /// The joint probability of the tool name's tokens.
        public var confidence: Double
    }

    /// One generated token: its text and its raw probability (before the grammar), as llama-server's n_probs.
    public struct Token: Sendable, Equatable {
        public var piece: String
        public var probability: Double
        public init(piece: String, probability: Double) { self.piece = piece; self.probability = probability }
    }

    /// The calls in the answer, each with its confidence (run_router.py confidences: the tokens that overlap the
    /// tool name's characters).
    public static func calls(_ tokens: [Token]) -> [Call] {
        let text = tokens.map(\.piece).joined()
        guard let object = try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any],
              let raw = object["calls"] as? [[String: Any]] else { return [] }
        var spans: [(Int, Int, Double)] = []
        var at = 0
        for t in tokens {
            let n = t.piece.unicodeScalars.count
            spans.append((at, at + n, log(max(t.probability, 1e-300))))
            at += n
        }
        let scalars = Array(text.unicodeScalars)
        func find(_ needle: String, from: Int) -> Int? {
            let n = Array(needle.unicodeScalars)
            guard from >= 0, scalars.count >= n.count, from <= scalars.count - n.count else { return nil }
            for i in from...(scalars.count - n.count) where Array(scalars[i..<(i + n.count)]) == n { return i }
            return nil
        }
        var confidences: [Double] = []
        var pos = 0
        while let k = find("\"tool\"", from: pos), let q1 = find("\"", from: k + 6), let q2 = find("\"", from: q1 + 1) {
            confidences.append(exp(spans.filter { $0.0 < q2 && $0.1 > q1 + 1 }.reduce(0) { $0 + $1.2 }))
            pos = q2 + 1
            let name = String(String.UnicodeScalarView(scalars[(q1 + 1)..<q2]))
            if name == unclear, let next = find("\"tool\"", from: pos), let end = find("}", from: pos), next < end,
               let a = find("\"", from: next + 6), let b = find("\"", from: a + 1) {
                pos = b + 1
            }
        }
        return raw.enumerated().compactMap { i, c in
            guard let tool = c["tool"] as? String else { return nil }
            var args: [String: Arg] = [:]
            for (k, v) in c["args"] as? [String: Any] ?? [:] {
                if let s = v as? String { args[k] = s == "all" && k == "which" ? .all : .text(s) }
                else if let n = v as? [Int] { args[k] = .numbers(n) }
                else if let s = v as? [String] { args[k] = .texts(s) }
            }
            return Call(tool: tool, args: args, confidence: i < confidences.count ? confidences[i] : 0)
        }
    }

    /// The request check's answer: P(yes) / (P(yes) + P(no)) from the first token's 40 likeliest (raw).
    public static func request(top: [Token]) -> Double {
        let yes = top.filter { $0.piece.trimmingCharacters(in: .whitespaces).lowercased() == "yes" }.reduce(0) { $0 + $1.probability }
        let no = top.filter { $0.piece.trimmingCharacters(in: .whitespaces).lowercased() == "no" }.reduce(0) { $0 + $1.probability }
        return yes + no > 0 ? yes / (yes + no) : 0
    }

    // MARK: - their own words (router_score.py words, near, in_their_words)

    static let stop: Set<String> = ["the", "a", "an", "my", "your", "to", "of", "for", "at", "in", "on", "and", "me", "i", "it", "some", "list"]
    static let numbers: [String: String] = [
        "one": "1", "two": "2", "three": "3", "four": "4", "five": "5", "six": "6", "seven": "7", "eight": "8",
        "nine": "9", "ten": "10", "eleven": "11", "twelve": "12", "fifteen": "15", "twenty": "20", "thirty": "30",
        "forty": "40", "forty-five": "45", "fifty": "50", "sixty": "60", "ninety": "90", "half": "30",
    ]
    nonisolated(unsafe) static let wordPattern = try! NSRegularExpression(pattern: #"[a-z0-9]+(?:'[a-z]+)?"#)

    public static func words(_ s: String) -> [String] {
        let s = SpokenForms.canon(s.lowercased().replacingOccurrences(of: "\u{2019}", with: "'"))
        return wordPattern.matches(in: s, range: NSRange(s.startIndex..., in: s)).compactMap {
            Range($0.range, in: s).map { w in numbers[String(s[w])] ?? String(s[w]) }
        }
    }

    /// One edit apart, for words of 4 letters or more.
    public static func near(_ a: String, _ b: String) -> Bool {
        if a == b { return true }
        let x = Array(a), y = Array(b)
        func trimS(_ s: String) -> String { var s = s; while s.hasSuffix("s") { s.removeLast() }; return s }
        if min(x.count, y.count) < 4 || abs(x.count - y.count) > 1 { return trimS(a) == trimS(b) }
        if x.count == y.count {
            if zip(x, y).filter({ $0 != $1 }).count <= 1 { return true }
            return (0..<(x.count - 1)).contains { i in
                var s = x
                s.swapAt(i, i + 1)
                return s == y
            }
        }
        let (short, long) = x.count < y.count ? (x, y) : (y, x)
        return long.indices.contains { i in
            var s = long
            s.remove(at: i)
            return s == short
        }
    }

    static func inTheirWords(_ value: Arg, _ said: [String]) -> Bool {
        let values: [String]
        switch value {
        case .text(let s): values = [s]
        case .texts(let s): values = s
        default: return true
        }
        return values.allSatisfy { v in words(v).allSatisfy { w in stop.contains(w) || said.contains { near(w, $0) } } }
    }

    static let wordy: Set<String> = ["when", "what", "name", "duration", "title", "list", "items", "hour", "artist", "mood", "topic", "to", "body"]
    static let parts: [String: [String]] = ["morning": ["morning", "am"], "afternoon": ["afternoon", "arvo"], "evening": ["evening", "tonight", "night"]]

    static func partSaid(_ part: String, _ said: [String]) -> Bool {
        (parts[part] ?? [part]).contains { k in said.contains { near(k, $0) } }
    }

    static func daySaid(_ day: String, _ said: [String]) -> Bool {
        if day == "today" { return true }
        let keys = day == "tomorrow" ? ["tomorrow", "tmrw", "tmr", "tomorow", "tommorow", "tommorrow"] : [day, String(day.prefix(3))]
        return keys.contains { k in said.contains(k) || (k.count >= 4 && said.contains { near(k, $0) }) }
            || (day != "tomorrow" && said.contains { $0.hasPrefix(day.prefix(3)) })
    }

    // MARK: - the gate

    /// What the model's reading does to the turn.
    public enum Outcome: Sendable, Equatable {
        /// An order in the hands' own words: the hands read it as if they had said it.
        case order(String)
        /// Nothing: her mind takes the turn.
        case talk
    }

    /// Something set, as the prompt lists it and a "which" picks it.
    public struct Item: Sendable, Hashable {
        public var kind: HandsBooking.Kind
        public var at: String
        public var what: String
        public var minutes: Int
        public var name: String

        public init(_ booking: HandsBooking, timeZone: TimeZone) {
            kind = booking.kind
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.timeZone = timeZone
            f.dateFormat = "yyyy-MM-dd HH:mm"
            at = f.string(from: Date(timeIntervalSince1970: booking.fireAt))
            name = booking.name ?? ""
            what = booking.kind == .reminder ? booking.text : booking.kind == .alarm ? (booking.name ?? "Alarm") : ""
            minutes = Int((booking.lasts ?? 0) / 60)
        }

        /// router_score.py Session.state_lines.
        public func line(_ n: Int) -> String {
            kind == .timer ? "\(n). timer \(minutes) minutes" + (name.isEmpty ? "" : " " + name)
                : "\(n). \(kind.rawValue) \(at)" + (what.isEmpty ? "" : " " + what)
        }
    }

    public static func state(_ items: [Item]) -> [String] { items.enumerated().map { $1.line($0 + 1) } }

    /// The turn's outcome from the model's calls and its request check. `said`: their words, with those of the turn
    /// a follow-up of hers answered. `items`: what is set, as the prompt listed it.
    public static func outcome(calls: [Call], request: Double, said: String, items: [Item]) -> Outcome {
        guard request >= requestThreshold else { return .talk }
        let heard = words(said)
        var orders: [String] = []
        for call in calls where call.confidence >= callThreshold {
            if call.tool == unclear {
                // "set a timer" with no length: the hands' own bare order asks the question.
                if case .text("incomplete")? = call.args["reason"], case .text(let tool)? = call.args["tool"],
                   let bare = bareOrders[tool] { orders.append(bare) }
                continue
            }
            var args = call.args
            var unsaid = args.filter { wordy.contains($0.key) && !inTheirWords($0.value, heard) }.map(\.key)
            if case .text(let d)? = args["day"], !daySaid(d, heard) { unsaid.append("day") }
            if case .text(let p)? = args["part"], !partSaid(p, heard) { unsaid.append("part") }
            if unsaid.contains(where: (required[call.tool] ?? []).contains) { continue }
            unsaid.forEach { args[$0] = nil }
            if let order = order(call.tool, args, items: items) { orders.append(order) }
        }
        return orders.isEmpty ? .talk : .order(orders.joined(separator: " and "))
    }

    // MARK: - the hands' own words for a call

    /// The bare order of a tool whose needed slot is missing: the hands ask for it (HandsSlot.bareOrder).
    static let bareOrders = ["timer": "set a timer", "alarm": "set an alarm", "reminder": "remind me"]

    static func text(_ a: Arg?) -> String? {
        if case .text(let s)? = a { let t = s.trimmingCharacters(in: .whitespaces); return t.isEmpty ? nil : t }
        return nil
    }

    static func things(_ a: Arg?) -> [String] {
        switch a {
        case .texts(let s)?: s.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        case .text(let s)?: [s]
        default: []
        }
    }

    static func joined(_ list: [String]) -> String {
        list.count <= 1 ? list.joined() : list.dropLast().joined(separator: ", ") + " and " + list.last!
    }

    /// The thing a "which" names, said as the hands' cancel reads it, or nil when it names none of that kind.
    static func named(_ kind: HandsBooking.Kind, _ which: Arg?, _ items: [Item]) -> String? {
        let mine = items.filter { $0.kind == kind }
        let picked: [Item]
        switch which {
        case .all?: return "all my \(kind.rawValue)s"
        case .numbers(let n)?: picked = n.compactMap { $0 >= 1 && $0 <= items.count && items[$0 - 1].kind == kind ? items[$0 - 1] : nil }
        default: picked = mine.count == 1 ? mine : []
        }
        guard picked.count == 1, let one = picked.first else { return picked.count > 1 ? "all my \(kind.rawValue)s" : nil }
        switch kind {
        case .timer: return one.name.isEmpty ? "my \(one.minutes) minute timer" : "my \(one.name) timer"
        case .alarm, .reminder:
            let time = String(one.at.suffix(5))
            return "my \(time) \(kind.rawValue)"
        }
    }

    /// The order the hands read for one call, or nil when they have none for it (a change of time, a Mac need).
    static func order(_ tool: String, _ a: [String: Arg], items: [Item]) -> String? {
        switch tool {
        case "reminder":
            guard let when = text(a["when"]) else { return "remind me" }
            return "remind me \(when)" + (text(a["what"]).map { " to \($0)" } ?? "")
        case "reminder_list": return "what reminders do I have"
        case "timer_list": return "what timers do I have"
        case "alarm_list": return "what alarms do I have"
        case "reminder_cancel": return named(.reminder, a["which"], items).map { "cancel \($0)" }
        case "timer_cancel": return named(.timer, a["which"], items).map { "cancel \($0)" }
        case "alarm_cancel": return named(.alarm, a["which"], items).map { "cancel \($0)" }
        case "timer":
            guard let length = text(a["duration"]) else { return "set a timer" }
            return "set a " + (text(a["name"]).map { "\($0) " } ?? "") + "timer for \(length)"
        case "alarm":
            guard let when = text(a["when"]) else { return "set an alarm" }
            return "set an alarm for \(when)" + (text(a["name"]).map { " called \($0)" } ?? "")
        case "calendar_read":
            let when = [text(a["day"]), text(a["part"]), text(a["hour"]).map { "at \($0)" }].compactMap { $0 }
            return "what's on my calendar" + (when.isEmpty ? "" : " " + when.joined(separator: " "))
        case "calendar_add":
            guard let title = text(a["title"]), let when = text(a["when"]) else { return nil }
            return "add \(title) to my calendar \(when)"
        case "list_add", "list_remove":
            let things = things(a["items"])
            guard !things.isEmpty else { return nil }
            let list = text(a["list"]).map(listName) ?? "shopping list"
            return tool == "list_add" ? "add \(joined(things)) to my \(list)" : "take \(joined(things)) off my \(list)"
        case "list_read": return "read my \(text(a["list"]).map(listName) ?? "shopping list")"
        case "list_clear": return "clear my \(text(a["list"]).map(listName) ?? "shopping list")"
        case "weather":
            let day = text(a["day"]).map { " " + ($0 == "today" || $0 == "tomorrow" ? $0 : "on " + $0) } ?? ""
            switch text(a["kind"]) {
            case "rain": return "will it rain\(day)"
            case "snow": return "will it snow\(day)"
            case "umbrella": return "do I need an umbrella\(day)"
            case "temperature": return "how cold is it going to be\(day)"
            default: return "what's the weather\(day)"
            }
        case "places":
            guard let what = text(a["what"]) else { return nil }
            return text(a["kind"]) == "route" ? "how long to get to \(what)" : "find a \(what) near me"
        case "music":
            switch text(a["order"]) {
            case "pause": return "pause the music"
            case "resume": return "resume the music"
            case "next": return "skip this song"
            case "previous": return "play the previous song"
            case "play":
                if let artist = text(a["artist"]) { return "play music by \(artist)" }
                if let mood = text(a["mood"]) { return "play something \(mood)" }
                return "play some music"
            default: return nil
            }
        case "facts": return text(a["topic"]).map { "look up \($0) on wikipedia" }
        case "compose":
            guard let to = text(a["to"]) else { return nil }
            switch text(a["kind"]) {
            case "call": return "call \(to)"
            case "facetime": return "facetime \(to)"
            case "message": return "text \(to)" + (text(a["body"]).map { " \($0)" } ?? "")
            default: return nil
            }
        case "shortcuts": return text(a["name"]).map { "run my \($0) shortcut" }
        case "health":
            switch text(a["measure"]) {
            case "sleep": return "how did I sleep last night"
            case "steps": return "how many steps have I taken today"
            case "heart": return "what's my heart rate"
            default: return nil
            }
        default: return nil  // a change of time, the Mac's tools: no order of the hands'
        }
    }

    /// "groceries" is their list's name; "the shopping list" is "shopping list".
    static func listName(_ s: String) -> String {
        var w = s.lowercased().split(separator: " ").map(String.init)
        while let f = w.first, ["the", "my", "our"].contains(f) { w.removeFirst() }
        if w.last != "list" { w.append("list") }
        return w.joined(separator: " ")
    }
}
