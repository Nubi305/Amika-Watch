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

/// The Kokoro voice's files (LiteVoice), in the app or downloaded. `bytes`: what is still to download, for the button's
/// name (VoiceDownloadText.downloadAlone).
public enum WorkingVoice: Sendable, Equatable {
    /// Bundled with the app: nothing to download.
    case inApp
    case ready
    case notDownloaded(bytes: Int)
    case downloading
    /// Stopped before it finished: it failed, or it was paused.
    case failed(bytes: Int)
    /// The voice stopped the app once, so the system voice is used (LiteVoiceGuard).
    case stoppedOnce

    public static let all: [WorkingVoice] = [.inApp, .ready, .notDownloaded(bytes: 94_800_000), .downloading,
                                             .failed(bytes: 94_800_000), .stoppedOnce]

    /// From LiteVoice's own states, never from its words (review-56 MUST 2: the status line's wording changed under a
    /// string match). `filesReady`: voice and VAD both here.
    public static func of(disabled: Bool, bundled: Bool, filesReady: Bool, state: VoiceDownloadState,
                          missingBytes: Int) -> WorkingVoice {
        if disabled { return .stoppedOnce }
        if bundled { return .inApp }
        if filesReady { return .ready }
        switch state {
        case .downloading: return .downloading
        case .failed, .paused: return .failed(bytes: missingBytes)
        case .inTheApp, .ready, .notDownloaded: return .notDownloaded(bytes: missingBytes)
        }
    }
}

/// Everything the screen reads. No name, no text, no identifier: only states.
public struct WorkingInputs: Sendable, Equatable {
    public var mind: MindDownloadState
    public var lite: LiteAvailability
    public var voice: WorkingVoice
    public var crisis: CrisisScreen.Status
    public var microphone: WorkingPermission
    public var speech: WorkingPermission
    /// Speech recognition can run on this iPhone for its language (SFSpeechRecognizer.supportsOnDeviceRecognition):
    /// Lite listens on-device only, so "allowed" alone is not enough (review-56).
    public var onDeviceSpeech: Bool
    public var notifications: WorkingPermission
    public var watch: WatchLink
    public var mac: SetupMac
    public var lookKept: Bool
    /// "1.5" and "26" (CFBundleShortVersionString, CFBundleVersion).
    public var version: String
    public var build: String

    public init(mind: MindDownloadState, lite: LiteAvailability, voice: WorkingVoice, crisis: CrisisScreen.Status,
                microphone: WorkingPermission, speech: WorkingPermission, notifications: WorkingPermission, watch: WatchLink,
                mac: SetupMac, lookKept: Bool, version: String, build: String, onDeviceSpeech: Bool = true) {
        (self.mind, self.lite, self.voice, self.crisis) = (mind, lite, voice, crisis)
        (self.microphone, self.speech, self.notifications, self.onDeviceSpeech) = (microphone, speech, notifications, onDeviceSpeech)
        (self.watch, self.mac, self.lookKept, self.version, self.build) = (watch, mac, lookKept, version, build)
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
    /// Amber with something for the person to do. False for an amber line that goes on by itself or has nothing to do
    /// (a download under way, the crisis model loading, no mind in this build): the top line does not count it
    /// (review-56).
    public var needsYou: Bool

    public init(_ item: WorkingItem, _ tone: WorkingTone, _ state: String, fix: String? = nil, action: WorkingAction? = nil,
                needsYou: Bool? = nil) {
        (self.item, self.tone, self.state, self.fix, self.action) = (item, tone, state, fix, action)
        self.needsYou = needsYou ?? (tone == .amber)
    }

    /// The word after the title: OK, Check, or Nothing to do (words, not color alone, spec 16.9).
    public var word: String { tone == .green ? WorkingTone.green.word : needsYou ? WorkingTone.amber.word : WorkingLine.nothingToDo }
    public static let nothingToDo = "Nothing to do"
}

/// The Working screen in four parts for its UI tests' audits (debug builds only, `-AmikaUITestWorkingRows`). Apple's
/// audit scrolls a screen that does not fit on one, and text it scrolled under the navigation bar failed contrast
/// (Compile 50703078900): each part fits between the bars at the default size, so nothing scrolls there. The first part
/// is the summary card and two rows; the others hold three rows at most, the last the rest. Every row is in exactly
/// one part, in the screen's order, with its own words.
public enum WorkingAuditPart: String, Sendable, CaseIterable {
    case first, second, third, fourth

    /// The summary card (what to check, and whether she can answer) shows in the first part only.
    public var showsSummary: Bool { self == .first }

