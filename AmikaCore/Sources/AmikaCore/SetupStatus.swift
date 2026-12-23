import Foundation

// Easy setup (docs/briefs/easy-setup.md): one source of truth for "is Amika set up on this iPhone and Watch?".
// The iPhone's first run, its Setup card (Home and Settings > Setup) and the Watch's one status line all read it.
// Everything here is a pure function of its inputs (her mind's download, free space, the Watch link and the hello's
// round trip, the Mac, the sideload expiry), so every combination is tested on Linux. Byte counts are Int64: the
// Watch's Int is 32 bits (F-build-105) and her mind is 2.5 GB.

// MARK: - Bytes in words

public enum SetupBytes {
    /// "2.5 GB", "350 MB". Int64 on every device.
    public static func text(_ bytes: Int64) -> String {
        bytes >= 1_000_000_000 ? String(format: "%.1f GB", Double(bytes) / 1e9)
            : "\(Int((Double(max(0, bytes)) / 1e6).rounded())) MB"
    }

    /// 0...100, rounded down; 0 when the total is unknown.
    public static func percent(done: Int64, of total: Int64) -> Int {
        guard total > 0 else { return 0 }
        return Int(min(100, max(0, (Double(done) / Double(total) * 100).rounded(.down))))
    }
}

// MARK: - Free space before the ask

/// Before her mind's Download: the file plus a margin must fit. The background download is written to a temporary
/// file on the same volume and moved into place (no second copy), so the margin is iOS's own headroom: with less than
/// about 1 GB free iOS starts purging caches and can refuse writes.
public enum MindSpace {
    public static let margin: Int64 = 1_000_000_000

    /// How many bytes they must free first, or nil when it fits (or free space is not known).
    public static func shortBy(fileBytes: Int64, freeBytes: Int64?) -> Int64? {
        guard let freeBytes else { return nil }
        let needed = fileBytes + margin
        return freeBytes >= needed ? nil : needed - freeBytes
    }

    /// "Her mind needs 3.5 GB free (2.5 GB and 1.0 GB to spare). Free 1.2 GB on this iPhone, then tap Check again."
    public static func shortLine(fileBytes: Int64, shortBy: Int64) -> String {
        "Her mind needs \(SetupBytes.text(fileBytes + margin)) free (\(SetupBytes.text(fileBytes)) and "
            + "\(SetupBytes.text(margin)) to spare). Free \(SetupBytes.text(shortBy)) on this iPhone, then tap Check again. "
            + MindMemory.withoutHerMind
    }
}

// MARK: - Memory before the ask

/// Before her mind's Download: memory for her to think in (the lead's gap check 7 (b)). The bar is phone-mind's
/// measured peak: gemma-3-4b Q4_K_M, ctx 4096, on a macOS runner's CPU (run 47581414656), 3,012,100,096 B peak RSS.
/// The iPhone's own footprint with Metal and its memory limit are not measured (only a real phone shows them), so a
/// reading under the bar warns and never blocks, and no reading (os_proc_available_memory is 0 off a device) says
/// "not measured".
public enum MindMemory {
    public static let needed: UInt64 = 3_012_100_096

    public enum Verdict: Sendable, Equatable {
        case enough
        case tooLittle(available: UInt64)
        case notMeasured
    }

    /// Each mind's measured peak, by its GGUF's sha256, for the mind the person chose (mind-up's "Which mind"). Gemma 3
    /// 4B: `needed` above (macOS runner). Gemma 4 12B QAT Q4_0: 7,816,986,624 B peak RSS on Linux CPU, llama-server
    /// b13004 at this engine's shape (ctx 4096, batch 512, one sequence, no CPU repack, a 2,436-token turn and its
    /// reply; gemma3 gave 2,926,223,360 B the same way), mind-up 2026-12-21. Not measured on a phone.
    public static let measuredPeak: [String: UInt64] = [
        "882e8d2db44dc554fb0ea5077cb7e4bc49e7342a1f0da57901c0802ea21a0863": needed,
        "93567e57a8fe10b23569b9d9ec38cd005deedf71e29477c421a4b83f418a538b": 7_816_986_624 as UInt64,
    ]

