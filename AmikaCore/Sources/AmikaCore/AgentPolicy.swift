import Foundation

// AGENT.md on the iPhone: amika-brain's agent_policy.py, the same rules (docs/briefs/soul.md). Each of her tools is
// on, ask first or off; enforced at each call site in code, never in her prompt. `gate` is .run, .ask or .refuse:
// refuse never calls the tool; ask runs only on an explicit yes (`mayRun`): a timeout, a denial or anything unclear
// runs nothing. Defaults are today's behaviour; an id the table does not know refuses (a typo fails closed).

public enum AgentGate: String, Sendable, Equatable { case run, ask, refuse }

public struct AgentTool: Sendable, Equatable {
    public let id: String
    public let defaultValue: String
    public let label: String
}

public struct AgentPolicy: Sendable, Equatable {
    public static let fileName = "AGENT.md"
    public static let on = "on", ask = "ask first", off = "off"
    public static let values = [on, ask, off]

    /// agent_policy.py `TOOLS`, in its order.
    public static let tools: [AgentTool] = [
        AgentTool(id: "reminders", defaultValue: on, label: "Reminders"),
        AgentTool(id: "alarms", defaultValue: on, label: "Alarms"),
        AgentTool(id: "timers", defaultValue: on, label: "Timers"),
        AgentTool(id: "mail.digest", defaultValue: on, label: "Read your mail digest"),
        AgentTool(id: "mail.send", defaultValue: on, label: "Send a mail reply you dictated"),
        AgentTool(id: "calendar.read", defaultValue: on, label: "Read your calendar"),
        AgentTool(id: "calendar.add", defaultValue: ask, label: "Add to your calendar"),
        AgentTool(id: "weather", defaultValue: on, label: "Weather"),
        AgentTool(id: "look", defaultValue: on, label: "Look through the camera"),
        AgentTool(id: "home", defaultValue: on, label: "Home Assistant"),
        AgentTool(id: "openamika.jobs", defaultValue: on, label: "OpenAmika helper jobs"),
        AgentTool(id: "lists", defaultValue: on, label: "Lists"),
        AgentTool(id: "places", defaultValue: on, label: "Places"),
        AgentTool(id: "music", defaultValue: on, label: "Music"),
        AgentTool(id: "facts", defaultValue: on, label: "Facts"),
        AgentTool(id: "compose", defaultValue: on, label: "Messages and calls you send yourself"),
        AgentTool(id: "messages.read", defaultValue: ask, label: "Read your Messages on the Mac"),
        AgentTool(id: "messages.send", defaultValue: ask, label: "Send a message from the Mac"),
        AgentTool(id: "mail.read", defaultValue: ask, label: "Read your mail in Mail on the Mac"),
        AgentTool(id: "apps.open", defaultValue: ask, label: "Open apps on the Mac"),
        AgentTool(id: "shortcuts.run", defaultValue: ask, label: "Run your Shortcuts"),
        AgentTool(id: "files.search", defaultValue: on, label: "Find files on the Mac"),
        AgentTool(id: "files.open", defaultValue: on, label: "Open files on the Mac"),
        AgentTool(id: "notes.read", defaultValue: ask, label: "Read your Notes"),
        AgentTool(id: "notes.add", defaultValue: ask, label: "Make a note in Notes"),
        AgentTool(id: "capture.photo", defaultValue: ask, label: "Take a picture with the Mac's camera"),
        AgentTool(id: "capture.screen", defaultValue: ask, label: "Look at your Mac's screen"),
        AgentTool(id: "capture.audio", defaultValue: ask, label: "Record a voice memo on the Mac"),
        AgentTool(id: "presence", defaultValue: on, label: "Know which device you're on"),
        AgentTool(id: "web.search", defaultValue: on, label: "Search the web"),
        AgentTool(id: "web.read", defaultValue: on, label: "Read web pages"),
        AgentTool(id: "social.trending", defaultValue: on, label: "What's trending on your sites"),
        AgentTool(id: "social.feed", defaultValue: on, label: "Read your social feeds"),
        AgentTool(id: "social.search", defaultValue: on, label: "Search your social sites"),
        AgentTool(id: "social.post", defaultValue: ask, label: "Post or reply for you, with a preview"),
        AgentTool(id: "history.recent", defaultValue: ask, label: "What you've been looking for online"),
        AgentTool(id: "news.today", defaultValue: on, label: "News and today's trends"),
        // web-act (docs/WEB_EYES.md): her browser acts on sites they turned on, on the Mac. What acts asks first.
        AgentTool(id: "web.open", defaultValue: ask, label: "Open a site you turned on and work there"),
        AgentTool(id: "web.look", defaultValue: on, label: "Look at the page she has open"),
        AgentTool(id: "web.step", defaultValue: ask, label: "Type, pick and follow links on that site"),
        AgentTool(id: "web.submit", defaultValue: ask, label: "Press a button that sends or changes something, with a card first"),
        AgentTool(id: "health.read", defaultValue: ask, label: "Read your sleep, steps and heart rate"),
        AgentTool(id: "contacts.read", defaultValue: ask, label: "Find people in your contacts"),
        AgentTool(id: "share.receive", defaultValue: on, label: "Things you share to her from other apps"),
        // docs/briefs/smart-home.md: their Apple Home on the iPhone (HomeHands). Off asks iOS for nothing.
        AgentTool(id: "home.read", defaultValue: ask, label: "Read your Apple Home"),
        AgentTool(id: "home.control", defaultValue: off, label: "Change things in your Apple Home"),
        AgentTool(id: "places.remind", defaultValue: ask, label: "Remind you when you arrive or leave a place"),
    ]
    /// agent_policy.py `ENFORCED`: where each tool is enforced in code, and so shown in that app's Settings. Shortcuts
    /// is enforced on both: each device runs its own Shortcuts.
    public static let enforcedMac = ["reminders", "mail.digest", "mail.send", "calendar.read", "weather", "look", "home",
                                     "openamika.jobs", "messages.read", "messages.send", "mail.read", "apps.open",
                                     "shortcuts.run", "files.search", "files.open", "notes.read", "notes.add",
                                     "capture.photo", "capture.screen", "capture.audio", "presence",
                                     "web.search", "web.read", "social.trending", "social.feed",
                                     "social.search", "social.post", "history.recent", "news.today", "contacts.read",
                                     "web.open", "web.look", "web.step", "web.submit"]
    public static let enforcedPhone = ["reminders", "alarms", "timers", "calendar.read", "lists", "calendar.add", "weather", "places", "music", "facts", "compose",
                                       "shortcuts.run", "health.read", "contacts.read", "share.receive", "home.read", "home.control", "places.remind"]
    /// agent_policy.py `ASK_AS_OFF["phone"]`: no turn of theirs to ask in (a share arrives from another app), so "ask
    /// first" works as off and Settings does not offer it.
    public static let askAsOffPhone = ["share.receive"]
    /// agent_policy.py `_kept`: "ask first" is refused for the phone's ask-as-off tools: written or read, it is kept as
    /// off, so AGENT.md, Settings and the gate say the same thing (the lead's review of hands-more 5-6).
    static func kept(_ key: String, _ value: String) -> String { value == ask && askAsOffPhone.contains(key) ? off : value }
    /// agent_policy.py `WARN_ON`: Settings warns before one of these is set to on.
    public static let warnOn = ["messages.send", "shortcuts.run"]

