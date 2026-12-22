import Foundation

// First run (spec 16.2, docs/briefs/easy-setup.md): 0 checks, 1 welcome, the disclaimer, her mind, 2 permissions in
// order, your Watch, your Mac (optional: Bridge setup only when they add it), 4 try her, 5 defaults. No Mac needed.
// The screens live in the apps; this is the state machine they drive, so the order, the skips and the way out to
// Demo Mode are tested here. Codable, so a first run interrupted by the app being killed resumes where it was.

public enum OnboardingDevice: String, Sendable, Codable {
    case phone, watch
}

/// Spec 16.2 step 2, in the order asked, one at a time, each with why.
public enum OnboardingPermission: String, Sendable, Codable, CaseIterable {
    case notifications, microphone, health, camera, mail

    public var title: String {
        switch self {
        case .notifications: "Notifications"
        case .microphone: "Microphone"
        case .health: "Health"
        case .camera: "Camera"
        case .mail: "Gmail / Outlook"
        }
    }

    /// The "why" line (spec 16.2).
    public var why: String {
        switch self {
        case .notifications: "So Amika can tap you every hour"
        case .microphone: "So she can hear you"
        case .health: "So she knows your heart rate / workout"
        case .camera: "So she can see when you ask her to look"
        case .mail: "So she can tell you who needs a reply"
        }
    }

    /// Shown under the why: the recording promise (spec 20.3), the health disclaimer (16.15), the photo promise
    /// (16.2), "later in Settings".
    public var note: String? {
        switch self {
        case .notifications: nil
        case .microphone: "Amika listens when you tap Talk. Audio is processed and deleted, never stored."
        case .health: "Amika's health comments are not medical advice."
        case .camera: "Each photo is deleted right after Amika looks. Nothing goes to your Photos."
        case .mail: "You can connect later in Settings."
        }
    }

    /// Where the system prompt appears. Hourly notifications are scheduled by the iPhone (spec 4.4, 16.3).
    public var device: OnboardingDevice {
        switch self {
        case .microphone, .health: .watch
        case .notifications, .camera, .mail: .phone
        }
    }

    /// Easy setup: first run asks only what the default path needs before Home. Health and Camera are asked at first
    /// use: Look asks for the camera when it is undetermined (CameraManager.authorization, the Home camera window),
    /// and Health Context is a switch in Settings, off by default, whose turning on makes the Watch ask HealthKit
    /// (HealthKitManager.requestAuthorizationIfNeeded). Mail is connected on the Mac: only after "Add my Mac".
    public func inFirstRun(withMac: Bool) -> Bool {
        switch self {
        case .notifications, .microphone: true
        case .mail: withMac
        case .health, .camera: false
        }
    }

    /// Spec 16.2 allows Skip for Health, Camera and Gmail/Outlook. Notifications and Microphone have no Skip button;
    /// the system prompt can still be denied, and the flow goes on either way.
    public var canSkip: Bool {
        switch self {
        case .health, .camera, .mail: true
        case .notifications, .microphone: false
        }
    }
}

public enum PermissionAnswer: String, Sendable, Codable {
    case granted, denied, skipped
    /// Explained here, asked on the other device the first time it is needed (the microphone is the Watch's).
    case later
}

/// Step 0's three checks. The spec's "iPhone on the same Wi-Fi as the PC" cannot be seen from the iPhone on its own;
/// a reachable Bridge is what it is for, so it is part of the Bridge check's fix text.
public enum OnboardingCheck: String, Sendable, Codable, CaseIterable {
    case watchPaired, bridgeReachable, openAmikaUp

    public var title: String {
        switch self {
        case .watchPaired: "Watch paired"
        case .bridgeReachable: "Bridge reachable"
        case .openAmikaUp: "OpenAmika running"
        }
    }

    /// What the Fix button says when the check is red.
    public var fix: String {
        switch self {
        case .watchPaired: "Pair your Watch in the iPhone's Watch app"
        case .bridgeReachable: "Is the Mac awake with the Bridge running, on the same Wi-Fi as this iPhone? Right IP?"
        case .openAmikaUp: "OpenAmika down - Restart OpenAmika"
        }
    }
}

public enum CheckStatus: Sendable, Equatable, Codable {
    /// Not known yet (e.g. no Bridge address entered).
    case unknown
    case ok
    case failed
}

