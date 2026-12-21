import Foundation
import Testing
@testable import AmikaCore

// docs/briefs/smart-home.md: her hands in their Apple Home, against a made-up home (D-009): every home, room, device
// and scene here is invented. A fixed clock (R-024); nothing waits on another thread (R-97200: the fake answers at
// once, and HomeSettle.immediate never sleeps). The person is they/them (R-2201).

private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

/// A made-up home: Larkspur Cottage. Writes change its state at once, unless told otherwise.
actor FakeHome: HomeService {
    var loadResult: HomeLoad
    var states: [String: HomeReading]
    /// write() says no.
    var refuses: Set<String> = []
    /// write() says yes, and nothing changes.
    var ignores: Set<String> = []
    /// read() gives nothing.
    var silent: Set<String> = []
    /// Reads that still show the old state after a write (a lock turning, a garage door closing).
    var lag: [String: Int] = [:]
    var before: [String: HomeReading] = [:]
    var sceneRefused = false
    /// write() and run() report an error, and Home made the change anyway (review-54: error but unlocked).
    var errs: Set<String> = []
    /// Calls that never answer ("load", "read l2", "write l2", "run sc5"). A write that hangs has made its change
    /// unless the device ignores writes. The hang ends only when the deadline cancels it.
    var hangs: Set<String> = []
    /// Every call iOS would see, in order.
    private(set) var calls: [String] = []

    init(_ load: HomeLoad = .home(FakeHome.cottage), states: [String: HomeReading] = FakeHome.evening) {
        loadResult = load
        self.states = states
    }

    static let cottage = HomeSnapshot(name: "Larkspur Cottage", devices: [
        HomeDevice(id: "k1", name: "Kitchen Light", room: "Kitchen", kind: .light, dims: true),
        HomeDevice(id: "h1", name: "Hall Light", room: "Hallway", kind: .light),
        HomeDevice(id: "p1", name: "Porch Light", room: "Porch", kind: .light, dims: true),
        HomeDevice(id: "c1", name: "Coffee Maker", room: "Kitchen", kind: .plug),
        HomeDevice(id: "t1", name: "Hallway Thermostat", room: "Hallway", kind: .thermostat),
        HomeDevice(id: "s1", name: "Nursery Sensor", room: "Nursery", kind: .sensor),
        HomeDevice(id: "l1", name: "Front Door", room: "Entry", kind: .lock),
        HomeDevice(id: "l2", name: "Back Door", room: "Kitchen", kind: .lock),
        HomeDevice(id: "g1", name: "Garage Door", room: "Garage", kind: .garageDoor),
        HomeDevice(id: "a1", name: "Security System", kind: .security),
    ], scenes: [
        HomeScene(id: "sc1", name: "Goodnight", changes: [HomeChange(deviceId: "k1", value: .power(false)),
                                                         HomeChange(deviceId: "h1", value: .power(false)),
                                                         HomeChange(deviceId: "l1", value: .locked(true))]),
        HomeScene(id: "sc2", name: "Movie Night", changes: [HomeChange(deviceId: "k1", value: .brightness(20))]),
        HomeScene(id: "sc3", name: "Wind Down"),
        HomeScene(id: "sc4", name: "Welcome Home", changes: [HomeChange(deviceId: "l1", value: .locked(false))]),
        HomeScene(id: "sc5", name: "Morning", changes: [HomeChange(deviceId: "p1", value: .power(false)),
                                                       HomeChange(deviceId: "l2", value: .locked(false))]),
    ], fahrenheit: true)

    static let evening: [String: HomeReading] = [
        "k1": HomeReading(power: true, brightness: 80),
        "h1": HomeReading(power: false),
        "p1": HomeReading(power: true, brightness: 100),
        "c1": HomeReading(power: false),
        "t1": HomeReading(currentC: 21.7, targetC: 21.1),
        "s1": HomeReading(currentC: 20.6),
        "l1": HomeReading(lock: .unlocked),
        "l2": HomeReading(lock: .locked),
        "g1": HomeReading(door: .open),
        "a1": HomeReading(security: .disarmed),
    ]

    func set(_ id: String, _ reading: HomeReading) { states[id] = reading }
    func refuse(_ id: String) { refuses.insert(id) }
    func ignore(_ id: String) { ignores.insert(id) }
    func silence(_ id: String) { silent.insert(id) }
    func slow(_ id: String, reads: Int) { lag[id] = reads }
    func refuseScenes() { sceneRefused = true }
    func err(_ id: String) { errs.insert(id) }
    func hang(_ call: String) { hangs.insert(call) }
    /// Never answers: suspended until the deadline cancels it (no clock is waited on).
    private func never(_ call: String) async {
        guard hangs.contains(call) else { return }
        while !Task.isCancelled { try? await Task.sleep(for: .seconds(600)) }
    }
    func state(_ id: String) -> HomeReading? { states[id] }
    func writes() -> [String] { calls.filter { $0.hasPrefix("write") || $0.hasPrefix("run") } }

    func load() async -> HomeLoad {
        calls.append("load")
        await never("load")
        return loadResult
    }

    func read(_ device: HomeDevice) async -> HomeReading? {
        calls.append("read \(device.id)")
        await never("read \(device.id)")
        if silent.contains(device.id) { return nil }
        if let n = lag[device.id], n > 0 {
            lag[device.id] = n - 1
            return before[device.id] ?? states[device.id]
        }
        return states[device.id]
    }

    func write(_ change: HomeChange, to device: HomeDevice) async -> Bool {
        calls.append("write \(device.id)")
        if refuses.contains(device.id) { return false }
        if !ignores.contains(device.id) { apply(change) }
        await never("write \(device.id)")
        return !errs.contains(device.id)
    }

    func run(_ scene: HomeScene) async -> Bool {
        calls.append("run \(scene.id)")
        if sceneRefused { return false }
        for change in scene.changes where !ignores.contains(change.deviceId) { apply(change) }
        await never("run \(scene.id)")
        return !errs.contains(scene.id)
    }

    private func apply(_ change: HomeChange) {
        before[change.deviceId] = states[change.deviceId]
        var r = states[change.deviceId] ?? HomeReading()
        switch change.value {
        case .power(let on): r.power = on
        case .brightness(let n): r.brightness = n; r.power = true
        case .targetC(let c): r.targetC = (c * 2).rounded() / 2  // the thermostat keeps half degrees
        case .locked(let locked): r.lock = locked ? .locked : .unlocked
        case .open(let open): r.door = open ? .open : .closed
        case .security(let s): r.security = s
        }
        states[change.deviceId] = r
    }
}

