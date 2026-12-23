import Foundation

// What the first-run screens say and when they show (spec 16.2, 16.15, 19.3, 20.2, 20.3). The screens live in the apps
// (AmikaPhone/Onboarding, AmikaWatch/Views/WatchFirstRunView.swift); every text and every rule they follow is here,
// tested on Linux. OnboardingFlow (Onboarding.swift) is the iPhone's state machine; WatchFirstRun is the Watch's.

/// The texts of the first-run screens that are not already on OnboardingFlow / OnboardingPermission / DemoMode.
public enum OnboardingText {
    /// Under "Meet Amika on your wrist".
    public static let welcomeBody =
        "She tells you the time, who needs a reply, and looks when you ask. Setting up takes about two minutes."
    /// What she says on the welcome screen when the user taps `hearHer` (system voice: her own voice comes from the
    /// Bridge, which is not connected yet).
    public static let welcomeLine = "Hi, I'm Amika. I'm so glad you're here. Let's get set up together."
    public static let hearHer = "Hear Amika say hi"
    public static let disclaimerTitle = "Before we start"
    /// Spec 16.15 Terms and 20.3 Children, one line each, under `OnboardingFlow.disclaimer`.
    public static let terms = [
        "Amika is an AI. She is not a human, a therapist or a doctor.",
        "Nothing she says is medical advice.",
        "For personal adult use only, not for children.",
        // "Your devices" takes in a Mac once one is added; first run is read by people with none (the no-Mac walk).
        "Your data stays on your devices. Delete it any time in Settings > Delete All My Amika Data.",
    ]
    /// Under the terms: opens PRIVACY.md, bundled (App Review 5.1.1: the policy is easy to reach in the app).
    public static let privacyLink = "Read the privacy policy"
    /// Closes the policy's sheet, back on the disclaimer.
    public static let privacyClose = "Done"
    public static let agree = "I understand"
    public static let allow = "Allow"
    public static let skip = "Skip"
    public static let next = "Continue"
    public static let finish = "Finish"
    public static let showAgain = "Show setup again"

    /// "Step 2 of 9", read by VoiceOver and shown small above each screen.
    public static func progress(_ position: (index: Int, count: Int)) -> String {
        "Step \(position.index) of \(position.count)"
    }

    /// The main button of a permission screen on `device`.
    public static func permissionButton(_ permission: OnboardingPermission, on device: OnboardingDevice) -> String {
        switch permission {
        case .health: "Turn on Health Context"
        case .mail: next
        default: permission.device == device ? allow : next
        }
    }

    /// The line that says where and when the system will ask, when it is not this screen's button that asks.
    public static func askedLater(_ permission: OnboardingPermission, on device: OnboardingDevice) -> String? {
        switch permission {
        case .microphone where device == .phone: "Your Watch asks the first time you talk to her."
        case .health where device == .phone: "Off unless you turn it on. Your Watch then asks which Health data she may read."
        case .mail: "Mail is connected on the Mac, next to the Bridge: run its connect command (Bridge README), then turn on live mail."
        default: nil
        }
    }

    public static let bridgeTitle = "Connect your Mac"
    public static let bridgeWhy = "Amika's small program on your Mac (the Bridge) connects your Mac to this iPhone."
    /// Local network, asked in context (spec 16.2 step 3, 17.5): iOS shows its prompt when the search starts.
    public static let localNetworkWhy =
        "iOS will ask to find devices on your local network. That is how this iPhone finds the Bridge on your Mac."
    public static let pairByCode = "Scan the code on the Mac"
    public static let testConnection = "Test Connection"
    public static let testing = "Testing..."
    public static let demoTitle = "Try her out"