    /// The bar for the mind with this file: its measured peak, or `needed` for a file not measured here.
    public static func needed(forMindSHA256 sha256: String?) -> UInt64 {
        sha256.flatMap { measuredPeak[$0.lowercased()] } ?? needed
    }

    public static let withoutHerMind = "Without her mind, Amika still answers as Lite: shorter replies, on this iPhone."

    /// `availableBytes`: os_proc_available_memory, what the app may still allocate; nil or 0 is unknown.
    public static func verdict(availableBytes: UInt64?, needed bar: UInt64 = needed) -> Verdict {
        guard let availableBytes, availableBytes > 0 else { return .notMeasured }
        return availableBytes >= bar ? .enough : .tooLittle(available: availableBytes)
    }

    /// The line under her mind's ask, or nil when there is enough.
    public static func line(_ verdict: Verdict, needed bar: UInt64 = needed) -> String? {
        switch verdict {
        case .enough:
            return nil
        case .tooLittle(let available):
            return "Her mind needs about \(SetupBytes.text(Int64(bar))) of memory while she thinks, and this iPhone "
                + "gives Amika \(SetupBytes.text(Int64(available))) now. You can still download her mind, but it may not load. "
                + withoutHerMind
        case .notMeasured:
            return "Memory for her mind: not measured on this iPhone. " + withoutHerMind
        }
    }
}

// MARK: - The hello: "connected" only after a round trip

/// The iPhone sends `setup_hello`; the Watch app answers. `isReachable` alone is not proof that Amika's Watch app
/// runs and answers, so the Watch row says "Connected" only once an answer came back.
public struct SetupHello: Sendable, Equatable {
    /// How long the iPhone waits for the Watch's answer.
    public static let timeout: TimeInterval = 8

    public enum State: Sendable, Equatable {
        /// Nothing sent yet.
        case idle
        case waiting(id: String, since: Date)
        /// The Watch app answered.
        case answered(at: Date)
        /// Sent, no answer in time (or the send failed).
        case timedOut
        /// The Watch is paired but Amika is not installed on it: nothing to say hello to.
        case appMissing
    }

    public private(set) var state: State = .idle
    /// The id of the last hello sent: its answer counts even after the timeout (the round trip happened). A newer
    /// hello (Try again) replaces it, so an older answer is ignored.
    public private(set) var lastId: String?

    public init(state: State = .idle) {
        self.state = state
    }

    public var connected: Bool {
        if case .answered = state { return true }
        return false
    }

    /// The link changed: a Watch unpaired, or Amika removed from it, forgets an earlier answer.
    public mutating func linkChanged(_ link: WatchLink) {
        if !link.activated || !link.paired {
            state = .idle
        } else if !link.appInstalled {
            state = .appMissing
        } else if state == .appMissing {
            state = .idle
        }
    }

    /// The hello to send now, or nil (no Watch app to send to, one is already waiting for its answer, or the Watch
    /// already answered and `again` is false: "Try again" sends one anyway).
    public mutating func send(link: WatchLink, id: String, now: Date, again: Bool = false) -> SetupWire? {
        linkChanged(link)
        guard link.activated, link.paired, link.appInstalled else { return nil }
        if connected, !again { return nil }
        if case .waiting(_, let since) = state, now.timeIntervalSince(since) < Self.timeout { return nil }
        state = .waiting(id: id, since: now)
        lastId = id
        return .hello(id: id, timestamp: now.timeIntervalSince1970)
    }

    /// An answer came back. Only the last hello sent counts, waiting or timed out (a late answer is still a round
    /// trip); true when it did.
    @discardableResult
    public mutating func received(ackFor id: String, now: Date) -> Bool {
        guard id == lastId else { return false }
        switch state {
        case .waiting, .timedOut: state = .answered(at: now)
        case .idle, .answered, .appMissing: return false
        }
        return true
    }