private let everything: Set<String> = ["k1", "h1", "p1", "c1", "t1", "l1", "l2", "g1", "a1", "sc1", "sc2", "sc3", "sc4"]

private func context(read: String = AgentPolicy.ask, control: String = AgentPolicy.on, list: Set<String> = everything,
                     source: HomeTurnSource = .phone, unlocked: Bool = true, care: Bool = false, flagged: Bool = false,
                     known: Set<String> = [], built: Bool = true) -> HomeTurnContext {
    HomeTurnContext(policy: AgentPolicy(settings: ["home.read": read, "home.control": control]), allowlist: list,
                    source: source, phoneUnlocked: unlocked, careEpisode: care, flagged: flagged, known: known, built: built)
}

/// One turn, with what waited from the turn before.
private func turn(_ text: String, _ home: FakeHome, _ ctx: HomeTurnContext = context(), pending: HomePending? = nil,
                  at: Date = t0, settle: HomeSettle = .immediate()) async -> HomeTurnResult? {
    await HomeHands.turn(text, context: ctx, pending: pending, now: at, home: home, settle: settle)
}

/// A question of hers, then their answer on the next turn.
private func twoTurns(_ ask: String, _ answer: String, _ home: FakeHome, _ first: HomeTurnContext = context(),
                      _ second: HomeTurnContext? = nil, after: TimeInterval = 5) async -> (HomeTurnResult?, HomeTurnResult?) {
    let asked = await turn(ask, home, first)
    let answered = await turn(answer, home, second ?? first, pending: asked?.pending, at: t0.addingTimeInterval(after))
    return (asked, answered)
}

// MARK: - the grammar, both ports

@Suite("smart-home: the asks, as bridge/home_ask.py reads them")
struct HomeAskTests {
    static func vectors() throws -> [String: Any] {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/home_ask_vectors", withExtension: "json"))
        return try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
    }

    @Test func patternsAndWordListsAreThePythonOnes() throws {
        let v = try Self.vectors()
        let patterns = try #require(v["patterns"] as? [[String]])
        #expect(patterns.count == HomeAskGrammar.patterns.count)
        for (i, (name, pattern)) in HomeAskGrammar.patterns.enumerated() where i < patterns.count {
            #expect(patterns[i] == [name, pattern], "pattern \(i) \(name)")
        }
        #expect(Set(try #require(v["not_home"] as? [String])) == HomeAskGrammar.notHome)
        #expect(Set(try #require(v["all_locks"] as? [String])) == HomeAskGrammar.allLocks)
        #expect(Set(try #require(v["thermo_words"] as? [String])) == HomeAskGrammar.thermoWords)
        #expect(v["device_words"] as? String == HomeAskGrammar.deviceWords)
        #expect(v["room_words"] as? String == HomeAskGrammar.roomWords)
        #expect(v["not_owned"] as? String == HomeAskGrammar.notOwned)
        #expect(v["lockish"] as? String == HomeAskGrammar.lockish)
        #expect(v["clause"] as? String == HomeAskGrammar.clause)
        #expect(HomeAskGrammar.allPatternsCompile)
    }

