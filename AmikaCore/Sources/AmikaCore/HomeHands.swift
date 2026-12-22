import Foundation

// docs/briefs/smart-home.md items 2 and 3: her hands in their Apple Home, safe by default.
//
// - AGENT.md `home.read` (default ask first) and `home.control` (default off). Off reads and changes nothing and asks
//   iOS for nothing; ask first asks them before anything is read or changed (`HomePending`).
// - Control only for what they put on their list in Settings ("Her home"); the rest is read only.
// - Every write is dry-run first: each device is read fresh and only what would change is written ("The Kitchen Light
//   is already off" changes nothing). Then it is written and read back: verified, write_failed or write_unconfirmed
//   (HomeWriteStatus). Unconfirmed is a failure: she never says a light is off unless iOS read it back off.
// - Locks, doors, garage doors and security systems (and a scene that touches one): an explicit yes on their next
//   turn, always; never from Siri or a reminder; from the Watch only with the iPhone unlocked. Unlocking, opening and
//   disarming are never done by her on her own (a reminder's turn changes nothing) and never in a care episode.
// - The crisis screen runs first on every turn: a flagged turn reads and changes nothing, and drops what waited.
// - Review-54: every call to their home has a deadline (HomeDeadline): past it a write is unconfirmed, never done.
//   After a write that failed or ran out, the device is read back and her line says what it reads. A scene that
//   would move a lock, door, garage door or alarm not on their list is refused, naming it; one that moves only
//   allowed ones names each in her question and her report. With HomeKit not built, or both switches off, only a
//   clear ask (HomeAskGrammar.clear) is hers: the rest go to her mind.
// Every line here is fixed, never her model's.

/// Where the turn came from.
public enum HomeTurnSource: String, Sendable, Equatable {
    /// Typed or spoken in Amika on the iPhone.
    case phone
    /// Spoken on the Watch, carried to the iPhone.
    case watch
    /// An App Intent: Siri or Shortcuts. It never answers a question of hers.
    case siri
    /// A reminder or anything else she did on her own: never changes their home.
    case reminder
}

/// What the turn's decision reads, besides their words.
public struct HomeTurnContext: Sendable, Equatable {
    public var policy: AgentPolicy
    /// The devices and scenes they let her control (Settings, "Her home"), by id.
    public var allowlist: Set<String>
    public var source: HomeTurnSource
    /// The iPhone is unlocked now (protected data available).
    public var phoneUnlocked: Bool
    /// After a flagged turn, until the check-in is answered (SpeaksFirstLedger.careEpisode).
    public var careEpisode: Bool
    /// This turn's crisis screen flagged it.
    public var flagged: Bool
    /// Names from their home as last read (devices, rooms, lower case): a target with no device word is a device only
    /// when it is one of these (HomeAskGrammar.read).
    public var known: Set<String>
    /// This build has the HomeKit entitlement (PhoneHome.built).
    public var built: Bool
    /// A `.siri` turn whose words are any text at all (Ask Amika, Tell Amika: IntentWords), so nothing changes on it.
    public var freeWords: Bool

    public init(policy: AgentPolicy, allowlist: Set<String>, source: HomeTurnSource, phoneUnlocked: Bool,
                careEpisode: Bool = false, flagged: Bool = false, known: Set<String> = [], built: Bool = true,
                freeWords: Bool = IntentWords.shared.running) {
        self.policy = policy
        self.allowlist = allowlist
        self.source = source
        self.phoneUnlocked = phoneUnlocked
        self.careEpisode = careEpisode
        self.flagged = flagged
        self.known = known
        self.built = built
        self.freeWords = freeWords
    }
}

/// What a control ask resolved to: the writes, or a scene, on the devices they allowed.
public struct HomePlan: Sendable, Equatable {
    public var ask: HomeAsk
    public var steps: [HomeChange]
    public var scene: HomeScene?
    /// The devices the steps (or the scene) touch, in order.
    public var devices: [HomeDevice]
    /// Matched, but not on their list: left alone, and said so.
    public var skipped: [HomeDevice]

