import Foundation

// Her mind's download says what it waits for (docs/briefs/first-run.md, step 3). On the person's first install the
// screen read "Downloading her mind: 0% of 2.5 GB" on 5G and never moved: the background session is Wi-Fi only unless
// cellular is allowed, and nothing said so. Here every state the download can be in has one line and, where there is
// something to do, one action: waiting for Wi-Fi (with the cellular offer, its size first), downloading (percent, then
// speed and time left once known), paused (Low Data Mode, Low Power Mode, or stopped), offline, failed (why, and Try
// again), not enough space (how much is needed). Pure functions of their inputs, tested on Linux; the app reads the
// inputs from URLSession, NWPathMonitor and ProcessInfo (AmikaPhone/Services/ModelDownloads.swift). Byte counts are
// Int64 (the Watch's Int is 32 bits, F-build-105).

// MARK: - The network, as the download sees it

/// The network from NWPathMonitor's path. The background session runs on Wi-Fi (or wired) that is neither expensive
/// nor constrained, unless the person allowed cellular for this download (MindDownloadConsent.allowCellular).
public enum MindNetwork: String, Sendable, Equatable, CaseIterable {
    case wifi
    /// Cellular, or a network iOS calls expensive (a personal hotspot).
    case cellular
    /// Low Data Mode (iOS calls the path constrained), on Wi-Fi or cellular.
    case lowData
    case offline

    /// From the path's fields. A path that is satisfied only over cellular is cellular even when iOS does not call it
    /// expensive (5G on a plan with more data): the Wi-Fi-only session cannot use it, so the download waits for Wi-Fi.
    public static func of(satisfied: Bool, wifi: Bool, wired: Bool, cellular: Bool, expensive: Bool,
                          constrained: Bool) -> MindNetwork {
        guard satisfied else { return .offline }
        if constrained { return .lowData }
        if expensive { return .cellular }
        if wifi || wired { return .wifi }
        return cellular ? .cellular : .wifi
    }

    /// The gate's view (MindDownloadGate): only Wi-Fi goes without the cellular consent.
    public var kind: NetworkKind {
        switch self {
        case .wifi: .wifi
        case .cellular, .lowData: .cellular
        case .offline: .offline
        }
    }
}

// MARK: - Speed and time left

/// The download's speed over the last `window` seconds, from the progress callbacks' byte counts and a monotonic clock
/// (the app passes ProcessInfo.systemUptime; tests pass made-up seconds, never the real date). Known once `minimumSpan`
/// seconds of progress were seen; a count that goes down (a restart) starts over.
public struct MindSpeed: Sendable, Equatable {
    public static let window: TimeInterval = 20
    public static let minimumSpan: TimeInterval = 3
    /// No new bytes for this long while it runs: stalled.
    public static let stallAfter: TimeInterval = 20

    public struct Sample: Sendable, Equatable {
        public var at: TimeInterval
        public var bytes: Int64
        public init(at: TimeInterval, bytes: Int64) {
            self.at = at
            self.bytes = bytes
        }
    }

    public private(set) var samples: [Sample] = []
    /// When the byte count last moved (or the download last started).
    public private(set) var lastMoveAt: TimeInterval?

    public init() {}

    public mutating func add(bytes: Int64, at now: TimeInterval) {
        if let last = samples.last, bytes < last.bytes { samples.removeAll() }
        if samples.last?.bytes != bytes { lastMoveAt = now }
        samples.append(Sample(at: now, bytes: bytes))
        samples.removeAll { now - $0.at > Self.window }
        if samples.isEmpty { samples.append(Sample(at: now, bytes: bytes)) }
    }

    /// The download (re)started now: nothing measured yet, and not stalled until `stallAfter` passes.
    public mutating func started(at now: TimeInterval) {
        samples.removeAll()
        lastMoveAt = now
    }

    public mutating func reset() {
        samples.removeAll()
        lastMoveAt = nil
    }