    /// The send failed at once (WatchConnectivity's error handler): no answer will come.
    public mutating func failed(id: String) {
        if case .waiting(let waiting, _) = state, waiting == id { state = .timedOut }
    }

    /// The setup stage could not be sent to a Watch that answered (or is being asked): it is not answering now, the
    /// same line and "Say hello again" as a hello that timed out (the lead, fable-review-app N4). With no Watch app,
    /// or none paired, the state already says so and is kept.
    public mutating func stageNotSent() {
        switch state {
        case .answered, .waiting: state = .timedOut
        case .idle, .timedOut, .appMissing: break
        }
    }

    /// Time passed: a hello without an answer after `timeout` has timed out.
    public mutating func tick(now: Date) {
        if case .waiting(_, let since) = state, now.timeIntervalSince(since) >= Self.timeout { state = .timedOut }
    }
}

// MARK: - The inputs

/// Her mind's download as the Setup card sees it (from AmikaCore MindDownloadGate and the app's MindDownload).
public enum SetupMind: Sendable, Equatable {
    /// This build offers no mind file: she answers as Lite. Nothing to do.
    case unavailable
    /// Not asked yet: size and licence shown first, nothing requested before the tap (D-290).
    case notAsked(bytes: Int64)
    case downloading(done: Int64, total: Int64)
    /// Chosen, stopped part-way (paused, interrupted): Resume.
    case paused(done: Int64, total: Int64)
    /// Chosen, on cellular without permission for it.
    case waitingForWiFi(done: Int64, total: Int64)
    case offline(done: Int64, total: Int64)
    /// The download stopped for good: the checksum failed twice, the network or the server refused, or the disk filled.
    case failed(ModelFetchFailure)
    case ready

    /// Chosen: downloading, paused, waiting or ready. Not Demo Mode.
    public var chosen: Bool {
        switch self {
        case .unavailable, .notAsked: false
        case .downloading, .paused, .waitingForWiFi, .offline, .failed, .ready: true
        }
    }

    /// What a stopped download says, by why it stopped. `shortBy`: for a full disk, how much to free (when known).
    public static func failedLine(_ failure: ModelFetchFailure, shortBy: Int64?) -> String {
        switch failure {
        case .checksum: "The download failed its check. Nothing was kept."
        case .network: "The download stopped: no connection. Try again when this iPhone is online."
        case .notAllowed: "The download's address is not one Amika trusts, so nothing was fetched. Try again later."
        case .refused: "The download stopped: this iPhone didn't start it. Try again."
        case .disk:
            shortBy.map { "This iPhone ran out of space. Free \(SetupBytes.text($0)), then tap Check again." }
                ?? "This iPhone ran out of space. Free some space, then try again."
        }
    }

    /// Where it stands from AmikaCore's gate and the app's download state.
    public static func of(gate: MindDownloadGate, ready: Bool, running: Bool, done: Int64?, total: Int64,
                          failed: ModelFetchFailure?) -> SetupMind {
        if ready { return .ready }
        if let failed { return .failed(failed) }
        let soFar = done ?? 0
        switch gate {
        case .notChosen: return .unavailable
        case .ask: return .notAsked(bytes: total)
        case .waitForWiFi: return .waitingForWiFi(done: soFar, total: total)
        case .offline: return .offline(done: soFar, total: total)
        case .go: return running ? .downloading(done: soFar, total: total) : .paused(done: soFar, total: total)
        }
    }
}

public enum SetupMac: Sendable, Equatable {
    case notPaired
    case paired(reachable: Bool?)
}

public struct SetupInputs: Sendable, Equatable {
    public var mind: SetupMind
    /// Bytes to free before her mind fits (MindSpace), nil when it fits or is not known.
    public var spaceShortBy: Int64?
    public var watch: WatchLink
    public var hello: SetupHello.State
    public var mac: SetupMac
    /// The sideloaded install's profile; `.unknown` in the simulator and for TestFlight / App Store builds.
    public var expiry: SideloadExpiry.Status
    /// Real tasks step 3: "Turn on everything" has walked the iOS permissions once (the optional row is then done).
    public var abilitiesWalked: Bool
    /// Her mind's percentage went back, and why (bar-fix): said on its row while it downloads or is paused.
    public var mindRestart: ModelRestart?