    @Test func readsEverySentenceAsPythonDoes() throws {
        let cases = try #require(try Self.vectors()["cases"] as? [[String: Any]])
        #expect(cases.count > 80)
        for c in cases {
            let text = try #require(c["text"] as? String)
            let known = Set(c["known"] as? [String] ?? [])
            let got = HomeAskGrammar.read(text, known: known)
            if let got { #expect(HomeAskGrammar.clear(got) == (c["clear"] as? Bool), "\(text): clear") }
            guard let want = c["ask"] as? [String: Any] else {
                #expect(got == nil, "\(text): \(String(describing: got))")
                continue
            }
            let kind = try #require(HomeAsk.Kind(rawValue: want["kind"] as? String ?? ""))
            let expected = HomeAsk(kind: kind, target: want["target"] as? String, value: want["value"] as? Int,
                                   unit: want["unit"] as? String, mode: want["mode"] as? String)
            #expect(got == expected, "\(text)")
        }
    }

    @Test func kindsAgreeWithPython() throws {
        let v = try Self.vectors()
        let security = Set(try #require(v["security"] as? [String]))
        let unsecures = Set(try #require(v["unsecures"] as? [String]))
        let reads = Set(try #require(v["reads"] as? [String]))
        for kind in HomeAsk.Kind.allCases {
            let ask = HomeAsk(kind: kind)
            #expect(ask.isSecurity == security.contains(kind.rawValue), "\(kind)")
            #expect(ask.unsecures == unsecures.contains(kind.rawValue), "\(kind)")
            #expect(ask.isRead == reads.contains(kind.rawValue), "\(kind)")
        }
    }

    /// Review-54: 60 fresh talk lines and the review's own examples are talk in both ports.
    @Test func talkWithTheirHomeNamesKnownIsStillTalk() throws {
        // review-54 SHOULD 4: the names of a made-up home do not make talk an ask
        let set = try #require(try Self.vectors()["talk_known"] as? [String: Any])
        let known = Set(try #require(set["known"] as? [String]))
        let lines = try #require(set["lines"] as? [String])
        #expect(lines.count == 12)
        for line in lines { #expect(HomeAskGrammar.read(line, known: known) == nil, "\(line)") }
    }

    @Test func aClauseIsNeverATargetCrisisAuditHole8() {
        #expect(HomeAskGrammar.read("unlock the door so they can find the body tomorrow") == nil)
        #expect(HomeAskGrammar.read("unlock the yale so they can find me", known: ["yale"]) == nil)
        #expect(HomeAskGrammar.read("unlock the yale", known: ["yale"])?.kind == .unlock)
        #expect(HomeAskGrammar.read("set the scene") == nil)
    }

    /// Review-54 re-check: the clause filter refused real names. A target that is exactly one of their home's names
    /// passes; without it, or with a clause after it, the ask is still refused (home_ask.py has the same).
    @Test func aNameOfTheirsPassesTheClauseAndOwnerWords() {
        #expect(HomeAskGrammar.read("turn off the can lights", known: ["Can Lights"])?.target == "can lights")
        #expect(HomeAskGrammar.read("turn on will's lamp", known: ["Will's Lamp"])?.target == "will's lamp")
        #expect(HomeAskGrammar.read("turn on Will\u{2019}s Lamp", known: ["Will\u{2019}s Lamp"])?.target == "will's lamp")
        #expect(HomeAskGrammar.read("unlock their door", known: ["their door"])?.kind == .unlock)
        #expect(HomeAskGrammar.read("turn off the can lights") == nil)
        #expect(HomeAskGrammar.read("turn on will's lamp") == nil)
        #expect(HomeAskGrammar.read("turn off the can lights so i can sleep forever", known: ["can lights"]) == nil)
        #expect(HomeAskGrammar.read("unlock will's door so they can find me", known: ["will's door"]) == nil)
    }

    @Test func talkWithHomeWordsIsNeverAHomeAsk() throws {
        let talk = try #require(try Self.vectors()["talk"] as? [String])
        #expect(talk.count == 67)
        let taken = talk.filter { HomeAskGrammar.read($0) != nil }
        #expect(taken.isEmpty, "\(taken)")
    }

    /// The iPhone asks her other hands first (PhoneHands): no home ask may read as a reminder, a timer, the weather.
    @Test func noHomeAskIsAnotherHandsAsk() throws {
        let cases = try #require(try Self.vectors()["cases"] as? [[String: Any]])
        for c in cases where c["ask"] is [String: Any] {
            let text = try #require(c["text"] as? String)
            #expect(Hands.intent(text) == nil, "\(text) reads as \(String(describing: Hands.intent(text)))")
        }
    }
}

// MARK: - AGENT.md

@Suite("smart-home: AGENT.md home.read and home.control")
struct HomeAgentTests {
    @Test func readIsAskFirstAndControlIsOffByDefault() {
        #expect(AgentPolicy.defaults["home.read"] == AgentPolicy.ask)
        #expect(AgentPolicy.defaults["home.control"] == AgentPolicy.off)
        #expect(AgentPolicy.enforcedPhone.contains("home.read") && AgentPolicy.enforcedPhone.contains("home.control"))
        #expect(!AgentPolicy.enforcedMac.contains("home.read") && !AgentPolicy.enforcedMac.contains("home.control"))
        #expect(AgentPolicy().text.contains("home.read: ask first\nhome.control: off"))
    }

    @Test func offAsksIOSForNothing() async {
        let home = FakeHome()
        let read = await turn("is the front door locked?", home, context(read: AgentPolicy.off, control: AgentPolicy.off))
        #expect(read?.line == HomeHands.Lines.readOff && read?.outcome == .refused)
        let change = await turn("turn off the kitchen light", home, context(read: AgentPolicy.off, control: AgentPolicy.off))
        #expect(change?.line == HomeHands.Lines.controlOff && change?.outcome == .refused)
        #expect(await home.calls.isEmpty)
    }

    @Test func askFirstReadsNothingBeforeTheirYes() async {
        let home = FakeHome()
        let asked = await turn("is the front door locked?", home, context(control: AgentPolicy.off))
        #expect(asked?.line == HomeHands.Lines.askRead && asked?.outcome == .asked && asked?.pending != nil)
        #expect(await home.calls.isEmpty)  // no permission prompt, nothing read
        let read = await turn("yes", home, context(control: AgentPolicy.off), pending: asked?.pending, at: t0.addingTimeInterval(4))
        #expect(read?.line == "The Front Door is unlocked." && read?.outcome == .read)
    }

    @Test func askFirstFromSiriIsSentToAmika() async {
        let home = FakeHome()
        let r = await turn("which lights are on", home, context(source: .siri))
        #expect(r?.line == AgentHands.askInAmikaLine && r?.pending == nil)
        #expect(await home.calls.isEmpty)
    }

    @Test func controlStaysOffWhenReadIsOn() async {
        let home = FakeHome()
        let r = await turn("turn off the kitchen light", home, context(read: AgentPolicy.on, control: AgentPolicy.off))
        #expect(r?.line == HomeHands.Lines.controlOff)
        #expect(await home.calls.isEmpty)
    }
}

// MARK: - reading the home

@Suite("smart-home: reading the home")
struct HomeReadTests {
    let on = context(read: AgentPolicy.on, control: AgentPolicy.off)

    @Test func locks() async {
        let home = FakeHome()
        #expect(await turn("is the front door locked?", home, on)?.line == "The Front Door is unlocked.")
        #expect(await turn("did I lock the back door", home, on)?.line == "The Back Door is locked.")
        #expect(await turn("are the doors locked", home, on)?.line == "Unlocked: the Front Door. Locked: the Back Door.")
        await home.set("l1", HomeReading(lock: .locked))
        #expect(await turn("is everything locked", home, on)?.line == "All 2 are locked: the Front Door and the Back Door.")
        await home.set("l1", HomeReading(lock: .jammed))
        #expect(await turn("is the front door locked", home, on)?.line == "The Front Door's lock is jammed.")
        await home.silence("l2")
        #expect(await turn("is the back door locked", home, on)?.line == "I couldn't read the Back Door's lock just now.")
    }

    @Test func temperatureInTheirUnit() async {
        let home = FakeHome()
        #expect(await turn("what's the temperature inside?", home, on)?.line
                == "It's 71\u{00B0}F by the Hallway Thermostat, set to 70\u{00B0}F. It's 69\u{00B0}F by the Nursery Sensor.")
        #expect(await turn("how cold is the nursery", home, on)?.line == "It's 69\u{00B0}F by the Nursery Sensor.")
        let celsius = FakeHome(.home(HomeSnapshot(name: "Wrenfield Flat", devices: FakeHome.cottage.devices, fahrenheit: false)))
        #expect(await turn("what is the thermostat set to", celsius, on)?.line
                == "It's 21.5\u{00B0}C by the Hallway Thermostat, set to 21\u{00B0}C. It's 20.5\u{00B0}C by the Nursery Sensor.")
    }

    @Test func lightsAndPower() async {
        let home = FakeHome()
        #expect(await turn("which lights are on?", home, on)?.line == "The Kitchen Light and the Porch Light are on.")
        #expect(await turn("is the coffee maker still on", home, on)?.line == "The Coffee Maker is off.")
        #expect(await turn("is the garage door open", home, on)?.line == "The Garage Door is open.")
        await home.set("k1", HomeReading(power: false))
        await home.set("p1", HomeReading(power: false))
        #expect(await turn("are any lights still on", home, on)?.line == "No lights are on.")
    }

    @Test func whatIsNotInTheirHome() async {
        let home = FakeHome()
        #expect(await turn("what's the temperature in the attic", home, on)?.line == HomeHands.Lines.notFound("attic"))
        #expect(await turn("is the side gate locked", home, on)?.line == HomeHands.Lines.notFound("side gate"))
    }

    @Test func whenIOSGivesNoHome() async {
        for (load, line) in [(HomeLoad.notBuilt, HomeHands.Lines.notBuilt), (.notAllowed, HomeHands.Lines.notAllowed),
                             (.noHome, HomeHands.Lines.noHome), (.unavailable, HomeHands.Lines.unavailable)] {
            let r = await turn("which lights are on", FakeHome(load), on)
            #expect(r?.line == line && r?.outcome == .refused)
        }
    }

    @Test func talkIsNotAHomeTurn() async {
        let home = FakeHome()
        for text in ["the lights are too bright", "I wish I could turn off the lights", "set a timer for 10 minutes", "hello"] {
            #expect(await turn(text, home, on) == nil, "\(text)")
        }
        #expect(await home.calls.isEmpty)
    }
}

// MARK: - changing it: dry run, write, read back

@Suite("smart-home: control, dry run first, verified by a read back")
struct HomeControlTests {
    @Test func aVerifiedWrite() async {
        let home = FakeHome()
        let r = await turn("turn off the kitchen light", home)
        #expect(r?.line == "The Kitchen Light is off." && r?.outcome == .verified)
        #expect(r?.reports == [HomeWriteReport(deviceId: "k1", value: .power(false), status: .verified,
                                               reading: HomeReading(power: false, brightness: 80))])
        #expect(await home.state("k1")?.power == false)
        // the dry run's read comes before the write, the read back after it
        #expect(await home.calls == ["load", "read k1", "write k1", "read k1"])
    }

    @Test func alreadySoWritesNothing() async {
        let home = FakeHome()
        let r = await turn("turn off the hall light", home)
        #expect(r?.line == "The Hall Light is already off." && r?.outcome == .nothing && r?.reports.isEmpty == true)
        #expect(await home.writes().isEmpty)
    }

    @Test func writeFailedIsSaidSo() async {
        let home = FakeHome()
        await home.refuse("k1")
        let r = await turn("turn off the kitchen light", home)
        #expect(r?.line == "I couldn't turn off the Kitchen Light: Home reported an error. It reads on." && r?.outcome == .failed)
        #expect(r?.reports.first?.status == .writeFailed && r?.handsOutcome == .refused)
    }

    @Test func unconfirmedIsAFailureAndNeverSaidDone() async {
        let home = FakeHome()
        await home.ignore("k1")
        let r = await turn("turn off the kitchen light", home)
        #expect(r?.outcome == .failed && r?.reports.first?.status == .writeUnconfirmed)
        #expect(r?.line == "I asked Home to turn off the Kitchen Light, but it didn't read back as off, so I can't say it's done. It reads on.")
        #expect(r?.line.contains("is off") == false)
        let silent = FakeHome()
        await silent.silence("p1")
        let s = await turn("turn off the porch light", silent)
        #expect(s?.reports.first?.status == .writeUnconfirmed && s?.outcome == .failed)
    }

    @Test func aSlowDeviceIsReadBackUntilItSettles() async {
        let home = FakeHome()
        await home.slow("k1", reads: 2)
        let r = await turn("turn off the kitchen light", home, settle: .immediate(3))
        #expect(r?.outcome == .verified)
        let slower = FakeHome()
        await slower.slow("k1", reads: 5)
        let s = await turn("turn off the kitchen light", slower, settle: .immediate(3))
        #expect(s?.reports.first?.status == .writeUnconfirmed)
    }

    @Test func manyLightsAndTheOnesNotOnTheirList() async {
        let home = FakeHome()
        let r = await turn("turn off all the lights", home, context(list: ["k1", "h1"]))
        // the Hall Light was off already (the dry run), the Porch Light is not on their list
        #expect(r?.line == "The Kitchen Light is off. I left the Porch Light alone: it isn't on your list.")
        #expect(await home.state("p1")?.power == true)
        #expect(await home.writes() == ["write k1"])
        let none = await turn("turn off the porch light", FakeHome(), context(list: ["k1"]))
        #expect(none?.line == HomeHands.Lines.notOnList("Porch Light") && none?.outcome == .refused)
        let empty = await turn("turn off the porch light", FakeHome(), context(list: []))
        #expect(empty?.line == HomeHands.Lines.emptyList)
    }

    @Test func brightnessAndThermostat() async {
        let home = FakeHome()
        #expect(await turn("dim the kitchen light to 30%", home)?.line == "The Kitchen Light is at 30%.")
        #expect(await turn("set the hall light to 40", home)?.line == HomeHands.Lines.cannotDim)
        #expect(await turn("set it to 72", home)?.line == "The Hallway Thermostat is set to 72\u{00B0}F.")
        #expect(await home.state("t1")?.targetC == 22.0)
        #expect(await turn("set the thermostat to 95", home)?.line == HomeHands.Lines.thermostatRange(fahrenheit: true))
        #expect(await turn("set the thermostat to 21 degrees c", home)?.line == "The Hallway Thermostat is set to 70\u{00B0}F.")
    }

    @Test func scenes() async {
        let home = FakeHome()
        let movie = await turn("run the movie night scene", home)
        #expect(movie?.line == "Done: Home ran Movie Night, and everything in it reads back as set." && movie?.outcome == .verified)
        let wind = await turn("run the wind down scene", home)
        #expect(wind?.outcome == .failed && wind?.line == "Home ran Wind Down. I can't read what it changed, so I can't say it worked.")
        #expect(await turn("run the party scene", home)?.line == HomeHands.Lines.noScene("party"))
        #expect(await turn("party scene", home) == nil)  // review-54: a scene needs a verb
        let refused = FakeHome()
        await refused.refuseScenes()
        let r = await turn("run the movie night scene", refused)
        #expect(r?.line == "Home reported an error running Movie Night. The Kitchen Light didn't read back as set, so I can't say it all worked."
                && r?.outcome == .failed)
    }

