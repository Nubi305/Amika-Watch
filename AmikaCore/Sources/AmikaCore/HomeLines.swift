import Foundation

// docs/briefs/smart-home.md: her fixed lines about their home (never her model's). Each says only what iOS read: a
// state is "on", "locked" or "closed" only from a fresh read, and a write is said done only once read back.

extension HomeHands {
    public enum Lines {
        public static let dropped = "Okay, I'll leave it as it is."
        public static let askRead = "Want me to check your Home? Say yes and I'll look."
        public static let readOff = "Reading your Home is switched off in what I may do. You can turn it on in Settings, under Her home."
        public static let controlOff = "Changing things in your Home is switched off, so I only read it. You can turn it on in Settings, under Her home."
        public static let emptyList = "You haven't picked anything I may change in your Home yet. You can pick in Settings, under Her home."
        public static let onlyWhenAsked = "I only change things in your home when you ask me to."
        public static let neverOnHerOwn = "I never unlock or open anything on my own. Ask me when you want it done."
        public static let careHeld = "I'm not going to unlock or open anything right now. I'm here with you. " + CrisisCard.line
        public static let oneAtATime = "I only unlock one door at a time. Tell me which one."
        public static let notFromSiri = "I don't do locks or doors from Siri. Ask me in Amika on your iPhone, and say yes there."
        public static let needsUnlocked = "I only do locks and doors with your iPhone unlocked. Unlock it and ask me again."
        public static let cannotDim = "That light can't be dimmed, but I can turn it on or off."
        public static let brightnessRange = "Brightness goes from 1 to 100 percent."
        public static let notBuilt = "Apple Home isn't set up in this version of Amika yet, so I can't reach your home."
        public static let notAllowed = "Amika isn't allowed to use your Home. You can allow it in the Settings app, under Privacy & Security, then Home."
        public static let noHome = "I don't see a home in the Home app yet."
        public static let unavailable = "I couldn't reach your Home just now."

        public static func load(_ load: HomeLoad) -> String {
            switch load {
            case .home: return ""
            case .noHome: return noHome
            case .notAllowed: return notAllowed
            case .notBuilt: return notBuilt
            case .unavailable: return unavailable
            }
        }

        public static func thermostatRange(fahrenheit: Bool) -> String {
            fahrenheit ? "I only set a thermostat between 50 and 90\u{00B0}F." : "I only set a thermostat between 10 and 32\u{00B0}C."
        }

        public static func notFound(_ target: String) -> String { "I couldn't find \"\(target)\" in your Home." }
        public static func noScene(_ name: String) -> String { "I couldn't find a scene called \"\(name)\" in your Home." }
        public static func notOnList(_ name: String) -> String {
            "The \(name) isn't on the list of things I may change. You can add it in Settings, under Her home."
        }
        public static func onOffOnly(_ device: HomeDevice) -> String { "I can only turn \(the(device)) on or off." }
        public static func which(_ devices: [HomeDevice]) -> String {
            "Which one: \(list(devices.map(the), or: true))? Say it again with its name."
        }

        public static func noneOf(_ kind: HomeAsk.Kind) -> String {
            switch kind {
            case .readLocks, .lock, .unlock: return "I don't see any locks in your Home."
            case .readDoor, .open, .close: return "I don't see any doors or garage doors in your Home."
            case .readTemperature, .thermostat: return "I don't see a thermostat or temperature sensor in your Home."
            case .readLights: return "I don't see any lights in your Home."
            case .arm, .disarm: return "I don't see a security system in your Home."
            default: return "I don't see that in your Home."
            }
        }

        /// What they left off their list: named, so they know it was not touched.
        public static func skipped(_ devices: [HomeDevice]) -> String {
            guard !devices.isEmpty else { return "" }
            return " I left \(list(devices.map(the))) alone: \(devices.count == 1 ? "it isn't" : "they aren't") on your list."
        }

        // MARK: reads

