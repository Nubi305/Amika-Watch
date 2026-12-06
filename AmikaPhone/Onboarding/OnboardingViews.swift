// Written on Linux; judged by the macOS CI (docs/DECISIONS.md D-07).
// The first-run screens (spec 16.2, 16.15, 19.3), one per OnboardingFlow step. Every text comes from AmikaCore
// (OnboardingFlow, OnboardingPermission, OnboardingText, ConnectionTest, DemoMode); the state is PhoneOnboarding.
// Each screen is one scrolling column, so nothing is cut off at the largest text size.
import SwiftUI
import WatchConnectivity
import AmikaCore

/// Wraps the app's root: first-run when it is due, the app otherwise. Never both.
struct PhoneFirstRunGate<Content: View>: View {
    let model: PhoneModel
    let content: Content
    private let onboarding = PhoneOnboarding.shared
    private let navigator = AppNavigator.shared
    @Environment(\.scenePhase) private var scenePhase
    @State private var wasInBackground = false

    init(model: PhoneModel, @ViewBuilder content: () -> Content) {
        self.model = model
        self.content = content()
    }

    var body: some View {
        Group {
            if onboarding.isOnScreen {
                OnboardingView(model: model, onboarding: onboarding).amikaTheme()
            } else {
                content
            }
        }
        // After Delete All, first-run starts again once the user leaves the result (spec 20.2).
        .onChange(of: navigator.tab) { onboarding.userMovedOn(tabChanged: true, cameBackFromBackground: false) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { wasInBackground = true }
            if phase == .active {
                onboarding.userMovedOn(tabChanged: false, cameBackFromBackground: wasInBackground)
                wasInBackground = false
            }
        }
    }
}

struct OnboardingView: View {
    @Bindable var model: PhoneModel
    @Bindable var onboarding: PhoneOnboarding
    @Environment(\.amikaPalette) private var palette

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AmikaSpacing.l) {
                    if let flow = onboarding.flow {
                        if let position = flow.position {
                            Text(OnboardingText.progress(position))
                                .amikaFont(AmikaType.phoneCaption)
                                .foregroundStyle(palette.colors.textSecondary)
                                .accessibilityIdentifier("onboardingProgress")
                        }
                        OnboardingStepView(model: model, onboarding: onboarding, flow: flow)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, AmikaSpacing.phonePadding)
                .padding(.vertical, AmikaSpacing.l)
            }
            .id(onboarding.flow.map { OnboardingText.title($0.step) } ?? "")  // each step starts at its top
            .amikaScreenBackground()
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

private struct OnboardingStepView: View {
    @Bindable var model: PhoneModel
    @Bindable var onboarding: PhoneOnboarding
    let flow: OnboardingFlow

    var body: some View {
        switch flow.step {
        case .checks, .welcome:
            WelcomeStep(onboarding: onboarding)
        case .disclaimer:
            DisclaimerStep(onboarding: onboarding)
        case .permission(let permission):
            PermissionStep(onboarding: onboarding, flow: flow, permission: permission)
        case .bridgeSetup:
            BridgeStep(model: model, onboarding: onboarding, flow: flow)
        case .demo:
            TryStep(onboarding: onboarding, flow: flow)
        case .defaults:
            DefaultsStep(onboarding: onboarding)
        case .done:
            EmptyView()
        }
    }
}

// MARK: - Pieces every step uses

private struct StepTitle: View {
    let text: String
    @Environment(\.amikaPalette) private var palette

    var body: some View {
        Text(text)
            .amikaFont(AmikaType.phoneTitle)
            .foregroundStyle(palette.colors.text)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("onboardingTitle")
    }
}

private struct StepText: View {
    let text: String
    var token = AmikaType.phoneBody
    @Environment(\.amikaPalette) private var palette

    init(_ text: String, token: TypeToken = AmikaType.phoneBody) {
        self.text = text
        self.token = token
    }

    var body: some View {
        Text(text)
            .amikaFont(token)
            .foregroundStyle(palette.colors.text)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// A secondary action: palette text on the palette surface (AmikaCardButtonStyle, the pair in AmikaCore's contrast
/// proof), full width and at least 44 pt tall.
private struct SecondaryButton: View {
    let title: String
    var systemImage: String?
    let action: () -> Void

    init(_ title: String, systemImage: String? = nil, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Group {
                if let systemImage {
                    Label(title, systemImage: systemImage)
                } else {
                    Text(title)
                }
            }
            .amikaFont(AmikaType.phoneHeadline)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: AmikaSpacing.minTap)
        }
        .buttonStyle(AmikaCardButtonStyle())
    }
}

