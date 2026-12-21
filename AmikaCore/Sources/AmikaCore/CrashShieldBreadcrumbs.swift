import Foundation

// crash-shield step 1 (docs/briefs/crash-shield.md): what the app was doing just before it ended, kept on the device.
//
// A ring of the last 200 events (about 15 KB of JSON, never over 32 KB), in the app's own container. Each event is a
// kind from a fixed list, a subsystem or screen from fixed lists, and at most one number: there is no field a sentence
// could go in, so none of the person's words, her replies, names or places can enter it, whatever a caller passes.
// Recording takes a lock and appends in memory: no file I/O on the caller's thread. A subsystem starting or finishing
// asks for a write on a utility queue (so the next launch knows what was running when the app died); background, a
// memory warning and a hang write at once (`flush`). Nothing here is sent anywhere: a report leaves the device only
// by the person's tap (D-188, CrashShieldReport).

/// The parts of the app a crash can be blamed on. Raw values are what the files and reports hold.
public enum ShieldSubsystem: String, Codable, CaseIterable, Sendable {
    case mind
    case crisisScreen = "crisis_screen"
    case voice
    case download
    case artPack = "art_pack"
    case look3D = "look_3d"
    case watchSession = "watch_session"
    case bridge
    /// Tests only: a subsystem nothing in the apps starts, for the forced-crash tests.
    case testOnly = "test_only"

    /// Subsystems that step down after a crash inside them (SubsystemGuard). The crisis screen never steps down
    /// (R-022: crisis help works in every mode); a download, the Watch link and the Bridge are only breadcrumbs.
    public var stepsDown: Bool {
        switch self {
        case .mind, .voice, .artPack, .look3D, .testOnly: true
        case .crisisScreen, .download, .watchSession, .bridge: false
        }
    }

    /// Plain words for the banner, the card and the report.
    public var title: String {
        switch self {
        case .mind: "her mind"
        case .crisisScreen: "the crisis screen"
        case .voice: "her voice"
        case .download: "a download"
        case .artPack: "her art pack"
        case .look3D: "her 3D look"
        case .watchSession: "the Watch link"
        case .bridge: "the Mac link"
        case .testOnly: "a test subsystem"
        }
    }
}

/// Screens a breadcrumb can name: a fixed list, never a title the person typed.
public enum ShieldScreen: String, Codable, CaseIterable, Sendable {
    case home, chat, talk, settings, about, crashes, memory, onboarding, mind
    case crisisCard = "crisis_card"
    case watchFace = "watch_face"
    case other

    /// The iPhone's tabs, by name.
    public static func of(_ tab: PhoneTab) -> ShieldScreen {
        switch tab {
        case .amika: .home
        case .chat: .chat
        case .settings: .settings
        case .digest, .camera: .other
        }
    }
}

public enum BreadcrumbKind: String, Codable, CaseIterable, Sendable {
    case launch, screen, started, finished, failed
    case turnBegan = "turn_began"
    case turnEnded = "turn_ended"
    case memoryWarning = "memory_warning"
    /// `value`: ProcessInfo.ThermalState's raw value (0 nominal ... 3 critical).
    case thermal
    case background, foreground, terminate
    /// `value`: milliseconds the main thread did not answer (HangWatchdog).
    case stall, hang
    case safeMode = "safe_mode"
    /// `value`: the GuardLevel's raw value it stepped down to.
    case stepDown = "step_down"
}

/// One event: what, where, and at most one number. `t` is seconds since this run's launch (no clock time of day).
public struct Breadcrumb: Codable, Sendable, Equatable {
    public var t: Double
    public var kind: BreadcrumbKind
    public var subsystem: ShieldSubsystem?
    public var screen: ShieldScreen?
    public var value: Int?

    public init(t: Double, kind: BreadcrumbKind, subsystem: ShieldSubsystem? = nil, screen: ShieldScreen? = nil, value: Int? = nil) {
        self.t = (t * 1000).rounded() / 1000
        self.kind = kind
        self.subsystem = subsystem
        self.screen = screen
        self.value = value
    }

    /// "12.400s started her mind" (the report's lines).
    public var line: String {
        var parts = [String(format: "%.3fs", t), kind.rawValue]
        if let subsystem { parts.append(subsystem.rawValue) }
        if let screen { parts.append(screen.rawValue) }
        if let value { parts.append(String(value)) }
        return parts.joined(separator: " ")
    }
}

public extension Array where Element == Breadcrumb {
    /// The subsystem started last and never finished or failed: where the run most likely ended (nil: none open).
    var lastUnfinished: ShieldSubsystem? {
        var open: [ShieldSubsystem] = []
        for crumb in self {
            guard let subsystem = crumb.subsystem else { continue }
            switch crumb.kind {
            case .started: open.append(subsystem)
            case .finished, .failed: if let index = open.lastIndex(of: subsystem) { open.remove(at: index) }
            default: continue
            }
        }
        return open.last
    }
}

