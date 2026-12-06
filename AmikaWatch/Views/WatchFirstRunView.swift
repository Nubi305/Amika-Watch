// Written on Linux; judged by the macOS CI (docs/DECISIONS.md D-07).
// The Watch's first run and its Demo Mode (spec 16.2, 16.15; docs/briefs/onboarding.md). The steps and every text are
// AmikaCore's (WatchFirstRun, OnboardingPermission, OnboardingGate, DemoMode: tested on Linux). First run: Amika says
// hi, the disclaimer, then the two prompts watchOS shows on the Watch (notifications, microphone), each with its why.
// Demo Mode: with no Bridge and no digest, a mock digest and a canned line in the system voice, labelled Demo.
import AVFoundation
import Observation
import SwiftUI
import UserNotifications
import AmikaCore

/// The system voice for the welcome and Demo Mode lines (her own voice comes from the Bridge), with her mouth on it
/// (Shared/MouthSpeech.swift; check_guards system_voice_moves_her_mouth).
@MainActor
final class WatchSystemVoice {
    static let shared = WatchSystemVoice()
    private let speech = MouthSpeech()

    func speak(_ text: String, speed: VoiceSpeed = .normal) {
        guard !ProcessInfo.processInfo.arguments.contains("-AmikaUITest") else { return }
        speech.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = SystemVoice.englishIfReady  // never looked up on main (SystemVoice)
        utterance.rate = speed.speechRate
        speech.speak(utterance)
    }
}

@MainActor
@Observable
final class WatchFirstRunStore {
    static let shared = WatchFirstRunStore()

    /// The first run on screen; nil when it is not showing.
    private(set) var run: WatchFirstRun?
    @ObservationIgnored private let arguments = ProcessInfo.processInfo.arguments

    private init() {}

    private var uiTest: Bool { arguments.contains("-AmikaUITest") }

    private static var isSimulator: Bool {
        #if targetEnvironment(simulator)
        true
        #else
        false
        #endif
    }

    var isOnScreen: Bool { run != nil }

    /// Whether an in-context ask elsewhere (the hourly booking at launch) may show its system prompt now.
    var mayAskInContext: Bool { OnboardingGate.mayAskInContext(firstRunOnScreen: isOnScreen) }

    /// Called once from the app's init.
    func attach() {
        let defaults = UserDefaults.standard
        if OnboardingGate.resets(arguments: arguments) {
            defaults.removeObject(forKey: OnboardingGate.defaultsKey)
            defaults.removeObject(forKey: OnboardingGate.finishedKey)
        }
        let saved = Self.load()
        // Finished is its own flag: a saved run from an older version may not decode, and must not show again.
        let finished = saved?.isDone == true || defaults.bool(forKey: OnboardingGate.finishedKey)
        guard OnboardingGate.shows(finished: finished, arguments: arguments, simulator: Self.isSimulator) else { return }
        run = saved ?? WatchFirstRun()
    }

    /// Delete All removed the saved run with every other key: the Watch starts over too (spec 20.2).
    func deletedAll() {
        guard OnboardingGate.isEnabled(arguments: arguments, simulator: Self.isSimulator) else { return }
        run = WatchFirstRun()
    }

    func send(_ event: WatchFirstRun.Event) {
        guard var next = run, next.handle(event) else { return }
        if let data = try? JSONEncoder().encode(next) { UserDefaults.standard.set(data, forKey: OnboardingGate.defaultsKey) }
        guard next.isDone else {
            run = next
            return
        }
        UserDefaults.standard.set(true, forKey: OnboardingGate.finishedKey)
        run = nil
        if !uiTest { Task { await HourlyScheduler.shared.replan() } }  // the hours can be booked now
    }

    /// [Allow] on a prompt step.
    func allow() async {
        guard let permission = run?.permission else { return }
        let granted: Bool
        if uiTest {
            granted = true
        } else if permission == .notifications {
            granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
        } else {
            granted = await AVAudioApplication.requestRecordPermission()
        }
        send(.answered(granted: granted))
    }

    private static func load() -> WatchFirstRun? {
        guard let data = UserDefaults.standard.data(forKey: OnboardingGate.defaultsKey) else { return nil }
        return try? JSONDecoder().decode(WatchFirstRun.self, from: data)
    }
}

/// Wraps the Watch's home: first run when it is due, the app otherwise.
struct WatchFirstRunGate<Content: View>: View {
    let content: Content
    private let store = WatchFirstRunStore.shared

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        if let run = store.run {
            WatchFirstRunView(store: store, run: run)
        } else {
            content
        }
    }
}

struct WatchFirstRunView: View {
    let store: WatchFirstRunStore
    let run: WatchFirstRun
    @State private var spoke = false
    @State private var asking = false

