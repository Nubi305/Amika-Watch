import Foundation

// MARK: - Her eyes on the iPhone: who looks, and what she says when she cannot (docs/briefs/phone-look.md step 5)

/// Why her eyes on this iPhone cannot look, each with the plain line the app shows or she says. Never a trap: every
/// failure on the way to a look (no mind, no eyes, too little memory, a picture that will not open, an engine error)
/// ends here, as one of these.
public enum LookTrouble: Error, Sendable, Equatable {
    /// Look is off in Settings.
    case lookOff
    /// Her mind is not downloaded on this iPhone (her eyes come with it).
    case noMind
    /// Her eyes are on their way: bytes done of total.
    case eyesDownloading(done: Int, total: Int)
    /// Her mind is here, her eyes are not (consent given before they were part of the download, or they failed).
    case noEyes(bytes: Int)
    /// Her eyes' download is paused by the person (Settings' Pause): bytes done of total.
    case eyesPaused(done: Int, total: Int)
    /// Her eyes are Gemma 3's projector: they fit her current mind only, not the bigger one chosen now (mind-up).
    case otherMind
    /// What the app may still allocate is under what a look was measured to need.
    case tooLittleMemory(available: UInt64, needed: UInt64)
    /// The pocket plan keeps her model unloaded now (low memory, critical heat, a flat battery).
    case notNow
    /// The picture did not decode (a broken file, a format ImageIO does not read).
    case unreadable
    /// The camera is not allowed.
    case cameraDenied
    /// The engine failed while it looked (the projector would not load, mtmd refused the picture).
    case failed

    public var line: String {
        switch self {
        case .lookOff:
            return "Look is off in Settings, so I can't see pictures."
        case .noMind:
            return "I can't see pictures on this iPhone yet: my mind isn't downloaded. Settings > Her mind on this "
                + "iPhone downloads it, and my eyes come with it."
        case .eyesDownloading(let done, let total):
            let percent = total > 0 ? min(99, max(0, done * 100 / total)) : 0
            return "My eyes are still downloading (\(percent)%). I can look at pictures once they're here."
        case .noEyes(let bytes):
            let size = bytes > 0 ? " (\(MindDownloadText.megabytes(bytes)))" : ""
            return "My eyes aren't on this iPhone yet\(size). Settings > Her mind on this iPhone downloads them."
        case .eyesPaused(let done, let total):
            let percent = total > 0 ? min(99, max(0, done * 100 / total)) : 0
            return "My eyes' download is paused (\(percent)%). Resume it in Settings > Her mind on this iPhone and I can "
                + "look at pictures."
        case .otherMind:
            return "My eyes fit my current mind, not the bigger one, so I can't look at pictures on this iPhone with it. "
                + "Settings > Her mind on this iPhone can switch back."
        case .tooLittleMemory(let available, let needed):
            return "To look at a picture I need about \(SetupBytes.text(Int64(needed))) of memory, and this iPhone "
                + "gives Amika \(SetupBytes.text(Int64(available))) now. Closing other apps may free enough."
        case .notNow:
            return "I can't look right now: this iPhone is short on memory, too warm or nearly flat. Try again in a minute."
        case .unreadable:
            return "I couldn't open that picture. Try another one."
        case .cameraDenied:
            return "Camera not allowed - enable in iPhone Settings"
        case .failed:
            return "Something went wrong while I looked, so I didn't see it. Try again?"
        }
    }

    /// Whether Settings > Her mind on this iPhone is where the person fixes it (the app offers that link).
    public var opensDownload: Bool {
        switch self {
        case .noMind, .eyesDownloading, .noEyes, .eyesPaused, .otherMind: return true
        default: return false
        }
    }

    /// Any error from a look, as one of these: a LookTrouble as it is, anything else `.failed` (never its text: an
    /// engine's error can hold a path).
    public static func of(_ error: Error) -> LookTrouble {
        (error as? LookTrouble) ?? (error as? LookTroubling)?.trouble ?? .failed
    }
}

/// An error that knows which LookTrouble it is (MindLlama's MindLookError conforms).
public protocol LookTroubling: Error {
    var trouble: LookTrouble { get }
}

/// Memory for a look: her mind and her eyes together. The bar is the peak MindBench measured with both loaded and one
/// picture read, on GitHub's macOS runner with Metal (Compile run 50679464021: 3703 MB peak RSS; the CPU run 3463 MB).
/// The iPhone's own footprint is not measured. Unlike her mind's download check (MindMemory, which only warns), a
/// look under the bar is not started: iOS ends an app over its limit, which the person sees as a crash.
public enum LookMemory {
    public static let needed: UInt64 = 3_703_000_000

    /// nil: enough, or not measured (os_proc_available_memory is 0 off a device). `residentBytes`: what her mind
    /// already holds when loaded (it is in the bar, so it is given back to the reading).
    public static func trouble(availableBytes: UInt64?, residentBytes: Int64? = nil) -> LookTrouble? {
        guard let availableBytes, availableBytes > 0 else { return nil }
        let held = UInt64(max(0, residentBytes ?? 0))
        let room = availableBytes &+ held
        return room >= needed ? nil : .tooLittleMemory(available: room, needed: needed)
    }
}

/// Who looks at a picture the person shows her, decided once per tap (Chat's camera button, a shared photo, the
/// Watch's Look, "Amika, look").
public enum LookEyes: Sendable, Equatable {
    /// Her own eyes on this iPhone: the picture never leaves it.
    case phone
    /// Her paired Mac (the Bridge's Look route): the iPhone cannot look, for `because`.
    case mac(because: LookTrouble)
    /// Nobody can: `because` is what the camera button says.
    case cannot(LookTrouble)

