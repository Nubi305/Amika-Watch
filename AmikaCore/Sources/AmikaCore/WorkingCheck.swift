import Foundation

// "Is she working?" (docs/briefs/first-run.md step 7, from the lead after build 26): one screen in Settings, also
// linked from setup's last step, where each part she needs is one line, green or amber, with the fix in plain words.
// Made so one screenshot tells someone helping them what is wrong. Nothing private on it: no names, no message text,
// no identifiers, no addresses; states, percentages, the version and the build number only. Plain logic, tested on
// Linux; the app (WorkingViews.swift) reads each input and shows the lines.

/// A permission as iOS reports it, folded to what the screen needs.
public enum WorkingPermission: String, Sendable, Equatable, CaseIterable {
    case granted
    /// Notifications delivered quietly (provisional) or for a while (ephemeral): they arrive.
    case limited
    case denied
    case notAsked
}

/// The Kokoro voice's files (LiteVoice), in the app or downloaded.
public enum WorkingVoice: Sendable, Equatable {
    /// Bundled with the app: nothing to download.
    case inApp
    case ready
    case notDownloaded
    case downloading
    case failed
    /// The voice stopped the app once, so the system voice is used (LiteVoiceGuard).
    case stoppedOnce

    public static let all: [WorkingVoice] = [.inApp, .ready, .notDownloaded, .downloading, .failed, .stoppedOnce]
}

/// Everything the screen reads. No name, no text, no identifier: only states.
public struct WorkingInputs: Sendable, Equatable {
    public var mind: MindDownloadState
    public var lite: LiteAvailability
    public var voice: WorkingVoice
    public var crisis: CrisisScreen.Status
    public var microphone: WorkingPermission
    public var speech: WorkingPermission
    public var notifications: WorkingPermission
    public var watch: WatchLink
    public var mac: SetupMac
    public var packKept: Bool
    /// "1.5" and "26" (CFBundleShortVersionString, CFBundleVersion).
    public var version: String
    public var build: String

    public init(mind: MindDownloadState, lite: LiteAvailability, voice: WorkingVoice, crisis: CrisisScreen.Status,
                microphone: WorkingPermission, speech: WorkingPermission, notifications: WorkingPermission, watch: WatchLink,
                mac: SetupMac, packKept: Bool, version: String, build: String) {
        (self.mind, self.lite, self.voice, self.crisis) = (mind, lite, voice, crisis)
        (self.microphone, self.speech, self.notifications) = (microphone, speech, notifications)
        (self.watch, self.mac, self.packKept, self.version, self.build) = (watch, mac, packKept, version, build)
    }
}

public enum WorkingItem: String, Sendable, CaseIterable {
    case mind, lite, voice, crisis, listening, notifications, watch, mac, look, build

    public var title: String {
        switch self {
        case .mind: "Her mind"
        case .lite: "Apple Intelligence"
        case .voice: "Her voice files"
        case .crisis: "Crisis screen"
        case .listening: "Microphone & speech"
        case .notifications: "Notifications"
        case .watch: "Apple Watch app"
        case .mac: "Mac (optional)"
        case .look: "Her look"
        case .build: "This build"
        }
    }

    /// The UI tests' handle on the line.
    public var identifier: String { "working.\(rawValue)" }
}

public enum WorkingTone: String, Sendable, Equatable {
    /// Works now; nothing to do.
    case green
    /// Not working fully, or waiting: the line says why and the fix says what to do.
    case amber

    /// Words, not color alone (spec 16.9).
    public var word: String { self == .green ? "OK" : "Check" }
}

/// The one button a line may offer: only where the app itself can do the fix.
public enum WorkingAction: String, Sendable, Equatable, CaseIterable {
    /// The system's own prompts for the microphone and speech recognition.
    case askListening
    /// The system's own prompt for notifications.
    case askNotifications
    /// Amika's page in the iPhone's Settings (its switches for the microphone, speech and notifications).
    case openSettings

    public var title: String {
        switch self {
        case .askListening, .askNotifications: "Ask now"
        case .openSettings: "Open Settings"
        }
    }
}

public struct WorkingLine: Sendable, Equatable {
    public var item: WorkingItem
    public var tone: WorkingTone
    /// Where it stands, short.
    public var state: String
    /// What to do, in plain words; nil when nothing is needed.
    public var fix: String?
    public var action: WorkingAction?

