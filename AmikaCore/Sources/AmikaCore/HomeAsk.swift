import Foundation

// docs/briefs/smart-home.md item 1: what they ask of their Apple Home, as words. bridge/home_ask.py reads the same
// words the same way: HomeAskTests holds this file to its patterns, word lists and answers (the vectors
// tools/gen_home_vectors.py writes). Every home and device in the tests is made up (D-009).
//
// A closed grammar (D-431/D-434): the whole utterance is one of the forms below after a polite lead ("hey Amika, can
// you"). "I wish I could turn off the lights", "don't unlock the door", "the lights are too bright" are talk, and so is
// anything naming what other hands own (the alarm clock, a timer, music) or the phone's own settings. The crisis screen
// runs before any of it, on every turn (HomeHands.decide).
//
// Review-54 (talk is not a home ask), as in home_ask.py: a scene needs a verb; a device read or change needs a device
// word as the target's last word or a name from their home (`known`); a target that is someone's or "of" something is
// talk; `notHome` is checked on the target as `target` leaves it. `clear` is an ask that names its kind outright.

/// One ask of their home. A nil target means "all of that kind" ("are the doors locked", "lock up").
public struct HomeAsk: Codable, Sendable, Equatable {
    public enum Kind: String, Codable, Sendable, CaseIterable {
        // reads
        case readLocks = "read_locks", readDoor = "read_door", readTemperature = "read_temperature"
        case readLights = "read_lights", readPower = "read_power"
        // controls
        case powerOn = "power_on", powerOff = "power_off", brightness, level, thermostat, scene
        case lock, unlock, open, close, arm, disarm
    }

    public var kind: Kind
    public var target: String?
    /// Brightness in percent, or a thermostat's number as said.
    public var value: Int?
    /// "percent", "degrees", "f" or "c", as said.
    public var unit: String?
    /// arm: "stay", "away" or "night", as said.
    public var mode: String?

    public init(kind: Kind, target: String? = nil, value: Int? = nil, unit: String? = nil, mode: String? = nil) {
        self.kind = kind
        self.target = target
        self.value = value
        self.unit = unit
        self.mode = mode
    }

    /// A read of the home (`home.read`); the rest change it (`home.control`).
    public var isRead: Bool { [.readLocks, .readDoor, .readTemperature, .readLights, .readPower].contains(kind) }
    /// Locks, doors, garage doors and security systems: an explicit yes in that turn, and the iPhone unlocked.
    public var isSecurity: Bool { [.lock, .unlock, .open, .close, .arm, .disarm].contains(kind) }
    /// What makes the home less safe: never by her on her own, never in a care episode.
    public var unsecures: Bool { [.unlock, .open, .disarm].contains(kind) }
}

public enum HomeAskGrammar {
    static let lead = #"^(?:(?:hey|hi|ok|okay)\s+)?(?:amika[,\s]+)?(?:please\s+)?(?:(?:can|could|would|will)\s+you\s+(?:please\s+)?)?"#
    static let tail = #"(?:\s+(?:please|for me|now|right now))*$"#
    static let art = #"(?:(?:all\s+)?(?:of\s+)?(?:the|my|our)\s+|all\s+)?"#
    static let securityWords = #"(?:security(?:\s+system)?|alarm\s+system|home\s+alarm|house\s+alarm|security\s+alarm|home\s+security|the\s+alarm|alarm)"#
    static let lightWord = #"(?:light|lights|lamp|lamps|bulb|bulbs)"#
    static let doorish = #"(?:door|doors|garage|garage\s+door|gate|gates)"#
    /// home_ask.py `DEVICE_WORDS`, `ROOM_WORDS`, `NOT_OWNED`, `LOCKISH` (review-54).
    public static let deviceWords = #"\b(?:lights?|lamps?|bulbs?|light\s+strips?|plugs?|outlets?|sockets?|switch(?:es)?|fans?|heaters?|"#
        + #"kettle|coffee\s+maker|coffee\s+machine|tv|television|humidifier|dehumidifier|purifier|diffuser|"#
        + #"sprinklers?|doors?|locks?|deadbolts?|garage|gates?|thermostat|sensor|a/?c|air\s+conditioner)(?:\s+\d+)?$"#
    public static let roomWords = #"\b(?:kitchen|bedroom|living\s+room|lounge|nursery|office|study|den|hall|hallway|bathroom|basement|"#
        + #"attic|garage|upstairs|downstairs|dining\s+room|family\s+room|playroom|porch|landing|loft|guest\s+room|"#
        + #"kids'?\s+room|master|laundry|utility\s+room|sunroom|conservatory|patio|yard|garden)\b"#
    public static let notOwned = #"^(?:your|his|her|their|its|someone'?s|everyone'?s)\b|\bof\b"#
    public static let lockish = #"\b(?:doors?|locks?|deadbolts?|garage|gates?)\b"#
    static let devicePattern = HandsPattern(deviceWords)
    static let roomPattern = HandsPattern(roomWords)
    static let notOwnedPattern = HandsPattern(notOwned)
    static let lockishPattern = HandsPattern(lockish)
    /// home_ask.py `CLAUSE` (crisis audit hole 8, D-27801; review-54 SHOULD 1): a target is a device's name, never a
    /// clause ("the door so they can find the body tomorrow") and never a bare article ("set the scene").
    public static let clause = #"\b(?:so|because|cause|cos|since|until|till|unless|before|after|when|whenever|while|if|then|that|which|who|where|i|he|she|they|we|you|can|could|will|would|should|must)\b|^(?:the|my|our|a|an|this|that|your)$"#
    static let clausePattern = HandsPattern(clause)

