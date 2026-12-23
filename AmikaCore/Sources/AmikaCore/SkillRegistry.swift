import Foundation

// her-skills step 2 (docs/briefs/her-skills.md): one skill registry. Every skill her hands brain may plan, in one
// place: its name, a plain description, its input schema, its permission (read / act / ask first / never from the
// Watch), the AGENT.md switch that turns it off (AgentPolicy), and an honest result line. The planner's grammar is
// built from this table (`planSchema`), SkillPlan runs a plan against it, and Settings > Skills lists it.
//
// The ids are the real-task bench's tool names (evals/real_tasks/score.py, run_plan.py's PLAN_TOOLS with dots):
// test_plan.py checks that every skill the planner can call is here. A skill's permission can depend on its
// arguments: `home` reads with home.read, changes things with home.control, and a lock or unlock always asks first
// and is never done from the Watch (held-out's wrong acts, evals/real_tasks/HER_SKILLS.md). Not here, by design:
// share.receive (things arrive from other apps, nothing she calls) and the Mac's own tools, which the Mac's AGENT.md
// gates (`mac` hands the need to their Mac and nothing else).

public struct SkillInput: Sendable, Equatable {
    public enum Kind: Sendable, Equatable {
        case text
        /// A time or a length of time in their words ("6:45 tomorrow", "20 minutes"): read by the hands' clock.
        case time
        /// One of these words.
        case choice([String])
        /// Several short texts, at most `max` (a list's items).
        case texts(max: Int)
        /// Which of the set ones: their numbers, or "all".
        case which
    }

    public let name: String
    public let kind: Kind
    public let required: Bool

    public init(_ name: String, _ kind: Kind, required: Bool = false) {
        self.name = name
        self.kind = kind
        self.required = required
    }
}

/// What a skill may do, as Settings shows it.
public enum SkillPermission: String, Sendable, Equatable, CaseIterable {
    case read = "read"
    case act = "act"
    case askFirst = "ask first"
    case neverFromWatch = "never from the Watch"
}

public struct Skill: Sendable, Equatable {
    public enum Access: Sendable, Equatable { case read, act }

    public let id: String
    public let name: String
    public let description: String
    public let inputs: [SkillInput]
    public let access: Access
    /// The AGENT.md switch that gates it (nil: the Mac's own AGENT.md does, for `mac`).
    public let policyTool: String?
    /// Always asks first, whatever the switch says (her read-back is the ask).
    public let alwaysAsks: Bool
    /// May be asked for from the Watch.
    public let fromWatch: Bool
    /// Cannot be taken back by a late crisis flag, or sends their words off the phone (LateFlag.waitsForVerdict: Maps,
    /// their Mac): it waits for the model's verdict.
    public let waitsForVerdict: Bool
    /// Sends their words off the phone (Maps, Wikipedia, their Mac): asked first in a plan even though it only reads.
    public let sendsWords: Bool
    /// Her honest lines: what she says when it was done and checked, and when it could not be done.
    public let doneLine: String
    public let failedLine: String

    init(_ id: String, _ name: String, _ description: String, _ inputs: [SkillInput] = [], access: Access, policy: String?,
         alwaysAsks: Bool = false, fromWatch: Bool = true, waits: Bool = false,
         sendsWords: Bool = false, done: String, failed: String) {
        self.id = id
        self.name = name
        self.description = description
        self.inputs = inputs
        self.access = access
        self.policyTool = policy
        self.alwaysAsks = alwaysAsks
        self.fromWatch = fromWatch
        self.waitsForVerdict = waits
        self.sendsWords = sendsWords
        self.doneLine = done
        self.failedLine = failed
    }

    /// The switch that gates this call (a skill's arguments can choose it: `home`).
    public func policyTool(_ args: [String: String]) -> String? {
        guard id == "home" else { return policyTool }
        return Skill.homeReads(args) ? "home.read" : "home.control"
    }

    public func access(_ args: [String: String]) -> Access {
        guard id == "home" else { return access }
        return Skill.homeReads(args) ? .read : .act
    }

