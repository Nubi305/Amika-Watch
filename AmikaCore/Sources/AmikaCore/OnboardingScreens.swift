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
        "Your data stays on your devices and your Mac. Delete it any time in Settings > Delete All My Amika Data.",
    ]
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

    public static let bridgeTitle = "Connect the Bridge"
    public static let bridgeWhy = "The Bridge is the small program on your Mac that connects Amika to this iPhone."
    /// Local network, asked in context (spec 16.2 step 3, 17.5): iOS shows its prompt when the search starts.
    public static let localNetworkWhy =
        "iOS will ask to find devices on your local network. That is how this iPhone finds the Bridge on your Mac."
    public static let pairByCode = "Scan the code on the Mac"
    public static let testConnection = "Test Connection"
    public static let testing = "Testing..."
    public static let demoTitle = "Try her out"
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
        case .disclaimer: disclaimerTitle
        case .permission(let permission): permission.title
        case .bridgeSetup: bridgeTitle
        case .demo: demoTitle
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
        let permissions = OnboardingPermission.allCases.filter(shown.contains).map(OnboardingStep.permission)
        let screens: [OnboardingStep] = reason == .firstRun
            ? [.welcome, .disclaimer] + permissions + [.bridgeSetup, .demo, .defaults] : [.bridgeSetup]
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
    public static let digestNote = "Made-up messages, so you can see how it works. Connect the Bridge in Settings to see yours."
    public static let replyNotSent = "Demo Mode - nothing was sent"
    /// The demo "Say hi" in Chat and in first-run.
    public static let sayHi = "Hi Amika"
    public static let trySayHi = "Try it: say hi"
    public static let lookLine = "This is Demo Mode, so I can't see yet. Connect the Bridge and ask me to look."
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
