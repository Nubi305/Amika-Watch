import Foundation

// The Watch mic's watchdog (watch-real, docs/COMPANION_NEXT.md problem 3). The engine tap has never run on a real
// Watch, and a report we could not read says it can deliver silence there (not verified). So the Watch checks every
// turn: no buffer within 1 s of the start, or only all-zero buffers 1.5 s after it, and the turn stops with plain words
// and a way to type. The first real buffer is also what makes the start haptic and "Listening" show: never before the
// mic is live. Pure and clock-driven; the Watch feeds it from the tap and checks it on its tick.

public enum MicFault: String, Sendable, Equatable, CaseIterable {
    /// No buffer came from the tap within `MicWatchdog.firstBufferDeadline` of the engine's start.
    case noBuffers = "no_buffers"
    /// Buffers came, but every sample was zero for `MicWatchdog.silentLimit`, and the mic never proved live.
    case allZero = "all_zero"
    /// The session or engine would not start (an error before any buffer).
    case startFailed = "start_failed"
    /// The session and engine did not start within `MicWatchdog.startTimeout` of the tap.
    case startTimedOut = "start_timed_out"

    /// The words on the Watch. Plain, and the same for every cause: the cause goes to the Lab.
    public static let message = "I can't hear the microphone"
    /// The second line, under the message: typing works.
    public static let offer = "You can type instead"
}

/// The watchdog's clock starts when the engine's start has returned, never at the tap: the session's activation and
/// the engine's start (seconds on a first activation, by one developer's report; not measured here) have their own
/// longer bound, `startTimeout`, with "Starting the mic..." on screen.
public struct MicWatchdog: Sendable, Equatable {
    /// Talk's line while the mic is starting: "Listening..." waits for the first real buffer.
    public static let startingLabel = "Starting the mic..."
    // The constants, in one place, for the Device day to set (the Lab shows "First buffer after N ms").
    /// From the engine's start to the first buffer.
    public static let firstBufferDeadline: TimeInterval = 1.0
    /// All-zero buffers this long before the mic proved live: a fault.
    public static let silentLimit: TimeInterval = 1.5
    /// After the mic proved live, no buffer at all this long: the tap stopped. The turn ends with what was heard.
    public static let stalledLimit: TimeInterval = 1.5
    /// From the tap to the engine's start (session activation included): the person is told, not left on a frozen
    /// button.
    public static let startTimeout: TimeInterval = 15
    /// When the app asks for a verdict after the engine's start, besides each buffer and its 0.5 s tick: past the
    /// first-buffer deadline (no buffer at all) and past the silent limit (zeros, then nothing: Round 37-2).
    public static let checkAfter: [TimeInterval] = [firstBufferDeadline + 0.05, silentLimit + 0.05]

    public enum Verdict: Sendable, Equatable {
        /// Waiting for the first buffer, still in time.
        case waiting
        /// The mic is live: real samples came.
        case live
        /// The mic was live, then the buffers stopped: end the turn with what was heard (not a fault for the person).
        case stalled
        case fault(MicFault)
    }

    public let startedAt: TimeInterval
    /// When the first buffer came (any buffer), nil before.
    public private(set) var firstBufferAt: TimeInterval?
    /// When the first buffer with a non-zero sample came: the mic is live from then on.
    public private(set) var liveAt: TimeInterval?
    /// The last buffer of any kind.
    public private(set) var lastBufferAt: TimeInterval?
    public private(set) var fault: MicFault?
    public private(set) var stalled = false

    /// `startedAt`: when the engine's start returned.
    public init(startedAt: TimeInterval) {
        self.startedAt = startedAt
    }

    /// Whether a mic start that began at `tappedAt` and has not reached the engine's start is over its bound.
    public static func startTimedOut(tappedAt: TimeInterval, now: TimeInterval) -> Bool {
        now - tappedAt >= startTimeout
    }

    /// From the engine's start to the first buffer, in ms; nil before it.
    public var firstBufferMs: Int? { firstBufferAt.map { max(0, Int((($0 - startedAt) * 1000).rounded())) } }

    /// One buffer from the tap at `at`. `peak`: its largest absolute sample (0: all zero). Returns true the first
    /// time the mic proves live (the caller plays the start haptic and shows "Listening").
    @discardableResult
    public mutating func buffer(peak: Int32, at: TimeInterval) -> Bool {
        guard fault == nil, !stalled else { return false }
        if firstBufferAt == nil { firstBufferAt = at }
        lastBufferAt = at
        if peak != 0 {
            if liveAt == nil {
                liveAt = at
                return true
            }
            return false
        }
        _ = check(at: at)
        return false
    }

    /// The session or the engine would not start.
    public mutating func startFailed() {
        if fault == nil { fault = .startFailed }
    }