    public var isSecurity: Bool { devices.contains { $0.isSecurity } }
    public var unsecures: Bool {
        (scene?.changes ?? steps).contains { $0.value.unsecures }
    }
}

extension HomeValue {
    /// A lock's, a door's or an alarm's state: what a scene may move only on their list, and names when it does.
    public var isSecurity: Bool {
        switch self {
        case .locked, .open, .security: return true
        default: return false
        }
    }
}

/// What waits for their next turn: a read on "ask first", or a change for their yes.
public struct HomePending: Sendable, Equatable {
    public enum What: Sendable, Equatable {
        case read(HomeAsk)
        case change(HomeAsk)
    }

    public var what: What
    public var at: Date

    public init(what: What, at: Date) {
        self.what = what
        self.at = at
    }
}

public enum HomeOutcome: String, Sendable, Equatable {
    /// A read was said.
    case read
    /// She asked their yes; nothing was read or changed yet.
    case asked
    /// Every write was read back as set.
    case verified
    /// A write failed or was not confirmed: said as that.
    case failed
    /// Off, not allowed, not on their list, a lock from the Watch with the iPhone locked: nothing was done.
    case refused
    /// Already as asked, or they said no: nothing to do.
    case nothing
}

public struct HomeTurnResult: Sendable, Equatable {
    public var line: String
    public var pending: HomePending?
    public var outcome: HomeOutcome
    public var reports: [HomeWriteReport]

    public init(line: String, pending: HomePending? = nil, outcome: HomeOutcome, reports: [HomeWriteReport] = []) {
        self.line = line
        self.pending = pending
        self.outcome = outcome
        self.reports = reports
    }

    /// The hands' outcome for her history (HandsOutcome): a failed or unconfirmed write is refused, never acted.
    public var handsOutcome: HandsOutcome {
        switch outcome {
        case .read, .verified: return .acted
        case .asked: return .asked
        case .failed, .refused: return .refused
        case .nothing: return .nothing
        }
    }
}

public enum HomeHands {
    public static let readTool = "home.read"
    public static let controlTool = "home.control"
    /// How long a question of hers waits: their next turn only, and at most this long.
    public static let ttl: TimeInterval = 120

    // MARK: the turn

    /// Her answer to this turn about their home; nil when it is not one (or the crisis screen flagged it): her other
    /// hands or her mind answer, and whatever waited is gone. `pending`: what she asked on the turn before, if
    /// anything. The result's `pending` is what waits for the next turn.
    public static func turn(_ text: String, context: HomeTurnContext, pending: HomePending?, now: Date,
                            home: any HomeService, settle: HomeSettle = .device) async -> HomeTurnResult? {
        guard !context.flagged else { return nil }
        // A turn from Siri or a reminder never answers a question of hers: only their own turn in Amika or on the Watch.
        if let pending, context.source == .phone || context.source == .watch, now.timeIntervalSince(pending.at) <= ttl,
           now >= pending.at {
            if isYes(text, to: pending) {
                // Their yes: decided again from the start, as this turn finds things (a switch turned off since, the
                // list changed, the iPhone locked, a care episode begun): the yes is never a way around a rule.
                switch pending.what {
                case .read(let ask): return await answer(ask, context: context, now: now, home: home, settle: settle, approved: true)
                case .change(let ask): return await answer(ask, context: context, now: now, home: home, settle: settle, approved: true)
                }
            }
            if Soul.no.contains(Soul.normalise(text)) { return HomeTurnResult(line: Lines.dropped, outcome: .nothing) }
        }
        guard let ask = HomeAskGrammar.read(text, known: context.known) else { return nil }
        // Review-54: with HomeKit not built, or both switches off, only an ask that names its kind outright is hers
        // ("Your Home isn't set up in this build", "Reading your Home is switched off"); the rest go to her mind.
        let bothOff = context.policy.gate(readTool) == .refuse && context.policy.gate(controlTool) == .refuse
        if !context.built || bothOff {
            guard HomeAskGrammar.clear(ask) else { return nil }
            if !context.built { return HomeTurnResult(line: Lines.notBuilt, outcome: .refused) }
        }
        return await answer(ask, context: context, now: now, home: home, settle: settle, approved: false)
    }

