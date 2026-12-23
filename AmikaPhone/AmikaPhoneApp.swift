// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). Verify with xcodebuild on a Mac.
import SwiftUI

@main
struct AmikaPhoneApp: App {
    @State private var model: PhoneModel
    @Environment(\.scenePhase) private var scenePhase

    init() {
        #if DEBUG
        UITestStart.apply()  // a UI test's named starting state, before anything below reads it (debug builds only)
        #endif
        #if DEBUG || targetEnvironment(simulator)
        HerLookTestPack.installIfAsked()  // -AmikaUITestLookPack only: a made-up art pack, or none
        #endif
        ReleaseProbe.startStageLog()  // crash-hunt stall step 1: her turn's stages in the probe's log (simulator only)
        // crash-shield: first, before anything it guards starts: did the last run end badly, Safe Mode, the guards.
        PhoneCrashShield.shared.start()
        ArtPackFiles.finishStopped()  // a delete or a switch of her pack that was stopped half way, before anything reads it
        // Spec 22.1: activate WatchConnectivity on launch, before any UI.
        PhoneConnectivityManager.shared.activate()
        PhoneMemoryFiles.sweepAtLaunch()  // Keep her memory: no unsealed copy outlives a killed export or import
        MemoryNightTask.register()  // memory-time: her nightly pass while charging, registered before launch ends
        let model = PhoneModel()
        PhoneForget.model = model  // memory-see: a Forget reaches Chat (PhoneForget.swift)
        SystemVoice.warmUp()  // the system voice is looked up off main before she first reads aloud (Shared/SystemVoice)
        PhoneCrisisScreen.warmUp()  // the crisis screen's model read off main; without it the phrases screen alone
        PhoneTurnJudge.warmUp()  // voice-turns: Smart Turn and its Silero read off main, one answer (review-53)
        // v1.5 alerts: the notification delegate and every category, in one place, before anything else posts.
        AmikaNotifications.shared.attach(model)
        AlertsFetcher.shared.attach(model)
        HourlyClipRenderer.shared.attach(model)  // hourly: her line as a clip for the Watch (docs/HOURLY.md)
        // research idea #3: a Done or Snooze tapped on the Lock Screen countdown, answered here once it is saved
        ReminderTapStore.answer = { await PhoneReminderCountdown.answerTaps() }
        // speaks-first: every person's turn tells her care hold its crisis screen (the turn door's one hook).
        model.onScreened = { [weak model] id, source, screened in
            SpeaksFirstPhone.screened(id, screened, source: source, words: model?.said(id))
        }
        // Her face and body keep care through the care episode (not only the hold: review-64 MUST 1). DEBUG:
        // `-AmikaUITestCare` stands in for a care episode (HomeTouchUITests: a tap in care gets calm), no flagged words.
        #if DEBUG
        let careTest = ProcessInfo.processInfo.arguments.contains("-AmikaUITestCare")
        AliveCareSource.reading = { careTest || SpeaksFirstPhone.careEpisode() }
        #else
        AliveCareSource.reading = { SpeaksFirstPhone.careEpisode() }
        #endif
        AliveCareSource.refreshed = { [weak model] in model?.publishPet() }  // the Lock Screen's still keeps care too
        Task { await ArtPackSync.shared.launched() }  // an app update or another pack: widgets and Live Activity drawn again
        PhoneMemoryKeeper.attach(model)  // Keep her memory: Delete All's state, and what an import clears
        PhoneOnboarding.shared.attach(model)  // first run (spec 16.2): shown until finished, resumes where it stopped
        DayContextRelay.shared.attach(model)  // calendar, weather, home (docs/CONTEXT.md)
        DeviceDiagnostics.shared.start()  // MetricKit crash and hang reports, kept on this iPhone (Debug Info)
        PhoneHerMessages.shared.start()  // her-messages step 3: what waits to be sent goes when the app comes in front
        PhoneCheckupLaunch.shared.start()  // her checkup's launch times (Settings > About > Run her checkup)
        PhonePlaceReminders.shared.start()  // place-remind: listens for the places she watches (iOS relaunches for them)
        PhoneMoveWakes.shared.start()  // awake-2: when they switched it on, iOS wakes her for a move or a visit
        PhoneIntentDoor.model = model  // ways in: Siri, Shortcuts and the controls reach this one model (AmikaPhone/Intents)
        PhoneTalkIntent.inApp = { PhoneIntentDoor.takeTalk() }
        CrisisCardHook.listen(to: model)  // round 42-3: a flagged turn the door dropped still shows the card
        _model = State(initialValue: model)
    }