/// The result of [Test Connection] (spec 16.2 step 3): Bridge + OpenAmika status, the exact error, how to fix it.
public struct ConnectionTest: Sendable, Equatable, Codable {
    public var bridge: CheckStatus
    public var openAmika: CheckStatus
    /// The exact error, shown as is.
    public var error: String?
    /// "How to fix" lines.
    public var hints: [String]

    public init(bridge: CheckStatus, openAmika: CheckStatus, error: String? = nil, hints: [String] = []) {
        self.bridge = bridge
        self.openAmika = openAmika
        self.error = error
        self.hints = hints
    }

    /// Reachable and the API key accepted. OpenAmika may still be down: the Bridge then answers with fallback text.
    public var bridgeOK: Bool { bridge == .ok }

    /// `health`: GET /health (no key). `keyCheck`: an authenticated call, since /health alone cannot tell a wrong key.
    public static func evaluate(health: Result<HealthResponse, BridgeError>, keyCheck: Result<Void, BridgeError>) -> ConnectionTest {
        switch health {
        case .failure(let error):
            return ConnectionTest(bridge: .failed, openAmika: .unknown, error: error.userMessage, hints: hints(for: error))
        case .success(let response):
            let brain = response.openamika.lowercased()
            let brainUp = ["up", "ok", "mock", "warming"].contains(brain)  // warming: up, her model still loading
            var hints: [String] = []
            if !brainUp { hints.append(OnboardingCheck.openAmikaUp.fix) }
            if brain == "mock" { hints.append("The Bridge is using its mock Amika: set it up for the real one (Bridge README)") }
            if case .failure(let error) = keyCheck {
                return ConnectionTest(bridge: .failed, openAmika: brainUp ? .ok : .failed, error: error.userMessage,
                                      hints: Self.hints(for: error) + hints)
            }
            return ConnectionTest(bridge: .ok, openAmika: brainUp ? .ok : .failed,
                                  error: brainUp ? nil : "OpenAmika down - Restart OpenAmika", hints: hints)
        }
    }

    /// Spec 16.2: "If fails, show exact error + How to fix (Firewall? PC asleep? Wrong IP?)". The computer is a Mac (lead D-52), so the hints say Mac.
    public static func hints(for error: BridgeError) -> [String] {
        switch error {
        case .unreachable:
            [
                "Mac asleep? Wake it, and set it to never sleep while you use Amika",
                "Bridge running? On the Mac, run ./install.sh in amika-watch-bridge (it then starts at login)",
                "Wrong IP? Use the Mac's current address, or Re-scan",
                "Firewall? Allow the Bridge's port (8000) on private networks",
                "Same Wi-Fi? The iPhone must be on the Mac's network, or use Tailscale",
            ]
        case .unauthorized: ["Copy BRIDGE_API_KEY from the Bridge's .env into Settings"]
        case .rateLimited: ["Wait 10 minutes, then enter the right API key"]
        case .insecureURL: ["Use https:// (Tailscale) for an address outside your home network"]
        case .badStatus, .invalidResponse: ["Update the Bridge (git pull) and restart it"]
        }
    }
}

public enum OnboardingStep: Sendable, Equatable, Codable {
    /// `disclaimer`: "Amika is an AI companion, not a medical professional" and the terms (spec 16.15), after Welcome.
    /// `mind`: her mind's download, size and licence first, nothing requested before the tap (D-290). `watch`: the
    /// Watch's state, connected only after a hello round trip (SetupHello). `mac`: optional, "Just my iPhone and Watch"
    /// goes on; "Add my Mac" opens `bridgeSetup`. A flow saved before these steps existed still decodes.
    /// `crisisCountry`: the helpline country for the crisis card, after Try (so the taps to her first reply stay as
    /// they were), suggested from the device's region, skippable (the lead's gap check, problem 7 (c)).
    /// `look`: her look (docs/briefs/first-run.md), after the greeting, only in a flow that offers it (no art pack was
    /// kept when it began): the stand-in, Add her look (Files, the importer's own checks) or Later.
    case checks, welcome, look, disclaimer, mind, permission(OnboardingPermission), watch, mac, bridgeSetup, demo, crisisCountry,
         defaults, done
}

/// Her mind's step: what they chose.
public enum MindChoice: String, Sendable, Codable {
    /// Download tapped: it runs in the background, the flow goes on at once.
    case download
    case later
    /// This build offers no mind file (the manifest's mind is pending): she answers as Lite.
    case none
}