    public init(mind: SetupMind, spaceShortBy: Int64? = nil, watch: WatchLink, hello: SetupHello.State = .idle,
                mac: SetupMac = .notPaired, expiry: SideloadExpiry.Status = .unknown, abilitiesWalked: Bool = false,
                mindRestart: ModelRestart? = nil) {
        self.mindRestart = mindRestart
        self.mind = mind
        self.spaceShortBy = spaceShortBy
        self.watch = watch
        self.hello = hello
        self.mac = mac
        self.expiry = expiry
        self.abilitiesWalked = abilitiesWalked
    }
}

// MARK: - The card

public enum SetupRowID: String, Sendable, CaseIterable {
    case mind, watch, mac, abilities, expiry

    public var title: String {
        switch self {
        case .mind: "Her mind"
        case .watch: "Apple Watch"
        case .mac: "Mac (optional)"
        case .abilities: "What she can do (optional)"
        case .expiry: "This install"
        }
    }
}

/// The one thing a row lets them do.
public enum SetupAction: String, Sendable, CaseIterable {
    /// Her mind's download (size and licence are on the row's line).
    case downloadMind
    case resumeMind
    case retryMind
    /// On cellular without permission: download over cellular anyway.
    case allowCellular
    /// Too little free space: they free some, then check again.
    case checkSpace
    /// No Watch paired: the iPhone's Watch app.
    case pairWatch
    /// Amika is not on the Watch: the Watch app's Available Apps.
    case installOnWatch
    /// On the Watch, not answering: open Amika on the Watch, then say hello again.
    case helloAgain
    case addMac
    /// A sideloaded install near or past its expiry: how to install again.
    case renewInstall
    /// Real tasks step 3: her tools on and the iOS permissions walked, in one step.
    case turnOnEverything

    public var title: String {
        switch self {
        case .downloadMind: "Download"
        case .resumeMind: "Resume"
        case .retryMind: "Try again"
        case .allowCellular: "Use cellular"
        case .checkSpace: "Check again"
        case .pairWatch: "Open the Watch app"
        case .installOnWatch: "Open the Watch app"
        case .helloAgain: "Try again"
        case .addMac: "Add my Mac"
        case .renewInstall: "How to renew"
        case .turnOnEverything: "Turn on everything"
        }
    }
}

public enum SetupRowState: String, Sendable {
    case done
    /// Moving on its own (downloading, saying hello): no action needed.
    case inProgress
    /// Waiting for something outside the app (Wi-Fi, the network); it may also offer an action.
    case waiting
    case needsAction
    /// Optional and not set up (the Mac).
    case optional
    /// Not possible on this device (no Watch support): nothing to do, not a dead end.
    case notApplicable
}

public struct SetupRow: Sendable, Equatable {
    public var id: SetupRowID
    /// The state in words, one short line.
    public var line: String
    public var state: SetupRowState
    /// At most one action.
    public var action: SetupAction?

    public var title: String { id.title }
}

public struct SetupStatus: Sendable, Equatable {
    public var rows: [SetupRow]

    public init(_ inputs: SetupInputs, now: Date) {
        var rows = [Self.mindRow(inputs), Self.watchRow(inputs), Self.macRow(inputs.mac), Self.abilitiesRow(inputs.abilitiesWalked)]
        if let expiry = Self.expiryRow(inputs.expiry, now: now) { rows.append(expiry) }
        self.rows = rows
    }

    public func row(_ id: SetupRowID) -> SetupRow? { rows.first { $0.id == id } }

    /// The rows the card waits for: her mind and the Watch.
    public static let required: [SetupRowID] = [.mind, .watch]

    /// Her mind and the Watch are done (or not possible here): the card leaves Home.
    public var requiredDone: Bool {
        Self.required.allSatisfy { id in
            guard let state = row(id)?.state else { return true }
            return state == .done || state == .notApplicable
        }
    }

