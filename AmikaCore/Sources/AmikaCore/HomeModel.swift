import Foundation

// docs/briefs/smart-home.md: her view of their Apple Home, as plain values. The iPhone fills them from HomeKit
// (AmikaPhone/Services/PhoneHome.swift, HMHomeManager behind `HomeService`); tests fill them from a made-up home
// (D-009). Nothing here talks to HomeKit, so all of it is decided and tested on Linux.

/// One thing in their home she can read, and with `home.control` on and on their list, change.
public struct HomeDevice: Codable, Sendable, Equatable, Identifiable {
    public enum Kind: String, Codable, Sendable, CaseIterable {
        case light, plug, fan, thermostat, sensor, lock, door
        case garageDoor = "garage_door"
        case security
    }

    /// HomeKit's identifier for the service (stable across launches on this iPhone).
    public var id: String
    /// Its name as the Home app shows it.
    public var name: String
    public var room: String?
    public var kind: Kind
    /// A light that can be dimmed.
    public var dims: Bool

    public init(id: String, name: String, room: String? = nil, kind: Kind, dims: Bool = false) {
        self.id = id
        self.name = name
        self.room = room
        self.kind = kind
        self.dims = dims
    }

    /// Locks, doors, garage doors and security systems: an explicit yes, the iPhone unlocked (HomeHands).
    public var isSecurity: Bool { [.lock, .door, .garageDoor, .security].contains(kind) }
}

/// What a change sets on one device.
public enum HomeValue: Codable, Sendable, Equatable {
    case power(Bool)
    case brightness(Int)
    /// A thermostat's target, in degrees Celsius (HomeKit's own unit).
    case targetC(Double)
    case locked(Bool)
    case open(Bool)
    case security(HomeSecurityState)

    /// Making the home less safe: unlocking, opening a door, disarming.
    public var unsecures: Bool {
        switch self {
        case .locked(false), .open(true), .security(.disarmed): return true
        default: return false
        }
    }
}

/// One write: a value for one device.
public struct HomeChange: Codable, Sendable, Equatable {
    public var deviceId: String
    public var value: HomeValue

    public init(deviceId: String, value: HomeValue) {
        self.deviceId = deviceId
        self.value = value
    }
}

/// A scene (HomeKit's action set) and the changes it makes, as far as she can read them.
public struct HomeScene: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var name: String
    public var changes: [HomeChange]

    public init(id: String, name: String, changes: [HomeChange] = []) {
        self.id = id
        self.name = name
        self.changes = changes
    }
}

public enum HomeLockState: String, Codable, Sendable { case locked, unlocked, jammed, unknown }
public enum HomeDoorState: String, Codable, Sendable { case open, closed, opening, closing, stopped }
public enum HomeSecurityState: String, Codable, Sendable { case stay, away, night, disarmed, triggered }

/// A fresh read of one device, as iOS gave it. A nil field was not read.
public struct HomeReading: Codable, Sendable, Equatable {
    public var power: Bool?
    public var brightness: Int?
    /// Degrees Celsius.
    public var currentC: Double?
    public var targetC: Double?
    public var lock: HomeLockState?
    public var door: HomeDoorState?
    public var security: HomeSecurityState?

    public init(power: Bool? = nil, brightness: Int? = nil, currentC: Double? = nil, targetC: Double? = nil,
                lock: HomeLockState? = nil, door: HomeDoorState? = nil, security: HomeSecurityState? = nil) {
        self.power = power
        self.brightness = brightness
        self.currentC = currentC
        self.targetC = targetC
        self.lock = lock
        self.door = door
        self.security = security
    }

    /// Whether this read shows `value` as set: true or false when it can tell, nil when it did not read that part.
    public func shows(_ value: HomeValue) -> Bool? {
        switch value {
        case .power(let on): return power.map { $0 == on }
        case .brightness(let n): return brightness.map { abs($0 - n) <= 1 }
        case .targetC(let c): return targetC.map { abs($0 - c) < 0.6 }  // a thermostat keeps its own step (0.5 °C)
        case .locked(let locked):
            guard let lock, lock != .unknown else { return nil }
            return lock == (locked ? .locked : .unlocked)
        case .open(let open):
            guard let door else { return nil }
            return door == (open ? .open : .closed)
        case .security(let state): return security.map { $0 == state }
        }
    }
}

/// Their home as the Home app has it now: one home (the primary), its devices and scenes.
public struct HomeSnapshot: Codable, Sendable, Equatable {
    public var name: String
    public var devices: [HomeDevice]
    public var scenes: [HomeScene]
    /// Their thermostats show Fahrenheit.
    public var fahrenheit: Bool