    var body: some Scene {
        WindowGroup {
            if ProcessInfo.processInfo.arguments.contains("-AmikaDesignShowcase") {
                DesignShowcase().amikaTheme()
            } else {
                PhoneFirstRunGate(model: model) {
                    PhoneRootView(model: model)
                        // alive-phone step 2: she greets them once Home is shown (after the first run), and again
                        // each time the app comes back (the scene phase below; OpenGreeting.minGap between).
                        .task {
                            PhoneOpenGreeting.rootShown = true
                            await PhoneOpenGreeting.opened(model: model)
                            #if DEBUG
                            await PhoneAttention.uiTestCall(model: model)  // -AmikaUITestCall only
                            await PhoneReminderSaid.uiTestDue(model: model)  // -AmikaUITestReminderDue only
                            #endif
                        }
                }
                    .onOpenURL {  // the amika:// scheme (Info.plist CFBundleURLTypes), read by AmikaCore AmikaLink
                        AppNavigator.shared.open($0)
                        PhoneIntentDoor.takeTalk()  // a Talk an intent or control asked for (a link never starts it)
                    }
                    // and an .amikamemory file opened in Amika (Info.plist UTExportedTypeDeclarations): Keep her memory
                    .sheet(item: Bindable(AppNavigator.shared).memorySheet) { sheet in
                        // Its own .amikaTheme(): this sheet hangs outside PhoneRootView's, and without it the rows were
                        // the system's light ones under the dark palette's white text (Compile 47673338827's shot).
                        Group {
                            switch sheet.kind {
                            case .export: KeepMemoryExportSheet { AppNavigator.shared.memoryLine = $0 }
                            case let .bring(file): KeepMemoryImportSheet(opened: file)
                            }
                        }
                        .amikaTheme()
                    }
                    .crashShieldCard()  // crash-shield: "Amika closed unexpectedly. Send a report?" (step 6)
                    // amika://crisis (ways-in, reviewer rounds 38-3a and 43-3): the card at once, over whatever is on
                    // screen (a sheet already up, first run), in a window of its own (CrisisCardCover).
                    .modifier(CrisisCardPresenter())
                    #if DEBUG && targetEnvironment(simulator)
                    .overlay(alignment: .top) { IntentProbeLine() }  // ways-in's Compile probe (-AmikaUITestAsk)
                    .task { IntentProbeRun.shared.startIfAsked() }
                    #endif
                    // Amika Pet: a Live Activity can only start in front, so try again when the app comes to the front.
                    .onChange(of: scenePhase) { _, phase in
                        // docs/briefs/float.md: in the background her frame loop runs only while she floats.
                        AmikaFloat.shared.sceneChanged(background: phase == .background)
                        guard phase == .active else { return }
                        CrisisCardCover.shared.show(AppNavigator.shared.crisisCard)  // set while the app had no scene in front
                        AliveArtLibrary.shared.recheck()  // art that could not be read before (the first unlock)
                        Task { await ArtPackSync.shared.learnKept() }  // and its stamp, if it is still not known
                        model.publishPet()
                        AmikaFloat.shared.appBecameActive()  // docs/briefs/float.md: back in the app, she is too
                        PhoneIntentDoor.takeTalk()  // ways in: a Talk asked by a control, Siri or the Action Button
                        ReminderIndex.refresh()  // ways in: Spotlight's copy of her reminders (SiriToolIntents)
                        Task { await model.takeShared() }  // Share to Amika: what another app's share sheet sent her
                        Task { await PhoneOpenGreeting.opened(model: model) }  // alive-phone: she greets them as they come back
                        Task { await PhonePocket.shared.readyAhead() }  // D-27832: her model loaded before their first message
                    }
            }
        }
        // Hourly (docs/HOURLY.md): re-book the iPhone's own hours on each return to the foreground and at its
        // background refresh (spec 18.6), not only when the Watch reports in (review B2).
        .onChange(of: scenePhase) { _, phase in
            // review-62 MUST 2: leaving the screen, Chat's last lines are on disk before iOS can end the app.
            if phase != .active { PhonePrivateFiles.chatWriter.flush() }
            PhoneResilience.shared.sceneChanged(phase)  // resilience: the crash marker follows the app in and out of the front
            PhoneCrashShield.shared.sceneChanged(phase)  // crash-shield: breadcrumbs written, the running marker cleared
            if phase == .active, !ProcessInfo.processInfo.arguments.contains("-AmikaUITest") {
                Task { await HourlyClipRenderer.shared.prepareNextHour() }
                BedtimePhone.plan()  // heart (D-62, review r7 B-N4): a night left out of the plan comes back on a later day
                MemoryNightTask.schedule()  // memory-time: the next night's pass (re-booking replaces the request)
                // v1.5 alerts: the Watch's pending Look (after its notification was tapped) and the queued alerts.
                Task {
                    // Only a tap on "Amika wants to look" takes the photo, never opening the app by hand (review).
                    await AmikaNotifications.shared.answerTappedLook()
                    await AlertsFetcher.shared.fetch()
                }
                Task { await DayContextRelay.shared.refresh() }  // next events, weather, home (docs/CONTEXT.md)
                Task {  // remind-me item 3: leave-time nudges; awake-2 step 4: her lines for them, written ahead
                    await PhoneLeaveTime.writeAhead(settings: model.settings)
                    await PhoneLeaveTime.refresh(settings: model.settings)
                }
                Task {  // research idea #7: her recaps written for their next ring; last night's sleep moves the morning
                    await PhoneMorningTrigger.checkSleep(settings: model.settings)
                    await PhoneRecap.plan(settings: model.settings)
                }
                Task { await PhoneBirthdays.pass() }
                Task { await PhoneHerNotes.pass() }  // round 3: her own notes, through the same gate
                Task {  // round 3: habits' check-ins for today and tomorrow, and the Watch's list
                    await PhoneHabits.shared.pass()
                    PhoneHabits.shared.pushToWatch()
                }  // round 3: birthdays and our dates within the week, through the gate
                Task {  // research idea #3: Lock Screen taps answered, firm countdowns now within reach started
                    await PhoneReminderCountdown.answerTaps()
                    PhoneReminderCountdown.catchUp()
                }
                Task {  // speaks-first: her lines that rang go into Chat and her history; then the next ones are written
                    await SpeaksFirstPhone.fileRung(model: model)
                    await SpeaksFirstPhone.writeAhead(model: model)
                    await HerFocusFilter.readNow()  // her-morning: a filter they changed or removed meanwhile
                    await PhoneLockVisit.plan(settings: model.settings)  // her-morning: after her lines, which come first
                }
            }
        }
        .onChange(of: model.settings.quietHours) {
            Task { await PhoneLockVisit.plan(settings: model.settings) }  // her-morning: a waiting visit never lands in them
        }
        .backgroundTask(.appRefresh(HourlyClipRenderer.refreshIdentifier)) {
            await HourlyClipRenderer.shared.backgroundRefresh()
            await AlertsFetcher.shared.fetch()  // v1.5 alerts: the hourly wake fetches queued alerts too
            // research idea #7: the sleep data that arrived meanwhile moves the morning; the recaps are written again
            await PhoneMorningTrigger.checkSleep(settings: model.settings)
            await PhoneRecap.plan(settings: model.settings)
            // awake, first part (the lead, D-27834): what each opening books a day or a week ahead is booked again at
            // this wake, so her check-ins, the birthdays and what they asked her to bring up go on through days the
            // app is not opened. Each pass leaves what is booked when its source does not answer and books nothing in
            // a care episode, as at an opening. awake-2 step 1: the leave-time nudges too, planned from the last place
            // the iPhone saw (LeaveAway: with no place, what is booked stays). Nothing that asks her mind or starts a
            // Live Activity. How often iOS gives this wake: not measured.
            if !ProcessInfo.processInfo.arguments.contains("-AmikaUITest") {
                await PhoneBirthdays.pass()
                await PhoneHerNotes.pass()
                await PhoneHabits.shared.pass()
                await PhoneHabits.shared.pushToWatch()
                await PhoneLeaveTime.refresh(settings: model.settings, front: false)
            }
        }
        // Her mind's download finished or stopped while the app was not running (ModelDownloads.swift).
        .backgroundTask(.urlSession(BackgroundModelTransport.wifiSessionID)) {
            await BackgroundModelTransport.shared.handleEvents(BackgroundModelTransport.wifiSessionID)
        }
        .backgroundTask(.urlSession(BackgroundModelTransport.cellularSessionID)) {
            await BackgroundModelTransport.shared.handleEvents(BackgroundModelTransport.cellularSessionID)
        }
    }
}