    /// The one thing to do next: the first required row that needs an action, else the first row waiting with one
    /// (cellular, an expiring install). Nil when done, or when what is left moves on its own.
    public var primary: SetupAction? {
        let open = rows.filter { $0.state != .done && $0.state != .notApplicable && $0.state != .optional }
        return open.first { $0.state == .needsAction && $0.action != nil }?.action
            ?? open.first { $0.action != nil }?.action
    }

    /// Home's short card at accessibility text sizes: the row the user is on. A required row that is not done leads,
    /// even moving on its own, before another row's action (review F1: her mind downloading and an install near
    /// expiry showed "This install"): first one that needs an action, then one with an action, then the first.
    /// Nil when her mind and the Watch are done.
    public var firstUnfinished: SetupRow? {
        let open = Self.required.compactMap { row($0) }.filter { $0.state != .done && $0.state != .notApplicable }
        return open.first { $0.state == .needsAction && $0.action != nil } ?? open.first { $0.action != nil } ?? open.first
    }

    /// docs/briefs/ship-fix.md 9: Home once her mind is ready. nil: the whole card (her mind is not ready yet, so its
    /// rows are needed), or nothing left (`requiredDone`: the card has left Home). Else the one line left, the
    /// Watch's, in its first sentence: it opens the whole card, where the row can be acted on.
    public var homeLine: String? {
        guard row(.mind)?.state == .done, !requiredDone, let watch = row(.watch) else { return nil }
        let first = watch.line.components(separatedBy: ". ").first ?? watch.line
        let short = first.hasSuffix("...") ? first : first.trimmingCharacters(in: CharacterSet(charactersIn: "."))
        return "\(watch.title): \(short)"
    }

    /// A row that is not done, not moving on its own, not optional and offers nothing to do. Never expected.
    public var deadEnds: [SetupRowID] {
        rows.filter { $0.state == .needsAction && $0.action == nil }.map(\.id)
    }

    // MARK: rows

    /// Real tasks step 3: optional, like the Mac; the card never waits for it.
    static func abilitiesRow(_ walked: Bool) -> SetupRow {
        walked ? SetupRow(id: .abilities, line: "Her tools are on and iOS has been asked. Settings > What she can do has each one.",
                          state: .done, action: nil)
            : SetupRow(id: .abilities, line: "Turn on her tools and allow what they need from iOS, in one step.",
                       state: .optional, action: .turnOnEverything)
    }

    static func mindRow(_ inputs: SetupInputs) -> SetupRow {
        func row(_ line: String, _ state: SetupRowState, _ action: SetupAction?) -> SetupRow {
            SetupRow(id: .mind, line: line, state: state, action: action)
        }
        let wentBack = inputs.mindRestart.map { ". " + MindDownloadText.startedOver($0) } ?? ""
        switch inputs.mind {
        case .unavailable:
            return row("Not offered in this version. She answers as \"lite\", on this iPhone.", .notApplicable, nil)
        case .notAsked(let bytes):
            if let short = inputs.spaceShortBy {
                return row(MindSpace.shortLine(fileBytes: bytes, shortBy: short), .needsAction, .checkSpace)
            }
            return row("Not downloaded yet (\(SetupBytes.text(bytes))). Until then she answers as \"lite\".", .needsAction,
                       .downloadMind)
        case .downloading(let done, let total):
            let line = "Downloading: \(SetupBytes.percent(done: done, of: total))% of \(SetupBytes.text(total))" + wentBack
            if let short = inputs.spaceShortBy {  // review E2: the disk is filling mid-download
                return row(line + (wentBack.isEmpty ? "." : "") + " This iPhone is nearly full: free \(SetupBytes.text(short)) so it can finish.",
                           .needsAction, .checkSpace)
            }
            return row(line, .inProgress, nil)
        case .paused(let done, let total):
            return row("Paused at \(SetupBytes.percent(done: done, of: total))% of \(SetupBytes.text(total))" + wentBack, .needsAction,
                       .resumeMind)
        case .waitingForWiFi(let done, let total):
            return row("Waiting for Wi-Fi (\(SetupBytes.percent(done: done, of: total))% of \(SetupBytes.text(total)))",
                       .waiting, .allowCellular)
        case .offline(let done, let total):
            return row("Offline. It goes on when this iPhone is back online (\(SetupBytes.percent(done: done, of: total))%).",
                       .waiting, nil)
        case .failed(let failure):
            if failure == .disk, let short = inputs.spaceShortBy {
                return row(SetupMind.failedLine(failure, shortBy: short), .needsAction, .checkSpace)
            }
            return row(SetupMind.failedLine(failure, shortBy: nil), .needsAction, .retryMind)
        case .ready:
            return row("Ready, on this iPhone.", .done, nil)
        }
    }