    public init(name: String, devices: [HomeDevice], scenes: [HomeScene] = [], fahrenheit: Bool = false) {
        self.name = name
        self.devices = devices
        self.scenes = scenes
        self.fahrenheit = fahrenheit
    }

    public func device(_ id: String) -> HomeDevice? { devices.first { $0.id == id } }
}

/// What asking iOS for their home gave.
public enum HomeLoad: Sendable, Equatable {
    case home(HomeSnapshot)
    /// The Home app has no home.
    case noHome
    /// They said no to Amika using their Home (Settings > Privacy & Security > Home).
    case notAllowed
    /// This build has no HomeKit entitlement (the TestFlight `homekit` switch was off, or a free Apple ID's install).
    case notBuilt
    /// HomeKit did not answer in time.
    case unavailable
}

/// Their Apple Home, behind a protocol: HMHomeManager on the iPhone (PhoneHome.swift), a made-up home in tests.
/// Nothing calls it while `home.read` and `home.control` are both off, or before their yes on "ask first", so iOS is
/// asked for nothing (no permission prompt) until they turn it on.
public protocol HomeService: Sendable {
    func load() async -> HomeLoad
    /// A fresh read from the accessory itself (never HomeKit's cached value). nil: it did not answer.
    func read(_ device: HomeDevice) async -> HomeReading?
    /// True when iOS took the write; it is verified only by a read back (`HomeHands.run`).
    func write(_ change: HomeChange, to device: HomeDevice) async -> Bool
    /// True when iOS ran the scene.
    func run(_ scene: HomeScene) async -> Bool
}

/// One call to their home, each with its own deadline (review-54, MUST 1: HomeKit may never answer).
public enum HomeCall: String, Sendable, CaseIterable {
    case load, read, write, run
}

/// How long a read back waits for a device to reach what was written (a lock or a garage door takes seconds), and how
/// long any one call to their home may take. `deadline(call)` returns when that call's time is up: the injected clock.
public struct HomeSettle: Sendable {
    public var tries: @Sendable (HomeDevice.Kind) -> Int
    public var pause: @Sendable (HomeDevice.Kind) async -> Void
    public var deadline: @Sendable (HomeCall) async -> Void

    public init(tries: @escaping @Sendable (HomeDevice.Kind) -> Int, pause: @escaping @Sendable (HomeDevice.Kind) async -> Void,
                deadline: @escaping @Sendable (HomeCall) async -> Void = HomeSettle.onTheClock) {
        self.tries = tries
        self.pause = pause
        self.deadline = deadline
    }

    /// The deadlines on the iPhone: a home's first read 12 s (PhoneHome waits 10 s for HomeKit's homes), a read 5 s, a
    /// write 10 s, a scene 15 s. Not measured on a real home.
    public static func seconds(_ call: HomeCall) -> Int {
        switch call {
        case .load: return 12
        case .read: return 5
        case .write: return 10
        case .run: return 15
        }
    }

    @Sendable public static func onTheClock(_ call: HomeCall) async {
        try? await Task.sleep(for: .seconds(seconds(call)))
    }

    /// On the iPhone: a light reads back within about 3 s, a lock within about 15 s, a garage door within about 40 s.
    /// Not measured on a real home (docs/briefs/smart-home.md, "Not measured").
    public static let device = HomeSettle(
        tries: { kind in
            switch kind {
            case .lock, .security: return 15
            case .door, .garageDoor: return 40
            default: return 4
            }
        },
        pause: { kind in try? await Task.sleep(for: .milliseconds(kind == .light || kind == .plug || kind == .fan ? 750 : 1000)) })

    /// Tests: each device gets `tries` reads, with no pause between them. The calls in `expired` find their time up at
    /// once; every other deadline is far off (600 s, cancelled as soon as the call answers), so no test waits on it.
    public static func immediate(_ tries: Int = 3, expired: Set<HomeCall> = []) -> HomeSettle {
        HomeSettle(tries: { _ in tries }, pause: { _ in }, deadline: { call in
            guard !expired.contains(call) else { return }
            try? await Task.sleep(for: .seconds(600))
        })
    }
}

/// The first of a call to their home and its deadline (review-54, MUST 1). nil: the deadline came first. A call that
/// outlives its deadline is left to finish on its own; nothing waits for it.
public enum HomeDeadline {
    public static func value<T: Sendable>(_ call: HomeCall, _ settle: HomeSettle,
                                          _ work: @escaping @Sendable () async -> T) async -> T? {
        let once = HomeOnce<T?>()
        // A turn cancelled (Delete All) stops waiting at once, as if the deadline came.
        return await withTaskCancellationHandler {
            await withCheckedContinuation { (done: CheckedContinuation<T?, Never>) in
                once.wait(done)
                let doing = Task { once.give(await work()) }
                let clock = Task { await settle.deadline(call); once.give(nil) }
                once.hold(doing, clock)
                if Task.isCancelled { once.give(nil) }
            }
        } onCancel: {
            once.give(nil)
        }
    }
}