/// Her look's step: what happened there.
public enum LookChoice: String, Sendable, Codable {
    /// A pack was imported on the step: her new look shows, then Continue.
    case added
    /// Later: she keeps the stand-in; the Home card and Settings offer it again.
    case later
}

/// The Mac step: what they chose.
public enum MacChoice: String, Sendable, Codable {
    /// "Just my iPhone and Watch" (the default).
    case phoneOnly
    case addMac
}

public enum OnboardingReason: String, Sendable, Codable {
    case firstRun
    /// The Bridge's address changed: only Bridge setup runs again (spec 16.2 "Re-onboarding").
    case bridgeMoved
}

public enum AppMode: String, Sendable, Codable {
    case live, demo
}

/// Step 4's tries.
public enum DemoTry: String, Sendable, Codable, CaseIterable {
    case talk, look, digest
}

public enum OnboardingEvent: Sendable, Equatable {
    /// [Continue] / [Finish].
    case next
    /// The system permission prompt came back.
    case answered(granted: Bool)
    /// [Skip], where the spec allows it.
    case skip
    /// "Skip Setup, Use Demo Mode".
    case useDemoMode
    /// Her mind's step: Download, Later, or nothing offered.
    case chooseMind(MindChoice)
    /// The Mac step's "Add my Mac": on to Bridge setup (code or Wi-Fi).
    case addMac
    case checked([OnboardingCheck: CheckStatus])
    case tested(ConnectionTest)
    case tried(DemoTry)
    /// The helpline country screen's Continue, with the country shown (a CrisisCountry code).
    case chooseCrisisCountry(String)
    /// Her look's step: the picked pack was imported (ArtPackImport) and is kept now.
    case lookAdded
}

public struct OnboardingFlow: Sendable, Equatable, Codable {
    public static let welcomeTitle = "Meet Amika on your wrist"
    /// Spec 16.15: shown in onboarding.
    public static let disclaimer = "Amika is an AI companion, not a medical professional."
    public static let demoButton = "Skip Setup, Use Demo Mode"

    public private(set) var step: OnboardingStep
    /// The device showing this flow: a permission of the other device is explained here and asked there.
    public private(set) var device: OnboardingDevice
    public private(set) var reason: OnboardingReason
    public private(set) var answers: [OnboardingPermission: PermissionAnswer]
    /// The permission screens this flow shows: those the system had no answer for when it started.
    public private(set) var shown: Set<OnboardingPermission>
    public private(set) var checks: [OnboardingCheck: CheckStatus]
    public private(set) var connection: ConnectionTest?
    public private(set) var tried: Set<DemoTry> = []
    /// Set when the flow is done.
    public private(set) var mode: AppMode?
    /// Her mind's step (nil: not reached, or a flow from before it existed).
    public private(set) var mindChoice: MindChoice?
    /// The Mac step (nil: not reached yet).
    public private(set) var macChoice: MacChoice?
    /// Her look's step is in this flow: no art pack was kept when it began (nil: a flow from before the step existed,
    /// which does not show it).
    public private(set) var lookOffered: Bool?
    /// Her look's step (nil: not reached, skipped because a pack is kept, or a flow from before it existed).
    public private(set) var lookChoice: LookChoice?
    /// A flow saved before her mind's step: where it stood, gone back to once her mind is chosen (review E6).
    public private(set) var resumeAfterMind: OnboardingStep?
    /// Step 5's toggles, starting from the spec's defaults (Voice on, Hourly on, Quiet Hours 11pm-7am, Manual Look on,
    /// Auto Look off).
    public var settings: AmikaSettings

    /// First run. `known`: permissions the system already has an answer for; their steps are not shown again
    /// (iOS shows its prompt only once).
    /// `offersLook`: show her look's step after the greeting (the app passes true when no art pack is kept).
    public init(known: [OnboardingPermission: PermissionAnswer] = [:], settings: AmikaSettings = AmikaSettings(),
                device: OnboardingDevice = .phone, offersLook: Bool = false) {
        step = .checks
        lookOffered = offersLook
        self.device = device
        reason = .firstRun
        answers = known
        shown = Set(OnboardingPermission.allCases.filter { known[$0] == nil })
        checks = Dictionary(uniqueKeysWithValues: OnboardingCheck.allCases.map { ($0, .unknown) })
        self.settings = settings
    }