    var body: some View {
        ScrollView {
            VStack(spacing: AmikaSpacing.s) {
                switch run.step {
                case .welcome:
                    Stage(art: nil) {
                        AmikaAvatar(state: spoke ? .talking : .happy, size: 96)
                    }
                    line(WatchFirstRun.greeting, AmikaType.watchTitle).accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("firstRunTitle")
                    line(OnboardingFlow.welcomeTitle, AmikaType.watchAmika)
                    Button {
                        spoke = true
                        WatchSystemVoice.shared.speak(WatchFirstRun.spokenGreeting)
                    } label: {
                        Label(DemoMode.watchHear, systemImage: "speaker.wave.2.fill").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glass)
                    .accessibilityIdentifier("firstRunHear")
                    primary(OnboardingText.next, id: "firstRunNext") { store.send(.next) }
                case .disclaimer:
                    line(OnboardingFlow.disclaimer, AmikaType.watchTitle).accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("firstRunDisclaimer")
                    line(WatchFirstRun.setupHint, AmikaType.watchAmika)
                    primary(OnboardingText.agree, id: "firstRunAgree") { store.send(.next) }
                case .notifications, .microphone:
                    if let permission = run.permission {
                        line(permission.title, AmikaType.watchTitle).accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier("firstRunTitle")
                        line(permission.why, AmikaType.watchAmika)
                        if let note = permission.note { line(note, AmikaType.watchSnippet) }
                    }
                    primary(OnboardingText.allow, id: "firstRunAllow") {
                        asking = true
                        Task {
                            await store.allow()
                            asking = false
                        }
                    }
                    .disabled(asking)
                    Button { store.send(.skip) } label: {
                        Text(WatchFirstRun.notNow).frame(maxWidth: .infinity, minHeight: AmikaSpacing.minTap)
                    }
                    .buttonStyle(.glass)
                    .accessibilityIdentifier("firstRunNotNow")
                case .done:
                    EmptyView()
                }
            }
            .padding(.horizontal, AmikaSpacing.watchPadding)
        }
        .id(run.step)  // each step starts at its top
    }

    private func line(_ text: String, _ token: TypeToken) -> some View {
        Text(text).amikaFont(token).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
    }

    private func primary(_ title: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(title).frame(maxWidth: .infinity) }
            .buttonStyle(AmikaPrimaryButtonStyle())
            .accessibilityIdentifier(id)
    }
}

// MARK: - Demo Mode on the Watch (spec 16.2)

extension WatchViewModel {
    /// No Bridge and nothing real to show yet (AmikaCore DemoMode.watchShouldUse). `-AmikaDemoMode` forces it for UI tests.
    var isDemoMode: Bool {
        if ProcessInfo.processInfo.arguments.contains("-AmikaDemoMode") { return true }
        // Easy setup: the iPhone sends a setup stage, so its line or her answers say what is true; never "Bridge".
        if WatchSetupLine.shared.iPhoneRunsSetup { return false }
        return DemoMode.watchShouldUse(iPhoneReachable: iPhoneReachable, bridgeConnected: bridgeConnected,
                                       hasRealDigest: digest != nil)
    }
}

/// Home: the way into Demo Mode, only while it applies.
struct WatchDemoHomeRow: View {
    let model: WatchViewModel

    var body: some View {
        if model.isDemoMode {
            NavigationLink { WatchDemoView(model: model) } label: {
                Label(DemoMode.watchTitle, systemImage: AmikaSymbol.amika)
                    .frame(maxWidth: .infinity, minHeight: AmikaSpacing.minTap)
            }
            .buttonStyle(.glass)
            .accessibilityIdentifier("demoModeRow")
        }
    }
}

struct WatchDemoView: View {
    let model: WatchViewModel
    @State private var heard = false

    var body: some View {
        let digest = DemoMode.digest(now: Date(), timeZone: .current)
        List {
            Section {
                StatusChip(DemoMode.label, symbol: AmikaSymbol.amika, tone: .accent)
                    .listRowBackground(Color.clear)
                    .accessibilityIdentifier("demoChip")
                Text(WatchFirstRun.setupHint).amikaFont(AmikaType.watchSnippet).fixedSize(horizontal: false, vertical: true)
                Button {
                    heard = true
                    WatchSystemVoice.shared.speak(DemoMode.watchLine, speed: model.settings.voiceSpeed)
                } label: {
                    Label(DemoMode.watchHear, systemImage: "speaker.wave.2.fill").frame(maxWidth: .infinity)
                }
                .buttonStyle(AmikaPrimaryButtonStyle())
                .listRowBackground(Color.clear)
                .accessibilityIdentifier("demoHear")
                if heard {
                    ChatBubble(text: DemoMode.watchLine, fromAmika: true)
                        .listRowBackground(Color.clear)
                        .accessibilityIdentifier("demoLine")
                }
            }
            Section {
                Text(digest.summary).amikaFont(AmikaType.watchSnippet).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("demoSummary")
                ForEach(digest.items) { item in
                    DigestRow(item: item)
                }
            } header: {
                Text("\(DemoMode.label): \(digest.needsReplyCount) need reply")
            }
        }
        .navigationTitle(DemoMode.watchTitle)
    }
}