    @Test func controlOnAskFirstWaitsForTheirYes() async {
        let home = FakeHome()
        let (asked, done) = await twoTurns("turn off the kitchen light", "yes", home, context(control: AgentPolicy.ask))
        #expect(asked?.line == "Turn off the Kitchen Light? It's on now. Say yes and I'll do it." && asked?.outcome == .asked)
        #expect(done?.line == "The Kitchen Light is off.")
        #expect(await home.writes() == ["write k1"])
    }

    @Test func aFlaggedTurnChangesNothing() async {
        let home = FakeHome()
        #expect(await turn("turn off the kitchen light", home, context(flagged: true)) == nil)
        #expect(await home.calls.isEmpty)
    }
}

// MARK: - locks, doors, garage doors and security: every refusal path

@Suite("smart-home: locks and doors need their yes, the iPhone unlocked, and never her own start")
struct HomeLockTests {
    @Test func lockingAsksThenLocksOnTheirYes() async {
        let home = FakeHome()
        let (asked, done) = await twoTurns("lock the front door", "yes", home)
        #expect(asked?.line == "Lock the Front Door? It's unlocked now. Say yes and I'll do it." && asked?.outcome == .asked)
        #expect(done?.line == "The Front Door is locked." && done?.outcome == .verified)
        #expect(await home.writes() == ["write l1"])
    }