    /// Bytes per second, or nil until known.
    public var bytesPerSecond: Double? {
        guard let first = samples.first, let last = samples.last else { return nil }
        let span = last.at - first.at
        guard span >= Self.minimumSpan, last.bytes > first.bytes else { return nil }
        return Double(last.bytes - first.bytes) / span
    }

    /// Whole seconds left at this speed, or nil until the speed is known.
    public func secondsLeft(done: Int64, total: Int64) -> Int? {
        guard let speed = bytesPerSecond, speed > 0, total > done else { return nil }
        return Int((Double(total - done) / speed).rounded(.up))
    }

    /// No bytes for `stallAfter` seconds at `now`.
    public func stalled(at now: TimeInterval) -> Bool {
        guard let lastMoveAt else { return false }
        return now - lastMoveAt >= Self.stallAfter
    }
}

// MARK: - The state

public enum MindPause: Sendable, Equatable {
    /// Low Data Mode is on: the Wi-Fi-only session does not use a constrained network.
    case lowDataMode
    /// Low Power Mode is on and nothing has come for a while: iOS may be holding the transfer.
    case lowPowerMode
    /// Stopped by their Pause (or by iOS cancelling it): Resume.
    case stopped
    /// First-run step 8 (the Fable first-day QA: "0% of 2.5 GB" with Resume and no reason): the transfer ended before it
    /// finished and nobody paused it. The connection dropped: it goes on when the connection is back, or Resume.
    case connectionLost
    /// Cut off for another reason: URLSession's error code (NSURLErrorDomain), nil when it gave none. Resume.
    case cutOff(code: Int?)

    /// How a transfer that ended early is read. `code`: the NSURLErrorDomain code of its error (nil: not a URL error);
    /// `pausedByPerson`: their Pause came first. Cancelled (-999) is a pause: Pause and iOS both cancel.
    public static func ended(urlErrorCode code: Int?, pausedByPerson: Bool) -> MindPause {
        if pausedByPerson || code == -999 { return .stopped }
        if let code, connectionCodes.contains(code) { return .connectionLost }
        return .cutOff(code: code)
    }

    /// Timed out, can't find or reach the host, connection lost, DNS, not connected, roaming off, data not allowed.
    static let connectionCodes: Set<Int> = [-1001, -1003, -1004, -1005, -1006, -1009, -1018, -1020]
}

public enum MindDownloadState: Sendable, Equatable {
    /// This build offers no mind file: she answers as Lite.
    case notOffered
    /// Not asked yet: size and licence first, nothing requested before the tap (D-290).
    case ask(bytes: Int64, licence: String)
    /// Chosen, on cellular (or a hotspot) without permission for it: the cellular offer.
    case waitingForWiFi(done: Int64, total: Int64)
    /// `stalled`: no bytes for a while although it runs.
    case downloading(done: Int64, total: Int64, bytesPerSecond: Double?, secondsLeft: Int?, stalled: Bool)
    case paused(done: Int64, total: Int64, why: MindPause)
    case offline(done: Int64, total: Int64)
    /// Not enough free space: `needed` in all (file and margin), `shortBy` to free.
    case noSpace(needed: Int64, shortBy: Int64)
    case failed(ModelFetchFailure)
    case ready