/// "Skip Setup, Use Demo Mode": on every step after the disclaimer (spec 19.3: never trap the user).
private struct DemoModeButton: View {
    let onboarding: PhoneOnboarding
    let flow: OnboardingFlow

    var body: some View {
        if flow.canUseDemoMode {
            SecondaryButton(OnboardingFlow.demoButton) { onboarding.send(.useDemoMode) }
                .accessibilityIdentifier("onboardingDemo")
        }
    }
}

// MARK: - Step 1: Welcome

private struct WelcomeStep: View {
    let onboarding: PhoneOnboarding

    var body: some View {
        // Her avatar: the private art when the build has it (D-009), else the drawn Amika. She talks while she speaks.
        Stage(art: nil) {
            AmikaAvatar(state: onboarding.speaking ? .talking : .happy, size: 200)
        }
        StepTitle(text: OnboardingFlow.welcomeTitle)
        StepText(OnboardingText.welcomeBody)
        ChatBubble(text: OnboardingText.welcomeLine, fromAmika: true)
        SecondaryButton(OnboardingText.hearHer, systemImage: "speaker.wave.2.fill") {
            Task { await onboarding.sayHello() }
        }
        .disabled(onboarding.speaking)
        .accessibilityIdentifier("onboardingHearHer")
        AmikaButton(OnboardingText.next) { onboarding.send(.next) }
            .accessibilityIdentifier("onboardingNext")
    }
}

// MARK: - The disclaimer and terms (spec 16.15)

private struct DisclaimerStep: View {
    let onboarding: PhoneOnboarding

    var body: some View {
        StepTitle(text: OnboardingText.disclaimerTitle)
        AmikaCard {
            StepText(OnboardingFlow.disclaimer, token: AmikaType.phoneHeadline)
                .accessibilityIdentifier("onboardingDisclaimer")
        }
        ForEach(OnboardingText.terms, id: \.self) { line in
            StepText(line)
        }
        AmikaButton(OnboardingText.agree) { onboarding.send(.next) }
            .accessibilityIdentifier("onboardingAgree")
    }
}

// MARK: - Step 2: one permission, with why

private struct PermissionStep: View {
    let onboarding: PhoneOnboarding
    let flow: OnboardingFlow
    let permission: OnboardingPermission
    @State private var asking = false

    private var symbol: String {
        switch permission {
        case .notifications: "bell.badge.fill"
        case .microphone: AmikaSymbol.talk
        case .health: "heart.fill"
        case .camera: AmikaSymbol.camera
        case .mail: AmikaSymbol.digest
        }
    }

    var body: some View {
        EmptyStateSymbol(name: symbol)
        StepTitle(text: permission.title)
        StepText(permission.why, token: AmikaType.phoneHeadline)
            .accessibilityIdentifier("onboardingWhy")
        if let note = permission.note {
            StepText(note).accessibilityIdentifier("onboardingNote")
        }
        if let later = OnboardingText.askedLater(permission, on: flow.device) {
            StepText(later)
        }
        AmikaButton(OnboardingText.permissionButton(permission, on: flow.device)) {
            asking = true
            Task {
                await onboarding.allow(permission)
                asking = false
            }
        }
        .disabled(asking)
        .accessibilityIdentifier("onboardingAllow")
        if flow.canSkip && permission != .mail {
            SecondaryButton(OnboardingText.skip) { onboarding.send(.skip) }
                .accessibilityIdentifier("onboardingSkip")
        }
        DemoModeButton(onboarding: onboarding, flow: flow)
    }
}

// MARK: - Step 3: the Bridge (by code or Bonjour in PairingView, or typed here), with step 0's checks