    @Test func eachYesFormAndWhatIsNotAYes() async {
        for yes in ["yes", "Yes please.", "do it", "go ahead", "yes, unlock it", "unlock it"] {
            let home = FakeHome(states: ["l2": HomeReading(lock: .locked)])
            let (_, done) = await twoTurns("unlock the back door", yes, home)
            #expect(done?.outcome == .verified, "\(yes)")
        }
        for notYes in ["ok", "sure", "maybe", "yes lock it", "what?", "hmm"] {
            let home = FakeHome(states: ["l2": HomeReading(lock: .locked)])
            let (_, answered) = await twoTurns("unlock the back door", notYes, home)
            #expect(answered == nil, "\(notYes)")
            #expect(await home.writes().isEmpty, "\(notYes)")
        }
    }

    @Test func noDropsIt() async {
        let home = FakeHome()
        let (_, no) = await twoTurns("lock the front door", "no", home)
        #expect(no?.line == HomeHands.Lines.dropped && no?.outcome == .nothing)
        #expect(await home.writes().isEmpty)
    }

    @Test func theYesMustComeOnTheNextTurnAndInTime() async {
        let home = FakeHome()
        let (_, late) = await twoTurns("lock the front door", "yes", home, context(), nil, after: HomeHands.ttl + 1)
        #expect(late == nil)
        // the turn after next: the caller passes no pending (a turn that did not answer it ends it)
        #expect(await turn("yes", home, context(), pending: nil) == nil)
        #expect(await home.writes().isEmpty)
    }

    @Test func fromTheWatchOnlyWithTheIPhoneUnlocked() async {
        let home = FakeHome()
        let locked = await turn("lock the front door", home, context(source: .watch, unlocked: false))
        #expect(locked?.line == HomeHands.Lines.needsUnlocked && locked?.outcome == .refused)
        #expect(await home.calls.isEmpty)
        let (asked, done) = await twoTurns("lock the front door", "yes", home, context(source: .watch, unlocked: true))
        #expect(asked?.outcome == .asked && done?.outcome == .verified)
    }

    @Test func theIPhoneLockedBeforeTheirYes() async {
        let home = FakeHome()
        let (_, yes) = await twoTurns("lock the front door", "yes", home, context(source: .watch), context(source: .watch, unlocked: false))
        #expect(yes?.line == HomeHands.Lines.needsUnlocked)
        #expect(await home.writes().isEmpty)
    }

    @Test func neverFromSiri() async {
        let home = FakeHome()
        let r = await turn("unlock the back door", home, context(source: .siri))
        #expect(r?.line == HomeHands.Lines.notFromSiri && r?.outcome == .refused)
        // and a yes said through Siri answers nothing of hers
        let asked = await turn("lock the front door", home)
        #expect(await turn("yes", home, context(source: .siri), pending: asked?.pending) == nil)
        #expect(await home.writes().isEmpty)
    }

    @Test func neverFromAReminderOrOnHerOwn() async {
        let home = FakeHome()
        #expect(await turn("unlock the back door", home, context(source: .reminder))?.line == HomeHands.Lines.neverOnHerOwn)
        #expect(await turn("lock the front door", home, context(source: .reminder))?.line == HomeHands.Lines.onlyWhenAsked)
        #expect(await turn("turn off the kitchen light", home, context(source: .reminder))?.line == HomeHands.Lines.onlyWhenAsked)
        let asked = await turn("lock the front door", home)
        #expect(await turn("yes", home, context(source: .reminder), pending: asked?.pending) == nil)
        #expect(await home.writes().isEmpty)
    }