    /// "Bridge moved? Re-scan" from Settings: straight to Bridge setup, then back to the app; settings kept.
    public static func reonboarding(settings: AmikaSettings, known: [OnboardingPermission: PermissionAnswer]) -> OnboardingFlow {
        var flow = OnboardingFlow(known: known, settings: settings)
        flow.step = .bridgeSetup
        flow.reason = .bridgeMoved
        return flow
    }

    public var canGoNext: Bool {
        switch step {
        case .checks, .welcome, .disclaimer, .watch, .mac, .demo, .crisisCountry, .defaults: true
        case .mind: false  // Download or Later, each its own button
        case .look: lookChoice == .added  // Add her look or Later; Continue once her new look shows
        case .permission(let permission): !asksHere(permission)
        case .bridgeSetup: connection?.bridgeOK == true
        case .done: false
        }
    }

    /// The app is live when a Mac answered or the iPhone answers by itself: her mind chosen, or Later (she answers as
    /// Lite on this iPhone, labelled). Only "Use Demo Mode" finishes as Demo Mode (the lead's decision on review E1).
    public var isLive: Bool { connection?.bridgeOK == true || mindChoice != nil }

    /// A saved first run that leaves the app live, not in Demo Mode (DemoMode.shouldUse's skippedSetup is its
    /// opposite): it finished live, or it finished in Demo Mode before her mind's step existed (no mind choice). Those
    /// older installs are upgraded to the iPhone-only path: the Setup card with her mind first and the Lite line, no
    /// "Connect Bridge" (the lead, review N3). Demo Mode taken now, after her mind's step, stays Demo Mode.
    public var endsLive: Bool { step == .done && (mode == .live || mindChoice == nil) }

    public var canSkip: Bool {
        if case .permission(let permission) = step { return permission.canSkip }
        return step == .crisisCountry || (step == .look && lookChoice == nil)
    }

    /// A pack is kept now (imported in Settings, or from the Mac) while the flow waits on her look's step, or before
    /// it: the step has nothing to offer and is left out. A pack added on the step itself keeps the step's result.
    public mutating func lookIsKept() {
        guard lookOffered == true, lookChoice == nil else { return }
        lookOffered = false
        if step == .look { step = .disclaimer }
    }

    /// True when this device shows the system prompt (or, for Health, the switch that leads to it) for `permission`.
    /// Health is the Watch's prompt but the iPhone's switch (Health Context, off by default), so it is answered here.
    public func asksHere(_ permission: OnboardingPermission) -> Bool {
        permission.device == device || permission == .health
    }

    /// Spec: "Skip Setup, Use Demo Mode" from any step after Welcome. Not from the disclaimer: it is always read.
    /// Once she is live (her mind chosen, or the Bridge answered) there is nothing to skip: [Finish] ends live.
    public var canUseDemoMode: Bool {
        switch step {
        case .checks, .welcome, .look, .disclaimer, .done: false
        // Her mind's step has its own way on (Later), so "Demo" is never read before she is chosen.
        case .mind: false
        case .permission, .watch, .mac, .bridgeSetup, .demo, .crisisCountry, .defaults:
            !(connection?.bridgeOK == true || mindChoice == .download)
        }
    }

    /// The app was started again with this saved flow. A Bridge test from an earlier launch does not open [Continue]
    /// on the Bridge step: the Bridge is tested again. A first run saved by the version before the Mac was optional
    /// (step `bridgeSetup`, no Mac chosen) lands on the Mac step, where "Just my iPhone and Watch" goes on.
    public mutating func resumed() {
        if step == .bridgeSetup {
            connection = nil
            if reason == .firstRun, macChoice == nil { step = .mac }
        }
        // Review E6: a first run saved before her mind's step existed goes back to it (answers already given are not
        // asked again), so it never finishes without her mind's choice.
        switch step {
        case .checks, .welcome, .look, .disclaimer, .mind, .done: break
        case .permission, .watch, .mac, .bridgeSetup, .demo, .crisisCountry, .defaults:
            if reason == .firstRun, mindChoice == nil {
                resumeAfterMind = step  // then back where it stood
                step = .mind
            }
        }
    }

    public var allChecksGreen: Bool { OnboardingCheck.allCases.allSatisfy { checks[$0] == .ok } }

    /// Step 4 "Try Digest": the mock digest unless mail was connected.
    public var showsMockDigest: Bool { answers[.mail] != .granted }