/// The ring. One per app run; `previousRun` is what the last run left behind.
public final class BreadcrumbLog: @unchecked Sendable {
    public static let capacity = 200
    /// The file is never larger than this (a corrupt or foreign file over it is not read).
    public static let maxBytes = 32 * 1024

    public let fileURL: URL
    /// The last run's events, read at launch (empty on a first run or an unreadable file).
    public let previousRun: [Breadcrumb]

    private let lock = NSLock()
    private let clock: @Sendable () -> Double
    private let launchedAt: Double
    private var ring: [Breadcrumb] = []
    private var writeQueued = false
    private let queue = DispatchQueue(label: "amika.crash-shield.breadcrumbs", qos: .utility)

    /// `clock`: seconds on any steady scale (the app passes ProcessInfo.systemUptime; tests pass their own).
    public init(folder: URL, clock: @escaping @Sendable () -> Double) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        fileURL = folder.appendingPathComponent("breadcrumbs.json")
        previousRun = Self.read(fileURL)
        self.clock = clock
        launchedAt = clock()
        ring.reserveCapacity(Self.capacity)
        ring.append(Breadcrumb(t: 0, kind: .launch))
        flush()  // the last run's file is replaced now: a crash in this launch must not show the last run's events
    }

    static func read(_ url: URL) -> [Breadcrumb] {
        guard let data = try? Data(contentsOf: url), data.count <= maxBytes,
              let crumbs = try? JSONDecoder().decode([Breadcrumb].self, from: data) else { return [] }
        return Array(crumbs.suffix(capacity))
    }

    /// Seconds since this run's launch.
    public var now: Double { clock() - launchedAt }

    /// Appends one event (oldest dropped past 200). No file I/O here: a start or finish of a subsystem queues a write.
    public func record(_ kind: BreadcrumbKind, subsystem: ShieldSubsystem? = nil, screen: ShieldScreen? = nil, value: Int? = nil) {
        let crumb = Breadcrumb(t: now, kind: kind, subsystem: subsystem, screen: screen, value: value)
        let write: Bool = lock.withLock {
            ring.append(crumb)
            if ring.count > Self.capacity { ring.removeFirst(ring.count - Self.capacity) }
            guard Self.writesSoon(kind), !writeQueued else { return false }
            writeQueued = true
            return true
        }
        if write { queue.async { [self] in writeFile() } }
    }

    static func writesSoon(_ kind: BreadcrumbKind) -> Bool {
        switch kind {
        case .started, .finished, .failed, .stepDown, .safeMode, .turnBegan, .screen, .foreground: true
        default: false
        }
    }

    public func started(_ subsystem: ShieldSubsystem) { record(.started, subsystem: subsystem) }
    public func finished(_ subsystem: ShieldSubsystem) { record(.finished, subsystem: subsystem) }
    public func failed(_ subsystem: ShieldSubsystem) { record(.failed, subsystem: subsystem) }
    public func screen(_ screen: ShieldScreen) { record(.screen, screen: screen) }
    /// A turn began (no words: the event alone).
    public func turnBegan() { record(.turnBegan) }
    public func turnEnded() { record(.turnEnded) }
    public func thermal(_ state: Int) { record(.thermal, value: state) }

    /// A memory warning: recorded and written at once (the system may end the app next).
    public func memoryWarning() {
        record(.memoryWarning)
        flush()
    }

    /// The app left the front, or ends: recorded and written at once.
    public func background() {
        record(.background)
        flush()
    }

    public func foreground() { record(.foreground) }

    /// This run's events, oldest first.
    public var crumbs: [Breadcrumb] { lock.withLock { ring } }

    /// Writes the ring now, before it returns (background, memory warning, the hang watchdog's thread, tests). Every
    /// write goes through the one serial queue, each taking its snapshot when it runs: a queued write can never land
    /// after this one with older events.
    public func flush() { queue.sync { writeFile() } }

    private func writeFile() {
        let snapshot: [Breadcrumb] = lock.withLock {
            writeQueued = false
            return ring
        }
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    /// Tests: returns once the queued write (if any) is done.
    public func waitForQueuedWrite() { queue.sync {} }

    /// Delete All: the file and this run's events (a fresh launch event stays).
    public func clear() {
        lock.withLock { ring = [Breadcrumb(t: now, kind: .launch)] }
        queue.sync { try? FileManager.default.removeItem(at: fileURL) }  // after any queued write
    }
}