    /// Whether this call asks first whatever its switch says.
    public func alwaysAsks(_ args: [String: String]) -> Bool {
        alwaysAsks || (id == "home" && Skill.homeSecures(args))
    }

    /// Whether a planned step of this call asks first, whatever its switch says (inject-redteam 2): all but a pure read,
    /// so anything that changes something or sends their words off the phone. `permission` stays what Settings shows,
    /// which is how the rules' own turns go today: no plan runs in the app yet.
    public func planAsks(_ args: [String: String]) -> Bool {
        alwaysAsks(args) || access(args) != .read || sendsWords
    }

    /// Whether this call may come from the Watch.
    public func fromWatch(_ args: [String: String]) -> Bool {
        fromWatch && !(id == "home" && Skill.homeSecures(args))
    }

    public func waitsForVerdict(_ args: [String: String]) -> Bool {
        waitsForVerdict && !(id == "home" && Skill.homeReads(args))
    }

    /// Where it runs (R-021): every skill runs on the iPhone alone but `mac`, which hands the ask to their Mac.
    public var needsMac: Bool { id == "mac" }

    /// The permission Settings shows for the skill as a whole (its strictest call).
    public var permission: SkillPermission {
        if !fromWatch || id == "home" { return .neverFromWatch }
        if alwaysAsks { return .askFirst }
        return access == .read ? .read : .act
    }