    /// Applies an event; false when it does not apply at this step (the state is then unchanged).
    @discardableResult
    public mutating func handle(_ event: OnboardingEvent) -> Bool {
        switch (step, event) {
        case (_, .checked(let results)):
            checks.merge(results) { _, new in new }
        case (.bridgeSetup, .tested(let test)):
            connection = test
            checks[.bridgeReachable] = test.bridge
            checks[.openAmikaUp] = test.openAmika
        case (.checks, .next):
            step = .welcome
        case (.welcome, .next):
            step = lookOffered == true ? .look : .disclaimer
        case (.look, .lookAdded) where lookChoice == nil:
            lookChoice = .added  // her new look on the same screen, then Continue
        case (.look, .skip) where lookChoice == nil:
            lookChoice = .later
            step = .disclaimer
        case (.look, .next) where lookChoice == .added:
            step = .disclaimer
        case (.disclaimer, .next):
            step = .mind
        case (.mind, .chooseMind(let choice)):
            mindChoice = choice
            step = resumeAfterMind ?? nextPermission(after: nil)
            resumeAfterMind = nil
        case (.watch, .next):
            step = .mac
        case (.mac, .next):
            macChoice = .phoneOnly
            step = .demo
        case (.mac, .addMac):
            macChoice = .addMac
            step = .bridgeSetup
        case (.bridgeSetup, .skip) where reason == .firstRun:
            // "Not now" on the Mac's screen: back to the default, no dead end without a Mac.
            macChoice = .phoneOnly
            connection = nil
            step = .demo
        case (.permission(let permission), .answered(let granted)) where asksHere(permission):
            answers[permission] = granted ? .granted : .denied
            if permission == .health { settings.healthContext = granted }  // opt-in (spec 2.7): on only when allowed
            step = nextPermission(after: permission)
        case (.permission(let permission), .next) where !asksHere(permission):
            answers[permission] = .later
            step = nextPermission(after: permission)
        case (.permission(let permission), .skip) where permission.canSkip:
            answers[permission] = .skipped
            if permission == .health { settings.healthContext = false }  // "Off unless you turn it on", also on a second run
            step = nextPermission(after: permission)
        case (.bridgeSetup, .next) where canGoNext:
            if reason == .bridgeMoved { finish(.live) } else { step = nextPermission(after: nil) }  // mail, with the Mac
        case (.demo, .tried(let what)):
            tried.insert(what)
        case (.demo, .next):
            step = .crisisCountry
        case (.crisisCountry, .chooseCrisisCountry(let code)):
            // The row's value: "" untouched (stays unset, following the region), else the row the person picked.
            settings.crisisCountry = CrisisCountry.sanitized(code)
            step = .defaults
        case (.crisisCountry, .next):
            step = .defaults  // Continue with what the screen set (its picker writes settings.crisisCountry)
        case (.crisisCountry, .skip):
            step = .defaults  // nothing chosen: the card keeps its stated default (CrisisCountry.resolve)
        case (.defaults, .next):
            finish(isLive ? .live : .demo)
        case (_, .useDemoMode) where canUseDemoMode:
            finish(.demo)
        default:
            return false
        }
        return true
    }

    private mutating func finish(_ mode: AppMode) {
        self.mode = mode
        step = .done
    }

    /// The permissions first run asks (OnboardingPermission.inFirstRun): Notifications and Microphone; mail only after
    /// "Add my Mac" and the Bridge answered. A flow saved on a step no longer asked (Health, Camera) finishes that step
    /// and goes on. After the permissions: the Watch (before the Mac is chosen), else Try.
    private func nextPermission(after current: OnboardingPermission?) -> OnboardingStep {
        let all = OnboardingPermission.allCases
        let start = current.flatMap { all.firstIndex(of: $0).map { $0 + 1 } } ?? 0
        let next = all[start...].first { answers[$0] == nil && $0.inFirstRun(withMac: macChoice == .addMac) }
        return next.map { .permission($0) } ?? (macChoice == nil ? .watch : .demo)
    }
}

/// Spec 16.2 "Re-onboarding: If Bridge IP changes, show 'Bridge moved? Re-scan' in Settings, not a crash."
public enum BridgeMoved {
    public static let text = "Bridge moved? Re-scan"
    /// Consecutive failures to reach the saved address before suggesting a re-scan.
    public static let unreachableStreak = 3