    // Her mind's step (D-290: size and licence first, nothing requested before the tap).
    public static let mindTitle = "Her mind"
    public static let mindLater = "Later"
    public static let mindLaterNote = "You can download it any time from the Setup card on Home."
    public static func mindDownload(bytes: Int) -> String { "Download (\(MindDownloadText.megabytes(bytes)))" }
    /// The step's ask: the size in GB and Wi-Fi unless cellular is allowed, in two short sentences; the licence next.
    /// `voiceBytes`: the part of `bytes` that is her voice, which comes with her mind (ipa-room).
    public static func mindAsk(bytes: Int, voiceBytes: Int = 0) -> String {
        voiceBytes > 0
            ? "Her mind and voice are a \(SetupBytes.text(Int64(bytes))) download (her voice \(MindDownloadText.megabytes(voiceBytes))). It needs Wi-Fi unless you allow cellular."
            : "Her mind is a \(SetupBytes.text(Int64(bytes))) download. It needs Wi-Fi unless you allow cellular."
    }
    public static func mindLicence(_ licence: String) -> String { "Licence: \(licence)." }
    /// Try her's Look and Digest with her mind and no Mac: made-up samples, labelled, never "Demo".
    public static let madeUp = "Made up"
    /// Later and no Mac: she answers as Lite on this iPhone, and the one line above every tab says so (the lead's
    /// decision on review E1). Nothing on that path says Demo, Bridge or Connect.
    public static let liteForNow = "Lite for now. Download her mind to hear her properly."
    public static let mindNone = "Her mind for this iPhone is not chosen yet. Until it is, she answers as \"lite\": quick and private, on this iPhone."
    public static let mindChosen = "Her mind is on its way. You can keep going: it downloads in the background."

    // The Watch's step: one line and one action for each state (SetupStatus).
    public static let watchTitle = "Your Apple Watch"
    public static let watchNote = "You can go on without your Watch and connect it later from the Setup card."

    // The Mac's step: optional. "Bridge" is never read on the default path.
    public static let macTitle = "Your Mac (optional)"
    public static let macWhy = "Amika works with just your iPhone and Watch. A Mac can add a bigger brain and your mail, now or later."
    public static let justPhone = "Just my iPhone and Watch"
    public static let addMac = "Add my Mac"
    public static let macCommandWhy = "On your Mac, open Terminal and paste this line. Copy puts it on your Mac's clipboard too, when both use the same Apple Account (Universal Clipboard)."
    public static let copy = "Copy"
    public static let copied = "Copied"
    public static let macNotNow = "Not now"

    // Try her: the path that is real at this moment, labelled.
    public static let sayHi = "Say hi"
    public static func tryLabel(herMind: Bool) -> String { herMind ? "Her mind" : "Lite" }
    /// Her mind on this iPhone when setup's "Say hi" is answered with no Mac (what the app reads from MindDownload).
    public enum FirstReplyMind: Sendable, Equatable {
        case ready
        case downloading(percent: Int?)
        case notDownloaded
    }

    /// What setup shows for "Say hi" with no Mac (the lead's gap check, problem 7 (a)): her mind's reply, labelled;
    /// a real Lite reply, labelled; else a plain line about her mind. Never the Mac or the Bridge: a person who never
    /// paired one could otherwise read "Lite: Bridge offline - Check Mac is on". `reply`: her line and its mode, or
    /// nil when none came.
    public static func firstReplyWithNoMac(reply: (text: String, mode: ReplyMode)?, mind: FirstReplyMind) -> String {
        if let reply, !reply.text.isEmpty, !speaksOfAMac(reply.text) {
            return "\(tryLabel(herMind: reply.mode == .phone)): \(reply.text)"
        }
        switch mind {
        case .ready:
            return "Her mind didn't answer this time. Try Say hi again."
        case .downloading(let percent):
            let done = percent.map { " (\($0)%)" } ?? ""
            return "Her mind is still downloading\(done). She'll answer here as soon as it's ready."
        case .notDownloaded:
            return "Her mind isn't on this iPhone yet. Download it in Setup and she'll answer here."
        }
    }

    /// A line about the Mac or the Bridge (their error texts, "Lite Amika: Mac asleep...").
    static func speaksOfAMac(_ text: String) -> Bool {
        ["Mac", "Bridge", "PC is on"].contains { text.contains($0) }
    }

    /// The helpline country screen (the lead's gap check, problem 7 (c)): one screen, skippable.
    public static let crisisCountryTitle = "Your helpline country"
    public static let crisisCountryText = "If things ever get hard, Amika shows free helplines you can call or text. "
        + "Pick your country so the numbers are right from day one. You can change it in Settings."
    public static let crisisCountrySkipped = "Skip, and she shows your region's numbers, or the international list, until you choose."

    /// The country the screen's row shows untouched: the device's region when the helpline table has it, the
    /// international list for a region it doesn't or for no region at all (the lead: one country's numbers shown to a
    /// person somewhere else is the worse mistake). Shown only: the row's value is `crisisCountryUntouched`.
    public static func crisisCountrySuggestion(region: String?) -> String {
        CrisisCountry.suggested(region: region)
    }

    /// The screen's row before the person picks one: the unset setting, named for what it shows now
    /// (CrisisCountry.settingsName). Continue sends it, and an unset country is saved as unset (round 41-1).
    public static let crisisCountryUntouched = ""