    public init(_ item: WorkingItem, _ tone: WorkingTone, _ state: String, fix: String? = nil, action: WorkingAction? = nil) {
        (self.item, self.tone, self.state, self.fix, self.action) = (item, tone, state, fix, action)
    }
}

public enum WorkingCheck {
    public static let title = "Is she working?"
    /// Setup's last step: the link's words.
    public static let setupLink = "Check that she's working"

    /// iOS Settings' pages, as iOS names them (the arrow as in PhoneOnlyTurn.settingsPath).
    static let arrow = " \u{2192} "
    static func iOS(_ parts: String...) -> String { (["Settings"] + parts).joined(separator: arrow) }
    /// Amika's own Settings tab, so it is never mistaken for the iPhone's.
    static func inAmika(_ group: String) -> String { "In Amika: Settings\(arrow)\(group)" }

    public static func lines(_ inputs: WorkingInputs) -> [WorkingLine] {
        WorkingItem.allCases.map { line($0, inputs) }
    }

    /// The top line: all green, or how many need a look and which, so the screenshot's first line says it.
    public static func summary(_ lines: [WorkingLine]) -> String {
        let amber = lines.filter { $0.tone == .amber }
        if amber.isEmpty { return "Everything is working." }
        let names = amber.map(\.item.title).joined(separator: ", ")
        return amber.count == 1 ? "1 thing to check: \(names)." : "\(amber.count) things to check: \(names)."
    }

    /// Whether she can answer on this iPhone now, from the lines: her mind, or Apple Intelligence (Lite), or a Mac.
    public static func answerLine(_ inputs: WorkingInputs) -> String {
        if inputs.mind == .ready { return "She answers with her own mind on this iPhone." }
        if inputs.lite.isAvailable { return "She answers with Apple Intelligence until her mind has downloaded." }
        if case .paired = inputs.mac { return "She answers through your Mac until her mind has downloaded." }
        return "She can't answer yet: turn on Apple Intelligence, or let her mind download."
    }

    public static func line(_ item: WorkingItem, _ i: WorkingInputs) -> WorkingLine {
        switch item {
        case .mind: return mind(i.mind)
        case .lite: return lite(i.lite, mindReady: i.mind == .ready)
        case .voice: return voice(i.voice)
        case .crisis: return crisis(i.crisis)
        case .listening: return listening(microphone: i.microphone, speech: i.speech)
        case .notifications: return notifications(i.notifications)
        case .watch: return watch(i.watch)
        case .mac: return mac(i.mac)
        case .look: return look(packKept: i.packKept)
        case .build: return WorkingLine(.build, .green, "Version \(i.version) (build \(i.build))")
        }
    }

    // MARK: - each line

    static func mind(_ state: MindDownloadState) -> WorkingLine {
        let herMind = inAmika("Her Mind")
        switch state {
        case .ready:
            return WorkingLine(.mind, .green, "Downloaded and checked")
        case .notOffered:
            return WorkingLine(.mind, .amber, "Not in this build",
                               fix: "Nothing to do here: she answers with Apple Intelligence, or a later build brings her mind.")
        case .ask(let bytes, _):
            return WorkingLine(.mind, .amber, "Not downloaded",
                               fix: "\(herMind), tap Download (\(SetupBytes.text(bytes))). Wi-Fi is best.")
        case .waitingForWiFi(let done, let total):
            return WorkingLine(.mind, .amber, "Waiting for Wi-Fi (\(SetupBytes.percent(done: done, of: total))%)",
                               fix: "Join Wi-Fi, or \(herMind) and tap Use cellular.")
        case .downloading(let done, let total, _, _, let stalled):
            let percent = "\(SetupBytes.percent(done: done, of: total))%"
            return stalled
                ? WorkingLine(.mind, .amber, "Downloading, stuck at \(percent)",
                              fix: "Check the connection. It goes on by itself when the connection allows.")
                : WorkingLine(.mind, .amber, "Downloading: \(percent)",
                              fix: "Nothing to do: it goes on by itself. Keep Amika open on Wi-Fi to finish sooner.")
        case .paused(let done, let total, let why):
            let percent = "\(SetupBytes.percent(done: done, of: total))%"
            switch why {
            case .lowDataMode:
                return WorkingLine(.mind, .amber, "Paused at \(percent): Low Data Mode",
                                   fix: "Turn off Low Data Mode, or \(herMind) and tap Download anyway.")
            case .lowPowerMode:
                return WorkingLine(.mind, .amber, "Paused at \(percent): Low Power Mode",
                                   fix: "Charge this iPhone or turn off Low Power Mode; it goes on by itself.")
            case .stopped:
                return WorkingLine(.mind, .amber, "Paused at \(percent)", fix: "\(herMind), tap Resume.")
            }
        case .offline(let done, let total):
            return WorkingLine(.mind, .amber, "Offline (\(SetupBytes.percent(done: done, of: total))%)",
                               fix: "Connect this iPhone to the internet; it goes on by itself.")
        case .noSpace(_, let shortBy):
            return WorkingLine(.mind, .amber, "Not enough space",
                               fix: "Free \(SetupBytes.text(shortBy)) on this iPhone, then \(herMind) and tap Check again.")
        case .failed:
            return WorkingLine(.mind, .amber, "Download stopped", fix: "\(herMind), tap Try again.")
        }
    }