        public static func said(_ kind: HomeAsk.Kind, _ readings: [(HomeDevice, HomeReading?)], fahrenheit: Bool) -> String {
            switch kind {
            case .readLocks:
                return grouped(readings, couldNot: { "I couldn't read \(the($0))'s lock just now." }) { r in
                    switch r.lock {
                    case .locked?: return "locked"
                    case .unlocked?: return "unlocked"
                    case .jammed?: return "jammed"
                    default: return nil
                    }
                }
            case .readDoor:
                return grouped(readings, couldNot: { "I couldn't read \(the($0)) just now." }) { r in
                    switch r.door {
                    case .open?: return "open"
                    case .closed?: return "closed"
                    case .opening?: return "opening"
                    case .closing?: return "closing"
                    case .stopped?: return "stopped partway"
                    case nil: return nil
                    }
                }
            case .readTemperature:
                var lines: [String] = []
                for (device, reading) in readings {
                    guard let c = reading?.currentC else { continue }
                    let set = reading?.targetC.map { ", set to \(degrees($0, fahrenheit: fahrenheit))" } ?? ""
                    lines.append("It's \(degrees(c, fahrenheit: fahrenheit)) by \(the(device))\(set).")
                }
                return lines.isEmpty ? "I couldn't read the temperature just now." : lines.joined(separator: " ")
            case .readLights:
                let on = readings.filter { $0.1?.power == true }.map { $0.0 }
                let unread = readings.filter { $0.1?.power == nil }.map { $0.0 }
                var line: String
                switch on.count {
                case 0: line = unread.count == readings.count ? "I couldn't read your lights just now." : "No lights are on."
                case 1: line = "\(cap(the(on[0]))) is on."
                default: line = "\(cap(list(on.map(the)))) are on."
                }
                if !unread.isEmpty, unread.count < readings.count {
                    line += unread.count == 1 ? " I couldn't read \(the(unread[0]))." : " I couldn't read \(unread.count) of them."
                }
                return line
            default:
                return grouped(readings, couldNot: { "I couldn't read \(the($0)) just now." }) { r in r.power.map { $0 ? "on" : "off" } }
            }
        }

        /// One device: "The Front Door is locked." Several: "Locked: the Front Door and the Back Door. Unlocked: …".
        static func grouped(_ readings: [(HomeDevice, HomeReading?)], couldNot: (HomeDevice) -> String,
                            state: (HomeReading) -> String?) -> String {
            if readings.count == 1 {
                let (device, reading) = readings[0]
                guard let reading, let s = state(reading) else { return couldNot(device) }
                return s == "jammed" ? "\(cap(the(device)))'s lock is jammed." : "\(cap(the(device))) is \(s)."
            }
            var order: [String] = []
            var groups: [String: [HomeDevice]] = [:]
            var unread: [HomeDevice] = []
            for (device, reading) in readings {
                guard let reading, let s = state(reading) else { unread.append(device); continue }
                if groups[s] == nil { order.append(s) }
                groups[s, default: []].append(device)
            }
            var parts: [String] = []
            if order.count == 1, let s = order.first, unread.isEmpty {
                parts.append("All \(groups[s]!.count) are \(s): \(list(groups[s]!.map(the))).")
            } else {
                for s in order { parts.append("\(cap(s)): \(list(groups[s]!.map(the))).") }
            }
            if !unread.isEmpty { parts.append("I couldn't read \(list(unread.map(the))) just now.") }
            return parts.joined(separator: " ")
        }

        // MARK: changes

        public static func already(_ plan: HomePlan, snapshot: HomeSnapshot) -> String {
            if let scene = plan.scene { return "Everything in \(scene.name) is already set." }
            guard let value = plan.steps.first?.value else { return "That's already done." }
            return "\(cap(list(plan.devices.map(the)))) \(plan.devices.count == 1 ? "is" : "are") already \(state(value, fahrenheit: snapshot.fahrenheit))."
        }

        /// Her question before a change that needs their yes, with what the dry run found it to be now.
        public static func confirm(_ plan: HomePlan, todo: [HomeChange], readings: [String: HomeReading?], snapshot: HomeSnapshot) -> String {
            if let scene = plan.scene {
                let touched = todo.compactMap { snapshot.device($0.deviceId) }
                let what = touched.isEmpty ? "" : " It changes \(list(touched.map(the)))."
                return "Run \(scene.name)?\(what) Say yes and I'll run it."
            }
            let devices = todo.compactMap { snapshot.device($0.deviceId) }
            guard let value = todo.first?.value, !devices.isEmpty else { return "Say yes and I'll do it." }
            var line = "\(cap(doing(value, list(devices.map(the)), fahrenheit: snapshot.fahrenheit)))?"
            if devices.count == 1 {
                let reading = readings[devices[0].id] ?? nil
                if let now = reading.flatMap({ current(value, $0, fahrenheit: snapshot.fahrenheit) }) {
                    line += " It's \(now) now."
                } else {
                    line += " I can't tell how it is now."
                }
            }
            return line + " Say yes and I'll do it."
        }

