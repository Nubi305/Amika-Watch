import AmikaCore
import Foundation
import HomeKit
import UIKit

// docs/briefs/smart-home.md: their Apple Home through HMHomeManager, behind AmikaCore's HomeService. AmikaCore
// HomeHands decides everything (the grammar, AGENT.md, their list, the lock rules, the dry run and the read back,
// her lines); this file only reads and writes HomeKit.
//
// Asked of iOS only when needed: no HMHomeManager exists (so no permission prompt) while `home.read` and
// `home.control` are both off, before their yes on "ask first", or in a build without the HomeKit entitlement
// (Info.plist AmikaHomeKit is NO unless the TestFlight workflow's `homekit` switch was on: then HomeLoad.notBuilt and
// her line says their Home isn't set up in this build).
//
// Review-54: every call to HomeKit has a deadline (AmikaCore HomeDeadline, HomeSettle.device). Delete All cancels a
// home turn in flight, and a call or a load that answers after it is dropped (`generation`): it never refills the
// home or the list. `managerRequests` counts each time she would make HMHomeManager (for the UI test on Her home).
//
// Kept: only their list (HomeBook, a private file out of backups). The home itself is held in memory for Settings
// and never written. Delete All forgets the list and every cached name (`wipe`).
//
// Checked: the decisions, in AmikaCore HomeHandsTests against a made-up home (Linux). Not measured: a real Home, its
// latency, and HomeKit's behaviour on a device (reads of an accessory that is asleep, a lock's or a garage door's
// time to settle, the order the permission prompt and the first home update come in).

@MainActor
final class PhoneHome: NSObject, HMHomeManagerDelegate {
    static let shared = PhoneHome()

    /// This build carries the HomeKit entitlement (the TestFlight workflow sets AMIKA_HOMEKIT=YES only with it).
    nonisolated static var built: Bool {
        (Bundle.main.object(forInfoDictionaryKey: "AmikaHomeKit") as? String)?.uppercased() == "YES"
    }

    /// How long the first read of their homes may take before she says she couldn't reach it.
    static let loadWait: TimeInterval = 10

    private var manager: HMHomeManager?
    /// Each time she reached the point of making HMHomeManager (whether this build could): Her home's UI test reads
    /// it (-AmikaUITest shows it) to see that opening the screen with no switch on asks iOS for nothing.
    private(set) var managerRequests = 0
    /// Delete All moves this on: a turn, a load or a call begun before it drops its answer.
    private(set) var generation = 0
    private var inFlight: Task<HomeTurnResult?, Never>?
    private var homesLoaded = false
    /// Their list: what she may change (by id), with names for Settings.
    private(set) var book: HomeBook
    /// The home as last read, for Settings and the turn's writes: memory only.
    private(set) var snapshot: HomeSnapshot?
    private(set) var lastLoad: HomeLoad?
    /// What she asked on the last turn (a read on "ask first", a change for their yes): their next turn only.
    private var waiting = HomeYesWait()
    private var services: [String: HMService] = [:]
    private var actionSets: [String: HMActionSet] = [:]
    private var home: HMHome?

    private override init() {
        book = PhonePrivateFiles.file(PrivateFiles.home).read().flatMap { try? JSONDecoder().decode(HomeBook.self, from: $0) } ?? HomeBook()
        super.init()
    }

    // MARK: the turn

    /// Her line for this turn about their home, or nil when it is not one (her other hands or her mind answer).
    /// `flagged`: the turn's crisis verdict, before anything here (a flagged turn reads and changes nothing).
    func turn(_ text: String, flagged: Bool, source: HomeTurnSource, careEpisode: Bool) async -> HomeTurnResult? {
        let waited = waiting.take()  // their next turn only: any turn ends what waited
        let context = HomeTurnContext(policy: PhoneSoul.policy(), allowlist: book.allowlist, source: source,
                                      phoneUnlocked: UIApplication.shared.isProtectedDataAvailable,
                                      careEpisode: careEpisode, flagged: flagged, known: known(), built: Self.built)
        let started = generation
        let service = PhoneHomeService(generation: started)
        let task = Task { await HomeHands.turn(text, context: context, pending: waited, now: Date(), home: service, settle: .device) }
        inFlight = task
        let result = await task.value
        if inFlight == task { inFlight = nil }
        // Delete All came while she was asking: what she found is dropped, and nothing waits.
        guard started == generation, !task.isCancelled else { return nil }
        waiting.hold(result?.pending)
        if result != nil { AmikaLog.app.info("home turn") }
        return result
    }