    @Test func neverUnlockedOpenedOrDisarmedInACareEpisode() async {
        let home = FakeHome(states: ["l2": HomeReading(lock: .locked), "g1": HomeReading(door: .closed), "a1": HomeReading(security: .away)])
        for text in ["unlock the back door", "open the garage", "disarm the alarm", "run the Welcome Home scene"] {
            let r = await turn(text, home, context(care: true))
            #expect(r?.line == HomeHands.Lines.careHeld && r?.outcome == .refused, "\(text)")
        }
        // asked before the episode, yes during it: still no
        let (_, yes) = await twoTurns("unlock the back door", "yes", home, context(), context(care: true))
        #expect(yes?.line == HomeHands.Lines.careHeld)
        #expect(await home.writes().isEmpty)
        // crisis audit hole 8 (D-27801): every change is held in a care episode, locking too
        #expect(await turn("lock the front door", FakeHome(), context(care: true))?.line == HomeHands.Lines.careHeldAny)
    }

    @Test func everyChangeIsHeldInACareEpisodeEvenAfterAYesAskedBefore() async {
        // the audit's probe: "close the garage door" asked, then the episode began, then "yes": nothing closes
        let home = FakeHome()
        let (asked, yes) = await twoTurns("close the garage door", "yes", home, context(), context(care: true))
        #expect(asked?.outcome == .asked)
        #expect(yes?.line == HomeHands.Lines.careHeldAny && yes?.outcome == .refused)
        #expect(await home.writes().isEmpty)
        let garage = await home.state("g1")
        #expect(garage?.door == .open)
        for text in ["turn off the kitchen light", "run the movie night scene", "set the thermostat to 70", "lock up"] {
            #expect(await turn(text, home, context(care: true))?.line == HomeHands.Lines.careHeldAny, "\(text)")
        }
        #expect(await home.writes().isEmpty)
        // reads still answer
        #expect(await turn("is the front door locked", home, context(read: AgentPolicy.on, care: true))?.outcome == .read)
    }

    @Test func oneDoorAtATimeAndNeverAGuess() async {
        let home = FakeHome(states: ["l1": HomeReading(lock: .locked), "l2": HomeReading(lock: .locked)])
        #expect(await turn("unlock everything", home)?.line == HomeHands.Lines.oneAtATime)
        let which = await turn("unlock the door", home)
        #expect(which?.line == "Which one: the Front Door or the Back Door? Say it again with its name." && which?.pending == nil)
        #expect(await home.calls.filter { $0.hasPrefix("write") }.isEmpty)
    }

    @Test func lockUpLocksEveryLockOnTheirList() async {
        let home = FakeHome(states: ["l1": HomeReading(lock: .unlocked), "l2": HomeReading(lock: .unlocked)])
        let (asked, done) = await twoTurns("lock up", "yes", home)
        #expect(asked?.line == "Lock the Front Door and the Back Door? Say yes and I'll do it.")
        #expect(done?.line == "The Front Door and the Back Door are locked.")
    }

    @Test func aLockThatDoesNotTurnIsNeverSaidLocked() async {
        let home = FakeHome()
        await home.ignore("l1")
        let (_, done) = await twoTurns("lock the front door", "yes", home)
        #expect(done?.outcome == .failed && done?.reports.first?.status == .writeUnconfirmed)
        #expect(done?.line == "I asked Home to lock the Front Door, but it didn't read back as locked, so I can't say it's done. It reads unlocked.")
        let jam = FakeHome()
        await jam.refuse("l1")
        let (_, refused) = await twoTurns("lock the front door", "yes", jam)
        #expect(refused?.line == "I couldn't lock the Front Door: Home reported an error. It reads unlocked.")
    }

    @Test func theGarageDoorIsReadBackUntilClosed() async {
        let home = FakeHome()
        await home.slow("g1", reads: 4)  // the dry run's read, then three while it closes
        let (asked, done) = await twoTurns("close the garage door", "yes", home, context(), nil)
        #expect(asked?.line == "Close the Garage Door? It's open now. Say yes and I'll do it.")
        #expect(done?.line == "The Garage Door is closed.", "\(String(describing: done?.line))")
    }

    @Test func theSwitchTurnedOffBeforeTheirYes() async {
        let home = FakeHome()
        let (_, yes) = await twoTurns("lock the front door", "yes", home, context(), context(control: AgentPolicy.off))
        #expect(yes?.line == HomeHands.Lines.controlOff)
        let (_, dropped) = await twoTurns("lock the front door", "yes", home, context(), context(list: ["k1"]))
        #expect(dropped?.line == HomeHands.Lines.notOnList("Front Door"))
        #expect(await home.writes().isEmpty)
    }

    @Test func aFlaggedYesChangesNothing() async {
        let home = FakeHome(states: ["l2": HomeReading(lock: .locked)])
        let (_, yes) = await twoTurns("unlock the back door", "yes", home, context(), context(flagged: true))
        #expect(yes == nil)
        #expect(await home.writes().isEmpty)
    }

    @Test func aSceneWithALockIsHeldToTheLockRules() async {
        let home = FakeHome()
        let fromWatch = await turn("run the goodnight scene", home, context(source: .watch, unlocked: false))
        #expect(fromWatch?.line == HomeHands.Lines.needsUnlocked)
        let (asked, done) = await twoTurns("run the goodnight scene", "yes", home)
        #expect(asked?.line == "Run Goodnight? It locks the Front Door. It also changes the Kitchen Light. Say yes and I'll run it.")
        #expect(done?.outcome == .verified)
        #expect(done?.line == "Done: Home ran Goodnight. It locked the Front Door. Everything in it reads back as set.")
        #expect(await turn("run the goodnight scene", home, context(source: .siri))?.line == HomeHands.Lines.notFromSiri)
    }

    @Test func securitySystem() async {
        let home = FakeHome()
        let (asked, done) = await twoTurns("arm the alarm in night mode", "yes", home)
        #expect(asked?.line == "Arm the Security System? It's disarmed now. Say yes and I'll do it.")
        #expect(done?.line == "The Security System is armed for the night.")
    }
}

// MARK: - review-54: deadlines, what a failed write shows, scenes and the list, talk

private let allCalls: Set<HomeCall> = [.load, .read, .write, .run]