    /// What Settings asks before `id` is set to `value` (nil: no question). Only for a WARN_ON tool going to on.
    public static func warning(for id: String, setTo value: String) -> String? {
        guard value == on, warnOn.contains(id) else { return nil }
        switch id {
        case "messages.send":
            return "Set sending messages to on? She still asks before each message, but a message she reads could try to get her to send one."
        case "shortcuts.run":
            return "Set running Shortcuts to on? She still asks before each one, but a Shortcut can do anything it was built to do."
        default:
            return "Set this to on? It can act for you without asking first."
        }
    }
    public static let defaults: [String: String] = Dictionary(uniqueKeysWithValues: tools.map { ($0.id, $0.defaultValue) })
    static let header = "# What Amika may do\n# One tool per line: on, ask first or off. Settings changes this file; you can edit it too."
    public static let offReply = "I can't do that one: it's switched off in what I may do. You can turn it on in Settings."

    public private(set) var settings: [String: String]

    public init(settings: [String: String] = [:]) {
        var s = AgentPolicy.defaults
        for (k, v) in settings where s[k] != nil && AgentPolicy.values.contains(v) { s[k] = AgentPolicy.kept(k, v) }
        self.settings = s
    }

    public init(text: String) { self.init(settings: AgentPolicy.parse(text)) }

    /// agent_policy.py `parse`.
    public static func parse(_ text: String) -> [String: String] {
        var found = defaults
        for raw in text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n").components(separatedBy: "\n") {
            var line = raw.pyStrip()
            if line.pyStartsWith("- ") { line = line.pyDropFirst(2).pyStrip() }
            guard !line.isEmpty, !line.pyStartsWith("#"), let colon = line.firstIndex(of: ":") else { continue }
            let key = String(line[..<colon]).pyStrip().pyLower
            let value = String(line[line.index(after: colon)...]).pyStrip().pyLower.pySplit().joined(separator: " ")
            if found[key] != nil, values.contains(value) { found[key] = kept(key, value) }
        }
        return found
    }

    /// agent_policy.py `render`.
    public static func render(_ settings: [String: String]) -> String {
        var lines = [header, ""]
        for tool in tools {
            let value = settings[tool.id] ?? tool.defaultValue
            lines.append("\(tool.id): \(values.contains(value) ? value : tool.defaultValue)")
        }
        return lines.joined(separator: "\n") + "\n"
    }

    public var text: String { AgentPolicy.render(settings) }

    public func gate(_ tool: String) -> AgentGate {
        switch settings[tool] {
        case AgentPolicy.on: return .run
        case AgentPolicy.ask: return .ask
        default: return .refuse
        }
    }

    public func allows(_ tool: String) -> Bool { gate(tool) == .run }

    /// Whether a call goes ahead: .run always, .ask only on an explicit yes (`approved == true`), .refuse never.
    public static func mayRun(_ gate: AgentGate, approved: Bool? = nil) -> Bool { gate == .run || (gate == .ask && approved == true) }

    @discardableResult public mutating func set(_ tool: String, _ value: String) -> Bool {
        guard settings[tool] != nil, AgentPolicy.values.contains(value) else { return false }
        settings[tool] = AgentPolicy.kept(tool, value)
        return true
    }

    /// AGENT.md in `home`: written with the defaults on first start; unreadable gives the defaults.
    public static func load(home: URL) -> AgentPolicy {
        let url = home.appendingPathComponent(fileName)
        guard FileManager.default.fileExists(atPath: url.path) else {
            let policy = AgentPolicy()
            policy.write(home: home)
            return policy
        }
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return AgentPolicy() }
        return AgentPolicy(text: text)
    }

    public func write(home: URL) {
        let url = home.appendingPathComponent(AgentPolicy.fileName)
        try? FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        try? Data(text.utf8).write(to: url, options: [.atomic])
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }
}