    /// A closed yes, on their next turn: "yes", "yes please", "do it", "go ahead", or "yes, lock it" naming the act.
    /// "ok" and "sure" are not enough for a home change.
    public static func isYes(_ text: String, to pending: HomePending) -> Bool {
        let t = Soul.normalise(text).replacingOccurrences(of: ",", with: "")
        if yesWords.contains(t) { return true }
        guard case .change(let ask) = pending.what, let verb = verb(ask.kind) else { return false }
        return t == "\(verb) it" || t == "yes \(verb) it" || t == "yes \(verb) them" || t == "\(verb) them"
    }

    static let yesWords: Set<String> = ["yes", "yeah", "yep", "yes please", "do it", "go ahead", "yes do it", "yes go ahead",
                                        "please do", "yes please do"]

    static func verb(_ kind: HomeAsk.Kind) -> String? {
        switch kind {
        case .lock: return "lock"
        case .unlock: return "unlock"
        case .open: return "open"
        case .close: return "close"
        case .arm: return "arm"
        case .disarm: return "disarm"
        case .powerOn: return "turn on"
        case .powerOff: return "turn off"
        case .scene: return "run"
        case .brightness, .level, .thermostat: return "set"
        default: return nil
        }
    }

    static func answer(_ ask: HomeAsk, context: HomeTurnContext, now: Date, home: any HomeService, settle: HomeSettle,
                       approved: Bool) async -> HomeTurnResult {
        if !context.built { return HomeTurnResult(line: Lines.notBuilt, outcome: .refused) }
        if ask.isRead { return await read(ask, context: context, now: now, home: home, settle: settle, approved: approved) }
        return await control(ask, context: context, now: now, home: home, settle: settle, approved: approved)
    }

    // MARK: reads

    static func read(_ ask: HomeAsk, context: HomeTurnContext, now: Date, home: any HomeService, settle: HomeSettle,
                     approved: Bool) async -> HomeTurnResult {
        switch context.policy.gate(readTool) {
        case .refuse:
            return HomeTurnResult(line: Lines.readOff, outcome: .refused)
        case .ask where !approved:
            // Nothing is read, and iOS is asked nothing, before their yes.
            guard context.source == .phone || context.source == .watch else {
                return HomeTurnResult(line: AgentHands.askInAmikaLine, outcome: .refused)
            }
            return HomeTurnResult(line: Lines.askRead, pending: HomePending(what: .read(ask), at: now), outcome: .asked)
        default:
            break
        }
        let snapshot: HomeSnapshot
        switch await load(home, settle) {
        case .home(let found): snapshot = found
        case let other: return HomeTurnResult(line: Lines.load(other), outcome: .refused)
        }
        let kinds: Set<HomeDevice.Kind>
        switch ask.kind {
        case .readLocks: kinds = [.lock]
        case .readDoor: kinds = [.door, .garageDoor]
        case .readTemperature: kinds = [.thermostat, .sensor]
        case .readLights: kinds = [.light]
        default: kinds = [.light, .plug, .fan]
        }
        let found = resolve(ask.kind == .readLights ? nil : ask.target, among: snapshot.devices, kinds: kinds)
        guard !found.isEmpty else {
            if let target = ask.target, ask.kind != .readLights { return HomeTurnResult(line: Lines.notFound(target), outcome: .nothing) }
            return HomeTurnResult(line: Lines.noneOf(ask.kind), outcome: .nothing)
        }
        var readings: [(HomeDevice, HomeReading?)] = []
        for device in found { readings.append((device, await read(device, home, settle))) }
        return HomeTurnResult(line: Lines.said(ask.kind, readings, fahrenheit: snapshot.fahrenheit), outcome: .read)
    }