    public static let tryLiteNote = "Until her mind is ready she answers as \"lite\": shorter, on this iPhone."
    public static let mindReadyNotice = "Her mind is ready"
    public static let mindReadyBody = "Amika now thinks with her own mind, on this iPhone."
    public static let defaultsTitle = "Pick your defaults"
    public static let defaultsNote = "You can change all of these later in Settings."

    public static func tryTitle(_ what: DemoTry) -> String {
        switch what {
        case .talk: "Say hi to Amika"
        case .look: "Try Look"
        case .digest: "Try Digest"
        }
    }

    /// Screen title of a step.
    public static func title(_ step: OnboardingStep) -> String {
        switch step {
        case .checks, .welcome: OnboardingFlow.welcomeTitle
        case .look: HerLookText.title
        case .disclaimer: disclaimerTitle
        case .permission(let permission): permission.title
        case .mind: mindTitle
        case .watch: watchTitle
        case .mac: macTitle
        case .bridgeSetup: bridgeTitle
        case .demo: demoTitle
        case .crisisCountry: crisisCountryTitle
        case .defaults: defaultsTitle
        case .done: ""
        }
    }

    /// One line for a check on the Bridge screen: "Bridge reachable: OK", "...: not yet", "...: <fix>".
    public static func checkLine(_ check: OnboardingCheck, _ status: CheckStatus) -> String {
        switch status {
        case .ok: "\(check.title): OK"
        case .unknown: "\(check.title): not checked yet"
        case .failed: "\(check.title): no. \(check.fix)"
        }
    }
}

extension OnboardingFlow {
    /// The screens between Welcome and Finish in the order this flow shows them (answered permissions are left out),
    /// and where `step` is among them. nil for `.checks` (it runs behind Welcome) and `.done`.
    public var position: (index: Int, count: Int)? {
        // Mail is connected on the Mac: its screen is in the count after "Add my Mac" (or when a flow saved before the
        // Mac was optional stands on it).
        let withMac = macChoice == .addMac
        let mailHere = shown.contains(.mail) && (withMac || step == .permission(.mail))
        // Health and Camera are asked at first use: in the count only when a flow saved before stands on them.
        let permissions = OnboardingPermission.allCases
            .filter { shown.contains($0) && $0 != .mail && ($0.inFirstRun(withMac: false) || step == .permission($0)) }
            .map(OnboardingStep.permission) + (mailHere && !withMac ? [.permission(.mail)] : [])
        let mac: [OnboardingStep] = withMac ? [.bridgeSetup] + (mailHere ? [.permission(.mail)] : []) : []
        let screens: [OnboardingStep] = reason == .firstRun
            ? [.welcome] + (lookOffered == true ? [.look] : []) + [.disclaimer, .mind] + permissions + [.watch, .mac] + mac + [.demo, .crisisCountry, .defaults] : [.bridgeSetup]
        guard let index = screens.firstIndex(of: step) else { return nil }
        return (index + 1, screens.count)
    }

    /// Step 0 runs behind the welcome screen (the three checks are shown on the Bridge screen, where a red one can be
    /// fixed): a flow at `.checks` moves to Welcome. A first minute that opens on three red checks is not a welcome.
    public mutating func skipChecksScreen() {
        if step == .checks { handle(.next) }
    }
}

/// When first-run shows (spec 16.2, 19.3, 20.2).
public enum OnboardingGate {
    /// UserDefaults key of the saved OnboardingFlow (iPhone) / WatchFirstRun (Watch). Not in DeleteAll.keptKeys, so
    /// Delete All removes it and first-run starts again (spec 20.2).
    public static let defaultsKey = "amika.onboarding"
    /// A fresh install for UI tests: forget the saved flow and show first-run.
    public static let resetArgument = "-AmikaResetOnboarding"
    /// Show first-run in the simulator when it has not been finished, keeping what is saved (resume, after Delete All).
    public static let enableArgument = "-AmikaOnboarding"
    public static let skipArgument = "-AmikaSkipOnboarding"

    /// On a device first-run is always on. In the simulator it is off unless a launch argument asks for it: every
    /// other UI test (and the ones other pieces add) launches straight into the app, as before this piece.
    public static func isEnabled(arguments: [String], simulator: Bool) -> Bool {
        if arguments.contains(skipArgument) { return false }
        return !simulator || arguments.contains(resetArgument) || arguments.contains(enableArgument)
    }

