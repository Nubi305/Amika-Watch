// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). Verify with xcodebuild on a Mac.
import SwiftUI
import WatchConnectivity
import WatchKit
import AmikaCore

/// Voice at :00: watchOS relaunches the app for a scheduled smart-alarm session and hands it over here. "If you don't
/// set the session's delegate in the handle(_:) method, the system ends the session" (Apple, Using extended runtime
/// sessions).
@MainActor
final class AmikaWatchDelegate: NSObject, WKApplicationDelegate {
    func handle(_ extendedRuntimeSession: WKExtendedRuntimeSession) {
        SmartAlarmChain.shared.adopt(extendedRuntimeSession)
    }
}

@main
struct AmikaWatchApp: App {
    @WKApplicationDelegateAdaptor(AmikaWatchDelegate.self) private var appDelegate
    @State private var model: WatchViewModel
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // crash-shield: first, before anything it guards starts: did the last run end badly, Safe Mode, the guards.
        WatchCrashShield.start()
        ArtPackFiles.finishStopped()  // a delete or a switch of her pack that was stopped half way, before anything reads it
        #if DEBUG || targetEnvironment(simulator)
        HerLookTestPack.installIfAsked()  // -AmikaUITestLookPack only: a made-up art pack, or none
        #endif
        // Spec 22.1: activate WatchConnectivity on launch, before any UI.
        WatchConnectivityManager.shared.activate()
        #if DEBUG && targetEnvironment(simulator)
        ArtPackReceiver.uiTestSideload()  // the art-pack proof: her art without WatchConnectivity (ArtPackReceiver.swift)
        #endif
        // Hourly (docs/HOURLY.md): the notification delegate must be set before launch finishes, for action taps.
        HourlyScheduler.shared.configure()
        WatchFirstRunStore.shared.attach()  // first run (spec 16.2): Amika says hi, then the Watch's two prompts with why
        let model = WatchViewModel()
        SystemVoice.warmUp()  // the system voice is looked up off main before she first speaks (SystemVoice)
        model.wireMoments()  // heart: HealthKit observers at launch, not from a view (docs/MOMENTS.md)
        // Her face keeps care (still and soft) while a crisis card is up on the Watch (review-64 SHOULD).
        AliveCareSource.reading = { [weak model] in model?.showsCare ?? false }
        AliveCareSource.refreshed = { [weak model] in model?.publishPet() }  // the complication's still keeps care too
        ArtPackReceiver.launched()  // an app update or another pack: the complications are drawn again
        MainStallWatch.shared.start { model.stallContext() }  // UI tests only (-AmikaStallWatch): WATCH-STALL lines
        _model = State(initialValue: model)
    }

    var body: some Scene {
        WindowGroup {
            if ProcessInfo.processInfo.arguments.contains("-AmikaDesignShowcase") {
                DesignShowcase().amikaWatchStyle()
            } else if ProcessInfo.processInfo.arguments.contains("-AmikaHourlyList") {
                NavigationStack { HourlyScheduleView(slots: HourlyScheduleView.uiTestSlots()) }.amikaWatchStyle()
            } else if ProcessInfo.processInfo.arguments.contains("-AmikaUITestBreathing") {
                NavigationStack { BreathingView() }.amikaWatchStyle()  // heart: the shortened session (docs/MOMENTS.md)
            } else if ProcessInfo.processInfo.arguments.contains("-AmikaUITestWristTap") {
                WristTapView(card: WristTapView.uiTestCard()).amikaWatchStyle()  // watch-alive step 2's long look
            } else if ProcessInfo.processInfo.arguments.contains("-AmikaUITestMorning") {
                NavigationStack { MorningView() }.amikaWatchStyle()
            } else if ProcessInfo.processInfo.arguments.contains("-AmikaSurfaceShowcase") {
                SurfaceShowcase(extra: AnyView(WatchEverywhereShowcase())).amikaWatchStyle()  // everywhere step 4
            } else {
                WatchFirstRunGate { AmikaHomeView(model: model) }.amikaWatchStyle()
                    // everywhere step 4: the wrist-raise greeting, and her face on the Always On display (its switch)
                    .watchEverywhere(careHere: { [model] in model.showsCare })
                    // Hourly start-up once launch has finished: it books a background refresh through
                    // WKApplication.shared(), which must not be touched from App.init.
                    .task { model.startHourly() }
                    // Voice at :00: the smart alarm can be armed only while the app is active (docs/VOICE.md).
                    .onChange(of: scenePhase) { _, phase in if phase == .active { model.voiceRoutesRefresh() } }
                    // AirPods lost while she speaks: paused until the user picks the Watch speaker (spec 16.4-e).
                    .speechRouteAlert()
                    .task { model.startMoments() }  // heart & rituals (docs/MOMENTS.md)
                    // amika://moment/bedtime (AmikaCore MomentLink). A link never starts the microphone (D-447):
                    // the complication's amika://talk only opens the app; listening starts from Amika's
                    // own intent or control (TalkToAmikaIntent, IntentInbox).
                    .onOpenURL { MomentsWatch.shared.open($0) }
                    .crashPrompt()  // crash-shield: "Amika closed unexpectedly. Send a report?" (step 7)
            }
        }
        // Resilience: the crash marker is set while the app is in front and cleared when it leaves (spec 21.1).
        .onChange(of: scenePhase) { _, phase in WatchResilience.shared.sceneChanged(phase) }
        // Hourly: the wake at about :45 (spec 4.4 step 8: the next one is booked first thing, docs/HOURLY.md 1c).
        .backgroundTask(.appRefresh(HourlyScheduler.refreshIdentifier)) { _ in
            await HourlyScheduler.shared.backgroundRefresh()
        }
        // Hourly: a clip or digest from the iPhone arriving while the app is in the background. Stay awake until
        // WatchConnectivity has handed everything over (bounded by the system's budget).
        .backgroundTask(.watchConnectivity) {
            for _ in 0..<20 where WCSession.default.hasContentPending {
                try? await Task.sleep(for: .milliseconds(250))
            }
        }
        // She taps your wrist (watch-alive step 2): her line from the iPhone drawn as her face and words.
        WKNotificationScene(controller: WristTapController.self, category: SpeaksFirstPlan.categoryIdentifier)
    }
}