    // MARK: control

    static func control(_ ask: HomeAsk, context: HomeTurnContext, now: Date, home: any HomeService, settle: HomeSettle,
                        approved: Bool) async -> HomeTurnResult {
        let gate = context.policy.gate(controlTool)
        guard gate != .refuse else { return HomeTurnResult(line: Lines.controlOff, outcome: .refused) }
        // Never by her on her own: a reminder's turn (or anything she started) changes nothing in their home.
        guard context.source != .reminder else {
            return HomeTurnResult(line: ask.unsecures ? Lines.neverOnHerOwn : Lines.onlyWhenAsked, outcome: .refused)
        }
        // What can't be resolved safely is refused before iOS is asked anything.
        // Crisis audit hole 8 (D-27801): in a care episode every change to their home is held, a yes asked before it
        // included (this runs again at the yes). Reads still answer.
        // (A scene is held once planned, where what it unlocks is known.)
        if context.careEpisode, ask.kind != .scene {
            return HomeTurnResult(line: ask.unsecures ? Lines.careHeld : Lines.careHeldAny, outcome: .refused)
        }
        if ask.kind == .unlock, ask.target == nil { return HomeTurnResult(line: Lines.oneAtATime, outcome: .refused) }
        if ask.isSecurity, let refused = securityRefusal(context) { return refused }
        guard !context.allowlist.isEmpty else { return HomeTurnResult(line: Lines.emptyList, outcome: .refused) }
        let snapshot: HomeSnapshot
        switch await load(home, settle) {
        case .home(let found): snapshot = found
        case let other: return HomeTurnResult(line: Lines.load(other), outcome: .refused)
        }
        let plan: HomePlan
        switch HomePlanner.plan(ask, in: snapshot, allowlist: context.allowlist) {
        case .failure(let refusal): return HomeTurnResult(line: refusal.line, outcome: refusal.outcome)
        case .success(let made): plan = made
        }
        // A scene that touches a lock or a door is held to the same rules as the lock itself.
        if context.careEpisode { return HomeTurnResult(line: plan.unsecures ? Lines.careHeld : Lines.careHeldAny, outcome: .refused) }
        if plan.isSecurity, let refused = securityRefusal(context) { return refused }
        let needsYes = plan.isSecurity || gate == .ask
        if needsYes || context.freeWords, !approved, context.source == .siri {
            return HomeTurnResult(line: AgentHands.askInAmikaLine, outcome: .refused)
        }
        // The dry run: each device read fresh; only what would change is written.
        var readings: [String: HomeReading?] = [:]
        for device in plan.devices where readings.index(forKey: device.id) == nil {
            readings.updateValue(await read(device, home, settle), forKey: device.id)  // a device that did not answer is kept as nil
        }
        let changes = plan.scene?.changes ?? plan.steps
        let todo = changes.filter { change in (readings[change.deviceId] ?? nil)?.shows(change.value) != true }
        if todo.isEmpty, !changes.isEmpty {
            return HomeTurnResult(line: Lines.already(plan, snapshot: snapshot) + Lines.skipped(plan.skipped), outcome: .nothing)
        }
        if needsYes, !approved {
            let line = Lines.confirm(plan, todo: todo, readings: readings, snapshot: snapshot) + Lines.skipped(plan.skipped)
            return HomeTurnResult(line: line, pending: HomePending(what: .change(ask), at: now), outcome: .asked)
        }
        let reports = await write(plan, todo: todo, snapshot: snapshot, home: home, settle: settle)
        let failed = reports.contains { $0.status.failed } || reports.isEmpty
        return HomeTurnResult(line: Lines.reported(plan, reports, snapshot: snapshot) + Lines.skipped(plan.skipped),
                              outcome: failed ? .failed : .verified, reports: reports)
    }