        /// What happened, write by write: done only when read back, and said as not done or not confirmed otherwise.
        public static func reported(_ plan: HomePlan, _ reports: [HomeWriteReport], snapshot: HomeSnapshot) -> String {
            let f = snapshot.fahrenheit
            if let scene = plan.scene {
                if reports.allSatisfy({ $0.status == .verified }), !reports.isEmpty {
                    return "Done: Home ran \(scene.name), and everything in it reads back as set."
                }
                if reports.contains(where: { $0.status == .writeFailed }) { return "I couldn't run \(scene.name): Home didn't take it." }
                let unconfirmed = reports.filter { $0.status == .writeUnconfirmed }.compactMap { snapshot.device($0.deviceId) }
                if unconfirmed.isEmpty {
                    return "I asked Home to run \(scene.name), but I can't read what it changed, so I can't say it worked."
                }
                return "Home ran \(scene.name), but \(list(unconfirmed.map(the))) didn't read back as set, so I can't say it all worked."
            }
            guard let value = reports.first?.value else { return "I couldn't do that: Home didn't take it." }
            var parts: [String] = []
            let done = devices(reports, .verified, snapshot)
            let failed = devices(reports, .writeFailed, snapshot)
            let unconfirmed = devices(reports, .writeUnconfirmed, snapshot)
            if !done.isEmpty {
                parts.append("\(cap(list(done.map(the)))) \(done.count == 1 ? "is" : "are") \(state(value, fahrenheit: f)).")
            }
            if !failed.isEmpty {
                parts.append("I couldn't \(doing(value, list(failed.map(the)), fahrenheit: f)): Home didn't take it.")
            }
            if !unconfirmed.isEmpty {
                let they = unconfirmed.count == 1 ? "it's" : "they're"
                parts.append("I asked Home to \(doing(value, list(unconfirmed.map(the)), fahrenheit: f)), but it didn't confirm, so I can't say \(they) \(state(value, fahrenheit: f)).")
            }
            return parts.joined(separator: " ")
        }

        static func devices(_ reports: [HomeWriteReport], _ status: HomeWriteStatus, _ snapshot: HomeSnapshot) -> [HomeDevice] {
            reports.filter { $0.status == status }.compactMap { snapshot.device($0.deviceId) }
        }

        // MARK: words

        static func the(_ device: HomeDevice) -> String { "the \(device.name)" }

        static func cap(_ text: String) -> String {
            guard let first = text.first else { return text }
            return first.uppercased() + text.dropFirst()
        }

        static func list(_ items: [String], or: Bool = false) -> String {
            switch items.count {
            case 0: return ""
            case 1: return items[0]
            default: return items.dropLast().joined(separator: ", ") + (or ? " or " : " and ") + items[items.count - 1]
            }
        }

        static func degrees(_ c: Double, fahrenheit: Bool) -> String {
            if fahrenheit { return "\(Int((c * 9 / 5 + 32).rounded()))\u{00B0}F" }
            let half = (c * 2).rounded() / 2
            return half == half.rounded() ? "\(Int(half))\u{00B0}C" : "\(half)\u{00B0}C"
        }

        static func state(_ value: HomeValue, fahrenheit: Bool) -> String {
            switch value {
            case .power(let on): return on ? "on" : "off"
            case .brightness(let n): return "at \(n)%"
            case .targetC(let c): return "set to \(degrees(c, fahrenheit: fahrenheit))"
            case .locked(let locked): return locked ? "locked" : "unlocked"
            case .open(let open): return open ? "open" : "closed"
            case .security(let s):
                switch s {
                case .stay: return "armed for when you're home"
                case .away: return "armed"
                case .night: return "armed for the night"
                case .disarmed: return "disarmed"
                case .triggered: return "going off"
                }
            }
        }

        static func doing(_ value: HomeValue, _ what: String, fahrenheit: Bool) -> String {
            switch value {
            case .power(let on): return "turn \(on ? "on" : "off") \(what)"
            case .brightness(let n): return "set \(what) to \(n)%"
            case .targetC(let c): return "set \(what) to \(degrees(c, fahrenheit: fahrenheit))"
            case .locked(let locked): return "\(locked ? "lock" : "unlock") \(what)"
            case .open(let open): return "\(open ? "open" : "close") \(what)"
            case .security(let s): return s == .disarmed ? "disarm \(what)" : "arm \(what)"
            }
        }

        /// How the device is now, in the words of the change asked: nil when the read did not show it.
        static func current(_ value: HomeValue, _ reading: HomeReading, fahrenheit: Bool) -> String? {
            switch value {
            case .power: return reading.power.map { $0 ? "on" : "off" }
            case .brightness: return reading.brightness.map { "at \($0)%" }
            case .targetC: return reading.targetC.map { "set to \(degrees($0, fahrenheit: fahrenheit))" }
            case .locked:
                switch reading.lock {
                case .locked?: return "locked"
                case .unlocked?: return "unlocked"
                case .jammed?: return "jammed"
                default: return nil
                }
            case .open:
                return reading.door.map { $0 == .stopped ? "stopped partway" : $0.rawValue }
            case .security: return reading.security.map { state(.security($0), fahrenheit: fahrenheit) }
            }
        }
    }
}