    /// Called on every buffer and on the Watch's tick. Once a fault (or a stall) is found it stays.
    public mutating func check(at now: TimeInterval) -> Verdict {
        if let fault { return .fault(fault) }
        if stalled { return .stalled }
        guard let lastBufferAt else {
            if now - startedAt >= Self.firstBufferDeadline {
                fault = .noBuffers
                return .fault(.noBuffers)
            }
            return .waiting
        }
        if liveAt != nil {
            // Once live, zeros are silence (the end of speech, handled by VoiceActivity), never a fault. Only buffers
            // that stop altogether end the turn here.
            if now - lastBufferAt >= Self.stalledLimit {
                stalled = true
                return .stalled
            }
            return .live
        }
        // Not live yet, so every buffer so far was all zero: nothing reaches the tap. The clock is the engine's start
        // (Round 34: one zero buffer and then nothing faulted at 1.75 s when it ran from that buffer). Buffers still
        // coming: all_zero; a few, then none: no_buffers. A Watch mic in a quiet room still reads a little noise (not
        // measured on a Watch).
        if now - startedAt >= Self.silentLimit {
            let cause: MicFault = now - lastBufferAt < Self.firstBufferDeadline / 2 ? .allZero : .noBuffers
            fault = cause
            return .fault(cause)
        }
        return .waiting
    }

    public var isLive: Bool { liveAt != nil && fault == nil }
}

/// The second capture path: `AVAudioRecorder` to a file that is deleted when the turn ends. Built, and off.
/// PRIVACY.md promises voice audio is never written to disk; this path changes that promise, so it stays off until
/// the real Watch proves the tap silent and the person says yes to the changed wording (docs/COMPANION_NEXT.md,
/// the person's decision 5). Nothing turns it on at run time.
public enum MicFileFallback {
    public static let enabled = false

    /// Whether a turn whose tap failed with `fault` may retry through the file path.
    public static func mayRetry(after fault: MicFault, enabled: Bool = MicFileFallback.enabled) -> Bool {
        guard enabled else { return false }
        return fault == .noBuffers || fault == .allZero
    }
}

/// The file path's reader (watch-real, MicFileFallback): AVAudioRecorder writes a WAV file as it records; the Watch
/// reads what is new every 0.1 s and gets 16 kHz mono PCM16 to send and to give the watchdog. The header is parsed
/// as it grows (it can arrive in pieces); the data chunk's size is not trusted while recording (it is written at
/// the end), so everything after its header is sound. Pure: tested on Linux; the file itself never leaves the Watch
/// and is deleted when the turn ends.
public struct WavStreamReader: Sendable, Equatable {
    public enum Failure: Error, Sendable, Equatable {
        /// Not a RIFF/WAVE file.
        case notWave
        /// Not 16 kHz mono 16-bit integer PCM.
        case wrongFormat
    }

    public let sampleRate: Int
    /// Bytes of the file read so far.
    public private(set) var offset = 0
    /// Where the sound begins, once the data chunk's header was read.
    public private(set) var dataStart: Int?
    private var header = Data()
    private var formatChecked = false
    /// An odd byte left from the last read (a sample split between two reads).
    private var carry = Data()

    public init(sampleRate: Int = AudioFormat.uploadSampleRate) {
        self.sampleRate = sampleRate
    }

    /// `bytes`: what is new in the file since the last call (the file grows; nothing is ever rewritten before the
    /// data). Returns the new PCM16, always an even number of bytes.
    public mutating func feed(_ bytes: Data) throws -> Data {
        offset += bytes.count
        guard dataStart == nil else { return evenBytes(carry + bytes) }
        header.append(bytes)
        guard header.count >= 12 else { return Data() }
        let h = [UInt8](header)
        guard h[0..<4] == [0x52, 0x49, 0x46, 0x46], h[8..<12] == [0x57, 0x41, 0x56, 0x45] else { throw Failure.notWave }
        var at = 12
        while at + 8 <= h.count {
            let id = String(decoding: h[at..<at + 4], as: UTF8.self)
            let size = Int(UInt32(h[at + 4]) | UInt32(h[at + 5]) << 8 | UInt32(h[at + 6]) << 16 | UInt32(h[at + 7]) << 24)
            let body = at + 8
            if id == "data" {
                guard formatChecked else { throw Failure.wrongFormat }
                dataStart = body
                let sound = header.count > body ? Data(h[body...]) : Data()
                header = Data()
                return evenBytes(sound)
            }
            guard body + size <= h.count else { return Data() }  // this chunk is not all here yet
            if id == "fmt " {
                guard size >= 16 else { throw Failure.wrongFormat }
                let f = Array(h[body..<body + 16])
                let format = Int(f[0]) | Int(f[1]) << 8
                let channels = Int(f[2]) | Int(f[3]) << 8
                let rate = Int(f[4]) | Int(f[5]) << 8 | Int(f[6]) << 16 | Int(f[7]) << 24
                let bits = Int(f[14]) | Int(f[15]) << 8
                guard format == 1, channels == 1, rate == sampleRate, bits == 16 else { throw Failure.wrongFormat }
                formatChecked = true
            }
            at = body + size + (size % 2)  // chunks are padded to an even size
        }
        return Data()
    }