    public func rows(_ lines: [WorkingLine]) -> [WorkingLine] {
        let starts = [0, 2, 5, 8]
        let index = Self.allCases.firstIndex(of: self) ?? 0
        let from = min(starts[index], lines.count)
        let to = index + 1 < starts.count ? min(starts[index + 1], lines.count) : lines.count
        return Array(lines[from..<to])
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
    /// Amber lines with nothing to do are not counted (review-56): only what the person can act on.
    public static func summary(_ lines: [WorkingLine]) -> String {
        let amber = lines.filter { $0.tone == .amber && $0.needsYou }
        if amber.isEmpty {
            return lines.allSatisfy { $0.tone == .green } ? "Everything is working." : "Nothing to check now."
        }
        let names = amber.map(\.item.title).joined(separator: ", ")
        return amber.count == 1 ? "1 thing to check: \(names)." : "\(amber.count) things to check: \(names)."
    }

    /// Her mind or Apple Intelligence (Lite) can answer on this iPhone now, with no Mac.
    public static func phoneCanAnswer(_ inputs: WorkingInputs) -> Bool { inputs.mind == .ready || inputs.lite.isAvailable }

    /// Whether she can answer now: her mind, or Apple Intelligence (Lite), or a Mac that answers now. A paired Mac that
    /// is asleep or not yet checked is never said to answer (review-56 M2); a build with no mind never says "until her
    /// mind has downloaded".
    public static func answerLine(_ inputs: WorkingInputs) -> String {
        let offered = inputs.mind != .notOffered
        let until = offered ? " until her mind has downloaded" : ""
        if inputs.mind == .ready { return "She answers with her own mind on this iPhone." }
        if inputs.lite.isAvailable { return "She answers with Apple Intelligence\(until)." }
        if inputs.mac == .paired(reachable: true) { return "She answers through your Mac\(until)." }
        var ways: [String] = []
        if case .paired = inputs.mac { ways.append("wake your Mac") }
        switch inputs.lite {
        case .available, .deviceNotEligible: break
        case .appleIntelligenceNotEnabled: ways.append("turn on Apple Intelligence")
        case .modelNotReady: ways.append("let Apple Intelligence finish getting ready")
        case .unsupportedLanguage, .unknown: ways.append("check Apple Intelligence")
        }
        if offered { ways.append("let her mind download") }
        if ways.isEmpty {
            return "She can't answer on this iPhone: this build has no mind to download, and Apple Intelligence isn't on this iPhone."
        }
        return "She can't answer yet: " + ways.joined(separator: ", or ") + "."
    }

    public static func line(_ item: WorkingItem, _ i: WorkingInputs) -> WorkingLine {
        switch item {
        case .mind: return mind(i.mind, liteAvailable: i.lite.isAvailable)
        case .lite: return lite(i.lite, mindReady: i.mind == .ready, mindOffered: i.mind != .notOffered)
        case .voice: return voice(i.voice)
        case .crisis: return crisis(i.crisis)
        case .listening: return listening(microphone: i.microphone, speech: i.speech, onDevice: i.onDeviceSpeech)
        case .notifications: return notifications(i.notifications)
        case .watch: return watch(i.watch)
        case .mac: return mac(i.mac, phoneCanAnswer: phoneCanAnswer(i))
        case .look: return look(lookKept: i.lookKept)
        case .build: return WorkingLine(.build, .green, "Version \(i.version) (build \(i.build))")
        }
    }

    // MARK: - each line

    /// Where her mind's buttons are: Amika's Settings, the Her Mind group, its "Her mind on this iPhone" screen.
    static let mindPage = inAmika("Her Mind") + arrow + MindDownloadText.title

    /// "In Amika: ... , tap <the button's own title>": the button named as that screen shows it (review-56).
    static func tap(_ action: MindDownloadAction, total: Int64) -> String {
        "\(mindPage), tap \(MindDownloadStateText.button(action, total: total))"
    }

    static func mind(_ state: MindDownloadState, liteAvailable: Bool = true) -> WorkingLine {
        switch state {
        case .ready:
            return WorkingLine(.mind, .green, "Downloaded and checked")
        case .notOffered:
            // No mind to download in this build: with Apple Intelligence on, nothing to do; without it, she has nothing
            // on this iPhone to answer with, and the line says so rather than "nothing to do".
            return liteAvailable
                ? WorkingLine(.mind, .amber, "Not in this build",
                              fix: "Nothing to do: she answers with Apple Intelligence. A later build brings her own mind.",
                              needsYou: false)
                : WorkingLine(.mind, .amber, "Not in this build",
                              fix: "This build has no mind to download, so on this iPhone she needs Apple Intelligence: see its line below.")
        case .ask(let bytes, _):
            return WorkingLine(.mind, .amber, "Not downloaded", fix: "\(tap(.download, total: bytes)). Wi-Fi is best.")
        case .waitingForWiFi(let done, let total):
            return WorkingLine(.mind, .amber, "Waiting for Wi-Fi (\(SetupBytes.percent(done: done, of: total))%)",
                               fix: "Join Wi-Fi, or \(tap(.useCellular, total: total)).")
        case .downloading(let done, let total, _, _, let stalled):
            let percent = "\(SetupBytes.percent(done: done, of: total))%"
            return stalled
                ? WorkingLine(.mind, .amber, "Downloading, stuck at \(percent)",
                              fix: "Check the connection. It goes on by itself when the connection allows.")
                : WorkingLine(.mind, .amber, "Downloading: \(percent)",
                              fix: "Nothing to do: it goes on by itself. Keep Amika open on Wi-Fi to finish sooner.", needsYou: false)
        case .paused(let done, let total, let why):
            let percent = "\(SetupBytes.percent(done: done, of: total))%"
            switch why {
            case .lowDataMode:
                return WorkingLine(.mind, .amber, "Paused at \(percent): Low Data Mode",
                                   fix: "Turn off Low Data Mode, or \(tap(.downloadAnyway, total: total)).")
            case .lowPowerMode:
                return WorkingLine(.mind, .amber, "Paused at \(percent): Low Power Mode",
                                   fix: "Charge this iPhone or turn off Low Power Mode; it goes on by itself.")
            case .stopped:
                return WorkingLine(.mind, .amber, "Paused at \(percent)", fix: "\(tap(.resume, total: total)).")
            case .connectionLost:
                return WorkingLine(.mind, .amber, "Stopped at \(percent): connection lost",
                                   fix: "Check the connection; it goes on by itself, or \(tap(.resume, total: total)).")
            case .cutOff(let code):
                return WorkingLine(.mind, .amber, "Stopped at \(percent)" + (code.map { ": error \($0)" } ?? ""),
                                   fix: "\(tap(.resume, total: total)) to try again.")
            }
        case .offline(let done, let total):
            return WorkingLine(.mind, .amber, "Offline (\(SetupBytes.percent(done: done, of: total))%)",
                               fix: "Connect this iPhone to the internet; it goes on by itself.")
        case .noSpace(let needed, let shortBy):
            return WorkingLine(.mind, .amber, "Not enough space",
                               fix: "Free \(SetupBytes.text(shortBy)) on this iPhone, then \(tap(.checkSpace, total: needed)).")
        case .failed:
            return WorkingLine(.mind, .amber, "Download stopped", fix: "\(tap(.retry, total: 0)).")
        }
    }

    static func lite(_ lite: LiteAvailability, mindReady: Bool, mindOffered: Bool = true) -> WorkingLine {
        let page = iOS("Apple Intelligence & Siri")
        // With her own mind ready she does not need it: still shown as it is, its fix says so, and it is not counted.
        let unless = mindReady ? " Not needed while her mind is downloaded." : ""
        let needed = !mindReady
        switch lite {
        case .available:
            return WorkingLine(.lite, .green, "On, model ready")
        case .appleIntelligenceNotEnabled:
            return WorkingLine(.lite, .amber, "Off", fix: "Turn it on in \(page).\(unless)", needsYou: needed)
        case .modelNotReady:
            return WorkingLine(.lite, .amber, "On, model not ready yet",
                               fix: "iOS is downloading it: keep this iPhone on Wi-Fi and charging. See \(page).\(unless)",
                               needsYou: needed)
        case .deviceNotEligible:
            return mindOffered
                ? WorkingLine(.lite, .amber, "Not on this iPhone",
                              fix: "Nothing to turn on: she answers with her own mind once it has downloaded.", needsYou: false)
                : WorkingLine(.lite, .amber, "Not on this iPhone",
                              fix: "Nothing to turn on here, and this build has no mind to download: she answers only through a Mac.",
                              needsYou: false)
        case .unsupportedLanguage:
            return WorkingLine(.lite, .amber, "Language not supported",
                               fix: "Choose a supported language in \(page).\(unless)", needsYou: needed)
        case .unknown:
            return WorkingLine(.lite, .amber, "Not available right now", fix: "Check \(page).\(unless)", needsYou: needed)
        }
    }

    /// What she does until her voice is here, in VoiceDownloadText.status's words.
    static let voiceMeanwhile = "She replies in text until it is here."

    static func voice(_ voice: WorkingVoice) -> WorkingLine {
        let lite = inAmika("Her Mind \u{2192} Lite Amika")
        switch voice {
        case .inApp: return WorkingLine(.voice, .green, "In the app")
        case .ready: return WorkingLine(.voice, .green, "Downloaded")
        // The button Settings → Her Mind → Lite Amika really shows (LiteViews), and what she does meanwhile as the
        // download's own line says it (VoiceDownloadText.status): she replies in text (review-56 MUST 2).
        case .notDownloaded(let bytes):
            return WorkingLine(.voice, .amber, "Not downloaded",
                               fix: "\(lite), tap \(VoiceDownloadText.downloadAlone(bytes: bytes)). \(Self.voiceMeanwhile)")
        case .downloading:
            return WorkingLine(.voice, .amber, "Downloading", fix: "Nothing to do: it goes on by itself.", needsYou: false)
        case .failed(let bytes):
            return WorkingLine(.voice, .amber, "Download stopped",
                               fix: "\(lite), tap \(VoiceDownloadText.downloadAlone(bytes: bytes)) again. \(Self.voiceMeanwhile)")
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
                               fix: "Nothing to do: it loads by itself. Until then the phrase check runs on every message.",
                               needsYou: false)
        case .missing, .bad, .error:
            let why = status == .missing ? "file missing" : status == .bad ? "file not the pinned one" : "file not read"
            return WorkingLine(.crisis, .amber, "Phrases only (\(why))",
                               fix: "The phrase check still runs on every message. Install the app again from TestFlight to get the model back.")
        }
    }

