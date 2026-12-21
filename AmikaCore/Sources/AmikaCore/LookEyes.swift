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
        case .noMind, .eyesDownloading, .noEyes: return true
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
    public static func decide(lookOn: Bool, mindReady: Bool, eyesReady: Bool, eyesDone: Int?, eyesBytes: Int?,
                              memory: LookTrouble?, macPaired: Bool) -> LookEyes {
        guard lookOn else { return .cannot(.lookOff) }
        let trouble: LookTrouble?
        if !mindReady {
            trouble = .noMind
        } else if !eyesReady {
            if let eyesDone, let eyesBytes, eyesBytes > 0 {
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

    /// Her eyes' own line once her mind is here: nil when they are here too or not in the manifest.
    public static func eyesLine(ready: Bool, done: Int?, bytes: Int?, failed: Bool) -> String? {
        guard let bytes, bytes > 0, !ready else { return nil }
        if failed { return "Her eyes (\(megabytes(bytes))) didn't download. Try again to let her see pictures." }
        guard let done else { return "Her eyes (\(megabytes(bytes))) download next, for pictures." }
        let percent = min(99, max(0, done * 100 / bytes))
        return "Her eyes: \(percent)% of \(megabytes(bytes))."
    }
}