    /// The turn as a home ask, read with their home's names, as `turn` reads it (PhoneHands asks the Bridge's screen
    /// for every one).
    func ask(_ text: String) -> HomeAsk? { HomeAskGrammar.read(text, known: known()) }

    /// Names from their home as last read, and from their list, lower case: what makes "the espresso" a device.
    private func known() -> Set<String> {
        var names = Set(book.allowed.values.map { $0.lowercased() })
        for device in snapshot?.devices ?? [] {
            names.insert(device.name.lowercased())
            if let room = device.room?.lowercased() { names.insert(room); names.insert("\(room) \(device.name.lowercased())") }
        }
        for scene in snapshot?.scenes ?? [] { names.insert(scene.name.lowercased()) }
        return names
    }

    /// A turn begins, whichever path answers it (PhoneHands.turnBegins): what she asked waits through the next turn's
    /// beginning only, so a Mac or Watch turn that never reaches `turn` can't leave it armed for the next one.
    func turnBegins() { waiting.began() }

    /// A turn that never reached `turn` ends what waited for their next turn (PhoneHands.line).
    func forgetPending() { waiting.flagged() }

    /// crisis-late (D-67002): a question of hers waits for their answer, which may write (their yes): the turn waits
    /// for the model's own verdict first (LateFlag.homeWaits).
    /// The Fable delta audit, SHOULD 3: `text` is their yes to her question that waits (what would write).
    func answersYes(_ text: String) -> Bool { LateFlag.answersYes(text, pending: waiting.pending) }

    // MARK: Settings

    /// Settings' list switch for one device or scene.
    func allow(_ id: String, name: String, _ on: Bool) {
        book.allow(id, name: name, on)
        save()
    }

    /// Settings: reads the home now (asks iOS; only when a switch is on, or they tapped to show it).
    @discardableResult
    func refresh() async -> HomeLoad {
        let started = generation
        let load = await loadHome()
        guard started == generation else { return .unavailable }
        if case .home(let found) = load {
            book.refresh(from: found)
            save()
        }
        return load
    }

    /// Delete All: their list, every cached name and the home held in memory. HomeKit itself is untouched.
    func wipe() {
        generation += 1
        inFlight?.cancel()
        inFlight = nil
        book = HomeBook()
        snapshot = nil
        lastLoad = nil
        waiting = HomeYesWait()
        services = [:]
        actionSets = [:]
        home = nil
        PhonePrivateFiles.file(PrivateFiles.home).remove()
    }

    private func save() {
        PhonePrivateFiles.write(PrivateFiles.home, book.isEmpty ? nil : try? JSONEncoder().encode(book))
    }

    // MARK: HomeKit

    func loadHome() async -> HomeLoad {
        let started = generation
        let load = await readHomes(started)
        guard started == generation else { return .unavailable }  // Delete All came first: nothing is kept
        lastLoad = load
        if case .home(let found) = load { snapshot = found } else { snapshot = nil }
        return load
    }