    private mutating func evenBytes(_ bytes: Data) -> Data {
        let usable = bytes.count - bytes.count % 2
        carry = bytes.count % 2 == 1 ? Data(bytes.suffix(1)) : Data()
        return Data(bytes.prefix(usable))
    }

    /// The largest absolute sample of little-endian PCM16 (0: all zero), for the watchdog.
    public static func peak(_ pcm: Data) -> Int32 {
        var peak: Int32 = 0
        for s in PCM16.samples(pcm) { peak = max(peak, abs(Int32(s))) }
        return peak
    }

    /// A WAV header for 16 kHz mono PCM16 (the tests build files with it; AVAudioRecorder writes its own).
    public static func header(sampleRate: Int = AudioFormat.uploadSampleRate, extraChunk: Data? = nil) -> Data {
        func le32(_ v: Int) -> [UInt8] { [UInt8(v & 0xFF), UInt8(v >> 8 & 0xFF), UInt8(v >> 16 & 0xFF), UInt8(v >> 24 & 0xFF)] }
        var d = Data("RIFF".utf8) + Data(le32(0)) + Data("WAVE".utf8)
        d += Data("fmt ".utf8) + Data(le32(16)) + Data([1, 0, 1, 0]) + Data(le32(sampleRate)) + Data(le32(sampleRate * 2))
        d += Data([2, 0, 16, 0])
        if let extraChunk { d += Data("LIST".utf8) + Data(le32(extraChunk.count)) + extraChunk + (extraChunk.count % 2 == 1 ? Data([0]) : Data()) }
        d += Data("data".utf8) + Data(le32(0))
        return d
    }
}

/// The Lab's lines for the Watch audio path (docs/LAB.md, the device script): what the person reads out on their
/// Watch. Each line ends in a number or "none"; nothing here is a claim about a Watch until it ran there.
public struct WatchAudioTally: Sendable, Equatable {
    /// Mic faults this launch, by cause.
    public private(set) var faults: [MicFault: Int] = [:]
    /// Tap to live mic, per turn, in ms (the first-turn time is the first of them).
    public private(set) var micStartMs: [Int] = []
    /// From the engine's start to the first buffer, per turn, in ms.
    public private(set) var firstBufferMs: [Int] = []
    /// Turns whose buffers stopped after the mic was live (ended with what was heard).
    public private(set) var stalls = 0
    /// The first session activation after launch (the warm cycle's, or the first turn's), in ms.
    public private(set) var firstActivationMs: Int?
    public private(set) var activations = 0
    public private(set) var deactivations = 0
    /// Turns ended this launch.
    public private(set) var turnsEnded = 0
    /// Turns whose sound came through the tap, and through the file path (MicFileFallback; OFF unless a build turns
    /// it on, so the file count stays 0 in a normal build).
    public private(set) var tapTurns = 0
    public private(set) var fileTurns = 0

    public init() {}

    /// A turn's mic proved live through `file` (true) or the tap (false).
    public mutating func micPath(file: Bool) { if file { fileTurns += 1 } else { tapTurns += 1 } }

    public mutating func fault(_ fault: MicFault) { faults[fault, default: 0] += 1 }

    public mutating func micStarted(afterMs ms: Int) { micStartMs.append(max(0, ms)) }

    public mutating func firstBuffer(afterMs ms: Int) { firstBufferMs.append(max(0, ms)) }

    public mutating func stalled() { stalls += 1 }

    public mutating func activation(ms: Int) { if firstActivationMs == nil { firstActivationMs = max(0, ms) } }

    public mutating func session(activations: Int, deactivations: Int, turnsEnded: Int) {
        self.activations = activations
        self.deactivations = deactivations
        self.turnsEnded = turnsEnded
    }

    public var lines: [String] {
        let faultText = MicFault.allCases.compactMap { f in faults[f].map { "\(f.rawValue) \($0)" } }.joined(separator: ", ")
        let fileState = MicFileFallback.enabled ? "on" : "off"
        var out = ["Mic path: tap \(tapTurns), file \(fileTurns) (file path \(fileState))"]
        out.append("Mic faults: " + (faultText.isEmpty ? "none" : faultText))
        out.append("First turn, tap to live mic: " + (micStartMs.first.map { "\($0) ms" } ?? "not measured"))
        if micStartMs.count > 1, let last = micStartMs.last { out.append("Last turn, tap to live mic: \(last) ms") }
        out.append("First activation: " + (firstActivationMs.map { "\($0) ms" } ?? "not measured"))
        out.append("First buffer after: " + (firstBufferMs.last.map { "\($0) ms" } ?? "not measured"))
        out.append("Mic stopped after live: \(stalls)")
        out.append("Session: \(activations) on, \(deactivations) off, \(turnsEnded) turns ended")
        return out
    }
}