    static func lite(_ lite: LiteAvailability, mindReady: Bool) -> WorkingLine {
        let page = iOS("Apple Intelligence & Siri")
        // With her own mind ready she does not need it: still shown as it is, its fix says so.
        let unless = mindReady ? " Not needed while her mind is downloaded." : ""
        switch lite {
        case .available:
            return WorkingLine(.lite, .green, "On, model ready")
        case .appleIntelligenceNotEnabled:
            return WorkingLine(.lite, .amber, "Off", fix: "Turn it on in \(page).\(unless)")
        case .modelNotReady:
            return WorkingLine(.lite, .amber, "On, model not ready yet",
                               fix: "iOS is downloading it: keep this iPhone on Wi-Fi and charging. See \(page).\(unless)")
        case .deviceNotEligible:
            return WorkingLine(.lite, .amber, "Not on this iPhone",
                               fix: "Nothing to turn on: she answers with her own mind once it has downloaded.")
        case .unsupportedLanguage:
            return WorkingLine(.lite, .amber, "Language not supported",
                               fix: "Choose a supported language in \(page).\(unless)")
        case .unknown:
            return WorkingLine(.lite, .amber, "Not available right now", fix: "Check \(page).\(unless)")
        }
    }

    static func voice(_ voice: WorkingVoice) -> WorkingLine {
        let lite = inAmika("Her Mind \u{2192} Lite Amika")
        switch voice {
        case .inApp: return WorkingLine(.voice, .green, "In the app")
        case .ready: return WorkingLine(.voice, .green, "Downloaded")
        case .notDownloaded:
            return WorkingLine(.voice, .amber, "Not downloaded",
                               fix: "\(lite), tap Download the Kokoro voice. Until then she speaks with the iPhone's voice.")
        case .downloading:
            return WorkingLine(.voice, .amber, "Downloading", fix: "Nothing to do: it goes on by itself.")
        case .failed:
            return WorkingLine(.voice, .amber, "Download stopped", fix: "\(lite), tap Download the Kokoro voice again.")
        case .stoppedOnce:
            return WorkingLine(.voice, .amber, "Stopped once; the iPhone's voice is used",
                               fix: "\(lite), tap Use the Kokoro voice again.")
        }
    }

    static func crisis(_ status: CrisisScreen.Status) -> WorkingLine {
        switch status {
        case .on: return WorkingLine(.crisis, .green, "On (model loaded)")
        case .notLoaded:
            return WorkingLine(.crisis, .amber, "Loading",
                               fix: "Nothing to do: it loads by itself. Until then the phrase check runs on every message.")
        case .missing, .bad, .error:
            let why = status == .missing ? "file missing" : status == .bad ? "file not the pinned one" : "file not read"
            return WorkingLine(.crisis, .amber, "Phrases only (\(why))",
                               fix: "The phrase check still runs on every message. Install the app again from TestFlight to get the model back.")
        }
    }

    static func listening(microphone: WorkingPermission, speech: WorkingPermission) -> WorkingLine {
        let page = iOS("Apps", "Amika")
        func off(_ p: WorkingPermission) -> Bool { p == .denied }
        func unasked(_ p: WorkingPermission) -> Bool { p == .notAsked }
        if off(microphone) || off(speech) {
            let which = [off(microphone) ? "Microphone" : nil, off(speech) ? "Speech Recognition" : nil].compactMap { $0 }
            return WorkingLine(.listening, .amber, "\(which.joined(separator: " and ")) off",
                               fix: "Turn on \(which.joined(separator: " and ")) in \(page). Typing still works.",
                               action: .openSettings)
        }
        if unasked(microphone) || unasked(speech) {
            return WorkingLine(.listening, .amber, "Not asked yet",
                               fix: "Tap Ask now and allow the microphone and speech recognition. Typing still works.",
                               action: .askListening)
        }
        return WorkingLine(.listening, .green, "Allowed")
    }