    /// Where it stands. `spaceShortBy`: MindSpace.shortBy for what is still to come (nil: it fits, or not known).
    /// `inVoicePart`: her voice's part of the run, whose files report their bytes only when whole, so a quiet spell
    /// there is never shown as a stall (nor as Low Power Mode's pause) (review-56 MUST 1).
    public static func of(gate: MindDownloadGate, network: MindNetwork, lowPower: Bool, ready: Bool, running: Bool,
                          done: Int64?, total: Int64, failed: ModelFetchFailure?, spaceShortBy: Int64?,
                          speed: MindSpeed, now: TimeInterval, cut: MindPause? = nil,
                          inVoicePart: Bool = false) -> MindDownloadState {
        if ready { return .ready }
        let soFar = done ?? 0
        let needed = max(0, total - soFar) + MindSpace.margin
        if let failed {
            if failed == .disk, let short = spaceShortBy { return .noSpace(needed: needed, shortBy: short) }
            return .failed(failed)
        }
        switch gate {
        case .notChosen:
            return .notOffered
        case .ask(let bytes, let licence):
            if let short = spaceShortBy { return .noSpace(needed: Int64(bytes) + MindSpace.margin, shortBy: short) }
            return .ask(bytes: Int64(bytes), licence: licence)
        case .offline:
            return .offline(done: soFar, total: total)
        case .waitForWiFi:
            return network == .lowData ? .paused(done: soFar, total: total, why: .lowDataMode)
                : .waitingForWiFi(done: soFar, total: total)
        case .go:
            if let short = spaceShortBy { return .noSpace(needed: needed, shortBy: short) }
            guard running else { return .paused(done: soFar, total: total, why: cut ?? .stopped) }
            let quiet = speed.stalled(at: now)
            let stalled = MindVoicePhase.stalled(inVoicePart: inVoicePart, speedStalled: quiet)
            if lowPower, stalled { return .paused(done: soFar, total: total, why: .lowPowerMode) }
            return .downloading(done: soFar, total: total, bytesPerSecond: quiet ? nil : speed.bytesPerSecond,
                                secondsLeft: quiet ? nil : speed.secondsLeft(done: soFar, total: total), stalled: stalled)
        }
    }

    /// The one thing to do here, if any.
    public var action: MindDownloadAction? {
        switch self {
        case .notOffered, .ready, .offline: nil
        case .ask: .download
        case .waitingForWiFi: .useCellular
        case .downloading: .pause
        case .paused(_, _, let why):
            switch why {
            case .lowDataMode: .downloadAnyway
            case .lowPowerMode: nil  // iOS holds it; it goes on by itself (the line says when)
            case .stopped, .connectionLost, .cutOff: .resume
            }
        case .noSpace: .checkSpace
        case .failed: .retry
        }
    }

    /// Still on its way (not ready, not refused for good, not unoffered): Home keeps showing it.
    public var showsOnHome: Bool {
        switch self {
        case .notOffered, .ready: false
        default: true
        }
    }
}

public enum MindDownloadAction: String, Sendable, Equatable {
    case download, useCellular, downloadAnyway, pause, resume, retry, checkSpace
}

// MARK: - Words

public enum MindDownloadStateText {
    /// The state's line. `restart`: the percentage went back while it downloads, and why (said with it, bar-fix).
    public static func line(_ state: MindDownloadState, restart: ModelRestart? = nil) -> String {
        guard case .downloading = state, let restart else { return line(of: state) }
        return line(of: state) + ". " + MindDownloadText.startedOver(restart)
    }

    private static func line(of state: MindDownloadState) -> String {
        switch state {
        case .notOffered:
            return MindDownloadText.notChosen
        case .ask(let bytes, _):
            return "Her mind (\(SetupBytes.text(bytes))) is ready to download. Until then she answers as \"lite\"."
        case .waitingForWiFi(let done, let total):
            return "Waiting for Wi-Fi. This iPhone is on cellular, and her mind (\(SetupBytes.text(total))) downloads over Wi-Fi unless you allow cellular."
                + soFar(done, total)
        case .downloading(let done, let total, _, _, _):
            return "Downloading her mind: \(SetupBytes.percent(done: done, of: total))% of \(SetupBytes.text(total))"
        case .paused(let done, let total, let why):
            switch why {
            case .lowDataMode:
                return "Paused: Low Data Mode is on, so her mind (\(SetupBytes.text(total))) waits. Turn it off in Settings, or download anyway."
                    + soFar(done, total)
            case .lowPowerMode:
                return "Paused: Low Power Mode is on and nothing has come in for a while. iOS can hold downloads then: it goes on when Low Power Mode is off or this iPhone charges."
                    + soFar(done, total)
            case .stopped:
                return "Paused at \(SetupBytes.percent(done: done, of: total))% of \(SetupBytes.text(total))."
            case .connectionLost:
                return "Stopped at \(SetupBytes.percent(done: done, of: total))% of \(SetupBytes.text(total)): the connection dropped. It goes on when this iPhone is back online, or tap Resume."
            case .cutOff(let code):
                return "Stopped at \(SetupBytes.percent(done: done, of: total))% of \(SetupBytes.text(total)): the download was cut off"
                    + (code.map { " (error \($0))" } ?? "") + ". Tap Resume to try again."
            }
        case .offline(let done, let total):
            return "Offline. Her mind downloads when this iPhone is back online." + soFar(done, total)
        case .noSpace(let needed, let shortBy):
            return "Not enough space. Her mind needs \(SetupBytes.text(needed)) free. Free \(SetupBytes.text(shortBy)) on this iPhone, then tap Check again."
        case .failed(let failure):
            return SetupMind.failedLine(failure, shortBy: nil)
        case .ready:
            return MindDownloadText.ready
        }
    }