    /// home_ask.py `NOT_HOME`: other hands' things and the phone's own, never a device in their home.
    public static let notHome: Set<String> = [
        "alarm", "alarms", "the alarm", "my alarm", "alarm clock", "timer", "timers", "reminder", "reminders", "music",
        "song", "the song", "podcast", "radio", "it", "that", "this", "them", "everything", "wifi", "wi-fi",
        "bluetooth", "notifications", "do not disturb", "phone", "my phone", "the phone", "screen", "the screen",
        "flashlight", "torch", "location", "location services", "sound", "the sound", "volume", "captions", "subtitles",
        "voice", "your voice", "always on", "always-on", "always-on display", "always on display", "airplane mode",
        "low power mode", "dark mode", "focus", "the focus", "you", "yourself", "me", "listening", "microphone", "mic",
        "camera", "the camera", "hotspot", "data", "cellular", "mobile data", "ringer", "silent mode", "autocorrect",
        "the stove", "stove", "oven", "the oven", "the heat", "heat", "heating", "the heating", "ac", "the ac", "a/c",
        "air conditioning", "the air conditioning", "the thermostat", "thermostat", "car", "the car", "my car",
        "computer", "the computer", "my computer", "mac", "the mac", "my mac", "laptop", "my laptop", "watch", "my watch",
        "amika", "the news", "the game", "the water", "water", "the tap", "the faucet", "the shower", "my brain",
        "my mind", "the world", "lights out",
    ]
    /// home_ask.py `ALL_LOCKS`: every lock.
    public static let allLocks: Set<String> = [
        "doors", "the doors", "all the doors", "all doors", "house", "the house", "everything", "all",
        "the locks", "locks", "all the locks", "all locks", "home", "the place", "up", "everything up",
    ]
    /// home_ask.py `THERMO_WORDS`: the thermostat with no name.
    public static let thermoWords: Set<String> = [
        "thermostat", "the thermostat", "heat", "the heat", "heating", "the heating", "temperature",
        "the temperature", "ac", "the ac", "a/c", "air", "the air", "air conditioning", "the air conditioning",
        "it", "the house", "the hvac", "hvac",
    ]
    static let units: [String: String] = ["%": "percent", "percent": "percent", "per cent": "percent", "degrees": "degrees",
                                          "deg": "degrees", "\u{00B0}": "degrees", "f": "f", "fahrenheit": "f", "c": "c",
                                          "celsius": "c"]