    static func watchRow(_ inputs: SetupInputs) -> SetupRow {
        func row(_ line: String, _ state: SetupRowState, _ action: SetupAction?) -> SetupRow {
            SetupRow(id: .watch, line: line, state: state, action: action)
        }
        let link = inputs.watch
        if !link.supported { return row("This device can't connect to an Apple Watch.", .notApplicable, nil) }
        if !link.activated { return row("Looking for your Watch...", .waiting, nil) }  // nothing to say hello to yet
        if !link.paired { return row("No Apple Watch is paired with this iPhone.", .needsAction, .pairWatch) }
        if !link.appInstalled {
            return row(SetupWatchInstall.rowLine, .needsAction, .installOnWatch)
        }
        switch inputs.hello {
        case .answered:
            return row("Connected.", .done, nil)
        case .waiting, .idle:  // idle: the first hello goes out on the next tick
            return row("Saying hello to your Watch...", .inProgress, nil)
        case .timedOut, .appMissing:
            return row("Amika is on your Watch but not answering now. Open Amika on your Watch.", .needsAction, .helloAgain)
        }
    }

    /// Public: Settings > Bridge & Pairing shows this row with no Mac paired, so the words have one source.
    public static func macRow(_ mac: SetupMac) -> SetupRow {
        switch mac {
        case .notPaired:
            SetupRow(id: .mac, line: "Not added. Amika works without it.", state: .optional, action: .addMac)
        case .paired(let reachable):
            reachable == false
                ? SetupRow(id: .mac, line: "Added, not answering now. Is your Mac awake?", state: .optional, action: nil)
                : SetupRow(id: .mac, line: "Added.", state: .done, action: nil)
        }
    }

    static func expiryRow(_ expiry: SideloadExpiry.Status, now: Date) -> SetupRow? {
        switch expiry {
        case .unknown:
            return nil
        case .ok(let expiresAt):
            let days = max(1, Int((expiresAt.timeIntervalSince(now) / 86_400).rounded(.down)))
            return SetupRow(id: .expiry, line: days == 1 ? "Works for 1 more day." : "Works for \(days) more days.",
                            state: .done, action: nil)
        case .expiringSoon(let warning):
            return SetupRow(id: .expiry, line: warning, state: .waiting, action: .renewInstall)
        case .expired:
            return SetupRow(id: .expiry, line: "This install has expired.", state: .needsAction, action: .renewInstall)
        }
    }
}

// MARK: - Amika's Watch app: the exact way to install it