    /// Locks, doors, garage doors and security systems: never from Siri (it can't say yes in Amika), and from anywhere
    /// only with the iPhone unlocked.
    static func securityRefusal(_ context: HomeTurnContext) -> HomeTurnResult? {
        if context.source == .siri { return HomeTurnResult(line: Lines.notFromSiri, outcome: .refused) }
        if !context.phoneUnlocked { return HomeTurnResult(line: Lines.needsUnlocked, outcome: .refused) }
        return nil
    }

    /// Their home, read within its deadline: past it, HomeKit did not answer in time.
    static func load(_ home: any HomeService, _ settle: HomeSettle) async -> HomeLoad {
        await HomeDeadline.value(.load, settle) { await home.load() } ?? .unavailable
    }

    /// A device read fresh within its deadline: nil when it did not answer, or not in time.
    static func read(_ device: HomeDevice, _ home: any HomeService, _ settle: HomeSettle) async -> HomeReading? {
        await HomeDeadline.value(.read, settle) { await home.read(device) } ?? nil
    }

    /// Writes what the dry run found to change, then reads each back until it shows the value or `settle` runs out.
    /// A write (or a scene) that failed or ran out of time is read back too, and its report keeps what it showed: Home
    /// can report an error and still have unlocked the door (review-54, MUST 2).
    static func write(_ plan: HomePlan, todo: [HomeChange], snapshot: HomeSnapshot, home: any HomeService,
                      settle: HomeSettle) async -> [HomeWriteReport] {
        var reports: [HomeWriteReport] = []
        if let scene = plan.scene {
            let ran = await HomeDeadline.value(.run, settle) { await home.run(scene) }
            // A scene whose changes she can't read is never said to have worked.
            guard !scene.changes.isEmpty else {
                return [HomeWriteReport(deviceId: "", value: .power(true), status: ran == false ? .writeFailed : .writeUnconfirmed,
                                        timedOut: ran == nil)]
            }
            for change in scene.changes {
                guard let device = snapshot.device(change.deviceId) else {
                    reports.append(HomeWriteReport(deviceId: change.deviceId, value: change.value,
                                                   status: ran == false ? .writeFailed : .writeUnconfirmed, timedOut: ran == nil))
                    continue
                }
                let back = await readBack(change, device, home: home, settle: settle)
                reports.append(HomeWriteReport(deviceId: change.deviceId, value: change.value,
                                               status: status(took: ran, shows: back.shows), reading: back.reading,
                                               timedOut: ran == nil))
            }
            return reports
        }
        for change in todo {
            guard let device = snapshot.device(change.deviceId) else { continue }
            let took = await HomeDeadline.value(.write, settle) { await home.write(change, to: device) }
            let back = await readBack(change, device, home: home, settle: settle)
            reports.append(HomeWriteReport(deviceId: change.deviceId, value: change.value,
                                           status: status(took: took, shows: back.shows), reading: back.reading,
                                           timedOut: took == nil))
        }
        return reports
    }

    /// verified only when iOS took it and it read back as set; an error is write_failed and no answer in time is
    /// write_unconfirmed, whatever the read back shows (her line says what it shows).
    static func status(took: Bool?, shows: Bool) -> HomeWriteStatus {
        switch took {
        case true?: return shows ? .verified : .writeUnconfirmed
        case false?: return .writeFailed
        case nil: return .writeUnconfirmed
        }
    }

    /// Reads the device until it shows the change or `settle` runs out; a read past its deadline ends the wait. The
    /// last reading it gave is kept.
    static func readBack(_ change: HomeChange, _ device: HomeDevice, home: any HomeService,
                         settle: HomeSettle) async -> (shows: Bool, reading: HomeReading?) {
        let tries = max(1, settle.tries(device.kind))
        var last: HomeReading?
        for attempt in 0..<tries {
            if attempt > 0 { await settle.pause(device.kind) }
            guard let answered = await HomeDeadline.value(.read, settle, { await home.read(device) }) else { break }
            guard let reading = answered else { continue }
            last = reading
            if reading.shows(change.value) == true { return (true, reading) }
        }
        return (false, last)
    }

