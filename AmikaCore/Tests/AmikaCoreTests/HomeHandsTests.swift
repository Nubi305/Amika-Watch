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
    func state(_ id: String) -> HomeReading? { states[id] }
    func writes() -> [String] { calls.filter { $0.hasPrefix("write") || $0.hasPrefix("run") } }

    func load() async -> HomeLoad {
        calls.append("load")
        return loadResult
    }

    func read(_ device: HomeDevice) async -> HomeReading? {
        calls.append("read \(device.id)")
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
        if ignores.contains(device.id) { return true }
        apply(change)
        return true
    }

    func run(_ scene: HomeScene) async -> Bool {
        calls.append("run \(scene.id)")
        if sceneRefused { return false }
        for change in scene.changes where !ignores.contains(change.deviceId) { apply(change) }
        return true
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
                     source: HomeTurnSource = .phone, unlocked: Bool = true, care: Bool = false, flagged: Bool = false) -> HomeTurnContext {
    HomeTurnContext(policy: AgentPolicy(settings: ["home.read": read, "home.control": control]), allowlist: list,
                    source: source, phoneUnlocked: unlocked, careEpisode: care, flagged: flagged)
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
        #expect(HomeAskGrammar.allPatternsCompile)
    }

    @Test func readsEverySentenceAsPythonDoes() throws {
        let cases = try #require(try Self.vectors()["cases"] as? [[String: Any]])
        #expect(cases.count > 80)
        for c in cases {
            let text = try #require(c["text"] as? String)
            let got = HomeAskGrammar.read(text)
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
        #expect(r?.reports == [HomeWriteReport(deviceId: "k1", value: .power(false), status: .verified)])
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
        #expect(r?.line == "I couldn't turn off the Kitchen Light: Home didn't take it." && r?.outcome == .failed)
        #expect(r?.reports.first?.status == .writeFailed && r?.handsOutcome == .refused)
    }

    @Test func unconfirmedIsAFailureAndNeverSaidDone() async {
        let home = FakeHome()
        await home.ignore("k1")
        let r = await turn("turn off the kitchen light", home)
        #expect(r?.outcome == .failed && r?.reports.first?.status == .writeUnconfirmed)
        #expect(r?.line == "I asked Home to turn off the Kitchen Light, but it didn't confirm, so I can't say it's off.")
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
        let movie = await turn("movie night scene", home)
        #expect(movie?.line == "Done: Home ran Movie Night, and everything in it reads back as set." && movie?.outcome == .verified)
        let wind = await turn("run the wind down scene", home)
        #expect(wind?.outcome == .failed && wind?.line == "I asked Home to run Wind Down, but I can't read what it changed, so I can't say it worked.")
        #expect(await turn("party scene", home)?.line == HomeHands.Lines.noScene("party"))
        let refused = FakeHome()
        await refused.refuseScenes()
        let r = await turn("movie night scene", refused)
        #expect(r?.line == "I couldn't run Movie Night: Home didn't take it." && r?.outcome == .failed)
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
        for text in ["unlock the back door", "open the garage", "disarm the alarm", "Welcome Home scene"] {
            let r = await turn(text, home, context(care: true))
            #expect(r?.line == HomeHands.Lines.careHeld && r?.outcome == .refused, "\(text)")
        }
        // asked before the episode, yes during it: still no
        let (_, yes) = await twoTurns("unlock the back door", "yes", home, context(), context(care: true))
        #expect(yes?.line == HomeHands.Lines.careHeld)
        #expect(await home.writes().isEmpty)
        // locking makes the home safer: asked as always
        #expect(await turn("lock the front door", FakeHome(), context(care: true))?.outcome == .asked)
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
        #expect(done?.line == "I asked Home to lock the Front Door, but it didn't confirm, so I can't say it's locked.")
        let jam = FakeHome()
        await jam.refuse("l1")
        let (_, refused) = await twoTurns("lock the front door", "yes", jam)
        #expect(refused?.line == "I couldn't lock the Front Door: Home didn't take it.")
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
        let fromWatch = await turn("goodnight scene", home, context(source: .watch, unlocked: false))
        #expect(fromWatch?.line == HomeHands.Lines.needsUnlocked)
        let (asked, done) = await twoTurns("goodnight scene", "yes", home)
        #expect(asked?.line == "Run Goodnight? It changes the Kitchen Light and the Front Door. Say yes and I'll run it.")
        #expect(done?.outcome == .verified)
        #expect(await turn("goodnight scene", home, context(source: .siri))?.line == HomeHands.Lines.notFromSiri)
    }

    @Test func securitySystem() async {
        let home = FakeHome()
        let (asked, done) = await twoTurns("arm the alarm in night mode", "yes", home)
        #expect(asked?.line == "Arm the Security System? It's disarmed now. Say yes and I'll do it.")
        #expect(done?.line == "The Security System is armed for the night.")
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