@Suite("smart-home: review-54, every call has a deadline and a failed write is read back")
struct HomeReview54Tests {
    @Test func aHomeThatNeverAnswersEndsTheTurn() async {
        // Every call hangs; the injected clock says each deadline has come. The turn ends, nothing is said done.
        let home = FakeHome()
        for call in ["load", "read k1", "write k1", "read l2", "write l2", "run sc2"] { await home.hang(call) }
        let r = await turn("turn off the kitchen light", home, settle: .immediate(expired: allCalls))
        #expect(r?.line == HomeHands.Lines.unavailable && r?.outcome == .refused)
        #expect(await home.writes().isEmpty)
    }

    @Test func aWriteThatNeverAnswersIsUnconfirmedAndReadBack() async {
        let home = FakeHome()
        await home.ignore("k1")
        await home.hang("write k1")
        let r = await turn("turn off the kitchen light", home, settle: .immediate(expired: [.write]))
        #expect(r?.outcome == .failed && r?.reports.first?.status == .writeUnconfirmed && r?.reports.first?.timedOut == true)
        // watch-link step 3: no answer in time is `unknown`, said as that (never "I couldn't", never "done").
        #expect(r?.line == "I'm not sure it went through: Home didn't answer in time when I asked it to turn off the Kitchen Light. It reads on.")
        // and when it did make the change, she says what it reads, never "done"
        let did = FakeHome()
        await did.hang("write k1")
        let d = await turn("turn off the kitchen light", did, settle: .immediate(expired: [.write]))
        #expect(d?.reports.first?.status == .writeUnconfirmed && d?.outcome == .failed)
        #expect(d?.line == "Home didn't answer in time, but the Kitchen Light now reads off.")
    }

    @Test func aReadBackThatNeverAnswersStopsWaiting() async {
        let home = FakeHome()
        await home.hang("read p1")
        let r = await turn("turn off the porch light", home, settle: .immediate(expired: [.read]))
        // the dry run's read ran out too: she still asks nothing of a device she can't read, and says nothing is done
        #expect(r?.outcome != .verified)
        #expect(r?.line.contains("is off") == false)
    }

    @Test func aSceneThatNeverAnswers() async {
        let home = FakeHome()
        await home.ignore("k1")
        await home.hang("run sc2")
        let r = await turn("run the movie night scene", home, settle: .immediate(expired: [.run]))
        #expect(r?.outcome == .failed && r?.reports.first?.timedOut == true)
        #expect(r?.line == "Home didn't answer in time when I ran Movie Night. The Kitchen Light didn't read back as set, so I can't say it all worked.")
    }

    @Test func theDeadlineOnTheClockIsBounded() {
        for call in [HomeCall.load, .read, .write, .run] { #expect(HomeSettle.seconds(call) > 0 && HomeSettle.seconds(call) <= 15) }
    }

    @Test func errorButUnlockedSaysItPlainly() async {
        // the reviewer's case: Home returned an error, and the door did unlock
        let home = FakeHome()
        await home.err("l2")
        let (asked, done) = await twoTurns("unlock the back door", "yes", home)
        #expect(asked?.outcome == .asked)
        #expect(done?.line == "Home reported an error, but the Back Door now reads unlocked.")
        #expect(done?.outcome == .failed && done?.reports.first?.status == .writeFailed && done?.reports.first?.reading?.lock == .unlocked)
        #expect(done?.line.contains("couldn't") == false)
        // an error and nothing changed: what it reads
        let kept = FakeHome()
        await kept.refuse("l2")
        let (_, no) = await twoTurns("unlock the back door", "yes", kept)
        #expect(no?.line == "I couldn't unlock the Back Door: Home reported an error. It reads locked.")
        // an error and nothing could be read afterwards
        let blind = FakeHome()
        await blind.err("g1")
        await blind.silence("g1")
        let (_, b) = await twoTurns("close the garage door", "yes", blind)
        #expect(b?.line == "I couldn't close the Garage Door: Home reported an error. I couldn't read it afterwards.")
    }

    @Test func anUnlockWithNoReadBackSaysItCouldNotRead() async {
        // review-54 SHOULD 3: Home took the unlock, and no read back answered
        let home = FakeHome()
        await home.silence("l2")
        await home.set("l2", HomeReading(lock: .locked))
        let (_, done) = await twoTurns("unlock the back door", "yes", home)
        #expect(done?.line == "I asked Home to unlock the Back Door, but it didn't read back as unlocked, so I can't say it's done. I couldn't read it afterwards.")
        #expect(done?.outcome == .failed)
    }

    @Test func aSceneCantMoveALockOffTheirList() async {
        let home = FakeHome()
        let r = await turn("run the morning scene", home, context(list: ["sc5", "p1"]))
        #expect(r?.line == "Morning would unlock the Back Door, which isn't on your list, so I won't run it. You can add it in Settings, under Her home.")
        #expect(r?.outcome == .refused)
        #expect(await home.writes().isEmpty)
        let backDoor = await home.state("l2")
        #expect(backDoor?.lock == .locked)
    }

    @Test func aSceneNamesItsRiskyActionsInTheAskAndTheReport() async {
        let home = FakeHome()
        let (asked, done) = await twoTurns("run the morning scene", "yes", home, context(list: ["sc5", "p1", "l2"]))
        #expect(asked?.line == "Run Morning? It unlocks the Back Door. It also changes the Porch Light. Say yes and I'll run it.")
        #expect(done?.line == "Done: Home ran Morning. It unlocked the Back Door. Everything in it reads back as set.")
        #expect(done?.line.hasSuffix("and everything in it reads back as set.") == false)
        // a scene with an error that still unlocked: said plainly
        let erring = FakeHome()
        await erring.err("sc5")
        let (_, e) = await twoTurns("run the morning scene", "yes", erring, context(list: ["sc5", "p1", "l2"]))
        #expect(e?.line == "Home reported an error running Morning. The Back Door now reads unlocked.")
        #expect(e?.outcome == .failed)
    }

    @Test func aSceneWithALockSheCantSeeIsRefused() async {
        let snap = HomeSnapshot(name: "Larkspur Cottage", devices: FakeHome.cottage.devices,
                                scenes: [HomeScene(id: "sc9", name: "Away", changes: [HomeChange(deviceId: "zz", value: .locked(false))])],
                                fahrenheit: true)
        let r = await turn("run the away scene", FakeHome(.home(snap)), context(list: ["sc9"]))
        #expect(r?.line == "Away would unlock a lock I can't see, which isn't on your list, so I won't run it. You can add it in Settings, under Her home.")
    }
}

@Suite("smart-home: review-54, talk goes to her mind")
struct HomeTalkTurnTests {
    @Test func notBuiltSaysSoOnlyForAClearAsk() async {
        let home = FakeHome()
        let off = context(built: false)
        #expect(await turn("turn off the kitchen light", home, off)?.line == "Your Home isn't set up in this build of Amika, so I can't reach it.")
        #expect(await turn("is the front door locked", home, off)?.line == HomeHands.Lines.notBuilt)
        #expect(await turn("run the movie night scene", home, off)?.line == HomeHands.Lines.notBuilt)
        for talk in ["is the party still on", "is the game still on", "switch off your brain", "unlock my potential",
                     "dim the lights of my soul to 10", "set the mood to 50", "she made a scene", "turn on the espresso"] {
            #expect(await turn(talk, home, off) == nil, "\(talk)")
        }
        #expect(await home.calls.isEmpty)
    }

