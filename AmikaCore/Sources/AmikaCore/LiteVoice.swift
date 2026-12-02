// Lite Amika's own voice (docs/LITE.md, docs/REUSE.md section 1 item 2): Kokoro on the iPhone's Neural Engine through
// FluidAudio, its model files from the Bridge (bridge/model_files.py), lip-sync from Kokoro's phoneme durations, and
// barge-in from Silero VAD on the iPhone mic. This file is the part that can be decided and tested without a device:
// what to download and where, how wide her mouth is at each moment, when to stop her, and when to stop trusting Kokoro.
import Foundation

// MARK: - model files from the Bridge

/// One pinned file: GET /models/manifest lists them, GET /models/files/{sha256} serves one.
public struct LiteModelFile: Codable, Sendable, Equatable {
    public var group: String
    /// Where FluidAudio looks for it, relative to the models folder handed to it.
    public var local: String
    public var size: Int
    public var sha256: String
    public var repo: String
    public var revision: String
    public var path: String
    /// The Bridge has it already (otherwise it fetches it from Hugging Face first).
    public var ready: Bool

    public init(group: String, local: String, size: Int, sha256: String, repo: String, revision: String, path: String, ready: Bool) {
        self.group = group
        self.local = local
        self.size = size
        self.sha256 = sha256
        self.repo = repo
        self.revision = revision
        self.path = path
        self.ready = ready
    }
}

public struct LiteModelManifest: Codable, Sendable, Equatable {
    public var files: [LiteModelFile]
    public var totalBytes: Int
    public var readyBytes: Int

    enum CodingKeys: String, CodingKey {
        case files
        case totalBytes = "total_bytes"
        case readyBytes = "ready_bytes"
    }

    public init(files: [LiteModelFile], totalBytes: Int, readyBytes: Int) {
        self.files = files
        self.totalBytes = totalBytes
        self.readyBytes = readyBytes
    }
}

public enum LiteModelGroup {
    /// Kokoro's CoreML chain, its G2P and its English lexicon: everything her voice needs.
    public static let voice: Set<String> = ["kokoro_ane", "kokoro_g2p", "kokoro_lexicon"]
    public static let vad: Set<String> = ["silero_vad"]
}

/// What the iPhone still has to download, given what is on disk. A file counts as there only when its size matches
/// and its SHA-256 was checked when it was written (`verified`): a cut download or a changed pin is fetched again.
public struct LiteModelPlan: Sendable, Equatable {
    public var missing: [LiteModelFile]
    public var bytes: Int { missing.reduce(0) { $0 + $1.size } }
    public var isComplete: Bool { missing.isEmpty }

    /// `verified`: local path -> the SHA-256 recorded when that file was checked and written.
    public init(manifest: LiteModelManifest, groups: Set<String>, verified: [String: String]) {
        missing = manifest.files.filter { groups.contains($0.group) && verified[$0.local] != $0.sha256 }
    }

    /// A manifest path that would leave the models folder (absolute, "..", empty parts) is never written.
    public static func isSafe(_ local: String) -> Bool {
        let parts = local.split(separator: "/", omittingEmptySubsequences: false)
        return !local.hasPrefix("/") && !parts.isEmpty && !parts.contains { $0.isEmpty || $0 == "." || $0 == ".." }
    }
}

// MARK: - lip-sync

/// Her mouth while she speaks: one openness (0 closed ... 1 wide) per 25 ms, from Kokoro's predicted duration of each
/// phoneme token (KokoroAneSynthesisResult.predictedDurations, in 600-sample frames at 24 kHz = 25 ms). Vowels open
/// wide, lips-together consonants (p b m) close, other consonants half open, pauses and punctuation close.
public struct LipSync: Sendable, Equatable {
    public static let frameSeconds = 0.025
    /// 0...10 per frame (compact on the wire: the Watch gets it with the reply).
    public var frames: [UInt8]

    public init(frames: [UInt8]) { self.frames = frames.map { min($0, 10) } }