    private func readHomes(_ started: Int) async -> HomeLoad {
        managerRequests += 1
        guard Self.built else { return .notBuilt }
        let manager: HMHomeManager
        if let made = self.manager {
            manager = made
        } else {
            manager = HMHomeManager()  // iOS asks the person here, the first time
            manager.delegate = self
            self.manager = manager
        }
        if !homesLoaded {
            for _ in 0..<Int(Self.loadWait * 10) where !homesLoaded {
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
        let status = manager.authorizationStatus
        if status.contains(.restricted) || (status.contains(.determined) && !status.contains(.authorized)) { return .notAllowed }
        guard homesLoaded, started == generation else { return .unavailable }
        // Their first home: HMHomeManager's primaryHome is no longer supported by iOS.
        guard let found = manager.homes.first else { return .noHome }
        return .home(snapshot(of: found))
    }

    nonisolated func homeManagerDidUpdateHomes(_ manager: HMHomeManager) {
        Task { @MainActor in PhoneHome.shared.homesLoaded = true }
    }

    nonisolated func homeManager(_ manager: HMHomeManager, didUpdate status: HMHomeManagerAuthorizationStatus) {
        let determined = status.contains(.determined)
        Task { @MainActor in if determined { PhoneHome.shared.homesLoaded = true } }
    }

    private func snapshot(of found: HMHome) -> HomeSnapshot {
        home = found
        services = [:]
        actionSets = [:]
        var devices: [HomeDevice] = []
        var fahrenheit: Bool?
        for accessory in found.accessories {
            let relevant = accessory.services.filter { Self.kind($0) != nil }
            for service in relevant {
                guard let kind = Self.kind(service) else { continue }
                let id = service.uniqueIdentifier.uuidString
                services[id] = service
                let name = relevant.count == 1 || service.name.isEmpty ? accessory.name : service.name
                let dims = service.characteristics.contains { $0.characteristicType == HMCharacteristicTypeBrightness }
                devices.append(HomeDevice(id: id, name: name, room: accessory.room?.name, kind: kind, dims: dims))
                if fahrenheit == nil, let units = Self.characteristic(service, HMCharacteristicTypeTemperatureUnits),
                   let raw = (units.value as? NSNumber)?.intValue {
                    fahrenheit = raw == 1
                }
            }
        }
        var scenes: [HomeScene] = []
        for set in found.actionSets {
            let id = set.uniqueIdentifier.uuidString
            actionSets[id] = set
            var changes: [HomeChange] = []
            for action in set.actions {
                guard let write = action as? HMCharacteristicWriteAction<NSCopying>, let service = write.characteristic.service,
                      let value = Self.value(of: write.characteristic.characteristicType, target: write.targetValue, kind: Self.kind(service))
                else { continue }
                changes.append(HomeChange(deviceId: service.uniqueIdentifier.uuidString, value: value))
            }
            scenes.append(HomeScene(id: id, name: set.name, changes: changes))
        }
        return HomeSnapshot(name: found.name, devices: devices, scenes: scenes,
                            fahrenheit: fahrenheit ?? (Locale.current.measurementSystem == .us))
    }

    fileprivate func read(_ device: HomeDevice) async -> HomeReading? {
        guard let service = services[device.id] else { return nil }
        var reading = HomeReading()
        var any = false
        for type in Self.readTypes(device.kind) {
            guard let characteristic = Self.characteristic(service, type), await Self.fresh(characteristic) else { continue }
            let number = characteristic.value as? NSNumber
            guard let number else { continue }
            any = true
            switch type {
            case HMCharacteristicTypePowerState: reading.power = number.boolValue
            case HMCharacteristicTypeBrightness: reading.brightness = number.intValue
            case HMCharacteristicTypeCurrentTemperature: reading.currentC = number.doubleValue
            case HMCharacteristicTypeTargetTemperature: reading.targetC = number.doubleValue
            case HMCharacteristicTypeCurrentLockMechanismState:
                reading.lock = [0: .unlocked, 1: .locked, 2: .jammed][number.intValue] ?? .unknown
            case HMCharacteristicTypeCurrentDoorState:
                reading.door = [0: .open, 1: .closed, 2: .opening, 3: .closing, 4: .stopped][number.intValue]
            case HMCharacteristicTypeCurrentPosition:
                let at = number.intValue
                reading.door = at <= 0 ? .closed : at >= 100 ? .open : .stopped
            case HMCharacteristicTypeCurrentSecuritySystemState:
                reading.security = [0: .stay, 1: .away, 2: .night, 3: .disarmed, 4: .triggered][number.intValue]
            default: break
            }
        }
        return any ? reading : nil
    }

    fileprivate func write(_ change: HomeChange, to device: HomeDevice) async -> Bool {
        guard let service = services[device.id], let (type, value) = Self.target(change.value, kind: device.kind),
              let characteristic = Self.characteristic(service, type) else { return false }
        return await withCheckedContinuation { (done: CheckedContinuation<Bool, Never>) in
            characteristic.writeValue(value) { @Sendable error in done.resume(returning: error == nil) }
        }
    }

    fileprivate func run(_ scene: HomeScene) async -> Bool {
        guard let home, let set = actionSets[scene.id] else { return false }
        return await withCheckedContinuation { (done: CheckedContinuation<Bool, Never>) in
            home.executeActionSet(set) { @Sendable error in done.resume(returning: error == nil) }
        }
    }

    // MARK: HomeKit's names

    static func kind(_ service: HMService) -> HomeDevice.Kind? {
        switch service.serviceType {
        case HMServiceTypeLightbulb: return .light
        case HMServiceTypeOutlet, HMServiceTypeSwitch: return .plug
        case HMServiceTypeFan: return .fan
        case HMServiceTypeThermostat: return .thermostat
        case HMServiceTypeTemperatureSensor: return .sensor
        case HMServiceTypeLockMechanism: return .lock
        case HMServiceTypeDoor: return .door
        case HMServiceTypeGarageDoorOpener: return .garageDoor
        case HMServiceTypeSecuritySystem: return .security
        default: return nil
        }
    }

    static func readTypes(_ kind: HomeDevice.Kind) -> [String] {
        switch kind {
        case .light: return [HMCharacteristicTypePowerState, HMCharacteristicTypeBrightness]
        case .plug, .fan: return [HMCharacteristicTypePowerState]
        case .thermostat: return [HMCharacteristicTypeCurrentTemperature, HMCharacteristicTypeTargetTemperature]
        case .sensor: return [HMCharacteristicTypeCurrentTemperature]
        case .lock: return [HMCharacteristicTypeCurrentLockMechanismState]
        case .door: return [HMCharacteristicTypeCurrentPosition]
        case .garageDoor: return [HMCharacteristicTypeCurrentDoorState]
        case .security: return [HMCharacteristicTypeCurrentSecuritySystemState]
        }
    }

    /// The characteristic and the value a change writes.
    static func target(_ value: HomeValue, kind: HomeDevice.Kind) -> (String, NSNumber)? {
        switch value {
        case .power(let on): return (HMCharacteristicTypePowerState, NSNumber(value: on))
        case .brightness(let n): return (HMCharacteristicTypeBrightness, NSNumber(value: n))
        case .targetC(let c): return (HMCharacteristicTypeTargetTemperature, NSNumber(value: c))
        case .locked(let locked): return (HMCharacteristicTypeTargetLockMechanismState, NSNumber(value: locked ? 1 : 0))
        case .open(let open):
            if kind == .door { return (HMCharacteristicTypeTargetPosition, NSNumber(value: open ? 100 : 0)) }
            return (HMCharacteristicTypeTargetDoorState, NSNumber(value: open ? 0 : 1))
        case .security(let state):
            let raw: [HomeSecurityState: Int] = [.stay: 0, .away: 1, .night: 2, .disarmed: 3]
            guard let n = raw[state] else { return nil }
            return (HMCharacteristicTypeTargetSecuritySystemState, NSNumber(value: n))
        }
    }

    /// A scene's write, as a HomeValue: nil for what she does not read back.
    static func value(of type: String, target: Any, kind: HomeDevice.Kind?) -> HomeValue? {
        guard let n = target as? NSNumber else { return nil }
        switch type {
        case HMCharacteristicTypePowerState: return .power(n.boolValue)
        case HMCharacteristicTypeBrightness: return .brightness(n.intValue)
        case HMCharacteristicTypeTargetTemperature: return .targetC(n.doubleValue)
        case HMCharacteristicTypeTargetLockMechanismState: return .locked(n.intValue == 1)
        case HMCharacteristicTypeTargetDoorState: return .open(n.intValue == 0)
        case HMCharacteristicTypeTargetPosition: return kind == .door ? .open(n.intValue >= 50) : nil
        case HMCharacteristicTypeTargetSecuritySystemState:
            return [0: .security(.stay), 1: .security(.away), 2: .security(.night), 3: .security(.disarmed)][n.intValue]
        default: return nil
        }
    }

    static func characteristic(_ service: HMService, _ type: String) -> HMCharacteristic? {
        service.characteristics.first { $0.characteristicType == type }
    }

    /// Reads the value from the accessory itself (never HomeKit's cached one); false when it did not answer.
    static func fresh(_ characteristic: HMCharacteristic) async -> Bool {
        await withCheckedContinuation { (done: CheckedContinuation<Bool, Never>) in
            characteristic.readValue { @Sendable error in done.resume(returning: error == nil) }
        }
    }
}

/// AmikaCore's HomeService on this iPhone: each call goes to PhoneHome on the main actor with plain values only.
/// A turn's calls are tied to the Delete All generation it began in: after Delete All, each asks HomeKit for nothing.
struct PhoneHomeService: HomeService {
    let generation: Int

    @MainActor private var current: Bool { PhoneHome.shared.generation == generation }

    func load() async -> HomeLoad {
        guard await current else { return .unavailable }
        return await PhoneHome.shared.loadHome()
    }

    func read(_ device: HomeDevice) async -> HomeReading? {
        guard await current else { return nil }
        return await PhoneHome.shared.read(device)
    }

    func write(_ change: HomeChange, to device: HomeDevice) async -> Bool {
        guard await current else { return false }
        return await PhoneHome.shared.write(change, to: device)
    }

    func run(_ scene: HomeScene) async -> Bool {
        guard await current else { return false }
        return await PhoneHome.shared.run(scene)
    }
}