/// Amika is not on the Watch yet (docs/briefs/first-run.md, step 4): the exact path, both ways, in one place. The row
/// updates itself: PhoneSetup reads WCSession.isWatchAppInstalled every second, and the hello follows once it is.
public enum SetupWatchInstall {
    public static let line = "Amika is not on your Watch yet."
    /// The two ways, one short paragraph each. TestFlight first (review-56): a TestFlight build is not in the Watch's
    /// App Store Purchased list. DEVICE CHECK: TestFlight's exact words for the Watch install, and that Available Apps
    /// lists a TestFlight build, are not measured on a device here (`deviceCheck`).
    public static let ways = [
        "In TestFlight on your iPhone: open Amika, then install it on your Apple Watch.",
        "Or in the Watch app on your iPhone: My Watch \u{2192} Available Apps \u{2192} Amika \u{2192} Install.",
    ]
    /// What a device has to confirm about `ways` (the report's "not measured" list).
    public static let deviceCheck = "TestFlight's wording for installing on Apple Watch, and Available Apps listing a TestFlight build"
    /// The Setup card's row: the line and both ways.
    public static var rowLine: String { ([line] + ways).joined(separator: " ") }
    /// The button: the iPhone's Watch app. iOS documents no link to a page inside it, so it opens on My Watch; that
    /// it opens at all is not measured on a device here (the scheme is itms-watchs://).
    public static let openWatchApp = "Open the Watch app"
    public static let appURL = "itms-watchs://"
    public static let updates = "This updates by itself once Amika is on your Watch."
}

// MARK: - The Watch's one line

/// What the Watch's Home says while the iPhone's setup is not done.
public enum SetupStage: Sendable, Equatable {
    case finishOnPhone
    case mindDownloading(percent: Int)
    /// `since`: when the iPhone first saw setup done (seconds since 1970); the Watch says "Ready" for a while after.
    case ready(since: TimeInterval)

    /// Where the iPhone stands. `firstRunDone`: the iPhone's first run was finished. The Watch is not a nag (the
    /// lead's decision on review E4): its line shows while the first run is unfinished or her mind downloads, then
    /// "Ready" once (`readySince`). After Later or a stopped download it says nothing (`.ready(since: 0)`: shown for
    /// no time); the iPhone's Setup card carries it.
    public static func of(firstRunDone: Bool, mind: SetupMind, macPaired: Bool, readySince: TimeInterval) -> SetupStage {
        guard firstRunDone else { return .finishOnPhone }
        switch mind {
        case .downloading(let done, let total), .paused(let done, let total), .waitingForWiFi(let done, let total),
             .offline(let done, let total):
            return macPaired ? .ready(since: readySince) : .mindDownloading(percent: SetupBytes.percent(done: done, of: total))
        case .notAsked, .failed:
            return isReady(mind: mind, macPaired: macPaired) ? .ready(since: readySince) : .ready(since: 0)
        case .ready, .unavailable:
            return .ready(since: readySince)
        }
    }
}

extension SetupStage {
    /// Setup is done: her mind is ready (or none is offered), or a Mac is paired. The moment "Ready" starts from.
    public static func isReady(mind: SetupMind, macPaired: Bool) -> Bool {
        if macPaired { return true }
        switch mind {
        case .ready, .unavailable: return true
        default: return false
        }
    }
}

public enum SetupWatchLine {
    /// "Ready" stays on the Watch's Home this long after setup was done, then the line goes.
    public static let readyShownFor: TimeInterval = 3600
    public static let finish = "Finish setup on your iPhone"
    public static let ready = "Ready"

    public static func downloading(_ percent: Int) -> String { "Her mind is downloading on your iPhone: \(percent)%" }

    /// The line, or nil when there is nothing to say.
    public static func text(_ stage: SetupStage?, now: Date) -> String? {
        switch stage {
        case nil: nil
        case .finishOnPhone: finish
        case .mindDownloading(let percent): downloading(percent)
        // since 0: setup is not really done (Later, a stopped download): nothing (review E4).
        case .ready(let since): since > 0 && now.timeIntervalSince1970 - since < readyShownFor ? ready : nil
        }
    }
}

// MARK: - On the wire

/// Setup's WatchConnectivity messages, decoded before WCMessage (like ResilienceWire and PresenceWire), so the
/// WCMessage switches in both apps stay as they are. Property-list types only.
/// - `setup_hello`: iPhone -> Watch with sendMessage and a reply handler; the reply is `setup_hello_ack`.
/// - `setup_status`: iPhone -> Watch inside the application context, under `contextKey`, next to the settings
///   (the context is one dictionary, latest wins: both halves are always sent together).
public enum SetupWire: Sendable, Equatable {
    case hello(id: String, timestamp: TimeInterval)
    case helloAck(id: String, timestamp: TimeInterval)
    case status(SetupStage, timestamp: TimeInterval)