    /// What the iPhone knows. `eyesBytes` nil: the manifest has no eyes (an older app's manifest): treated as missing.
    /// `eyesFit`: her eyes fit the mind chosen now (her current mind; mind-up's bigger mind has none). `eyesPaused`:
    /// the person paused their download.
    public static func decide(lookOn: Bool, mindReady: Bool, eyesReady: Bool, eyesDone: Int?, eyesBytes: Int?,
                              memory: LookTrouble?, macPaired: Bool, eyesFit: Bool = true, eyesPaused: Bool = false) -> LookEyes {
        guard lookOn else { return .cannot(.lookOff) }
        let trouble: LookTrouble?
        if !mindReady {
            trouble = .noMind
        } else if !eyesFit {
            trouble = .otherMind
        } else if !eyesReady {
            if eyesPaused, let eyesDone, let eyesBytes, eyesBytes > 0 {
                trouble = .eyesPaused(done: eyesDone, total: eyesBytes)
            } else if let eyesDone, let eyesBytes, eyesBytes > 0 {
                trouble = .eyesDownloading(done: eyesDone, total: eyesBytes)
            } else {
                trouble = .noEyes(bytes: eyesBytes ?? 0)
            }
        } else {
            trouble = memory
        }
        guard let trouble else { return .phone }
        return macPaired ? .mac(because: trouble) : .cannot(trouble)
    }

    /// The line under Chat's camera button (and the button's accessibility hint): who will look, or what is missing.
    public var line: String {
        switch self {
        case .phone: return "Amika looks on this iPhone. The picture stays here and isn't kept."
        case .mac(let because): return "Your Mac looks: " + because.line
        case .cannot(let because): return because.line
        }
    }

    /// The caption on her answer: which one looked.
    public var lookedBy: String? {
        switch self {
        case .phone: return LookOnPhone.lookedHere
        case .mac: return LookOnPhone.lookedByMac
        case .cannot: return nil
        }
    }

    public var canLook: Bool {
        if case .cannot = self { return false }
        return true
    }
}

// MARK: - The download line for her eyes

extension MindDownloadText {
    /// The ask's extra paragraph: her eyes come with her mind, with their own size.
    public static func eyesParagraph(bytes: Int) -> String {
        "Her eyes come with it: \(megabytes(bytes)) more, so she can look at pictures you show her. Pictures stay "
            + "on this iPhone."
    }

    /// The Download button's size: her mind and her eyes.
    public static func downloadSize(mind: Int, eyes: Int?) -> String {
        megabytes(mind + max(0, eyes ?? 0))
    }

}

// MARK: - Her eyes' own download (the lead's pass on phone-look: apart from her mind, paused and resumed as hers is)

/// The one thing to do for her eyes' download in Settings.
public enum EyesDownloadAction: String, Sendable, Equatable {
    case download, pause, resume, retry
}

/// Where her eyes' download stands once her mind is here: its line and its one action. Her eyes come down after her
/// mind, in a run of their own, so a pause, a network cut or a failure of theirs never touches her mind, and the person
/// pauses and resumes them as they do her mind's (a person's pause is kept until they resume; a cut resumes by itself
/// when the network allows).
public struct EyesDownload: Sendable, Equatable {
    public var bytes: Int?
    public var ready = false
    public var consent = false
    public var running = false
    public var pausedByPerson = false
    public var done: Int?
    public var failed = false
    /// Her eyes fit the mind chosen now (her current mind; the bigger one has no eyes).
    public var fitsMind = true

    public init(bytes: Int?, ready: Bool = false, consent: Bool = false, running: Bool = false, pausedByPerson: Bool = false,
                done: Int? = nil, failed: Bool = false, fitsMind: Bool = true) {
        self.bytes = bytes; self.ready = ready; self.consent = consent; self.running = running
        self.pausedByPerson = pausedByPerson; self.done = done; self.failed = failed; self.fitsMind = fitsMind
    }

    /// Nothing to show: none in the manifest, or here.
    var hidden: Bool { (bytes ?? 0) <= 0 || ready }

    private var percent: Int {
        guard let bytes, bytes > 0, let done else { return 0 }
        return min(99, max(0, done * 100 / bytes))
    }

    public var line: String? {
        guard !hidden, let bytes else { return nil }
        let size = MindDownloadText.megabytes(bytes)
        if !fitsMind { return "Her eyes fit her current mind, so with the bigger one she can't look at pictures here." }
        if failed { return "Her eyes (\(size)) didn't download. Try again to let her see pictures." }
        if !consent { return "Her eyes (\(size)) let her look at pictures you show her. They download on their own." }
        if pausedByPerson { return "Her eyes: paused at \(percent)% of \(size). Resume to let her see pictures." }
        guard (done ?? 0) > 0 else { return running ? "Her eyes: starting (\(size))." : "Her eyes (\(size)) download next, for pictures." }
        return running ? "Her eyes: \(percent)% of \(size)." : "Her eyes: \(percent)% of \(size), waiting for the network to go on."
    }

    public var action: EyesDownloadAction? {
        guard !hidden, fitsMind else { return nil }
        if !consent { return .download }
        if failed { return .retry }
        if pausedByPerson { return .resume }
        if running { return .pause }
        return (done ?? 0) > 0 ? .resume : nil
    }

    /// Whether the app starts (or goes on with) their run now: a yes, not paused by the person, not failed, fitting
    /// her mind, and her mind here (`mindReady`) on a network the download gate allows (`networkGo`).
    public func starts(mindReady: Bool, networkGo: Bool) -> Bool {
        !hidden && fitsMind && consent && !pausedByPerson && !failed && !running && mindReady && networkGo
    }
}