/// One answer, given once: the first of the work and the clock. The other's task is cancelled.
final class HomeOnce<T: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var done: CheckedContinuation<T, Never>?
    private var given = false
    private var tasks: [Task<Void, Never>] = []

    func wait(_ continuation: CheckedContinuation<T, Never>) {
        lock.lock()
        done = continuation
        lock.unlock()
    }

    func hold(_ tasks: Task<Void, Never>...) {
        lock.lock()
        let late = given
        if !late { self.tasks = tasks }
        lock.unlock()
        if late { tasks.forEach { $0.cancel() } }
    }

    func give(_ value: T) {
        lock.lock()
        guard !given, let done else { lock.unlock(); return }
        given = true
        self.done = nil
        let others = tasks
        tasks = []
        lock.unlock()
        others.forEach { $0.cancel() }
        done.resume(returning: value)
    }
}

/// How a write ended, as the brief names it. write_unconfirmed counts as a failure: she never says a light is off
/// unless iOS read it back off.
public enum HomeWriteStatus: String, Codable, Sendable, Equatable {
    case verified
    case writeFailed = "write_failed"
    case writeUnconfirmed = "write_unconfirmed"

    public var failed: Bool { self != .verified }
}

/// One device's write and how it ended. Review-54, MUST 2: after any write that failed or did not answer, the device
/// is read back, and `reading` is what it showed last (nil: it did not answer), so her line says what it reads now.
public struct HomeWriteReport: Codable, Sendable, Equatable {
    public var deviceId: String
    public var value: HomeValue
    public var status: HomeWriteStatus
    /// The last read back, after the write.
    public var reading: HomeReading?
    /// The write (or the scene) did not answer before its deadline: unconfirmed, never done.
    public var timedOut: Bool

    public init(deviceId: String, value: HomeValue, status: HomeWriteStatus, reading: HomeReading? = nil, timedOut: Bool = false) {
        self.deviceId = deviceId
        self.value = value
        self.status = status
        self.reading = reading
        self.timedOut = timedOut
    }

    /// The read back shows what was asked, whatever the write said.
    public var shows: Bool { reading?.shows(value) == true }
}

/// What she keeps about their home: only their list of what she may change, by id, with each name as it was when
/// they picked it (so Settings can show the list while the home can't be read). Nothing she read is kept. An iPhone
/// file out of backups (PrivateFiles.home); Delete All removes it and forgets every cached name.
public struct HomeBook: Codable, Sendable, Equatable {
    public static let fileName = "home.json"
    public var allowed: [String: String]

    public init(allowed: [String: String] = [:]) { self.allowed = allowed }

    public var allowlist: Set<String> { Set(allowed.keys) }
    public var isEmpty: Bool { allowed.isEmpty }

    /// Their switch for one device or scene in Settings.
    public mutating func allow(_ id: String, name: String, _ on: Bool) {
        if on { allowed[id] = name } else { allowed[id] = nil }
    }

    /// The home as read now: what is gone from it leaves the list; a renamed device keeps its place, with its new name.
    public mutating func refresh(from snapshot: HomeSnapshot) {
        var names: [String: String] = [:]
        for device in snapshot.devices { names[device.id] = device.name }
        for scene in snapshot.scenes { names[scene.id] = scene.name }
        allowed = allowed.reduce(into: [:]) { kept, entry in
            if let name = names[entry.key] { kept[entry.key] = name }
        }
    }
}

/// What she asked about their home, waiting for their yes (crisis audit hole 8, D-27801): for the very next turn only,
/// whichever path that turn takes. `began` runs at every turn's entry (PhoneModel, beside PhoneHands.turnBegins):
/// the asking turn's question lives through the next entry and is gone at the one after, so a Mac or Watch turn that
/// never reaches the home hook can't leave it armed. A flag on any path (`flagged`) drops it at once.
public struct HomeWaiting: Sendable, Equatable {
    public private(set) var pending: HomePending?
    private var begun = 0

    public init() {}

    /// The turn's result: what waits now (nil ends it).
    public mutating func hold(_ pending: HomePending?) {
        self.pending = pending
        begun = 0
    }

    /// What waited, for this turn: taken, so any turn ends it.
    public mutating func take() -> HomePending? {
        defer { pending = nil }
        return pending
    }

    public mutating func began() {
        guard pending != nil else { return }
        begun += 1
        if begun > 1 { pending = nil }
    }

    public mutating func flagged() { pending = nil }
}