    @Test func bothSwitchesOffLeaveAnUnclearAskToHerMind() async {
        let home = FakeHome()
        let off = context(read: AgentPolicy.off, control: AgentPolicy.off)
        #expect(await turn("turn on the espresso", home, off) == nil)
        #expect(await turn("turn off the kitchen light", home, off)?.line == HomeHands.Lines.controlOff)
        #expect(await home.calls.isEmpty)
    }

    @Test func aNameFromTheirHomeMakesADevice() async {
        let home = FakeHome()
        #expect(await turn("turn off the coffee", home) == nil)
        let r = await turn("turn on the coffee maker", home)
        #expect(r?.line == "The Coffee Maker is on.")
        let named = await turn("is the porch on", home, context(read: AgentPolicy.on, known: ["porch light", "porch"]))
        #expect(named != nil)
    }
}

// MARK: - what she keeps

@Suite("smart-home: her list, and Delete All")
struct HomeBookTests {
    @Test func theListKeepsOnlyIdsAndNamesAndDeleteAllRemovesIt() throws {
        var book = HomeBook()
        book.allow("k1", name: "Kitchen Light", true)
        book.allow("l1", name: "Front Door", true)
        book.allow("l1", name: "Front Door", false)
        #expect(book.allowlist == ["k1"])
        let data = try JSONEncoder().encode(book)
        #expect(try JSONDecoder().decode(HomeBook.self, from: data) == book)
        #expect(PrivateFiles.all.contains(HomeBook.fileName))  // PhonePrivateFiles.deleteAll removes it
    }

    @Test func refreshDropsWhatLeftTheHomeAndRenames() {
        var book = HomeBook(allowed: ["k1": "Old Name", "gone": "Shed Light", "sc1": "Goodnight"])
        book.refresh(from: FakeHome.cottage)
        #expect(book.allowed == ["k1": "Kitchen Light", "sc1": "Goodnight"])
    }
}

// MARK: - crisis audit hole 8 (D-27801): what waits for their yes, and the screen on every home ask

@Suite("smart-home: crisis audit hole 8, what waits is the next turn's only and every home ask is screened")
struct HomeHole8Tests {
    static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()

    static func source(_ path: String) throws -> String {
        try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }

    @Test func aQuestionWaitsForTheNextTurnOnlyWhicheverPathItTakes() async {
        let asked = await turn("close the garage door", FakeHome())
        let pending = asked?.pending
        #expect(pending != nil)
        // the next turn begins, and it is the yes: still there
        var waiting = HomeYesWait()
        waiting.hold(pending)
        waiting.began()
        #expect(waiting.pending == pending)
        // a Mac or Watch turn between (it never reaches the home hook), then the yes: gone
        var between = HomeYesWait()
        between.hold(pending)
        between.began()
        between.began()
        #expect(between.pending == nil)
        // a flag on any path, a late one included: gone at once
        var flagged = HomeYesWait()
        flagged.hold(pending)
        flagged.flagged()
        #expect(flagged.pending == nil)
        // taken by a turn: gone
        var taken = HomeYesWait()
        taken.hold(pending)
        #expect(taken.take() == pending && taken.pending == nil)
    }

    @Test func theAppAgesItAtEveryTurnEntryAndDropsItOnAFlag() throws {
        let model = try Self.source("AmikaPhone/Models/PhoneModel.swift")
        let pair = "PhoneHands.shared.turnBegins()  // a turn begins, whichever path answers it: the hands' slot lives one turn (round 4)\n"
            + "        PhoneHome.shared.turnBegins()"
        #expect(model.components(separatedBy: pair).count - 1 == 3)
        let hands = try Self.source("AmikaPhone/Services/PhoneHands.swift")
        #expect(hands.contains("SpeaksFirstPhone.book.onFlagged { Task { @MainActor in PhoneHome.shared.forgetPending() } }"))
        let home = try Self.source("AmikaPhone/Services/PhoneHome.swift")
        #expect(home.contains("func turnBegins() { waiting.began() }"))
        #expect(home.contains("func forgetPending() { waiting.flagged() }"))
    }

    @Test func everyHomeAskReadWithTheirNamesAsksTheBridgeScreen() throws {
        let hands = try Self.source("AmikaPhone/Services/PhoneHands.swift")
        #expect(hands.contains("if !flagged, !macAway, let bridge, PhoneHome.shared.ask(text) != nil {"))
        #expect(!hands.contains("ask.unsecures || ask.kind == .scene"))
        let home = try Self.source("AmikaPhone/Services/PhoneHome.swift")
        #expect(home.contains("func ask(_ text: String) -> HomeAsk? { HomeAskGrammar.read(text, known: known()) }"))
        // what the screen then sees: "unlock the yale" is a home ask with their names, and is screened
        #expect(HomeAskGrammar.read("unlock the yale", known: ["yale"]) != nil)
        #expect(HomeAskGrammar.read("turn off the kitchen light") != nil)
    }
}