private struct BridgeStep: View {
    @Bindable var model: PhoneModel
    let onboarding: PhoneOnboarding
    let flow: OnboardingFlow
    @Environment(\.amikaPalette) private var palette
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let colors = palette.colors
        StepTitle(text: OnboardingText.bridgeTitle)
        StepText(OnboardingText.bridgeWhy)
        // Local network, asked in context: iOS shows its prompt when the search on the next screen starts.
        StepText(OnboardingText.localNetworkWhy).accessibilityIdentifier("onboardingLocalNetwork")
        NavigationLink { PairingView(model: model) } label: {
            Label(OnboardingText.pairByCode, systemImage: "qrcode.viewfinder").frame(maxWidth: .infinity)
        }
        .buttonStyle(AmikaPrimaryButtonStyle())
        .accessibilityIdentifier("onboardingPair")
        AmikaCard {
            StepText("Bridge address", token: AmikaType.phoneCaption)
            TextField("Bridge address", text: $model.bridgeURL,
                      prompt: Text("http://192.168.1.10:8000").foregroundStyle(colors.textSecondary), axis: .vertical)
                .lineLimit(1...3).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                .foregroundStyle(colors.text)
                .frame(minHeight: AmikaSpacing.minTap)
                // A new field at each text size, as the thread's Reply field (D-266): during the audit's own text-size
                // change the empty field grew 20 pt and moved every row below it, and 'Test Connection' and 'Skip
                // Setup' failed contrast though they measured 17.00:1 at rest (lead run 47537418155, dy=20).
                .id(typeSize)
                .onChange(of: model.bridgeURL) { _, url in
                    let oneLine = url.filter { !$0.isNewline }
                    if oneLine != url { model.bridgeURL = oneLine }
                }
                .accessibilityIdentifier("onboardingBridgeURL")
            StepText("Bridge API key", token: AmikaType.phoneCaption)
            SecureField("Bridge API key", text: $model.apiKey,
                        prompt: Text("From the Bridge's .env").foregroundStyle(colors.textSecondary))
                .foregroundStyle(colors.text)
                .frame(minHeight: AmikaSpacing.minTap)
                .accessibilityIdentifier("onboardingBridgeKey")
        }
        SecondaryButton(onboarding.testing ? OnboardingText.testing : OnboardingText.testConnection) {
            Task { await onboarding.testConnection() }
        }
        .disabled(onboarding.testing)
        .accessibilityIdentifier("onboardingTest")
        if let test = flow.connection {
            ConnectionResult(test: test)
        }
        ForEach(OnboardingCheck.allCases, id: \.self) { check in
            CheckLine(check: check, status: flow.checks[check] ?? .unknown)
        }
        if flow.canGoNext {
            AmikaButton(OnboardingText.next) { onboarding.send(.next) }
                .accessibilityIdentifier("onboardingNext")
        }
        DemoModeButton(onboarding: onboarding, flow: flow)
    }
}

/// The result of Test Connection: the exact error and how to fix it (spec 16.2 step 3).
private struct ConnectionResult: View {
    let test: ConnectionTest

    var body: some View {
        if let error = test.error {
            Banner(test.bridgeOK ? .warning : .error, title: error)
                .accessibilityIdentifier("onboardingTestError")
        } else {
            Banner(.success, title: "Connected")
                .accessibilityIdentifier("onboardingTestOK")
        }
        if !test.hints.isEmpty {
            AmikaCard {
                AmikaSectionHeader(title: "How to fix", symbol: AmikaSymbol.bridge)
                ForEach(test.hints, id: \.self) { hint in
                    StepText(hint, token: AmikaType.phoneCallout)
                }
            }
        }
    }
}

private struct CheckLine: View {
    let check: OnboardingCheck
    let status: CheckStatus

    var body: some View {
        switch status {
        case .ok:
            StatusChip(OnboardingText.checkLine(check, status), symbol: AmikaSymbol.done, tone: .success)
        case .unknown:
            StatusChip(OnboardingText.checkLine(check, status), symbol: AmikaSymbol.waiting, tone: .neutral)
        case .failed:
            StatusChip(check.title, symbol: AmikaSymbol.needsReply, tone: .danger)
            StepText(check.fix, token: AmikaType.phoneCallout)
        }
    }
}

// MARK: - Step 4: try her out

private struct TryStep: View {
    let onboarding: PhoneOnboarding
    let flow: OnboardingFlow

    var body: some View {
        StepTitle(text: OnboardingText.demoTitle)
        ForEach(DemoTry.allCases, id: \.self) { what in
            AmikaCard {
                SecondaryButton(OnboardingText.tryTitle(what), systemImage: symbol(what)) {
                    Task { await onboarding.tryOut(what) }
                }
                .disabled(onboarding.busyTry != nil)
                .accessibilityIdentifier("onboardingTry-\(what.rawValue)")
                if let result = onboarding.tryResults[what] {
                    StepText(result).accessibilityIdentifier("onboardingTryResult-\(what.rawValue)")
                }
                if what == .digest {
                    ForEach(onboarding.tryDigestItems) { item in
                        PhoneDigestRow(item: item)
                    }
                }
            }
        }
        AmikaButton(OnboardingText.next) { onboarding.send(.next) }
            .accessibilityIdentifier("onboardingNext")
        DemoModeButton(onboarding: onboarding, flow: flow)
    }

    private func symbol(_ what: DemoTry) -> String {
        switch what {
        case .talk: AmikaSymbol.talk
        case .look: AmikaSymbol.look
        case .digest: AmikaSymbol.digest
        }
    }
}

// MARK: - Step 5: defaults (spec 16.2: Voice on, Hourly on, Quiet Hours 11pm-7am, Manual Look on, Auto Look off)

private struct DefaultsStep: View {
    @Bindable var onboarding: PhoneOnboarding
    @Environment(\.amikaPalette) private var palette