    /// The order as `problem` reads it (any case, spaces around it), so "UNLOCK" is held to a lock's rules too.
    static func homeOrder(_ args: [String: String]) -> String {
        (args["order"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
    static func homeReads(_ args: [String: String]) -> Bool { args["order"] == nil || homeOrder(args) == "read" }
    static func homeSecures(_ args: [String: String]) -> Bool {
        let order = homeOrder(args)
        let thing = (args["thing"] ?? "").lowercased()
        return order == "lock" || order == "unlock" || thing.contains("door") || thing.contains("garage")
    }

    /// The first thing wrong with `args` against the input schema, in her words (nil: they fit).
    public func problem(_ args: [String: String]) -> String? {
        for input in inputs {
            let value = (args[input.name] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if value.isEmpty {
                if input.required { return "I need to know the \(input.name) for that." }
                continue
            }
            switch input.kind {
            case .choice(let words) where !words.contains(value.lowercased()):
                return "I can't \(name.lowercased()) with \(value)."
            case .texts(let max) where value.split(separator: "|").count > max:
                return "That's more than \(max) at once for me."
            case .which where value != "all" && value.split(separator: "|").contains(where: { Int($0) == nil }):
                return "I couldn't tell which one you meant."
            default:
                continue
            }
        }
        let known = Set(inputs.map(\.name))
        if let extra = args.keys.sorted().first(where: { !known.contains($0) }) { return "I don't know what \(extra) means for that." }
        return nil
    }
}

public enum SkillRegistry {
    static let days = ["today", "tomorrow", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday"]

    public static let all: [Skill] = [
        Skill("reminder", "Set a reminder", "Reminds you of something at a time.",
              [SkillInput("when", .time, required: true), SkillInput("what", .text)], access: .act, policy: "reminders",
              done: "I set the reminder.", failed: "I couldn't set that reminder."),
        Skill("reminder.list", "List reminders", "Says which reminders are set.", access: .read, policy: "reminders",
              done: "Here are your reminders.", failed: "I couldn't read your reminders."),
        Skill("reminder.cancel", "Cancel reminders", "Cancels reminders that are set.", [SkillInput("which", .which)],
              access: .act, policy: "reminders", waits: true,
              done: "I cancelled it.", failed: "I couldn't cancel that reminder."),
        Skill("reminder.change", "Move a reminder", "Moves a reminder to a new time.",
              [SkillInput("which", .which), SkillInput("when", .time, required: true)], access: .act, policy: "reminders", waits: true,
              done: "I moved the reminder.", failed: "I couldn't move that reminder."),
        Skill("alarm", "Set an alarm", "Sets a wake-up alarm at a clock time.",
              [SkillInput("when", .time, required: true), SkillInput("name", .text)], access: .act, policy: "alarms",
              done: "Your alarm is set.", failed: "I couldn't set that alarm."),
        Skill("alarm.list", "List alarms", "Says which alarms are set.", access: .read, policy: "alarms",
              done: "Here are your alarms.", failed: "I couldn't read your alarms."),
        Skill("alarm.cancel", "Turn off alarms", "Turns off alarms that are set.", [SkillInput("which", .which)],
              access: .act, policy: "alarms", waits: true, done: "I turned it off.", failed: "I couldn't turn that alarm off."),
        Skill("alarm.change", "Move an alarm", "Moves an alarm to a new time.",
              [SkillInput("which", .which), SkillInput("when", .time, required: true)], access: .act, policy: "alarms", waits: true,
              done: "I moved your alarm.", failed: "I couldn't move that alarm."),
        Skill("timer", "Start a timer", "Starts a countdown timer.",
              [SkillInput("duration", .time, required: true), SkillInput("name", .text)], access: .act, policy: "timers",
              done: "Your timer is running.", failed: "I couldn't start that timer."),
        Skill("timer.list", "List timers", "Says which timers are running and how long is left.", access: .read, policy: "timers",
              done: "Here are your timers.", failed: "I couldn't read your timers."),
        Skill("timer.cancel", "Stop timers", "Stops timers that are running.", [SkillInput("which", .which)],
              access: .act, policy: "timers", waits: true, done: "I stopped it.", failed: "I couldn't stop that timer."),
        Skill("timer.change", "Change a timer", "Changes a running timer to a new length.",
              [SkillInput("which", .which), SkillInput("duration", .time, required: true)], access: .act, policy: "timers", waits: true,
              done: "I changed your timer.", failed: "I couldn't change that timer."),
        Skill("calendar.read", "Read your calendar", "Tells you what's on your calendar.",
              [SkillInput("day", .choice(days)), SkillInput("part", .choice(["morning", "afternoon", "evening"])), SkillInput("hour", .time)],
              access: .read, policy: "calendar.read", done: "Here's your calendar.", failed: "I couldn't read your calendar."),
        Skill("calendar.add", "Add an event", "Adds an event after she reads it back and you say yes.",
              [SkillInput("title", .text, required: true), SkillInput("when", .time, required: true)], access: .act,
              policy: "calendar.add", alwaysAsks: true, waits: true,
              done: "It's on your calendar.", failed: "I couldn't add that to your calendar."),
        Skill("calendar.change", "Move or cancel an event", "Moves an event to a new time, or cancels it, after you say yes.",
              [SkillInput("event", .text, required: true), SkillInput("when", .time), SkillInput("cancel", .choice(["yes", "no"]))],
              access: .act, policy: "calendar.add", alwaysAsks: true, waits: true,
              done: "I changed it on your calendar.", failed: "I couldn't change that on your calendar."),
        Skill("list.add", "Add to a list", "Adds things to one of your lists.",
              [SkillInput("list", .text), SkillInput("items", .texts(max: 6), required: true)], access: .act, policy: "lists", waits: true,
              done: "I added it to your list.", failed: "I couldn't add that to your list."),
        Skill("list.remove", "Take off a list", "Takes things off one of your lists.",
              [SkillInput("list", .text), SkillInput("items", .texts(max: 6), required: true)], access: .act, policy: "lists", waits: true,
              done: "I took it off your list.", failed: "I couldn't take that off your list."),
        Skill("list.read", "Read a list", "Reads one of your lists.", [SkillInput("list", .text)], access: .read, policy: "lists",
              done: "Here's your list.", failed: "I couldn't read that list."),
        Skill("list.clear", "Empty a list", "Empties one of your lists.", [SkillInput("list", .text)], access: .act, policy: "lists",
              waits: true, done: "I emptied the list.", failed: "I couldn't empty that list."),
        Skill("weather", "Weather", "Tells you the weather where you are.",
              [SkillInput("day", .choice(days)), SkillInput("kind", .choice(["general", "rain", "snow", "umbrella", "temperature"]))],
              access: .read, policy: "weather", done: "Here's the weather.", failed: "I couldn't get the weather."),
        Skill("places", "Find a place", "Finds places near you and how long it takes to get there.",
              [SkillInput("kind", .choice(["near", "route"])), SkillInput("what", .text, required: true)], access: .read, policy: "places", waits: true, sendsWords: true,
              done: "Here's what I found.", failed: "I couldn't find that place."),
        Skill("place_remind", "Remind at a place", "Reminds you when you arrive at or leave a place you set.",
              [SkillInput("place", .text, required: true), SkillInput("on", .choice(["arrive", "leave"]), required: true), SkillInput("what", .text)],
              access: .act, policy: "places.remind", alwaysAsks: true, waits: true,  // Maps finds the place first
              done: "I'll remind you there.", failed: "I couldn't set that place reminder."),
        Skill("music", "Music", "Plays, skips and pauses your music.",
              [SkillInput("order", .choice(["play", "pause", "resume", "next", "previous"]), required: true),
               SkillInput("artist", .text), SkillInput("mood", .text)], access: .act, policy: "music",
              done: "Done.", failed: "I couldn't do that with your music."),
        Skill("facts", "Facts", "Answers questions with a definite answer, like a capital or a date.",
              [SkillInput("topic", .text, required: true)], access: .read, policy: "facts", sendsWords: true,  // Wikipedia gets the topic
              done: "Here's what I know.", failed: "I don't know that one for sure."),
        Skill("compose", "Message or call", "Starts a message or a call; you tap send yourself.",
              [SkillInput("kind", .choice(["message", "call", "facetime"]), required: true), SkillInput("to", .text, required: true),
               SkillInput("body", .text)], access: .act, policy: "compose", waits: true,
              done: "It's ready for you to send.", failed: "I couldn't start that."),
        Skill("shortcuts", "Run a Shortcut", "Runs a Shortcut you name, after you say yes.", [SkillInput("name", .text, required: true)],
              access: .act, policy: "shortcuts.run", alwaysAsks: true, fromWatch: false, waits: true,
              done: "I ran the Shortcut.", failed: "I couldn't run that Shortcut."),
        Skill("health", "Read Health", "Reads your sleep, steps and heart rate, never writes them.",
              [SkillInput("measure", .choice(["sleep", "steps", "heart"]), required: true)], access: .read, policy: "health.read",
              done: "Here are your numbers.", failed: "I couldn't read that from Health."),
        Skill("contacts", "Find a contact", "Finds a person in your contacts when you name them, and tells you their number.",
              [SkillInput("name", .text, required: true)], access: .read, policy: "contacts.read",
              done: "I found them.", failed: "I couldn't find them in your contacts."),
        Skill("home", "Apple Home", "Reads or changes the things in your Apple Home; a lock or a door always asks first, and only from your iPhone.",
              [SkillInput("order", .choice(["read", "on", "off", "set", "lock", "unlock"]), required: true),
               SkillInput("thing", .text), SkillInput("value", .text)], access: .act, policy: "home.control", waits: true,
              done: "Done in your Home.", failed: "I couldn't do that in your Home."),
        Skill("mac", "Ask your Mac", "Hands mail, the web, apps and looking to your Mac, which has its own switches.",
              [SkillInput("need", .choice(["mail", "tools", "look"]), required: true)], access: .read, policy: nil, waits: true, sendsWords: true,
              done: "I asked your Mac.", failed: "Your Mac isn't with me right now, so I can't do that one."),
    ]

    public static func skill(_ id: String) -> Skill? { all.first { $0.id == id } }

    /// The planner's grammar: a JSON schema of a plan of up to `maxSteps` calls, each one of these skills with its
    /// inputs (`enabled`: the skills whose switch is not off; a switched-off skill is never offered).
    public static func planSchema(maxSteps: Int = 4, enabled: [Skill] = all) -> String {
        let calls: [[String: Any]] = enabled.map { skill in
            var properties: [String: Any] = [:]
            for input in skill.inputs {
                switch input.kind {
                case .text, .time: properties[input.name] = ["type": "string"]
                case .choice(let words): properties[input.name] = ["enum": words]
                case .texts(let max): properties[input.name] = ["type": "array", "items": ["type": "string"], "minItems": 1, "maxItems": max]
                case .which:
                    properties[input.name] = ["anyOf": [["type": "array", "items": ["type": "integer"], "minItems": 1, "maxItems": 4],
                                                        ["const": "all"]]]
                }
            }
            let args: [String: Any] = ["type": "object", "properties": properties, "additionalProperties": false,
                                       "required": skill.inputs.filter(\.required).map(\.name)]
            return ["type": "object", "properties": ["tool": ["const": skill.id], "args": args],
                    "required": ["tool", "args"], "additionalProperties": false]
        }
        let schema: [String: Any] = ["type": "object", "additionalProperties": false, "required": ["calls"],
                                     "properties": ["calls": ["type": "array", "maxItems": maxSteps, "items": ["anyOf": calls]]]]
        guard let data = try? JSONSerialization.data(withJSONObject: schema, options: [.sortedKeys]),
              let text = String(data: data, encoding: .utf8) else { return "{}" }
        return text
    }

    /// The skills a policy leaves on or ask first (what Settings shows switched on and the planner may offer).
    public static func enabled(_ policy: AgentPolicy) -> [Skill] {
        all.filter { skill in
            guard let tool = skill.policyTool else { return true }
            if skill.id == "home" { return policy.gate("home.read") != .refuse || policy.gate("home.control") != .refuse }
            return policy.gate(tool) != .refuse
        }
    }
}

// Settings > Skills (her-skills step 2): every skill the phone runs, each with its switch. A switch is AGENT.md's
// (AgentPolicy), so skills that share one say so: turning off "Set an alarm" turns off every alarm skill, and the row
// names them. Turning one on gives its tool's default, and "ask first" for a tool that is off by default (never on
// without its read-back: home.control). Apple Home's row switches home.control; its reads have their own switch on
// the "What she can do" screen.
public enum SkillSettings {
    public struct Row: Sendable, Equatable {
        public let skill: Skill
        /// The AGENT.md switch the row's toggle sets.
        public let tool: String
        /// The other skills that share its switch, by name.
        public let shares: [String]
    }

    /// The rows Settings > Skills shows: the skills the phone enforces (a switch shown is a switch obeyed), in the
    /// registry's order. `mac` is not here: the Mac keeps its own list.
    public static var rows: [Row] {
        SkillRegistry.all.compactMap { skill in
            guard let tool = skill.policyTool, AgentPolicy.enforcedPhone.contains(tool) else { return nil }
            let shares = SkillRegistry.all.filter { $0.id != skill.id && $0.policyTool == tool }.map(\.name)
            return Row(skill: skill, tool: tool, shares: shares)
        }
    }

    public static func isOn(_ row: Row, _ policy: AgentPolicy) -> Bool { policy.gate(row.tool) != .refuse }

    /// The AGENT.md value a row's toggle writes.
    public static func value(turningOn on: Bool, tool: String) -> String {
        guard on else { return AgentPolicy.off }
        let initial = AgentPolicy.defaults[tool] ?? AgentPolicy.ask
        return initial == AgentPolicy.off ? AgentPolicy.ask : initial
    }

    /// The row's second line: what it does, its permission, and the skills sharing its switch.
    public static func detail(_ row: Row) -> String {
        var line = "\(row.skill.description) Permission: \(row.skill.permission.rawValue)."
        if !row.shares.isEmpty { line += " Its switch also covers: \(row.shares.joined(separator: ", "))." }
        return line
    }
}