    /// `tokens`: each input token's phoneme symbol ("" for padding or unknown ids). `durations`: frames per token.
    /// `audioSeconds`: the audio's real length; the timeline is stretched to it (durations are predictions).
    public init(tokens: [String], durations: [Int], audioSeconds: Double? = nil) {
        var raw: [UInt8] = []
        for (i, count) in durations.enumerated() where count > 0 {
            let level = UInt8((Self.openness(of: i < tokens.count ? tokens[i] : "") * 10).rounded())
            raw.append(contentsOf: repeatElement(level, count: count))
        }
        if let audioSeconds, audioSeconds > 0, !raw.isEmpty {
            let target = max(1, Int((audioSeconds / Self.frameSeconds).rounded()))
            raw = (0..<target).map { raw[min(raw.count - 1, $0 * raw.count / target)] }
        }
        frames = raw
    }

    public var duration: TimeInterval { Double(frames.count) * Self.frameSeconds }

    /// How open her mouth is `elapsed` seconds into the audio; nil before it starts or once it is over.
    public func openness(at elapsed: TimeInterval) -> Double? {
        guard elapsed >= 0 else { return nil }
        let index = Int(elapsed / Self.frameSeconds)
        guard index < frames.count else { return nil }
        return Double(frames[index]) / 10
    }

    static let vowels = Set("aeiouyæɑɒɔəɛɜɪʊʌøœɐɚɝᵻɨʉɯɤAIOWYQ")
    static let lipsClosed = Set("pbm")

    /// Openness for one Kokoro phoneme symbol (Misaki's set: IPA, with capitals for diphthongs).
    public static func openness(of symbol: String) -> Double {
        guard let first = symbol.first else { return 0 }
        if vowels.contains(first) { return 1 }
        if lipsClosed.contains(first) { return 0 }
        if first.isLetter { return 0.4 }
        return 0  // space, punctuation, stress marks: a pause
    }
}

// MARK: - barge-in

/// Stops her the moment you speak (Silero VAD on the iPhone mic, docs/LITE.md). She speaks on the Watch; the iPhone
/// listens from when the reply leaves until it should have ended. The first `grace` seconds are ignored (the Watch
/// has not started playing yet). Not measured: whether the iPhone mic hears the Watch's own speaker as speech.
public struct BargeInGate: Sendable, Equatable {
    public var grace: TimeInterval
    public var tail: TimeInterval
    public private(set) var id: String?
    private var from: TimeInterval = 0
    private var until: TimeInterval = 0

    public init(grace: TimeInterval = 0.4, tail: TimeInterval = 1.0) {
        self.grace = grace
        self.tail = tail
    }

    public var isListening: Bool { id != nil }

    /// A reply with `seconds` of audio went to the Watch at `now`.
    public mutating func replySent(id: String, seconds: TimeInterval, now: TimeInterval) {
        guard seconds > 0 else { return }
        self.id = id
        from = now + grace
        until = now + seconds + tail
    }

    /// The reply ended, was stopped, or a new turn began.
    public mutating func reset() { id = nil }

    /// Speech started at `now`: the id of the reply to stop, or nil.
    public mutating func speechStarted(now: TimeInterval) -> String? {
        guard let current = id else { return nil }
        if now > until { id = nil; return nil }
        guard now >= from else { return nil }
        id = nil
        return current
    }

    /// Whether the mic is still needed (false once the reply should be over).
    public mutating func stillNeeded(now: TimeInterval) -> Bool {
        if id != nil, now > until { id = nil }
        return id != nil
    }
}

// MARK: - crash guard

/// FluidAudio warns that on iOS 26.4 and later Kokoro "can intermittently crash synthesis in libBNNS" (no OS version
/// or routing shown safe for long sessions). A crash there kills the app, so the guard marks each synthesis and, if
/// the app starts again with a mark still set, Kokoro is switched off and she speaks with the system voice until the
/// user turns her voice back on in Settings.
public struct LiteVoiceGuard: Codable, Sendable, Equatable {
    public private(set) var inProgress = false
    public private(set) var crashes = 0
    public private(set) var disabled = false

    public init() {}

    /// At launch: a mark left over means the last synthesis never finished.
    public mutating func launched() {
        if inProgress {
            crashes += 1
            disabled = true
            inProgress = false
        }
    }

    /// Before a synthesis. False: don't use Kokoro.
    public mutating func begin() -> Bool {
        guard !disabled else { return false }
        inProgress = true
        return true
    }

    public mutating func end() { inProgress = false }

    /// Settings > Lite Amika > "Use her voice again".
    public mutating func reenable() {
        disabled = false
        inProgress = false
    }
}