    /// The second line while it downloads: speed and time left once known, or that nothing has come for a while; none
    /// while the speed is not known yet.
    public static func detail(_ state: MindDownloadState) -> String? {
        guard case .downloading(_, _, let speed, let left, let stalled) = state else { return nil }
        if stalled { return "Nothing has come in for a while. It goes on by itself when the connection allows." }
        // Nothing until the speed is known (the brief: "speed and time left once known"); a row of its own at the
        // largest size moved the card under the bar (probe run 50578625704).
        guard let speed else { return nil }
        let rate = "\(SetupBytes.text(Int64(speed.rounded())))/s"
        return left.map { "\(rate), \(timeLeft($0))" } ?? rate
    }

    /// "about 8 min left", "about 1 h 5 min left", "less than a minute left".
    public static func timeLeft(_ seconds: Int) -> String {
        if seconds < 60 { return "less than a minute left" }
        let minutes = (seconds + 59) / 60
        if minutes < 60 { return "about \(minutes) min left" }
        let hours = minutes / 60, rest = minutes % 60
        return rest == 0 ? "about \(hours) h left" : "about \(hours) h \(rest) min left"
    }

    /// The action's button. The cellular offer says the size first (it is never automatic).
    public static func button(_ action: MindDownloadAction, total: Int64) -> String {
        switch action {
        case .download: "Download (\(SetupBytes.text(total)))"
        case .useCellular: "Download on cellular (\(SetupBytes.text(total)))"
        case .downloadAnyway: "Download anyway (\(SetupBytes.text(total)))"
        case .pause: "Pause"
        case .resume: "Resume"
        case .retry: SetupAction.retryMind.title
        case .checkSpace: SetupAction.checkSpace.title
        }
    }

    /// The question before cellular (or Low Data Mode) is used: the size first, this download only.
    public static func cellularQuestion(total: Int64) -> String { "Download \(SetupBytes.text(total)) on cellular?" }
    public static let cellularMessage =
        "Only for this download of her mind. Your carrier may charge for the data. On Wi-Fi it goes on as before."
    public static func lowDataQuestion(total: Int64) -> String { "Download \(SetupBytes.text(total)) with Low Data Mode on?" }
    public static let lowDataMessage = "Only for this download of her mind. Low Data Mode stays on for everything else."

    private static func soFar(_ done: Int64, _ total: Int64) -> String {
        done > 0 ? " \(SetupBytes.percent(done: done, of: total))% so far." : ""
    }
}

/// Her voice comes first in her mind's download (ipa-room): what the run does when that part ends, and whether the
/// screen may call it stalled. Lead merge 51d2b28 into first-run.
public enum MindVoicePhase {
    public enum Next: Sendable, Equatable { case stop, startAgain }

    /// Her voice's part was paused. "Download on cellular" pauses a Wi-Fi-only run to start it again on the cellular
    /// session: then it starts again; a pause of theirs stops it.
    public static func afterPause(restartForCellular: Bool) -> Next { restartForCellular ? .startAgain : .stop }

    /// Her voice's files report their bytes only once each file is whole, so no bytes for a while is no sign of a stall
    /// during her voice's part: only her mind's part, which reports as it comes, can be called stalled.
    public static func stalled(inVoicePart: Bool, speedStalled: Bool) -> Bool { !inVoicePart && speedStalled }
}