    public static let contextKey = "setup"

    public var type: String {
        switch self {
        case .hello: "setup_hello"
        case .helloAck: "setup_hello_ack"
        case .status: "setup_status"
        }
    }

    public func dictionary() -> [String: Any] {
        var d: [String: Any] = ["type": type, "protocol_version": wcProtocolVersion]
        switch self {
        case .hello(let id, let timestamp), .helloAck(let id, let timestamp):
            d["id"] = id
            d["timestamp"] = timestamp
        case .status(let stage, let timestamp):
            d["timestamp"] = timestamp
            switch stage {
            case .finishOnPhone:
                d["stage"] = "finish"
            case .mindDownloading(let percent):
                d["stage"] = "mind"
                d["percent"] = percent
            case .ready(let since):
                d["stage"] = "ready"
                d["ready_at"] = since
            }
        }
        return d
    }

    public init?(dictionary d: [String: Any]) {
        guard let type = d["type"] as? String else { return nil }
        let timestamp = (d["timestamp"] as? NSNumber)?.doubleValue ?? 0
        switch type {
        case "setup_hello", "setup_hello_ack":
            guard let id = d["id"] as? String, !id.isEmpty else { return nil }
            self = type == "setup_hello" ? .hello(id: id, timestamp: timestamp) : .helloAck(id: id, timestamp: timestamp)
        case "setup_status":
            switch d["stage"] as? String {
            case "finish":
                self = .status(.finishOnPhone, timestamp: timestamp)
            case "mind":
                let percent = (d["percent"] as? NSNumber)?.intValue ?? 0
                self = .status(.mindDownloading(percent: min(100, max(0, percent))), timestamp: timestamp)
            case "ready":
                self = .status(.ready(since: (d["ready_at"] as? NSNumber)?.doubleValue ?? timestamp), timestamp: timestamp)
            default:
                return nil
            }
        default:
            return nil
        }
    }

    /// The status the iPhone put in an application context, if any.
    public static func status(inContext context: [String: Any]) -> SetupWire? {
        (context[contextKey] as? [String: Any]).flatMap(SetupWire.init(dictionary:))
    }

    /// The iPhone's next application context: the one it sent last with `setup` replaced (or the settings half
    /// replaced, keeping `setup`). Never drops the other half.
    public static func context(previous: [String: Any], settings: [String: Any]?, setup: SetupWire?) -> [String: Any] {
        var next = settings ?? previous
        if settings != nil { next[contextKey] = previous[contextKey] }
        if let setup { next[contextKey] = setup.dictionary() }
        return next
    }
}

// MARK: - The Mac's one line

/// "Add my Mac": the one command they paste in the Mac's Terminal (install-amika.sh, docs/briefs/easy-install.md).
/// --mac-brain-only runs only the Mac's setup and ends on its pairing code (Amika is already on this iPhone). Written
/// out in full: install-amika.sh's test (test_the_apps_add_my_mac_line_is_the_scripts_own) looks for this exact line,
/// and its branch flips with the script's AMIKA_BRANCH.
public enum MacSetupCommand {
    public static let line =
        "bash <(curl -fsSL https://raw.githubusercontent.com/Nubi305/Amika-Watch/claude/epic-brown-wgr4lg/install-amika.sh) --mac-brain-only"
}

/// Settings' Mac group, by whether a Mac is paired (an API key is saved; the same test as Settings' own Bridge
/// section). With no Mac it reads as the first run's Mac step does, and nothing in it says Bridge (phone-ship's
/// finding: a person with no Mac met "Bridge & Pairing" on Settings' root). Paired, it keeps its Bridge words.
public enum SettingsMacGroup {
    public static func title(macPaired: Bool) -> String {
        macPaired ? "Bridge & Pairing" : OnboardingText.macTitle
    }

    /// The group screen's first section header.
    public static func sectionHeader(macPaired: Bool) -> String {
        macPaired ? "Bridge" : "Mac (optional)"
    }
}