    static func listening(microphone: WorkingPermission, speech: WorkingPermission, onDevice: Bool = true) -> WorkingLine {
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
        if !onDevice {
            return WorkingLine(.listening, .amber, "Allowed, but speech isn't on this iPhone yet",
                               fix: "Speech recognition for this iPhone's language isn't on the device yet: keep it on Wi-Fi so iOS can download it, or check \(iOS("General", "Language & Region")). Typing still works.")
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

    /// `phoneCanAnswer`: her mind or Apple Intelligence answers on this iPhone now. Only then is "meanwhile" said
    /// (review-56 M2).
    static func mac(_ mac: SetupMac, phoneCanAnswer: Bool = true) -> WorkingLine {
        switch mac {
        case .notPaired: return WorkingLine(.mac, .green, "Not set up (optional: not needed)")
        case .paired(reachable: true): return WorkingLine(.mac, .green, "Paired and reachable")
        case .paired(reachable: nil): return WorkingLine(.mac, .green, "Paired (not checked yet)")
        case .paired(reachable: false):
            return WorkingLine(.mac, .amber, "Paired, not reachable now",
                               fix: phoneCanAnswer
                                   ? "Optional: wake the Mac and keep it on the same network. She answers on this iPhone meanwhile."
                                   : "Wake the Mac and keep it on the same network: until it answers, or her mind or Apple Intelligence is ready, she can't answer.")
        }
    }

    /// The import button's own title in Settings → Appearance (ArtPackRow in the app).
    public static let lookButton = "Import Her Art"

    static func look(lookKept: Bool) -> WorkingLine {
        lookKept
            ? WorkingLine(.look, .green, "Her look is imported")
            : WorkingLine(.look, .amber, HerLookText.notImported,
                          fix: "\(inAmika("Appearance")), tap \(lookButton) and choose her art pack (.zip).")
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
                                 notifications: .granted, watch: watchOK, mac: .notPaired, lookKept: true, version: "1.5", build: "99")
        case "amber":
            return WorkingInputs(mind: .waitingForWiFi(done: 420_000_000, total: 2_100_000_000), lite: .appleIntelligenceNotEnabled,
                                 voice: .notDownloaded(bytes: 94_800_000), crisis: .missing, microphone: .denied, speech: .granted,
                                 notifications: .denied,
                                 watch: WatchLink(supported: true, activated: true, paired: true, appInstalled: false, reachable: false),
                                 mac: .paired(reachable: false), lookKept: false, version: "1.5", build: "99")
        case "firstMinute":
            return WorkingInputs(mind: .downloading(done: 630_000_000, total: 2_100_000_000, bytesPerSecond: nil, secondsLeft: nil,
                                                    stalled: false),
                                 lite: .available, voice: .inApp, crisis: .on, microphone: .notAsked, speech: .notAsked,
                                 notifications: .notAsked,
                                 watch: WatchLink(supported: true, activated: true, paired: true, appInstalled: true, reachable: false),
                                 mac: .notPaired, lookKept: false, version: "1.5", build: "99")
        default:
            return nil
        }
    }
}