    /// The Settings prompt, or nil. Shown when Bonjour found a Bridge but not at the saved address, or the saved one
    /// has failed `unreachableStreak` times in a row. A PC that also advertises other addresses (Wi-Fi and Ethernet,
    /// IPv4 and IPv6) or a second Bridge on the LAN is not a move while the saved address is still among those found.
    public static func prompt(saved: URL?, discovered: [URL], failuresInARow: Int) -> String? {
        guard let saved else { return nil }
        let moved = !discovered.isEmpty && !discovered.contains { key($0) == key(saved) }
        return moved || failuresInARow >= unreachableStreak ? text : nil
    }

    private static func key(_ url: URL) -> String {
        let port = url.port ?? (url.scheme?.lowercased() == "https" ? 443 : 80)
        return "\(url.host?.lowercased() ?? ""):\(port)"
    }
}

/// Demo Mode (spec 16.2): with no Bridge, the app still opens with a mock Amika and a mock digest, under a banner.
/// Never a blank screen.
public enum DemoMode {
    public static let banner = "Demo Mode - Connect Bridge in Settings"
    public static let greeting = "Hi, I'm Amika. This is Demo Mode - connect the Bridge in Settings and we can really talk."
    public static let digestId = "demo"

    /// Demo Mode when no Bridge is set up, or it cannot be reached and there is no real digest to show yet.
    /// With a real digest cached, the app shows that one with the offline banner instead (spec 4.4): mock messages
    /// are never mixed with the user's own. `bridgeReachable` nil = not checked yet (not Demo Mode for that moment).
    /// `mindChosen`: her mind is downloading or ready on this iPhone (SetupMind.chosen): she is live without a Mac
    /// (docs/briefs/easy-setup.md), so it is not Demo Mode. The digest keeps its Demo label (mail lives on the Mac).
    /// `skippedSetup`: the user took "Skip Setup, Use Demo Mode" (the saved first run's mode is `.demo`). Demo Mode
    /// exists only then (the lead's decision on review E1): Later with no Mac is live on Lite, labelled, and nothing
    /// on that path says Demo, Bridge or Connect. Once skipped, it stays Demo until something real answers.
    public static func shouldUse(skippedSetup: Bool = false, bridgeConfigured: Bool, bridgeReachable: Bool?,
                                 hasRealDigest: Bool, mindChosen: Bool = false) -> Bool {
        guard skippedSetup, !mindChosen else { return false }
        return !bridgeConfigured || (bridgeReachable == false && !hasRealDigest)
    }

    /// The mock digest: made-up people, 2 NEEDS REPLY and 1 WAITING, received in the last hours.
    public static func digest(now: Date, timeZone: TimeZone) -> DigestResponse {
        func ago(_ minutes: Double) -> String { ISO8601.string(now.addingTimeInterval(-minutes * 60), timeZone: timeZone) }
        let items = [
            DigestItem(id: "demo-1", senderName: "Sarah Lee", senderEmail: "sarah@example.com", subject: "dinner",
                       snippet: "Are we still on for dinner tonight at 7?", urgency: .needsReply,
                       urgencyReason: "Asks a question", suggestedReply: "Yes, 7 works.", receivedAt: ago(35), source: .gmail),
            DigestItem(id: "demo-2", senderName: "Mike Chen", senderEmail: "mike@example.org", subject: "code review",
                       snippet: "Can you look at the PR before standup?", urgency: .needsReply,
                       urgencyReason: "Requests an action", suggestedReply: "I'll review it tonight.", receivedAt: ago(90),
                       source: .outlook),
            DigestItem(id: "demo-3", senderName: "Ana Ruiz", senderEmail: "ana@example.net", subject: "photos",
                       snippet: "Sent you the photos from Saturday!", urgency: .waiting, urgencyReason: "You replied last",
                       receivedAt: ago(180), source: .gmail),
        ]
        return DigestResponse(digestId: digestId, timestamp: ISO8601.string(now, timeZone: timeZone), needsReplyCount: 2,
                              waitingCount: 1, items: items,
                              summary: "You have 2 that need you: Sarah about dinner, Mike about code review.")
    }

    /// Her answer in Demo Mode: text for the system voice (no Bridge, no audio), so Talk is never silent.
    public static func reply(to text: String) -> TalkResponse {
        TalkResponse(text: "This is Demo Mode, so I can't really hear you yet. Connect the Bridge in Settings and we'll talk.",
                     audioBase64: nil, avatarState: AvatarState.happy.rawValue, fallback: true)
    }
}