    // MARK: finding devices

    /// Words that name a kind of device, not one device: "the lights", "the kitchen lamp", "the locks".
    static let kindWords: [String: Set<HomeDevice.Kind>] = [
        "light": [.light], "lamp": [.light], "bulb": [.light],
        "plug": [.plug], "outlet": [.plug], "socket": [.plug],
        "fan": [.fan], "thermostat": [.thermostat], "sensor": [.sensor],
        "lock": [.lock], "door": [.lock, .door, .garageDoor], "gate": [.lock, .door, .garageDoor],
    ]

    static func words(_ text: String) -> [String] {
        MemoryRules.straight(text).lowercased()
            .split(whereSeparator: { !($0.isLetter || $0.isNumber || $0 == "'") })
            .map { w in
                var s = String(w)
                if s.hasSuffix("'s") { s.removeLast(2) }
                if s.count > 3, s.hasSuffix("s"), !s.hasSuffix("ss") { s.removeLast() }
                return s
            }
    }

    /// The devices of `kinds` a target names: one whose name (or room and name) is the target; else those whose name
    /// and room hold every word of it that is not a kind word ("kitchen lights": the lights in the kitchen). A nil
    /// target, or one of kind words only ("the lights"), is all of them.
    public static func resolve(_ target: String?, among devices: [HomeDevice], kinds: Set<HomeDevice.Kind>) -> [HomeDevice] {
        var pool = devices.filter { kinds.contains($0.kind) }
        guard let target else { return pool }
        let said = words(target)
        let exact = pool.filter { words($0.name) == said || words(($0.room ?? "") + " " + $0.name) == said }
        if !exact.isEmpty { return exact }
        let named = said.compactMap { kindWords[$0] }
        if !named.isEmpty {
            let allowed = named.reduce(Set<HomeDevice.Kind>()) { $0.union($1) }
            pool = pool.filter { allowed.contains($0.kind) }
        }
        let qualifier = said.filter { kindWords[$0] == nil }
        guard !qualifier.isEmpty else { return named.isEmpty ? [] : pool }
        return pool.filter { device in
            let has = Set(words(device.name) + words(device.room ?? ""))
            return qualifier.allSatisfy { has.contains($0) }
        }
    }

    public static func scene(_ target: String?, among scenes: [HomeScene]) -> HomeScene? {
        guard let target else { return nil }
        let said = words(target).filter { $0 != "scene" }
        return scenes.first { words($0.name).filter { $0 != "scene" } == said }
    }
}

/// What a control ask becomes on their home and their list, or why it can't be done.
enum HomePlanner {
    struct Refusal: Error, Equatable {
        var line: String
        var outcome: HomeOutcome = .refused
    }