    static func notifications(_ p: WorkingPermission) -> WorkingLine {
        switch p {
        case .granted: return WorkingLine(.notifications, .green, "Allowed")
        case .limited: return WorkingLine(.notifications, .green, "Allowed (delivered quietly)")
        case .denied:
            return WorkingLine(.notifications, .amber, "Off",
                               fix: "Turn on Allow Notifications in \(iOS("Notifications", "Amika")) for her check-ins and reminders.",
                               action: .openSettings)
        case .notAsked:
            return WorkingLine(.notifications, .amber, "Not asked yet",
                               fix: "Tap Ask now and allow them, for her check-ins and reminders.", action: .askNotifications)
        }
    }

    static func watch(_ link: WatchLink) -> WorkingLine {
        if !link.supported { return WorkingLine(.watch, .amber, "Not on this device", fix: "Amika's Watch app needs an iPhone.") }
        if !link.activated {
            return WorkingLine(.watch, .amber, "Not connected yet", fix: "Open Amika again; if it stays, restart this iPhone.")
        }
        if !link.paired {
            return WorkingLine(.watch, .amber, "No Watch paired", fix: "Pair your Apple Watch in the Watch app on this iPhone.")
        }
        if !link.appInstalled {
            return WorkingLine(.watch, .amber, "Not installed on the Watch", fix: SetupWatchInstall.ways.joined(separator: " "))
        }
        // Reachable only while Amika is open on the Watch (WatchConnectivity): closed there is not a fault.
        return link.reachable
            ? WorkingLine(.watch, .green, "Installed and reachable now")
            : WorkingLine(.watch, .green, "Installed (reachable when open on the Watch)")
    }

    static func mac(_ mac: SetupMac) -> WorkingLine {
        switch mac {
        case .notPaired: return WorkingLine(.mac, .green, "Not set up (optional: not needed)")
        case .paired(reachable: true): return WorkingLine(.mac, .green, "Paired and reachable")
        case .paired(reachable: nil): return WorkingLine(.mac, .green, "Paired (not checked yet)")
        case .paired(reachable: false):
            return WorkingLine(.mac, .amber, "Paired, not reachable now",
                               fix: "Optional: wake the Mac and keep it on the same network. She answers on this iPhone meanwhile.")
        }
    }

    static func look(packKept: Bool) -> WorkingLine {
        packKept
            ? WorkingLine(.look, .green, "Her art pack is kept")
            : WorkingLine(.look, .amber, "The stand-in look", fix: "\(inAmika("Appearance")), tap Add her look and choose her art pack.")
    }
}

// MARK: - made-up states for the UI tests (no real data: nothing here comes from a person or a device)

extension WorkingInputs {
    /// -AmikaUITestWorking <name>: every line green, every line amber, or the build 26 first minute.
    public static func uiTest(_ name: String) -> WorkingInputs? {
        let watchOK = WatchLink(supported: true, activated: true, paired: true, appInstalled: true, reachable: true)
        switch name {
        case "green":
            return WorkingInputs(mind: .ready, lite: .available, voice: .inApp, crisis: .on, microphone: .granted, speech: .granted,
                                 notifications: .granted, watch: watchOK, mac: .notPaired, packKept: true, version: "1.5", build: "99")
        case "amber":
            return WorkingInputs(mind: .waitingForWiFi(done: 420_000_000, total: 2_100_000_000), lite: .appleIntelligenceNotEnabled,
                                 voice: .notDownloaded, crisis: .missing, microphone: .denied, speech: .granted,
                                 notifications: .denied,
                                 watch: WatchLink(supported: true, activated: true, paired: true, appInstalled: false, reachable: false),
                                 mac: .paired(reachable: false), packKept: false, version: "1.5", build: "99")
        case "firstMinute":
            return WorkingInputs(mind: .downloading(done: 630_000_000, total: 2_100_000_000, bytesPerSecond: nil, secondsLeft: nil,
                                                    stalled: false),
                                 lite: .available, voice: .inApp, crisis: .on, microphone: .notAsked, speech: .notAsked,
                                 notifications: .notAsked,
                                 watch: WatchLink(supported: true, activated: true, paired: true, appInstalled: true, reachable: false),
                                 mac: .notPaired, packKept: false, version: "1.5", build: "99")
        default:
            return nil
        }
    }
}