    public static func resets(arguments: [String]) -> Bool { arguments.contains(resetArgument) }

    /// UserDefaults key of "first-run was finished" (a Bool), kept apart from the saved flow: a later version that
    /// adds a field to OnboardingFlow, WatchFirstRun or AmikaSettings cannot decode the old flow, and must not show
    /// first-run again to someone who finished it. Not in DeleteAll.keptKeys either.
    public static let finishedKey = "amika.onboarding.finished"

    /// An install from before first-run existed: no saved flow, no finished flag, but a Bridge key is already saved.
    /// It counts as finished (the user set the app up by hand in Settings). After Delete All the apps save a fresh
    /// flow, so this does not apply there and first-run starts again (spec 20.2).
    public static func countsAsFinished(finishedFlag: Bool, hasSavedFlow: Bool, bridgeKeySaved: Bool, arguments: [String]) -> Bool {
        if resets(arguments: arguments) { return false }
        return finishedFlag || (!hasSavedFlow && bridgeKeySaved)
    }

    /// After Delete All first-run comes back when the user leaves the result line: on another tab, or when the app
    /// returns from the background. Not on `.inactive` alone (Control Center, a Face ID sheet), which would cover
    /// the line they are reading.
    public static func restartsAfterDeleteAll(tabChanged: Bool, cameBackFromBackground: Bool) -> Bool {
        tabChanged || cameBackFromBackground
    }

    /// Shown when enabled and not finished. `finished`: a saved flow that reached Done.
    public static func shows(finished: Bool, arguments: [String], simulator: Bool) -> Bool {
        isEnabled(arguments: arguments, simulator: simulator) && !finished
    }

    /// An in-context permission ask outside first-run (hourly booking at launch, first Talk, first Look). Not while
    /// first-run is on screen: the system prompt would come before its "why", or on top of another step. Afterwards it
    /// is the fallback for a step the user skipped; the system shows each prompt once, so nothing asks twice.
    public static func mayAskInContext(firstRunOnScreen: Bool) -> Bool { !firstRunOnScreen }
}

/// The Watch's first run: Amika says hi, the disclaimer, then the two prompts watchOS shows on the Watch itself
/// (notifications for the hourly tap, the microphone for Talk), each with its why. Everything else is set up on the
/// iPhone. Codable, so it resumes where it stopped.
public struct WatchFirstRun: Sendable, Equatable, Codable {
    public enum Step: String, Sendable, Codable, CaseIterable {
        case welcome, disclaimer, notifications, microphone, done
    }

    public enum Event: Sendable, Equatable {
        case next
        case answered(granted: Bool)
        /// "Not now": the prompt then comes the first time it is needed.
        case skip
    }

    public static let greeting = "Hi, I'm Amika."
    /// Spoken through the system voice on the welcome screen (her own voice needs the Bridge).
    public static let spokenGreeting = "Hi, I'm Amika. I'm happy to be on your wrist."
    public static let setupHint = "Finish setting up in the Amika app on your iPhone."
    public static let notNow = "Not now"
    /// Easy setup: Health is not a first-run step (it is asked at first use), and stress moments are on by default, so
    /// once the iPhone's settings arrive the Watch asks for Health from its Home. This line shows on the Watch first,
    /// for a moment before watchOS's own prompt and behind it, so the ask never comes without her reason.
    public static let healthReason = "Next, Health: so I can notice when a breathing minute might help. Not medical advice."
    /// How long the reason is on screen before watchOS's prompt covers it.
    public static let healthReasonSeconds: Double = 3

    public private(set) var step: Step = .welcome
    public private(set) var answers: [OnboardingPermission: PermissionAnswer] = [:]

    /// `known`: prompts watchOS has already answered; their steps are not shown.
    public init(known: [OnboardingPermission: PermissionAnswer] = [:]) {
        answers = known
    }

    public var isDone: Bool { step == .done }

    /// The permission this step asks for.
    public var permission: OnboardingPermission? {
        switch step {
        case .notifications: .notifications
        case .microphone: .microphone
        case .welcome, .disclaimer, .done: nil
        }
    }

    @discardableResult
    public mutating func handle(_ event: Event) -> Bool {
        switch (step, event) {
        case (.welcome, .next):
            step = .disclaimer
        case (.disclaimer, .next):
            step = after(.disclaimer)
        case (.notifications, .answered(let granted)), (.microphone, .answered(let granted)):
            if let permission { answers[permission] = granted ? .granted : .denied }
            step = after(step)
        case (.notifications, .skip), (.microphone, .skip):
            if let permission { answers[permission] = .skipped }
            step = after(step)
        default:
            return false
        }
        return true
    }