    /// home_ask.py `_PATTERNS`, in its order: (name, the whole pattern).
    public static let patterns: [(String, String)] = [
        ("read_locks", #"(?:is|are)\s+"# + art + #"(.+?)\s+(?:still\s+)?(?:locked|unlocked|locked\s+up)"#),
        ("read_locks", #"did\s+i\s+lock\s+"# + art + #"(.+?)"#),
        ("read_locks", #"(?:is|are)\s+(?:the\s+)?(?:doors?|house|everything)\s+(?:all\s+)?locked"#),
        ("read_door", #"(?:is|are)\s+"# + art + #"(.+?"# + doorish + #")\s+(?:still\s+)?(open|closed|shut)"#),
        ("read_temperature", #"what(?:'s|\s+is)\s+the\s+temperature\s+(?:inside|in\s+here|indoors|at\s+home|in\s+the\s+house)"#),
        ("read_temperature", #"how\s+(?:warm|cold|hot)\s+is\s+it\s+(?:inside|in\s+here|indoors|at\s+home|in\s+the\s+house)"#),
        ("read_temperature", #"what(?:'s|\s+is)\s+(?:the\s+)?thermostat\s+(?:set\s+to|at|reading|on|saying)"#),
        ("read_temperature", #"what(?:'s|\s+is)\s+the\s+(?:inside|indoor|house)\s+temperature"#),
        ("read_temperature", #"what(?:'s|\s+is)\s+the\s+temperature\s+in\s+(?:the\s+|my\s+)?(.+?)"#),
        ("read_temperature", #"how\s+(?:warm|cold|hot)\s+is\s+(?:it\s+in\s+)?(?:the\s+|my\s+)(.+?)"#),
        ("read_lights", #"(?:which|what)\s+lights\s+are\s+(?:still\s+)?on"#),
        ("read_lights", #"(?:are|is)\s+(?:any\s+(?:of\s+)?)?(?:the\s+)?lights?\s+(?:still\s+)?(?:on|left\s+on)"#),
        ("read_lights", #"did\s+i\s+leave\s+(?:any\s+(?:of\s+)?)?(?:the\s+)?lights\s+on"#),
        ("read_power", #"(?:is|are)\s+"# + art + #"(.+?)\s+(?:still\s+)?(?:switched\s+|turned\s+)?(?:on|off)"#),
        ("read_power", #"did\s+i\s+leave\s+"# + art + #"(.+?)\s+on"#),
        ("arm", #"arm\s+"# + art + securityWords + #"(?:\s+(?:in|to|on)\s+)?(?:\s*(stay|away|night|home)(?:\s+mode)?)?"#),
        ("disarm", #"disarm\s+"# + art + securityWords),
        ("arm", #"(?:turn|switch|set)\s+on\s+"# + art + #"(?:security(?:\s+system)?|alarm\s+system|home\s+security)"#),
        ("disarm", #"(?:turn|switch|shut)\s+off\s+"# + art + #"(?:security(?:\s+system)?|alarm\s+system|home\s+security)"#),
        ("lock_word", #"(lock|unlock)\s+"# + art + #"(.+?)"#),
        ("lock_word", #"(lock)\s+(up|everything|everything\s+up)"#),
        ("door_word", #"(open|close|shut)\s+"# + art + #"(.+?"# + doorish + #")"#),
        ("scene", #"(?:run|start|activate|set|play|do|turn\s+on|switch\s+on|put\s+on)\s+"# + art + #"(.+?)\s+scene"#),
        ("scene", #"(?:run|start|activate|set|play|do|turn\s+on|switch\s+on|put\s+on)\s+(?:the\s+)?scene\s+"#
            + #"(?!(?:again|for|from|of|in|on|at|to|with|up|back|now|tonight|today)\b)(.+?)"#),
        ("thermostat", #"(?:set|turn|put|change)\s+(?:the\s+|my\s+)?(thermostat|heat|heating|temperature|ac|a/c|air\s+conditioning|air|it|hvac)"#
            + #"(?:\s+(?:up|down))?\s+to\s+(\d{1,3})(?:\s*(?:degrees|deg|\u00b0))?(?:\s*(f|c|fahrenheit|celsius))?"#),
        ("thermostat", #"make\s+it\s+(\d{1,3})\s*(?:degrees|deg|\u00b0)(?:\s*(f|c|fahrenheit|celsius))?(?:\s+(?:in\s+here|inside|in\s+the\s+house))?"#),
        ("level", #"(dim|brighten|set|turn(?:\s+(?:up|down))?|put|change)\s+"# + art + #"(.+?)(?:\s+(?:up|down))?\s+to\s+(\d{1,3})"#
            + #"(?:\s*(%|percent|per\s+cent|degrees|deg|\u00b0))?(?:\s*(f|c|fahrenheit|celsius))?"#),
        ("power", #"(?:turn|switch|shut|flip)\s+(on|off)\s+"# + art + #"(.+?)"#),
        ("power_room", #"(?:turn|switch|shut|flip)\s+"# + art + #"(.+?)\s+(on|off)\s+(?:in|on)\s+(?:the\s+|my\s+)?([a-z'\-]+(?:\s+[a-z'\-]+)?)"#),
        ("power_after", #"(?:turn|switch|shut|flip)\s+"# + art + #"(.+?)\s+(on|off)"#),
        ("power_after", #"((?:[a-z'\-]+\s+){0,3}"# + lightWord + #")\s+(on|off)"#),
    ].map { ($0.0, lead + $0.1 + tail) }

    static let compiled: [(String, HandsPattern)] = patterns.map { ($0.0, HandsPattern($0.1)) }
    static var allPatternsCompile: Bool { patterns.allSatisfy { HandsPattern.compiles($0.1) } }

    static let leadingArticle = HandsPattern(#"^(?:all\s+)?(?:of\s+)?(?:the|my|our)\s+"#)
    static let leadingAll = HandsPattern(#"^all\s+"#)
    static let roomSuffix = HandsPattern(#"^(.+?)\s+(?:in|on)\s+(?:the\s+|my\s+)?([a-z'\-]+(?:\s+[a-z'\-]+)?)$"#)
    static let notALockTarget = HandsPattern(#"\b(?:phone|screen|car|account|computer|mac|laptop|watch|out)\b"#)
    static let notALockOrder = HandsPattern(#"\b(?:phone|screen|car|account|computer|mac|laptop|watch|in|me|you|it|away|out|achievement|level)\b"#)
    static let notARoom = HandsPattern(#"\b(?:outside|out|today|tomorrow|tonight|weather|city|town)\b"#)
    static let saidDegrees = HandsPattern(#"\d\s*(?:degrees|deg|\u00b0)"#)
    static let thermoEnd = HandsPattern(#"\b(?:thermostat|heater|heating|ac|a/c)$"#)
    static let lightEnd = HandsPattern(#"\b"# + lightWord + #"$"#)

    /// home_ask.py `said`: apostrophes straightened, lower case, one space, no end marks.
    public static func said(_ text: String) -> String {
        var s = MemoryRules.straight(text).pyLower.pySplit().joined(separator: " ")
        while let last = s.last, "?.!,".contains(last) { s.removeLast() }
        return s.pyStrip()
    }

    /// home_ask.py `target`: "the lights in the kitchen" -> "kitchen lights".
    public static func target(_ raw: String?) -> String? {
        guard let raw else { return nil }
        var t = raw.pySplit().joined(separator: " ").pyStrip(" ,")
        t = leadingArticle.sub("", t)
        t = leadingAll.sub("", t)
        if let room = roomSuffix.search(t), let thing = room.group(1), let place = room.group(2), thing != "everything", thing != "it" {
            t = "\(place) \(thing)"
        }
        return t.isEmpty ? nil : t
    }

    /// home_ask.py `_NOT_HOME_T`: `notHome` as `target` leaves a target ("the game" is read as "game").
    static let notHomeTargets: Set<String> = Set(notHome.compactMap { target($0) })

    /// home_ask.py `_home_target`: a target, not a sentence. A name from their own home, exactly, is theirs and a name
    /// ("Can Lights", "Will's Lamp"): the owner and clause words do not refuse it (review-54 re-check). Only exactly.
    static func homeTarget(_ t: String?, _ known: Set<String> = []) -> Bool {
        guard let t else { return false }
        return !notHome.contains(t) && !notHomeTargets.contains(t) && !t.pyEndsWith(" mode") && !t.pyStartsWith("the ")
            && !t.pyStartsWith("my ")
            && (known.contains(t) || (notOwnedPattern.search(t) == nil && clausePattern.search(t) == nil))
    }

    /// home_ask.py `_device`: a device word last, a name from their home, or (`room`) a room.
    static func device(_ t: String?, _ known: Set<String>, room: Bool = false) -> Bool {
        guard let t else { return false }
        return devicePattern.search(t) != nil || known.contains(t) || (room && roomPattern.search(t) != nil)
    }

    /// home_ask.py `clear`: no target, a scene, or a device word last in the target. A target only their home's names
    /// make a device is not clear.
    public static func clear(_ ask: HomeAsk) -> Bool {
        guard let t = ask.target else { return true }
        return ask.kind == .scene || devicePattern.search(t) != nil
    }

    /// home_ask.py `read`. `known`: names from their home (devices, rooms), any case.
    public static func read(_ text: String, known: Set<String> = []) -> HomeAsk? {
        let known = Set(known.map { MemoryRules.straight($0).pyLower.pySplit().joined(separator: " ") })  // as `said` reads their words
        let s = said(text)
        guard !s.isEmpty else { return nil }
        for (name, pattern) in compiled {
            guard let m = pattern.search(s) else { continue }
            let g = Array(m.groups.dropFirst())
            func at(_ i: Int) -> String? { i < g.count ? g[i] : nil }
            switch name {
            case "read_locks":
                let t = target(at(0))
                guard let t, !allLocks.contains(t) else { return HomeAsk(kind: .readLocks) }
                guard homeTarget(t, known), notALockTarget.search(t) == nil else { return nil }
                return lockishPattern.search(t) != nil || known.contains(t) ? HomeAsk(kind: .readLocks, target: t) : nil
            case "read_door":
                let t = target(at(0))
                return homeTarget(t, known) ? HomeAsk(kind: .readDoor, target: t) : nil
            case "read_temperature":
                let t = target(at(0))
                guard let t, !["house", "home", "here", "inside", "the house"].contains(t) else { return HomeAsk(kind: .readTemperature) }
                guard homeTarget(t, known), notARoom.search(t) == nil else { return nil }
                return device(t, known, room: true) ? HomeAsk(kind: .readTemperature, target: t) : nil
            case "read_lights":
                return HomeAsk(kind: .readLights)
            case "read_power":
                let t = target(at(0))
                if let t, ["lights", "light", "any lights", "any light"].contains(t) { return HomeAsk(kind: .readLights) }
                return homeTarget(t, known) && device(t, known) ? HomeAsk(kind: .readPower, target: t) : nil
            case "arm":
                let mode = at(0)
                return HomeAsk(kind: .arm, mode: mode == "home" ? "stay" : mode)
            case "disarm":
                return HomeAsk(kind: .disarm)
            case "lock_word":
                let kind: HomeAsk.Kind = at(0) == "unlock" ? .unlock : .lock
                let t = target(at(1))
                guard let t, !allLocks.contains(t) else { return HomeAsk(kind: kind) }
                guard homeTarget(t, known), notALockOrder.search(t) == nil else { return nil }
                return lockishPattern.search(t) != nil || known.contains(t) ? HomeAsk(kind: kind, target: t) : nil
            case "door_word":
                let t = target(at(1))
                guard homeTarget(t, known) else { return nil }
                return HomeAsk(kind: at(0) == "open" ? .open : .close, target: t)
            case "scene":
                let t = target(at(0))
                return homeTarget(t, known) ? HomeAsk(kind: .scene, target: t) : nil
            case "thermostat":
                let (number, unit) = g.count == 3 ? (at(1), at(2)) : (at(0), at(1))
                guard let number, let n = Int(number) else { return nil }
                let u = unit.flatMap { units[$0] } ?? (saidDegrees.search(s) != nil ? "degrees" : nil)
                return HomeAsk(kind: .thermostat, value: n, unit: u)
            case "level":
                guard let number = at(2), let n = Int(number) else { return nil }
                let verb = at(0) ?? ""
                let t = target(at(1))
                let u = at(4).flatMap { units[$0] } ?? at(3).flatMap { units[$0] }
                if let t, thermoWords.contains(t) { return HomeAsk(kind: .thermostat, value: n, unit: u) }
                if ["degrees", "f", "c"].contains(u ?? "") || thermoEnd.search(t ?? "") != nil {
                    return homeTarget(t, known) && device(t, known, room: true) ? HomeAsk(kind: .thermostat, target: t, value: n, unit: u) : nil
                }
                guard let t, homeTarget(t, known), device(t, known, room: verb == "dim" || verb == "brighten") else { return nil }
                if u == "percent" || verb == "dim" || verb == "brighten" || lightEnd.search(t) != nil {
                    return HomeAsk(kind: .brightness, target: t, value: n, unit: "percent")
                }
                return HomeAsk(kind: .level, target: t, value: n)
            default:
                let state: String?, t: String?
                switch name {
                case "power": (state, t) = (at(0), target(at(1)))
                case "power_room": (state, t) = (at(1), target("\(at(0) ?? "") in \(at(2) ?? "")"))
                default: (state, t) = (at(1), target(at(0)))
                }
                guard homeTarget(t, known), device(t, known) else { return nil }
                return HomeAsk(kind: state == "on" ? .powerOn : .powerOff, target: t)
            }
        }
        return nil
    }

    public static func asks(_ text: String, known: Set<String> = []) -> Bool { read(text, known: known) != nil }
}