    var body: some View {
        let quiet = onboarding.settings.quietHours
        StepTitle(text: OnboardingText.defaultsTitle)
        StepText(OnboardingText.defaultsNote)
        AmikaCard {
            Group {
                Toggle("Amika voice", isOn: $onboarding.settings.voice)
                Toggle("Hourly Time Voice", isOn: $onboarding.settings.hourlyTimeVoice)
                Toggle("Hourly Digest", isOn: $onboarding.settings.hourlyDigest)
                Toggle("Quiet Hours \(quiet.start.text)-\(quiet.end.text)", isOn: $onboarding.settings.quietHours.enabled)
                Toggle("Manual Look", isOn: $onboarding.settings.manualLook)
                Toggle("Auto Look", isOn: $onboarding.settings.autoLook)
            }
            .frame(minHeight: AmikaSpacing.minTap)
        }
        .foregroundStyle(palette.colors.text)
        WatchFaceCard()
        AmikaButton(OnboardingText.finish) { onboarding.send(.next) }
            .accessibilityIdentifier("onboardingFinish")
    }
}

/// docs/briefs/wrist.md part 2: put Amika on the watch face, with why. Shown under the Hourly switches while a paired
/// Watch has the app and Amika is not on its active face (WatchFaceSetup, AmikaCore); read again when the user comes
/// back from the Watch. Finish works either way: it is asked, never required.
private struct WatchFaceCard: View {
    @Environment(\.amikaPalette) private var palette
    @Environment(\.scenePhase) private var scenePhase
    @State private var link = WatchFaceCard.read()

    private struct Link: Equatable {
        var paired = false, installed = false, onFace = false
    }

    private static func read() -> Link {
        guard WCSession.isSupported() else { return Link() }
        let session = WCSession.default
        guard session.activationState == .activated else { return Link() }
        return Link(paired: session.isPaired, installed: session.isWatchAppInstalled, onFace: session.isComplicationEnabled)
    }

    var body: some View {
        Group {
            if WatchFaceSetup.shows(watchPaired: link.paired, watchAppInstalled: link.installed, complicationEnabled: link.onFace,
                                    arguments: ProcessInfo.processInfo.arguments) {
                AmikaCard {
                    VStack(alignment: .leading, spacing: AmikaSpacing.m) {
                        Text(WatchFaceSetup.title)
                            .amikaFont(AmikaType.phoneHeadline)
                            .foregroundStyle(palette.colors.text)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier("onboardingWatchFace")
                        StepText(WatchFaceSetup.why)
                            .accessibilityIdentifier("onboardingWatchFaceWhy")
                        ForEach(Array(WatchFaceSetup.steps.enumerated()), id: \.offset) { index, step in
                            StepText("\(index + 1). \(step)")
                        }
                        if let done = WatchFaceSetup.status(complicationEnabled: link.onFace) {
                            StepText(done).accessibilityIdentifier("onboardingWatchFaceDone")
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .contain)
                }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { link = Self.read() }
        }
    }
}

// MARK: - In the app: Settings > Show setup again, and Demo Mode for real

/// Settings > About: runs first-run again from Welcome (spec 16.2).
struct ShowSetupAgainRow: View {
    var body: some View {
        Button(OnboardingText.showAgain) { PhoneOnboarding.shared.begin() }
            .accessibilityIdentifier("showSetupAgain")
    }
}

/// Digest in Demo Mode: says the rows under it are made up (spec 16.2: clearly labelled).
struct DemoDigestHeader: View {
    var body: some View {
        VStack(alignment: .leading, spacing: AmikaSpacing.xs) {
            StatusChip(DemoMode.label, symbol: AmikaSymbol.amika, tone: .accent)
            StepText(DemoMode.digestNote, token: AmikaType.phoneCallout)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("demoDigestHeader")
    }
}

/// Chat in Demo Mode: one tap shows a mock exchange, and she says it in the system voice.
struct DemoChatTry: View {
    let model: PhoneModel
    @State private var voice = PhoneVoice()

    var body: some View {
        VStack(spacing: AmikaSpacing.s) {
            StatusChip(DemoMode.label, symbol: AmikaSymbol.amika, tone: .accent)
            AmikaButton(DemoMode.trySayHi, systemImage: AmikaSymbol.chat, fullWidth: false) {
                let reply = model.addDemoExchange()
                guard !ProcessInfo.processInfo.arguments.contains("-AmikaUITest"), model.settings.voice else { return }
                Task { await voice.say(text: reply, audio: nil, speed: model.settings.voiceSpeed) }
            }
            .accessibilityIdentifier("demoSayHi")
        }
    }
}