    private func after(_ current: Step) -> Step {
        if current == .disclaimer, answers[.notifications] == nil { return .notifications }
        if current != .microphone, answers[.microphone] == nil { return .microphone }
        return .done
    }
}

extension DemoMode {
    /// The label on everything made up (spec 16.2: "clearly labelled").
    public static let label = "Demo"
    public static let digestNote = "Made-up messages, to show how it works. Add your Mac in Settings to see yours."
    public static let replyNotSent = "Demo Mode - nothing was sent"
    /// The demo "Say hi" in Chat and in first-run.
    public static let sayHi = "Hi Amika"
    public static let trySayHi = "Try it: say hi"
    public static let lookLine = "Made up: I can't see yet. Add your Mac in Settings, Setup and ask me to look."
    /// The Watch's canned spoken line (system voice).
    public static let watchLine = "Hi, I'm Amika. This is Demo Mode. Connect the Bridge in the iPhone app and we can really talk."
    public static let watchTitle = "Demo Mode"
    public static let watchHear = "Hear Amika"

    public static func isDemo(_ item: DigestItem) -> Bool { item.id.hasPrefix("demo-") }
    public static func isDemo(_ digest: DigestResponse) -> Bool { digest.digestId == digestId }

    /// What a digest screen shows: the real one when there is one; in Demo Mode with none, the mock one.
    /// Only with no Bridge set up: a paired user whose Bridge cannot be reached sees the "couldn't load" state and
    /// its Retry, not made-up mail (review of v15-onboarding).
    public static func shownDigest(real: DigestResponse?, demoMode: Bool, bridgeConfigured: Bool, now: Date,
                                   timeZone: TimeZone) -> DigestResponse? {
        real ?? (demoMode && !bridgeConfigured ? digest(now: now, timeZone: timeZone) : nil)
    }

    /// The Watch has no Bridge address of its own: Demo Mode when it has no real digest and the iPhone is out of reach
    /// or says the Bridge is not connected.
    public static func watchShouldUse(iPhoneReachable: Bool, bridgeConnected: Bool, hasRealDigest: Bool) -> Bool {
        !hasRealDigest && (!iPhoneReachable || !bridgeConnected)
    }
}

/// Onboarding's watch-face step (docs/briefs/wrist.md part 2): put Amika on the watch face, with why. Without her on
/// the active face watchOS gives the Watch app no background time at all (docs/HOURLY.md 1c), so the digest behind
/// her hourly goes stale and the iPhone has to ring the hours instead.
public enum WatchFaceSetup {
    public static let title = "Put Amika on your watch face"
    public static let why = "With Amika on your watch face, her hourly comes from your wrist with the latest messages, "
        + "and you see her face every time you raise your wrist. Without it, your Watch gives her no time to update."
    /// How, in the order the user does it (iPhone Watch app > Face Gallery is the other way; both add a complication).
    public static let steps = [
        "On your Watch, touch and hold the watch face, then tap Edit.",
        "Swipe to Complications and tap a spot.",
        "Choose Amika.",
    ]
    public static let done = "Amika is on your watch face."
    public static let later = "I'll do it later"

    /// Whether the step is shown: a Watch with the app, and Amika not on the active face yet
    /// (`WCSession.isComplicationEnabled`). No Watch: nothing to put her on.
    public static func asks(watchPaired: Bool, watchAppInstalled: Bool, complicationEnabled: Bool) -> Bool {
        watchPaired && watchAppInstalled && !complicationEnabled
    }

    /// UI tests: shows the step on a simulator with no Watch paired (macOS CI's onboarding test finds it and audits it).
    public static let uiTestArgument = "-AmikaUITestWatchFace"

    /// Where the iPhone's onboarding shows it: on the last step (Pick your defaults), under the Hourly switches it
    /// serves, while `asks` holds; `uiTestArgument` shows it on a simulator.
    public static func shows(watchPaired: Bool, watchAppInstalled: Bool, complicationEnabled: Bool, arguments: [String]) -> Bool {
        arguments.contains(uiTestArgument)
            || asks(watchPaired: watchPaired, watchAppInstalled: watchAppInstalled, complicationEnabled: complicationEnabled)
    }

    /// The line under the steps: done once the complication is on the active face.
    public static func status(complicationEnabled: Bool) -> String? {
        complicationEnabled ? done : nil
    }
}