    static func plan(_ ask: HomeAsk, in snapshot: HomeSnapshot, allowlist: Set<String>) -> Result<HomePlan, Refusal> {
        if ask.kind == .scene {
            guard let scene = HomeHands.scene(ask.target, among: snapshot.scenes) else {
                return .failure(Refusal(line: HomeHands.Lines.noScene(ask.target ?? ""), outcome: .nothing))
            }
            guard allowlist.contains(scene.id) else { return .failure(Refusal(line: HomeHands.Lines.notOnList(scene.name))) }
            // Review-54, MUST 3: a scene never moves a lock, door, garage door or alarm that isn't on their list (one
            // she can't see counts as not on it).
            let offList = scene.changes.filter { change in
                guard let device = snapshot.device(change.deviceId) else { return change.value.isSecurity }
                return device.isSecurity && !allowlist.contains(device.id)
            }
            if !offList.isEmpty {
                return .failure(Refusal(line: HomeHands.Lines.sceneOffList(scene, offList, snapshot: snapshot)))
            }
            let devices = scene.changes.compactMap { snapshot.device($0.deviceId) }
            return .success(HomePlan(ask: ask, steps: [], scene: scene, devices: devices, skipped: []))
        }
        let kinds: Set<HomeDevice.Kind>
        switch ask.kind {
        case .powerOn, .powerOff: kinds = [.light, .plug, .fan]
        case .brightness: kinds = [.light]
        case .thermostat: kinds = [.thermostat]
        case .level: kinds = [.light, .thermostat, .fan, .plug]
        case .lock, .unlock: kinds = [.lock]
        case .open, .close: kinds = [.door, .garageDoor]
        case .arm, .disarm: kinds = [.security]
        default: kinds = []
        }
        var matched = HomeHands.resolve(ask.target, among: snapshot.devices, kinds: kinds)
        guard !matched.isEmpty else {
            if let target = ask.target { return .failure(Refusal(line: HomeHands.Lines.notFound(target), outcome: .nothing)) }
            return .failure(Refusal(line: HomeHands.Lines.noneOf(ask.kind), outcome: .nothing))
        }
        var kind = ask.kind
        if kind == .level {
            if matched.allSatisfy({ $0.kind == .light }) {
                kind = .brightness
            } else if matched.allSatisfy({ $0.kind == .thermostat }) {
                kind = .thermostat
            } else {
                return .failure(Refusal(line: HomeHands.Lines.onOffOnly(matched[0]), outcome: .nothing))
            }
        }
        // One at a time where it opens the home, or where "it" could be any of several: never a guess.
        let single: Bool = [.unlock, .open, .disarm, .arm, .thermostat].contains(kind)
        if single, matched.count > 1 { return .failure(Refusal(line: HomeHands.Lines.which(matched), outcome: .nothing)) }
        let value: HomeValue
        switch kind {
        case .powerOn: value = .power(true)
        case .powerOff: value = .power(false)
        case .brightness:
            matched = matched.filter(\.dims)
            guard !matched.isEmpty else { return .failure(Refusal(line: HomeHands.Lines.cannotDim, outcome: .nothing)) }
            guard let n = ask.value, (1...100).contains(n) else { return .failure(Refusal(line: HomeHands.Lines.brightnessRange, outcome: .nothing)) }
            value = .brightness(n)
        case .thermostat:
            guard let c = celsius(ask, fahrenheit: snapshot.fahrenheit) else {
                return .failure(Refusal(line: HomeHands.Lines.thermostatRange(fahrenheit: unitIsF(ask, snapshot.fahrenheit)), outcome: .nothing))
            }
            value = .targetC(c)
        case .lock, .unlock: value = .locked(kind == .lock)
        case .open, .close: value = .open(kind == .open)
        case .arm: value = .security(HomeSecurityState(rawValue: ask.mode ?? "away") ?? .away)
        case .disarm: value = .security(.disarmed)
        default: return .failure(Refusal(line: HomeHands.Lines.notFound(ask.target ?? ""), outcome: .nothing))
        }
        let allowed = matched.filter { allowlist.contains($0.id) }
        guard !allowed.isEmpty else { return .failure(Refusal(line: HomeHands.Lines.notOnList(matched[0].name))) }
        var plannedAsk = ask
        plannedAsk.kind = kind
        return .success(HomePlan(ask: plannedAsk, steps: allowed.map { HomeChange(deviceId: $0.id, value: value) }, scene: nil,
                                 devices: allowed, skipped: matched.filter { !allowlist.contains($0.id) }))
    }

    static func unitIsF(_ ask: HomeAsk, _ homeF: Bool) -> Bool {
        switch ask.unit {
        case "f"?: return true
        case "c"?: return false
        default: return homeF
        }
    }

    /// The target in Celsius, or nil outside 50 to 90 °F (10 to 32 °C).
    static func celsius(_ ask: HomeAsk, fahrenheit homeF: Bool) -> Double? {
        guard let n = ask.value else { return nil }
        if unitIsF(ask, homeF) {
            guard (50...90).contains(n) else { return nil }
            return (Double(n) - 32) * 5 / 9
        }
        guard (10...32).contains(n) else { return nil }
        return Double(n)
    }
}
