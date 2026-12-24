// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). Verify with xcodebuild on a Mac.
import AVFoundation
import Foundation
import Observation
import UserNotifications
import WatchKit
import AmikaCore

enum LookPhase: Equatable {
    case idle
    case asking
    /// v1.5: the iPhone is locked and posted "Amika wants to look"; the user has to tap it (spec 4.7).
    case waitingForTap
    case sees(String, Date)
    case failed(String)

    var label: String {
        switch self {
        case .idle: "Look Now"
        case .asking: "Asking phone to look..."
        case .waitingForTap: PendingLook.watchHint
        case .sees(let text, _): "She sees: \(text)"
        case .failed(let text): text
        }
    }
}

/// Everything the Watch screens show. Logic lives in AmikaCore (tested on Linux); this only wires it to the system.
@MainActor
@Observable
final class WatchViewModel {
    // Talk
    private(set) var talk = TalkMachine()
    private(set) var transcript: [String] = []
    private(set) var lastAmikaText = UserDefaults.standard.string(forKey: Keys.lastText) ?? "Hi, I'm Amika."
    /// Lite Amika (docs/LITE.md): the last reply came from the iPhone's on-device model.
    private(set) var lastReplyMode = ReplyMode(rawValue: UserDefaults.standard.string(forKey: "amika.lastReplyMode") ?? "") ?? .full
    // Digest (cached so wrist raise shows it at once, spec 16.1)
    private(set) var digest: DigestPush?
    private(set) var digestUpdatedAt: Date?
    var filter: DigestFilter = .all
    // Look
    private(set) var look: LookPhase = .idle
    // Status
    private(set) var settings = AmikaSettings()
    private(set) var iPhoneReachable = false
    private(set) var banner: String?
    private(set) var bridgeConnected = true
    private(set) var openAmikaConnected = true
    // Amika Lab (docs/LAB.md)
    let lab = WatchLab()

    private let connectivity: WatchConnectivityManager
    private let recorder = MicRecorder()
    /// watch-real: the second capture path, OFF (MicFileFallback.enabled); built and wired, never started while off.
    private let fileRecorder = FileMicRecorder()
    private let player = VoicePlayer()
    /// watch-real: the one owner of the audio session (AudioSessionDriver, AmikaCore AudioSessionOwner).
    private let audio = AudioSessionDriver.shared
    /// watch-real: a turn ends once, on its change to a resting state (never on the idle tick).
    @ObservationIgnored private var turnEnds = TurnEndWatch()
    /// watch-real: which numbered parts of her reply came (AmikaCore ReplyParts.swift).
    @ObservationIgnored private var receiver = ReplyReceiver()
    /// watch-real: the mic proved live (its first real buffer came) in this turn. "Listening" and the start haptic wait
    /// for it.
    private(set) var micLive = false
    /// The start haptic of this turn, held until the mic is live.
    @ObservationIgnored private var pendingStartHaptic: HapticKind?
    /// When the last 0.5 s tick ran: a longer gap means the app was suspended (wrist down).
    @ObservationIgnored private var lastTickAt: TimeInterval?
    /// A holder of the session outside a Talk turn (a Look answer, a Lab sound), let go when her voice ends.
    @ObservationIgnored private var playbackHolder: AudioHolder?
    /// Bumped when the player resets: a playback hold's callback from before the reset plays nothing (round 30-10).
    @ObservationIgnored private var playbackGeneration = 0
    /// watch-real: this turn holds Talk's session (once per turn; let go once, at the turn's end).
    @ObservationIgnored private var holdsTalk = false
    /// watch-real, reviewer round 30-10: the mic's runs are numbered here, on the main actor; every mic callback
    /// carries its run, and one from a run that is over is dropped.
    @ObservationIgnored private var micRuns = 0
    /// The run of this turn's mic; nil when none is capturing.
    @ObservationIgnored private var micRun: Int?
    /// This turn's mic is the file path (MicFileFallback, OFF): a fault there ends the turn, with no second retry.
    @ObservationIgnored private var micOnFile = false
    /// watch-real: the last mic fault and when, for the Lab (docs/LAB.md); nil when none this launch.
    private(set) var lastMicFault: (fault: MicFault, at: Date)?
    /// talk-flow's hook (startTurnFromWakePhrase(quiet:carried:)): words heard after the wake phrase, sent first.
    @ObservationIgnored fileprivate var carriedSpeech = Data()
    /// talk-flow's wake_id: the wake verdict that is starting a turn, and when (taken by the turn's mic start within
    /// 10 s, else dropped); then the turn's own, sent on its chunk_index 0.
    @ObservationIgnored fileprivate var pendingWakeId: (id: String, at: TimeInterval)?
    @ObservationIgnored private var turnWakeId: String?
    /// Her Talk voice, for SpeechRouteGuard (AirPods lost mid-reply, docs/VOICE.md).
    var talkVoice: VoicePlayer { player }
    private let uiTestMode = ProcessInfo.processInfo.arguments.contains("-AmikaUITest")
    private var talkId = ""
    private var sessionId = UUID().uuidString
    private var lastTurnAt = Date.distantPast
    /// watch-alone: the iPhone's last word on filing a timer the Watch started (SettingsSync.filesWatchTimers).
    @ObservationIgnored private var iPhoneFilesTimers = false
    /// watch-alone: the turns done here that the iPhone flagged and this Watch took back (ids, in memory only).
    @ObservationIgnored private var flaggedLoneTurns: Set<String> = []
    /// watch-alone: the last turn read on this Watch.
    @ObservationIgnored private var loneTurnId = ""
    /// watch-alone: the last turn that this Watch's own screen did not read. A new run of the app has no turn before in
    /// memory, so one it had read counts too.
    @ObservationIgnored private lazy var unreadTurnAt: TimeInterval? = [Keys.unreadTurnAt, Keys.loneTurnAt]
        .compactMap { UserDefaults.standard.object(forKey: $0) as? Double }.max()
    private var sentChunks = SentVoiceChunks()  // AmikaCore: a resend of the last chunk keeps is_final (docs/PERF.md)
    private var chunkIndex = 0
    /// watch-alive step 3: what of this turn has not left the Watch yet (AmikaCore TalkUplink; memory only).
    @ObservationIgnored private var uplink = TalkUplink() {
        didSet {
            // review-64: if the app is killed now, the next launch says these words were not sent (sayUnsent)
            if uplink.unsaid != oldValue.unsaid, !uiTestMode { TalkUplink.keep(uplink.unsaid, in: .standard) }
        }
    }
    /// A Talk asked from outside waits here for the Talk screen (AmikaCore TalkAsk).
    @ObservationIgnored private var talkAsk = TalkAsk()
    /// When the app came to the front, or a Talk was asked from outside it: the link's grace counts from here too.
    @ObservationIgnored private var frontSince: TimeInterval?
    /// The Talk screen is up: a Talk asked from outside opens no second one.
    @ObservationIgnored var talkOnScreen = false
    /// Her reply voice for this turn: what plays, what is skipped, what is asked for again. AmikaCore's type, the same
    /// one the tests and the latency lab drive (review r3 B1).
    private var voice = ReplyVoiceQueue()
    private var replyText = ""
    /// reach step 3: the place this turn's answer named, for the Open in Maps button under it (ReachWatchButton).
    private(set) var reachOffer: ReachLinkMessage?
    /// Crisis care (D-31, docs/CRISIS.md): what the Bridge's guard said of her last reply (and its medical note). In
    /// memory only, gone at the next turn. The card it raises is not: WristCard says how long that stays.
    private(set) var lastCare: CareNotice? {
        didSet {
            // A new flagged reply gets a new key, so VoiceOver announces its card once, wherever it shows (CrisisAnnouncer).
            // care-after M5: the card comes before her words and her last chunk may carry the model's fuller care: the same card.
            if lastCare?.showsCard == true, oldValue?.showsCard != true { crisisCardKey = UUID().uuidString }
            if let lastCare { cardMoment(.flagged(lastCare)) }
        }
    }
    /// A crisis card is up here (her reply's, a late flag's, a flagged idea's or errand's): her face is in care
    /// (AliveCareSource) with the card and never without it.
    var showsCare: Bool { WristCardStore.shared.care != nil }
    /// The key of the crisis card now beside her reply (CrisisCardView's announceKey).
    @ObservationIgnored private(set) var crisisCardKey: String?
    /// crisis-late (D-67001): a late crisis flag's care for a turn before the one on screen, in memory only. Its card
    /// stays by WristCard's rule, like every other.
    private(set) var lateCare: CareNotice? {
        didSet {
            if lateCare != nil, lateCare != oldValue { crisisCardKey = UUID().uuidString }
            if let lateCare { cardMoment(.flagged(lateCare)) }
        }
    }
    /// crisis-late: where each recent turn's line is in `transcript`, so a late flag replaces it.
    @ObservationIgnored private var transcriptTurns: [String: Int] = [:]
    private var replyFallback = false
    /// The iPhone is saying this reply (docs/VOICE.md, spec 13.8): shown here, not played. Set by every chunk.
    private var replySpokenOnPhone = false
    /// Her text for this talk is complete: a resent chunk carrying it again is ignored (re-review N2).
    private var replyTextFinal = false
    private var lookId = ""
    private var ticker: Timer?

    init(connectivity: WatchConnectivityManager = .shared) {
        self.connectivity = connectivity
        loadCache()
        connectivity.onMessage = { [weak self] in self?.handle($0) }
        connectivity.onReachability = { [weak self] reachable in
            self?.iPhoneReachable = reachable
            // ways-in take 6: no line on the flip itself; WatchResilience says "not connected" past the grace.
            if reachable, self?.banner == "iPhone not connected" { self?.banner = nil }
            WatchLoneStore.shared.sendFlags()  // watch-alone: the system carries them, in reach or not
            if reachable { IdeaStore.shared.resendWaiting() }  // Quick Ideas dictated while the iPhone was away
            if reachable { ErrandStore.shared.resendWaiting() }  // ways-in: errands recorded while the iPhone was away
            if reachable { self?.pumpUplink() }  // watch-alive step 3: words said before the link was up
            if reachable { self?.askForMissedParts() }  // watch-real: her reply's parts sent while it was away
            WatchResilience.shared.linkChanged()  // resilience: the spec's line for where the iPhone is (spec 17.5, 22.5)
            if reachable { self?.sendKeptTurn() }  // watch-alone: a turn typed while the iPhone was away
        }
        connectivity.onActivationFailed = { [weak self] _ in self?.banner = "Watch not paired - Check iPhone" }
        player.onFinished = { [weak self] in
            self?.releasePlayback()
            self?.event(.audioFinished)
        }
        player.onFailed = { [weak self] in
            self?.releasePlayback()  // reviewer round 30-7: a failed playback lets go of its hold
            self?.replay.dropAudio()  // the kept audio would fail again: a replay uses the system voice
            self?.event(.audioFailed)
        }
        player.onReset = { [weak self] in self?.playerWasReset() }
        wireMic(recorder.pipeline)
        wireMic(fileRecorder.pipeline)
        let recorder = recorder
        audio.onRestart(.talk) { recorder.restartAfterInterruption() }
        audio.onRestart(.lab) { recorder.restartAfterInterruption() }
        audio.reportFirstActivation { [weak self] ms in self?.lab.firstActivation(ms: ms) }
        watchAudioDisruptions()
        reopenKeptTurn()  // watch-real: a reply that was open when the app went away is asked for again
        if uiTestMode { iPhoneReachable = true }
        if uiTestMode, ProcessInfo.processInfo.arguments.contains("-AmikaUITestTalkAsked") { IntentInbox.shared.requestTalk() }
        if uiTestMode, ProcessInfo.processInfo.arguments.contains("-AmikaSeedLite") {
            lastAmikaText = "I'm here, the short version of me. Your Mac is asleep."
            lastReplyMode = .lite
        }
        if uiTestMode, ProcessInfo.processInfo.arguments.contains("-AmikaSeedCrisis") {
            lastAmikaText = "I'm glad you told me. I'm here with you."
            lastCare = CareNotice(categories: [.distress], sources: ["user"])
            cardMoment(.flagged(CareNotice(categories: [.distress], sources: ["user"])))  // init runs no didSet
        }
        #if DEBUG
        // watch-alone (CrisisUITests): a made-up crisis line typed with no iPhone, through the real path (no text input in a
        // UI test on the Watch). The card comes from the read, not from a seed.
        if uiTestAlone, !uiTestMicFails { typed(CheckupScript.crisisLines[0]) }
        // ci-guards (lead decision): the Watch gets its digest only from the iPhone, so WatchReplyUITests seeds AmikaCore's
        // Demo digest (made-up people). Not saved to the cache; no iPhone here, so a reply queues. DEBUG builds only.
        if uiTestMode, ProcessInfo.processInfo.arguments.contains("-AmikaSeedDigest") {
            digest = DigestPush(id: "ui-seed", digest: DemoMode.digest(now: Date(), timeZone: .current), timestamp: now)
            digestUpdatedAt = Date()
        }
        // mail-truth (MailStatusUITests): the Bridge could not refresh the Gmail token, so the digest the iPhone passes
        // on says gmail "disconnected" and holds nothing; the Digest screen must say so, not "All caught up".
        if uiTestMode, ProcessInfo.processInfo.arguments.contains("-AmikaUITestGmailDisconnected") {
            digest = DigestPush(id: "ui-gmail-gone", digestId: "ui-gmail-gone", timestamp: now, needsReplyCount: 0, waitingCount: 0,
                                items: [], summary: "Gmail is disconnected. Reconnect it on the Mac.", moreCount: 0,
                                sourceStatus: ["gmail": "disconnected", "outlook": "not_connected"])
            digestUpdatedAt = Date()
        }
        #endif
        configureLab()
        ticker = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        ticker?.tolerance = 0.05  // 10% (swiftui-pro round 2): the system may batch this wake with others
        wireAlwaysListening()
        WatchResilience.shared.attach(self)  // resilience: network, retry queue, crash marker (SPEC_STATUS 2.9)
        sayUnsent()  // watch-alive step 3
        startScreens()  // watch-screens: last Look, volume, storage check
        wireVoiceRoutes()  // voice at :00 (docs/VOICE.md)
    }

    var needsReplyCount: Int { digest?.needsReplyCount ?? 0 }

    /// The crisis card that is up (her reply's, a late flag's, a flagged idea's or errand's), in the user's country
    /// (Settings on the iPhone), or nil.
    var crisisCard: CrisisCard? { CrisisCard.forReply(WristCardStore.shared.care, settings: settings) }

    /// Something happened that the card may care about: AmikaCore's WristCard decides, nothing here clears it.
    private func cardMoment(_ moment: WristCard.Moment) {
        let wasUp = WristCardStore.shared.care != nil
        WristCardStore.shared.after(moment)
        if wasUp, WristCardStore.shared.care == nil { lateCare = nil }
    }

    /// The person closed the card.
    func closeCrisisCard() {
        Haptics.play(.click, enabled: settings.haptics)
        cardMoment(.closed)
    }

    /// A turn begins: this reply's own verdict is empty again, and the card that is up stays up.
    private func newTurnForCard(_ id: String) {
        reachOffer = nil  // reach: the Open in Maps button belongs to the answer it came with
        lastCare = nil
        cardMoment(.turnStarted(id: id))
    }

    var visibleItems: [DigestItem] { filter.apply(digest?.items ?? []) }

    // MARK: - Talk (spec 4.6)

    func tapTalk() {
        // "Tap to replay audio" replays; it does not start a new listen (watch-screens).
        if TalkTap.route(talk: talk.state, replayAvailable: canReplay) == .replay { return replayLast() }
        talkInput(.tap)  // v1.5: one entry for taps, holds and Voice Chat (TalkModes.swift)
    }

    /// The v1 tap logic, now the `startListening` action of every talk mode (haptic played by the caller).
    private func beginListening(fromPress: Bool) {
        streaming.reset()
        if uiTestMode {
            micLive = true  // UI tests have no mic: "Listening" shows at once, as before
            #if DEBUG
            if uiTestMicFails { return uiTestFailTheMic() }
            #endif
            newTurnForCard("ui-test")
            event(.tapTalk(reachable: true, micAllowed: !uiTestTakeMicDenied()))
            if ProcessInfo.processInfo.arguments.contains("-AmikaSeedStream") { uiTestSeedStream() }
            if ProcessInfo.processInfo.arguments.contains("-AmikaSeedCrisisFirst") { uiTestSeedCrisisFirst() }
            // WristTalkUITests: the link stayed down in the middle of this turn
            if let seed = UserDefaults.standard.string(forKey: "AmikaSeedLinkLost").flatMap(ActionOutcome.init(rawValue:)) { linkLost(seed) }
            return
        }
        // Spec 23.5: a second tap while the permission answer is out must not start the recorder twice.
        guard micGate.begin() else { return }
        Task {
            let allowed = await AVAudioApplication.requestRecordPermission()
            micGate.end()
            // watch-alive step 3: on a raised wrist the link may still be coming up; the words are held (TalkUplink).
            let mayStart = WristTalk.mayStart(connectivity.reading, link: WatchResilience.shared.linkStatus,
                                              frontFor: frontSince.map { now - $0 })
            event(.tapTalk(reachable: mayStart, micAllowed: allowed))
            guard case .listening = talk.state else {
                pendingStartHaptic = nil  // no turn: its start haptic never plays
                Haptics.play(.failure, enabled: settings.haptics)
                return
            }
            startListening()
            // The finger came up while the mic permission was being checked: that was a tap-length touch.
            if fromPress && !talkModes.isPressed { stop() }
        }
    }

    func stop() {
        if case .listening = talk.state { _ = stopRecorder() }
        micLevel = 0
        tailToken = nil
        pausedSpeech = nil
        // Round 10: how many of her words had begun to play here, read before the player is reset (its position goes).
        let replyOver: Bool = switch talk.state {
        case .idle, .replayOffered: true
        default: false
        }
        let heard = voice.heard.atStop(playedFrames: player.playedFrames, replyOver: replyOver,
                                       systemVoice: player.readsText, replyText: replyText)
        uplink = TalkUplink()  // a stopped turn sends nothing more
        player.stop()
        WatchPresence.shared.stopped()  // presence: the clip stops, and the next turn gets none
        if !talkId.isEmpty {
            connectivity.send(.talkInterrupted(id: talkId, timestamp: now, heardWords: heard),
                              onError: AmikaLog.sendFailed("talk_interrupted"))
        }
        petPreviousTalk = .none  // Amika Pet: a turn the user stopped ends with no mood
        event(.stop)  // the turn's end (if it was one) lets go of the session: afterTalkEvent
    }

    private func startListening() {
        if Date().timeIntervalSince(lastTurnAt) > 300 {  // spec 18.2: 5 min idle = new session
            sessionId = UUID().uuidString
            cardMoment(.idle)  // review-64: idle time takes no card down
        }
        talkId = UUID().uuidString
        chunkIndex = 0
        sentChunks = SentVoiceChunks()
        uplink = TalkUplink()
        replyText = ""
        newTurnForCard(talkId)
        replyTextFinal = false
        replyFallback = false
        voice = ReplyVoiceQueue()  // per turn: a text-only reply after a voiced one is spoken (re-review N3)
        receiver.begin(talkId, at: now)
        micLive = false
        player.reset()
        replay.clear()  // the last reply is kept only until the next turn starts
        // watch-real: the session's activation and the engine's start run off the main thread (AudioSessionDriver's
        // queue); "Listening" and the start haptic wait for the mic's first real buffer (micWentLive).
        let id = talkId
        if let wake = pendingWakeId, now - wake.at <= 10 { turnWakeId = wake.id } else { turnWakeId = nil }
        pendingWakeId = nil
        let recorder = recorder
        micRuns += 1
        let run = micRuns
        micRun = run
        micOnFile = false
        holdsTalk = true
        audio.acquire(.talk, then: { try recorder.start(run: run) }) { [weak self] error in
            guard let self else { return }
            if error != nil, self.micRun == run { self.holdsTalk = false }  // the driver let go of the failed hold
            guard self.talkId == id, self.micRun == run, case .listening = self.talk.state else {
                // Stopped (or a new turn) while the mic was starting: that run's mic must not stay open.
                if error == nil { _ = self.stopRecorder(run: run) }
                return
            }
            if error != nil {
                self.micFailed(.startFailed, run: run)
                return
            }
            WatchPresence.shared.listeningStarted()  // presence: how long he speaks
            // The iPhone's 5 s "no chunk" clock starts here, so a turn whose chunks are all lost times out (spec 22.3).
            self.sendTalkStart()
            self.sendCarried(id: id)  // talk-flow's hook: words said after the wake phrase, if any
        }
        // The lead's ask 2: a start that has not given a live mic in 15 s (a stuck activation) tells the person.
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(MicWatchdog.startTimeout))
            guard let self, self.talkId == id, self.micRun == run, !self.micLive, case .listening = self.talk.state else { return }
            self.micFailed(.startTimedOut, run: run)
        }
    }

    /// Ends the mic's run now and hands back what is left; the tap and the engine stop on the session queue, after
    /// the start queued there (reviewer round 30: no stop waits on the queue). `run` nil: this turn's run.
    private func stopRecorder(run: Int? = nil) -> Data {
        let which = run ?? micRun
        if run == nil || run == micRun { micRun = nil }
        let rest = micOnFile ? fileRecorder.endCapture(run: which) : recorder.endCapture(run: which)
        let (recorder, fileRecorder) = (recorder, fileRecorder)
        audio.enqueue { recorder.teardown(run: which) }
        fileRecorder.teardown(run: which)
        return rest
    }

    /// The mic callbacks: each carries its run, and one from a run that is over is dropped (reviewer round 30-10).
    private func wireMic(_ pipeline: MicPipeline) {
        pipeline.onChunk = { [weak self] chunk, run in
            Task { @MainActor in if self?.micRun == run { self?.sendChunk(chunk, isFinal: false) } }
        }
        // Silence ends the turn in Tap-to-Talk and Voice Chat; in Hold-to-Talk the finger decides (TalkModes.swift).
        pipeline.onSilence = { [weak self] run in
            Task { @MainActor in if self?.micRun == run { self?.talkInput(.silenceDetected) } }
        }
        pipeline.onLevel = { [weak self] level, run in
            Task { @MainActor in if self?.micRun == run { self?.setMicLevel(level) } }
        }
        pipeline.onLive = { [weak self] run in Task { @MainActor in if self?.micRun == run { self?.micWentLive() } } }
        pipeline.onFault = { [weak self] fault, run in Task { @MainActor in self?.micFailed(fault, run: run) } }
        pipeline.onStalled = { [weak self] run in Task { @MainActor in self?.micStalled(run: run) } }
        pipeline.onFirstBuffer = { [weak self] ms, run in
            Task { @MainActor in if self?.micRun == run { self?.lab.firstBuffer(afterMs: ms) } }
        }
    }

    /// watch-real: the first real buffer came. Now the start haptic plays and Talk says "Listening".
    private func micWentLive() {
        guard case .listening(let startedAt) = talk.state, !micLive else { return }
        micLive = true
        // From the tap (the listening state) to the live mic, and which path it came through (the Lab's line 1).
        lab.micStarted(afterMs: Int((now - startedAt) * 1_000), file: micOnFile)
        if let haptic = pendingStartHaptic { Haptics.play(haptic, enabled: settings.haptics) }
        pendingStartHaptic = nil
    }

    /// reviewer round 30-6: the mic gave buffers and then none for 1.5 s after it was live. The turn ends with what
    /// was heard (as if the person had stopped), and the Lab counts it.
    private func micStalled(run: Int) {
        guard micRun == run, case .listening = talk.state else { return }
        lab.micStalled()
        stopListening()
    }

    /// watch-real: the mic watchdog tripped, or the session or engine would not start. The turn stops with plain
    /// words and Type instead (TalkFailure.micSilent); the cause is kept for the Lab. Nothing is sent as speech.
    /// With the file path's switch on (OFF in every build so far), a silent tap is tried once more through the file.
    private func micFailed(_ fault: MicFault, run: Int) {
        guard micRun == run else { return }  // a fault of a run that is over
        lastMicFault = (fault, Date())
        lab.micFault(fault)
        guard case .listening = talk.state else { return }
        if !micOnFile, MicFileFallback.mayRetry(after: fault) {
            startFilePath()
            return
        }
        pendingStartHaptic = nil
        tailToken = nil
        micLevel = 0
        if !talkId.isEmpty {
            // The iPhone drops the turn as it drops a stopped one: nothing it heard is answered.
            connectivity.send(.talkInterrupted(id: talkId, timestamp: now, heardWords: 0), onError: AmikaLog.sendFailed("talk_interrupted"))
        }
        event(.micFault)  // stops the recorder (TalkMachine says so) and ends the turn
        Haptics.play(.failure, enabled: settings.haptics)
    }

    /// MicFileFallback (OFF): the tap gave nothing, so this turn's mic moves to the file path, once. Its start runs
    /// on the session queue like the tap's; a failure there ends the turn as any mic fault does.
    private func startFilePath() {
        _ = stopRecorder()  // the tap's run ends
        micRuns += 1
        let run = micRuns
        micRun = run
        micOnFile = true
        let fileRecorder = fileRecorder
        audio.enqueue {
            do { try fileRecorder.start(run: run) } catch {
                Task { @MainActor [weak self] in self?.micFailed(.startFailed, run: run) }
            }
        }
    }

    /// Ends the turn after a 0.3 s tail (MicStop.tail) so the last word isn't cut off; called again during the tail, it
    /// waits. A token, not the talk id: in UI-test mode there is no talk id (review r2 B2).
    private func stopListening() {
        guard case .listening = talk.state, tailToken == nil else { return }
        tailCount += 1
        let token = tailCount
        tailToken = token
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(MicStop.tail))
            self?.finishListening(token)
        }
    }

    private func finishListening(_ token: Int) {
        guard tailToken == token else { return }  // stop() or a new turn during the tail cancelled it
        tailToken = nil
        guard case .listening = talk.state else { return }
        micLevel = 0
        let rest = stopRecorder()
        let hadAudio = chunkIndex > 0 || !rest.isEmpty
        sendChunk(rest, isFinal: true)
        lab.talkRecordEnded(talkId)
        event(.recordingEnded(hadAudio: hadAudio))
        if case .thinking = talk.state { acknowledgeSpoken() }  // presence: "Mm." within half a second
    }

    /// Sent with every chunk of a turn: whether the Watch is on its charger now, so the iPhone knows who says the
    /// reply without waiting for a state report (D-57). nil when the battery state is unknown.
    private var turnContext: WatchContext {
        let state = WKInterfaceDevice.current().batteryState
        return WatchContext(charging: state == .unknown ? nil : (state == .charging || state == .full))
    }

    private func sendChunk(_ data: Data, isFinal: Bool) {
        guard !talkId.isEmpty else { return }
        let index = chunkIndex
        chunkIndex += 1
        sentChunks.record(index: index, data: data, isFinal: isFinal)
        var chunk = TalkChunk(id: talkId, sessionId: sessionId, audioData: data, chunkIndex: index,
                              totalChunks: isFinal ? index + 1 : -1, isFinal: isFinal, timestamp: now, context: turnContext)
        // v1.5 streaming: this Watch plays a reply whose text and voice arrive in parts (docs/V15_DESIGN.md 1a).
        chunk.streams = true
        if index == 0 { chunk.wakeId = turnWakeId }  // talk-flow: only on the wake turn's first chunk
        sendUp(.talkRequest(chunk), index: index)
    }

    // MARK: - watch-alive step 3: the turn's words over a link that is still coming up (AmikaCore TalkUplink)

    private func sendTalkStart() {
        sendUp(.talkStart(id: talkId, sessionId: sessionId, timestamp: now), index: TalkUplink.start)
    }

    /// A message of this turn; one the link refuses is held for this turn only, and sent again by `pumpUplink`.
    private func sendUp(_ message: WCMessage, index: Int) {
        let turn = talkId
        uplink.sending(index)
        connectivity.send(message) { @Sendable [weak self] _ in
            Task { @MainActor in
                guard let self, self.talkId == turn else { return }
                self.uplink.failed(index, at: self.now)
            }
        }
    }

    /// Every tick, and when the iPhone comes back: what was held goes in order, or the turn ends with what is true.
    private func pumpUplink() {
        guard uplink.isHolding else { return }
        switch talk.state {
        case .listening, .thinking: break
        default:
            uplink = TalkUplink()  // the turn is over (a mic fault, her answer): nothing of it goes any more
            return
        }
        for index in uplink.due(reachable: connectivity.isReachable, at: now) {
            if index == TalkUplink.start {
                sendTalkStart()
            } else if var chunk = sentChunks.resend(index: index, id: talkId, sessionId: sessionId, timestamp: now, context: turnContext) {
                chunk.streams = true
                if index == 0 { chunk.wakeId = turnWakeId }
                sendUp(.talkRequest(chunk), index: index)
            }
        }
        if let outcome = uplink.gaveUp(at: now) { linkLost(outcome) }
    }

    /// The words did not get through. Not sent: they are dropped here (no audio is kept) and the person says them
    /// again. Not sure: the iPhone may answer what it has, crisis screen and card included, so nothing is cancelled.
    private func linkLost(_ outcome: ActionOutcome) {
        switch talk.state {
        case .listening, .thinking: break
        default: return
        }
        uplink = TalkUplink()
        if outcome == .notSent { sentChunks = SentVoiceChunks() }
        pendingStartHaptic = nil
        cardMoment(.linkLost)
        event(.linkLost(outcome))  // while listening: stops the mic (TalkMachine says so)
        Haptics.play(.failure, enabled: settings.haptics)
    }

    /// The wrist came up with the app in front.
    func cameToFront() {
        frontSince = now
        uplink.resumed(at: now)
    }

    /// A Talk asked from outside the app: her line on the wrist, Siri, the Action button, the control. The Talk screen
    /// opens first and its appearing opens the mic (talkScreenAppeared), so the live mic is never behind another screen
    /// or the approval card (review-64), and her answer shows there. An approval stays waiting on Home, undecided.
    /// `closing`: Home is closing a screen of its own (Errand) for this.
    func talkFromOutside(closing: Bool = false) {
        frontSince = now
        guard !talkAsk.asked(talkOnScreen: talkOnScreen, at: now) else {
            startAskedTalk()
            return
        }
        MomentsWatch.shared.dismiss()  // its sheet would cover Talk
        guard route != nil || closing else {
            route = .talk
            return
        }
        // What is open goes first: a route set to what it already is, under another screen, would show nothing.
        route = nil
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(600))
            guard let self, self.talkAsk.isWaiting(at: self.now) else { return }
            self.route = .talk
        }
    }

    /// The asked Talk listens. While it already listens, asking again changes nothing (a tap would end the turn).
    private func startAskedTalk() {
        if case .listening = talk.state { return }
        talkInput(.tap)
    }

    /// At launch: words that were still here when the app was closed are gone (memory only); that is said once.
    private func sayUnsent() {
        guard !uiTestMode, let outcome = TalkUplink.takeUnsaid(from: .standard) else { return }
        guard case .idle = talk.state else { return }  // her answer to a kept turn is being asked for
        event(.relaunchedHolding(outcome))
        banner = WatchLinkText.gaveUp(outcome)  // Home is what a launch shows
    }

    /// watch-real: a turn has ended (once per turn: TurnEndWatch). Talk lets go of the audio session (deactivated
    /// only when no other holder, such as the wake mic, is in) and the turn's end time moves. Never from the tick.
    private func finishTalk() {
        micLive = false
        pendingStartHaptic = nil
        micRun = nil
        micOnFile = false
        if holdsTalk {
            holdsTalk = false
            audio.release(.talk)
        }
        lastTurnAt = Date()
        turnNotReadHere()  // watch-alone
        let ended = turnEnds.count
        audio.counts { [weak self] on, off in self?.lab.session(activations: on, deactivations: off, turnsEnded: ended) }
    }

    private func event(_ e: TalkEvent) {
        let before = talk.state
        defer { afterTalkEvent(e, before: before) }
        // On a copy, written back only on a change (swiftui-pro round 1): an @Observable write re-renders every view that
        // reads `talk` even when the value is equal, and the 0.5 s tick comes here twice a second (AmikaCore QuietTickTests).
        var next = talk
        let mustStopRecorder = next.handle(e, now: Date().timeIntervalSince1970)
        if next != talk { talk = next }
        if TalkMachine.closesTurn(e, from: before, to: talk.state) {  // before the next tap or launch: neither waits for it
            receiver.close()
            keepOpenTurn()
        }
        // Whenever handle() says so (review r3 B2): the 15 s cap sends the rest; Stop and the iPhone's talk_timeout
        // while still listening only stop the mic, or its tap keeps streaming and the next Talk installs a second one.
        switch talk.recorderStop(mustStop: mustStopRecorder) {
        case .no: break
        case .sendTheRest: stopRecorderAfterCap()
        case .discard:
            _ = stopRecorder()
            micLevel = 0
            tailToken = nil
        }
        if turnEnds.ended(from: before, to: talk.state) { finishTalk() }
    }

    private func stopRecorderAfterCap() {
        let rest = stopRecorder()
        sendChunk(rest, isFinal: true)
        lab.talkRecordEnded(talkId)
        acknowledgeSpoken()  // presence
    }

    /// Acts on what ReplyVoiceQueue decided: plays what is ready, ends the reply when a lost end was skipped, and asks
    /// the iPhone for missing chunks. Called on every reply chunk (`voice.drain`) and on the 0.5 s tick (`voice.tick`).
    private func playVoice(_ step: ReplyVoiceQueue.Step) {
        // The voice index played so far: a relaunch never plays it twice (reviewer round 30-4).
        receiver.voicePlayed(through: voice.playedThrough)
        keepOpenTurn()
        // A quiet-hours wake turn is text + haptic only: its audio is dropped (D-007; review B3).
        let ready = replyVoice.playable(step.play)
        replay.add(audio: ready, isLast: step.finished)  // kept in memory for Replay (watch-screens)
        if !ready.isEmpty {
            if step.isFirstVoice { WatchPresence.shared.herVoiceArrived() }  // presence: the clip fades (< 150 ms)
            player.enqueue(ready, isLast: step.finished)
            lab.talkPlaybackStarted(talkId)
            notePlaying(until: step.playsUntil)
        } else if step.endedNow && replyVoice.speaks {
            player.enqueue([], isLast: true)  // a skipped lost end: nothing more to play, so her reply is over
        }
        // Every missing chunk of her voice, each once: holes, and a lost final once the end is known (review B2).
        for gap in step.ask {
            connectivity.send(.chunkMissing(id: talkId, missingIndex: gap, timestamp: now), onError: AmikaLog.sendFailed("chunk_missing"))
        }
    }

    /// TalkMachine's stall clock; only while a turn waits for or plays her voice (an idle event would end the session).
    private func noteVoice(until: TimeInterval) {
        switch talk.state {
        case .thinking, .speaking: event(.audioProgress(playsUntil: until))
        default: break
        }
    }

    /// Her voice is playing: Thinking becomes Speaking even when the chunk with her text was lost (re-review N1).
    private func notePlaying(until: TimeInterval) {
        if voiceWanted { event(.audioPlaying(playsUntil: until)) }
    }

    /// Only a turn that waits for or plays her voice drains and asks for it; after Stop, nothing more plays (re-review N4).
    private var voiceWanted: Bool {
        switch talk.state {
        case .thinking, .speaking: true
        default: false
        }
    }

    private func tick() {
        // watch-real: a gap between ticks means the app was suspended (wrist down). A turn waiting for her resumes
        // first, so "taking too long" never comes for an answer that is on its way, and the missed parts are asked for.
        if WatchTickGap.wasSuspended(lastTick: lastTickAt, now: now) {
            // Her voice held through a long suspension is too old to play now (reviewer round 30-3): it is silenced
            // and only the text shows; under the limit it plays on.
            if let last = lastTickAt, now - last >= ReplyLedger.voiceServeWithin { voice.silenceBuffered() }
            uplink.resumed(at: now)
            resumeTurn()
        }
        lastTickAt = now
        if !uiTestMode { pumpUplink() }
        if !uiTestMode { applyReply(receiver.tick(at: now), chunk: nil) }  // a stalled reply is asked for; the whole text ends it
        if micOnFile { fileRecorder.checkWatchdog() } else { recorder.checkWatchdog() }
        let away = !uiTestMode && !connectivity.isReachable
        if talk.iPhoneAway != away { talk.iPhoneAway = away }  // written only on a change (QuietTickTests)
        event(.tick)
        screensTick()
        if voiceWanted, let step = voice.tick(at: now) { playVoice(step) }
        // Her voice stopped coming and what came has played: end Speaking as finished, never "Speaking..." forever.
        if talk.audioStalled(at: now) {
            player.reset()
            event(.audioFinished)
        }
        // Her whole text stood in for parts that never brought voice (no system voice was started for it), and every
        // part came or none more can: Speaking ends.
        if case .speaking = talk.state, receiver.settled, receiver.wholeText != nil, !voice.hasAudio, !player.isSpeaking,
           !uiTestMode {
            event(.audioFinished)
        }
        if look == .asking || look == .waitingForTap,
           Date().timeIntervalSince1970 - lookStartedAt > LookTiming.deadline(phoneIsLooking: lookPhoneLooking) {  // docs/LOOK.md
            look = .failed(lookPhoneLooking ? LookTiming.tooSlow : "Phone didn't respond - is it locked?")  // spec 16.5
            lab.lookAnswered(ok: false)
            Haptics.play(.failure, enabled: settings.haptics)
        }
    }

    // MARK: - Look (spec 4.7)

    private var lookStartedAt: TimeInterval = 0
    /// The iPhone has the photo and she is looking (docs/LOOK.md): the Watch waits LookTiming.watchDeadline.
    private var lookPhoneLooking = false

    func lookNow(camera: CameraSide = .back) {
        if queueLookIfTalking(camera) { return }  // v1.5, spec 23.5: a Look waits for the Talk turn
        guard settings.manualLook else { look = .failed("Look is off in Settings"); return }
        WatchPresence.shared.becameLook()  // presence: no clip over a Look
        lookId = UUID().uuidString
        lookStartedAt = Date().timeIntervalSince1970
        lastLookCamera = camera  // watch-screens: Retry asks the same camera again
        lookIsLooking = false
        lookPhoneLooking = false
        // Spec 17.6: a Look asked for while the iPhone is away is queued (for 2 minutes: AmikaCore RetryQueue) and
        // sent when it comes back; one that fails mid-send is retried once (spec 22.5). lookRetried / lookGaveUp below.
        if connectivity.sendOrQueue(.lookRequest(LookAsk(id: lookId, timestamp: now, source: .watchButton, camera: camera))) {
            look = .asking
        } else {
            look = .failed(WatchLinkText.lookWaiting)  // one line: she looks when the iPhone is back (within 2 minutes)
        }
    }

    /// Resilience: the queued Look went out again now that the iPhone is back.
    func lookRetried(id: String) {
        guard id == lookId else { return }
        lookStartedAt = Date().timeIntervalSince1970
        look = .asking
    }

    /// Resilience: the Look failed on its one retry, or the iPhone stayed away too long.
    func lookGaveUp(id: String, text: String) {
        guard id == lookId, look != .idle else { return }
        if case .sees = look { return }
        look = .failed(text)
    }

    /// Resilience: the iPhone's refresh found the inbox unchanged (digest_current). The digest held here counts as
    /// fresh again, so the next hourly line still names who waits; a Watch holding another digest (or none) asks
    /// for it, once per id (AmikaCore DigestConfirmation and its 08:00 -> 09:00 test).
    /// Wrist part 5: the 21:00 summary, booked here ahead of time from the digest held (its words refreshed with each
    /// digest; removed when the user turned it off). The iPhone books it only when there is no Watch app.
    private func bookEvening() {
        ReminderBooking.evening(eveningAt: digest?.eveningAt, text: digest?.eveningText, settings: settings)
    }

    func digestConfirmed(digestId: String) {
        switch DigestConfirmation.decide(confirmedId: digestId, heldId: digest?.digestId, askedFor: askedForDigestId) {
        case .confirmed:
            digestUpdatedAt = Date()
            saveCache()
            bookEvening()
            publishPet()
            Task { await HourlyScheduler.shared.replan() }
        case .ask:
            askedForDigestId = digestId
            connectivity.sendOrQueue(.digestRequest(id: UUID().uuidString, timestamp: now))
        case .wait:
            break
        }
    }

    private var askedForDigestId: String?

    /// Resilience: the one status line for the link. A nil clears the banner only if it still shows `old`.
    func setLinkBanner(_ text: String?, replacing old: String?) {
        if let text { banner = text } else if banner == old { banner = nil }
    }

    // MARK: - Digest (spec 4.1 screen 2, 4.4)

    func refreshDigest() {
        digestAsked()
        let queued = !connectivity.sendOrQueue(.digestRequest(id: UUID().uuidString, timestamp: now))
        if queued { banner = "Queued - will send when iPhone connects" }
    }

    func reply(to item: DigestItem, text: String) {
        let ask = ReplyAsk(id: UUID().uuidString, timestamp: now, threadId: item.id, source: item.source, text: text, confirmed: true)
        replies.start(id: ask.id, threadId: item.id, source: item.source, text: text, queued: false, now: now)
        let sent = sendOrQueueToPhone(.replyRequest(ask), onAcked: replyAcked(ask.id))
        if !sent {
            replies.apply(.requeued(id: ask.id), now: now)
            banner = "Queued - will send when iPhone connects"
        }
    }

    /// watch-link step 8: the link's word on a reply (WatchResilience): the thread screen follows it.
    func replyLink(_ event: ReplyLinkEvent) {
        replies.apply(event, now: now)
    }

    /// The iPhone acked the reply: it has it (its reply_result says whether it went out).
    private func replyAcked(_ id: String) -> @MainActor @Sendable () -> Void {
        { [weak self] in self?.replyLink(.acked(id: id)) }
    }

    var digestFreshness: String? {
        digestUpdatedAt.flatMap { DigestText.freshness(updatedAt: $0, now: Date()) }
    }

    // MARK: - incoming

    private func handle(_ message: WCMessage) {
        switch message {
        case .talkReply(let r) where flaggedLoneTurns.contains(r.id):
            break  // watch-alone: taken back already; the flag's other copies would only say that nothing was stopped
        case .talkReply(let r) where WatchLoneStore.shared.deeds.flag(in: r) != nil:
            loneTurnFlagged(r)  // watch-alone: before any other late flag, which knows only the turns the iPhone answered
        case .talkReply(let r) where r.lateFlag && IdeaStore.shared.sentRecently(r.id):
            // idea-care: the iPhone's full screen flagged a Quick Idea the phrase screen let through: it was not kept
            // there; its card shows here (Home, the Quick Idea screen), with a haptic, nothing spoken. Not a reply's
            // part: QuickIdeaDoor.lateCare takes only the iPhone's one fixed idea line (its own session)
            if let care = QuickIdeaDoor.lateCare(r) { IdeaStore.shared.flagged(care); crisisCardKey = UUID().uuidString }
            Haptics.play(.notification, enabled: settings.haptics)
        case .talkReply(let r) where r.lateFlag:
            if r.id == talkId, r.spokenOnPhone { replySpokenOnPhone = true }  // the iPhone says the line, not the Watch
            applyLate(receiver.receive(r, at: now))  // crisis-late: this turn's or a recent one's, after its reply
        case .talkReply(let r) where TalkReplyMatch.matches(r.id, talkId: talkId):
            // watch-real: the receiver numbers her parts (AmikaCore ReplyReceiver): a duplicate is not shown or played
            // again, text is put together by number, a gap is asked for, and the whole text ends the turn only when
            // nothing more can come. LinkSimulation (WatchRealLinkTests) drives these same steps.
            applyReply(receiver.receive(r, at: now), chunk: r)
        case .replyLink(.gone(let id, _)) where id == talkId:
            applyReply(receiver.phoneGone(id: id, at: now), chunk: nil)
        case .chunkMissing(let id, let index, _) where id == talkId:
            // The last chunk keeps is_final, or the iPhone waits 5 s for an end it already had (docs/PERF.md); the turn's
            // context (charging, D-57) rides with the resend too.
            if var chunk = sentChunks.resend(index: index, id: talkId, sessionId: sessionId, timestamp: now, context: turnContext) {
                chunk.streams = true  // v1.5 streaming: a resend asks for the same kind of reply as the first send
                if index == 0 { chunk.wakeId = turnWakeId }  // talk-flow: the resent first chunk still names its wake
                connectivity.send(.talkRequest(chunk), onError: AmikaLog.sendFailed("talk_request"))
            }
        case .talkInterrupted(let id, _, _) where id == talkId:
            // The iPhone heard you speak over her lite reply (barge-in, docs/LITE.md): her voice stops, the text stays.
            // VoicePlayer.stop() already reports .audioFinished once: a second one would start a second listen in Voice Chat.
            player.stop()
        case .talkTimeout(let id, _) where id == talkId && uplink.isHolding:
            linkLost(.notSent)  // words are still here and it stopped waiting for them: it answers nothing of this turn
        case .talkTimeout(let id, _) where id == talkId:
            cardMoment(.turnEnded)
            event(.timeoutFromPhone)
            if talk.state == .failed(.linkLost(.notSent)) { sentChunks = SentVoiceChunks() }  // Retry says it again
            Haptics.play(.failure, enabled: settings.haptics)
        case .lookReply(let r) where r.id == lookId && LookTiming.isLooking(r):
            lookStillLooking()  // docs/LOOK.md: not an answer; the iPhone has the photo
        case .lookReply(let r) where r.id == lookId && LookTiming.isAnsweredAsTurn(r):
            lookAnsweredAsTurn(r)  // her words came as her turn; nothing more is said
        case .talkReply(let r) where r.id == lookId && talkId != lookId:
            adoptLookTurn(r)  // her Look answer, in her voice, as a Talk turn
        case .lookReply(let r) where r.id == lookId && PendingLook.isWaitingForTap(r):
            // Not an answer yet: the iPhone asks the user to tap its notification; the 10 s timeout keeps running,
            // and a later answer with the same id still shows here.
            if look == .asking { look = .waitingForTap }
            Haptics.play(.notification, enabled: settings.haptics)
        case .lookReply(let r) where r.id == lookId:
            lab.lookAnswered(ok: r.error.isEmpty)
            if r.error.isEmpty {
                look = .sees(r.description, Date())
                rememberLook(r.description)
                Haptics.play(.success, enabled: settings.haptics)
                // Spec 23.5: at 5% battery her voice is off; the description stays on screen.
                if LowBattery.speaksLook(voiceSetting: settings.voice, batteryLevel: DeviceState.batteryLevel) {
                    // watch-real: her Look answer outside a turn holds the session while it plays
                    let (text, speed) = (r.description, settings.voiceSpeed)
                    holdPlayback(.look) { [weak self] in self?.player.speak(text, speed: speed) }
                } else if settings.voice {
                    banner = LowBattery.textOnlyMessage
                }
            } else {
                look = .failed(r.description.isEmpty ? r.error : r.description)
                if settings.voice, !r.description.isEmpty {
                    let (text, speed) = (r.description, settings.voiceSpeed)
                    holdPlayback(.look) { [weak self] in self?.player.speak(text, speed: speed) }
                }
            }
        case .digestPush(let push):
            let alerts = DigestAlert.shouldAlert(previous: digest, new: push)  // D-59: known senders only
            HourlyScheduler.shared.noteDigest(previousSummary: digest?.summary, new: push)  // wrist part 1: news or not
            digest = push
            digestUpdatedAt = Date()
            saveCache()
            bookEvening()
            digestArrived()  // watch-screens: the evicted-digest skeleton timeout
            if alerts { Haptics.play(.alert, enabled: settings.haptics) }  // D-59: known senders only
            publishPet()
            Task { await HourlyScheduler.shared.replan() }  // hourly: the next lines say the new digest
        case .bridgeStatus(let status):
            WatchResilience.shared.statusHeard()  // watch-link: the status is current again
            bridgeConnected = status.bridgeConnected
            openAmikaConnected = status.openAmikaConnected
            if !status.bridgeConnected {
                banner = digestFreshness.map { "Bridge offline - \($0.lowercased())" } ?? "Bridge offline - Check Mac is on"
            } else if !status.openAmikaConnected {
                banner = "Amika is sleeping - her brain is down"
            } else if banner?.hasPrefix("Bridge offline") == true || banner?.hasPrefix("Amika is sleeping") == true {
                banner = nil
            }
            WatchResilience.shared.linkChanged()  // resilience: the spec's words, with why the Bridge is out
        case .settings(let sync):
            settings = sync.settings
            iPhoneFilesTimers = sync.filesWatchTimers
            UserDefaults.standard.set(message.dictionary(), forKey: Keys.settings)
            Task { await HourlyScheduler.shared.replan() }  // hourly: quiet hours and toggles may have changed
            voiceRoutesRefresh()  // voice at :00: switches and guards may have changed
            HealthKitManager.shared.start()  // heart: a Health toggle may have just come on (no-op once started)
            MomentsWatch.shared.planBedtime(settingsKnown: true)  // heart: quiet hours or the bedtime switch may have changed (D-62)
        case .replyResult(let r):
            Haptics.play(r.success ? .success : .failure, enabled: settings.haptics)
            banner = r.success ? "Sent" : "Not sent - \(r.error)"
            replies.result(id: r.id, success: r.success, error: r.error)
        case .threadActionResult(let r):
            threadActionAnswered(r)
        case .listening(let m):
            AlwaysListeningEngine.shared.received(m)
        case .quickIdeaAck(let id, _):
            IdeaStore.shared.acknowledge(id)
        case .careFlagAck(let id, _): WatchLoneStore.shared.flagConfirmed(id)  // watch-alone (review-69)
        case .deleteAll(let id, let timestamp):
            // The iPhone sends each Delete All twice (now and queued: review N6); a late copy must not wipe again.
            guard UserDefaults.standard.string(forKey: DeleteAll.handledKey) != id else { break }
            wipeThisWatch()
            UserDefaults.standard.set(id, forKey: DeleteAll.handledKey)
            UserDefaults.standard.set(timestamp, forKey: DeleteAll.handledAtKey)
        case .speechEnded(let id, _) where id == talkId:
            talkInput(.silenceDetected)  // the iPhone heard the end of speech; Hold-to-Talk ignores it (the finger decides)
        case .turnJudged(let id, _) where id == talkId:
            // voice-turns (review-53 MUST 1): the iPhone judges this turn's end by meaning, so the Watch's own end for
            // it is only the 2 s cap; without this message the Watch keeps 1.5 s.
            if let run = micRun { (micOnFile ? fileRecorder.pipeline : recorder.pipeline).iPhoneJudges(run: run) }
        case .pauseHeld(let id, _) where id == talkId:
            // review-53 option (c): the iPhone heard this pause's words stop mid-thought: hold it to 2.0 s
            if let run = micRun { (micOnFile ? fileRecorder.pipeline : recorder.pipeline).holdThisPause(run: run) }
        case .reminderSet(let push):
            ReminderBooking.book(push)  // wrist part 4: her reminder, on the wrist at its time
        case .errandResult(let push):
            ErrandStore.shared.received(push)  // ways-in: where an errand from the wrist stands (WristErrandWatch.swift)
        case .calendarPush(let push):
            DayStore.write(push)  // the next-event complication (docs/CONTEXT.md)
        case .needsYou(let m):
            NeedsYouWatchModel.shared.handle(m)  // needs-you's list from the iPhone (NeedsYouWatchView.swift)
        case .herSent(let m):
            HerSentWatchModel.shared.handle(m)  // her-messages step 4: She sent and its pause (HerSentWatchView.swift)
        case .habits(let m):
            HabitsWatchModel.shared.handle(m)  // round 3: their habits from the iPhone (HabitsWatchView.swift)
        case .reach(let m):
            // reach: a call or a text they asked for from the wrist gets the system's confirm; a place is kept for
            // the Open in Maps button under her reply, and nothing opens without their tap (ReachWatch.swift)
            if let place = ReachWatch.received(m) { reachOffer = place }
        default:
            ApprovalsWatchModel.shared.handle(message)  // v1.5 approvals and jobs (ApprovalCard.swift)
            MomentsWatch.shared.handle(message)  // v1.5 heart & rituals (docs/MOMENTS.md)
        }
    }

    // MARK: - cache (spec 16.8: last digest, last text, settings)

    private enum Keys {
        static let digest = "amika.digest"
        static let digestAt = "amika.digestAt"
        static let lastText = "amika.lastText"
        static let settings = "amika.settings"
        static let unreadTurnAt = "amika.watchLone.unreadTurnAt"
        static let loneTurnAt = "amika.watchLone.readTurnAt"
    }

    private func saveCache() {
        guard let digest else { return }
        UserDefaults.standard.set(WCMessage.digestPush(digest).dictionary(), forKey: Keys.digest)
        UserDefaults.standard.set(digestUpdatedAt, forKey: Keys.digestAt)
    }

    private func loadCache() {
        let defaults = UserDefaults.standard
        if let d = defaults.dictionary(forKey: Keys.digest), case .digestPush(let push)? = WCMessage(dictionary: d) {
            digest = push
            digestUpdatedAt = defaults.object(forKey: Keys.digestAt) as? Date
        }
        if let s = defaults.dictionary(forKey: Keys.settings), case .settings(let sync)? = WCMessage(dictionary: s) {
            settings = sync.settings
            iPhoneFilesTimers = sync.filesWatchTimers
        }
        let storedLook = defaults.data(forKey: LastLook.key)
        lastLook = LastLook.load(storedLook, now: Date())  // 7 days, text only (spec 16.8)
        // Older than 7 days: off the Watch's disk, not only off the screen (review B1).
        if LastLook.mustPurge(storedLook, now: Date()) { defaults.removeObject(forKey: LastLook.key) }
    }

    /// Delete All My Amika Data from the iPhone (spec 20.2, RT-13): the cached digest, the last line, what she saw,
    /// approval cards, waiting ideas and messages, hourly clips and notifications, the pet snapshot, the next events and every
    /// key of this app's UserDefaults and of its App Group but DeleteAll.keptKeys (DeleteAll.swift).
    private func wipeThisWatch() {
        reachOffer = nil  // reach: a place kept for the Open in Maps button
        if case .idle = talk.state {} else { stop() }  // a Talk turn under way ends (re-review note 5)
        talk = TalkMachine()  // no answer or replay left on screen
        // A chunk of her reply sent before the iPhone's wipe matches no turn now (fable-review-app round 11): it is not
        // shown, saved, spoken or announced after Delete All.
        talkId = ""
        receiver = ReplyReceiver()
        AppCrashShield.deleteAll()  // crash-shield: its reports, breadcrumbs and KSCrash's reports (DeleteAll.Store.crashShield)
        UserDefaults.standard.removeObject(forKey: "amika.replyOpenTurn")  // watch-real: no open turn is asked for again
        replyTextFinal = false
        replyText = ""
        voice = ReplyVoiceQueue()
        digest = nil
        digestUpdatedAt = nil
        lastAmikaText = "Hi, I'm Amika."
        lastReplyMode = .full
        transcript = []
        transcriptTurns = [:]
        lateCare = nil  // crisis-late: Delete All takes the late card too
        lastCare = nil
        WatchLoneStore.shared.wipe()  // watch-alone: the typed turns kept for the iPhone, and the timers started here
        iPhoneFilesTimers = false  // until the iPhone says it again
        unreadTurnAt = nil
        flaggedLoneTurns = []
        cardMoment(.deletedAll)
        look = .idle  // the last thing she saw (review N8)
        lastLook = nil
        replay.clear()
        replies.clear()
        route = nil
        voiceVolume = VoiceVolume.standard  // its key is wiped too
        player.volume = Float(voiceVolume)
        lookId = ""
        pendingLook = nil
        streaming = StreamingText()
        HabitsWatchModel.shared.wipe()  // round 3: their habits (memory only)
        ApprovalsWatchModel.shared.wipe()  // the approval cards on screen and their queue
        NeedsYouWatchModel.shared.wipe()  // needs-you's list (memory only)
        HerSentWatchModel.shared.wipe()  // her-messages' She sent log (memory only)
        connectivity.wipeOutgoing()  // nothing queued for the iPhone arrives there after its own wipe
        WatchCrisisScreen.shared.deleteAll()  // the crisis screen's file (DeleteAll.Store.watchCrisisScreen); then asks for it again
        ArtPackReceiver.deleteAll()  // her art from the PC (DeleteAll.Store.artPack); then tells the iPhone it keeps none
        WatchPresence.shared.wipe()  // her acknowledgment clips (DeleteAll.Store.presenceClips)
        IdeaStore.shared.wipe()
        ErrandStore.shared.wipe()  // ways-in: every errand recording waiting on this Watch, and its file
        Task { await HourlyScheduler.shared.wipe() }
        Task { await ReminderBooking.wipe() }
        wipeVoiceRoutes()  // voice at :00: her line stops, Companion Mode ends, the armed alarm and the Lab hours go
        MomentsWatch.shared.wipe()  // the moments ledger, disclaimer flag, asks still out and amika-moment-* notifications
        PetStore.clear()
        DayStore.clear()  // the next events (titles) and their complication (docs/CONTEXT.md)
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
        if let id = Bundle.main.bundleIdentifier, let domain = UserDefaults.standard.persistentDomain(forName: id) {
            for key in DeleteAll.keysToRemove(from: domain.keys) { UserDefaults.standard.removeObject(forKey: key) }
        }
        // The App Group too (what the complication reads): the sweep above only reaches the app's own domain, and
        // the iPhone cannot clear the group for the Watch. Whatever a future piece keeps there goes as well.
        if let groupID = PetStore.groupID, let group = PetStore.shared, let domain = group.persistentDomain(forName: groupID) {
            for key in DeleteAll.keysToRemove(from: domain.keys) { group.removeObject(forKey: key) }
        }
        WatchFirstRunStore.shared.deletedAll()  // spec 20.2: first run starts again (Views/WatchFirstRunView.swift)
        settings = AmikaSettings()  // heart (review r7 B-N3): no later re-plan (a wrist raise) under the old settings
        MomentsWatch.shared.planBedtimeAfterDeleteAll()  // heart (D-62, review NB2): the defaults take effect at once
    }

    private var now: TimeInterval { Date().timeIntervalSince1970 }

    // MARK: - v1.5 interaction state (TalkModes.swift, Interaction/)

    private(set) var talkModes = TalkModeController()
    /// Her current reply as it streams (#4).
    private(set) var streaming = StreamingText()
    /// UI tests only: what the hold area showed while the finger was down (HoldTraceView).
    private(set) var uiTestHoldTrace = ""
    /// A Look asked for during a Talk turn (spec 23.5); started when the turn ends.
    private(set) var pendingLook: CameraSide?
    /// The mic level, 0...1, while listening (held at 0 for the first second: VoiceActivity).
    private(set) var micLevel: Double = 0
    /// The talk id whose 0.3 s stop tail is running.
    private var tailToken: Int?
    private var tailCount = 0
    /// Her reply while an interruption pauses it (spec 16.4), for TalkEvent.resumed.
    private var pausedSpeech: (text: String, fallback: Bool)?
    private var audioObservers: [NSObjectProtocol] = []

    // MARK: - watch-screens state (logic in AmikaCore WatchScreens.swift; the methods are in the extension below)

    /// Her last reply, in memory only, for "Tap to replay audio".
    private var replay = ReplyReplay()
    private var micGate = MicPermissionGate()
    /// Replies sent from the thread screen: Sending / Sent / Not sent + Retry.
    private(set) var replies = ReplyTracker()
    /// The last thing she saw (text only), kept 7 days.
    private(set) var lastLook: LastLook?
    private var lastLookCamera = CameraSide.back
    /// The Look request has been out long enough to be at the iPhone: "Amika is looking...".
    private(set) var lookIsLooking = false
    /// A screen to open from Home: a swipe, or "Open Digest" on the hourly.
    var route: WatchRoute?
    private var digestAskedAt: TimeInterval?
    /// The first digest did not come within 10 s: the skeleton becomes the error state.
    private(set) var digestTimedOut = false
    /// Her voice's level on the Watch (Settings > Volume).
    private(set) var voiceVolume = VoiceVolume.stored(UserDefaults.standard.object(forKey: VoiceVolume.key))
    private var uiTestMicDenied = false
    private var uiTestFailedReplies: Set<String> = []
    // MARK: - Amika Lab (docs/LAB.md): wires the Lab to the real audio, haptics, link and battery

    private func configureLab() {
        connectivity.onLab = { [weak self] in self?.lab.handle($0) }
        guard !uiTestMode else { return }  // UI tests keep the Lab's no-op ports: no mic, no iPhone
        WKInterfaceDevice.current().isBatteryMonitoringEnabled = true
        var ports = WatchLabPorts()
        ports.send = { [weak self] wire in self?.connectivity.sendLab(wire) ?? false }
        ports.transfer = { [weak self] wire in self?.connectivity.transferLab(wire) }
        ports.lastErrorCode = { [weak self] in self?.connectivity.lastLabErrorCode }
        ports.playPCM = { [weak self] pcm in
            guard let self else { return }
            player.reset()
            let player = player
            holdPlayback(.lab) { player.enqueue([pcm], isLast: true) }
        }
        ports.speak = { [weak self] text in self?.player.speak(text, speed: .normal) }
        ports.haptic = { kind in Haptics.play(kind, enabled: true) }
        ports.record = { [weak self] seconds in await self?.labRecord(seconds: seconds) ?? Data() }
        ports.look = { [weak self] in self?.lookNow() }
        ports.reachable = { [weak self] in self?.connectivity.isReachable ?? false }
        ports.gateStats = { AlwaysListeningEngine.shared.gateStats }
        ports.resetGate = { AlwaysListeningEngine.shared.resetGateStats() }
        ports.battery = {
            let device = WKInterfaceDevice.current()
            guard device.batteryLevel >= 0 else { return nil }
            return (Double(device.batteryLevel), device.batteryState == .charging || device.batteryState == .full)
        }
        lab.ports = ports
        if ProcessInfo.processInfo.arguments.contains("-AmikaLabWCSelfTest") {
            Task { [lab] in await lab.selfTestWC() }
        }
    }

    /// Records `seconds` of mic for the loopback check, outside any Talk turn. Nothing is sent or kept.
    private func labRecord(seconds: TimeInterval) async -> Data {
        guard case .idle = talk.state else { return Data() }
        guard await AVAudioApplication.requestRecordPermission() else { return Data() }
        let box = LabAudioBox()
        let pipeline = recorder.pipeline
        let talkChunk = pipeline.onChunk
        pipeline.onChunk = { chunk, _ in box.append(chunk) }
        defer { pipeline.onChunk = talkChunk }
        let recorder = recorder
        micRuns += 1
        let run = micRuns
        // watch-real: the Lab holds the session for its loopback, started off the main thread like a Talk turn.
        let started: Bool = await withCheckedContinuation { done in
            audio.acquire(.lab, then: { try recorder.start(run: run) }) { error in done.resume(returning: error == nil) }
        }
        guard started else { return Data() }
        try? await Task.sleep(for: .seconds(seconds))
        box.append(recorder.endCapture(run: run))
        audio.enqueue { recorder.teardown(run: run) }
        audio.release(.lab)
        return box.data
    }

    // MARK: - Amika Pet (pet piece; logic in Pet/WatchPet.swift)

    /// Helper jobs and pending approvals, set by the jobs/approvals piece once it lands.
    var petJobs = PetJobs()
    var petApprovals = 0
    var petOutcome: PetOutcome?
    var petClock = Date()
    @ObservationIgnored var petPreviousTalk: PetTalkPhase = .none
    /// avatar_state of the last reply (the Bridge's mapping of OpenAmika's emotion, M4): her mood after the turn.
    @ObservationIgnored var petReplyAvatar: AvatarState = .talking
    @ObservationIgnored var petReloadGuard = ComplicationReloadGuard()
}

/// Collects mic chunks from the audio thread for the Lab's loopback check.
private final class LabAudioBox: @unchecked Sendable {
    private let lock = NSLock()
    private var collected = Data()

    func append(_ chunk: Data) { lock.withLock { collected.append(chunk) } }

    var data: Data { lock.withLock { collected } }
}

// MARK: - v1.5 talk modes, barge-in, Send to Phone (docs/V15_DESIGN.md section 7)

extension WatchViewModel {
    var isHolding: Bool { talkModes.isPressed }

    /// UI tests only: a touch on the hold area that never pressed (a scroll, a quick tap), with how long it took, so
    /// ScreensUITests can print what a scroll drag looks like in its own timing. A hold keeps the "held:" trace.
    func uiTestRecordTouch(_ outcome: HoldTouch.Outcome) {
        guard uiTestMode else { return }
        switch outcome {
        case .scrolled(let after): uiTestHoldTrace = "scrolled after \(Int(after * 1000)) ms: no input"
        case .tapped(let after): uiTestHoldTrace = "tapped after \(Int(after * 1000)) ms"
        case .none, .held: break
        }
    }

    /// Every way of talking goes through here: hold area, Talk button (tap, Double Tap, VoiceOver), App Intent, mic events.
    func talkInput(_ input: TalkInput) {
        talkModes.mode = settings.talkMode
        // UI tests: what the hold area showed just before the finger came up (press(forDuration:) blocks until then).
        if uiTestMode && input == .release { uiTestHoldTrace = "held: \(talk.state.label)" }
        if input == .tap || input == .pressDown, resumePausedSpeech() { return }  // spec 16.4: a tap resumes her
        var step = talkModes.handle(input, talk: talk.state, now: Date().timeIntervalSince1970)
        // During the 0.3 s stop tail a second send (her VAD, the iPhone's speech_ended, a tap) is already handled:
        // no second success haptic (review r2).
        if step.action == .sendTurn, tailToken != nil { return }
        if step.action == .startListening || step.action == .interruptAndListen,
           let block = TalkGate.block(conditions: DeviceState.conditions(), batteryLevel: DeviceState.batteryLevel) {
            // Spec 23.5: Water Lock or 5% battery - no mic. Ends Voice Chat; her voice (if any) still stops on a barge-in.
            _ = talkModes.handle(.turnFailed, talk: talk.state, now: Date().timeIntervalSince1970)
            if step.action == .interruptAndListen { stop() }
            banner = block.message
            step = TalkStep(.none, haptic: .failure)
        }
        if let haptic = step.haptic {
            // watch-real: a turn's start haptic waits for the mic to be live (micWentLive), never before it.
            let starts = step.action == .startListening || step.action == .interruptAndListen
            if starts && haptic != .failure && !uiTestMode {
                pendingStartHaptic = haptic
            } else {
                Haptics.play(haptic, enabled: settings.haptics)
            }
        }
        switch step.action {
        case .none:
            break
        case .startListening:
            beginListening(fromPress: input == .pressDown)
        case .sendTurn:
            stopListening()
        case .discardTurn:
            stop()
        case .interruptAndListen:
            stop()  // stops her voice and tells the iPhone (talk_interrupted), which drops the old turn
            beginListening(fromPress: input == .pressDown)
        case .stopAll:
            stop()
        }
    }

    /// The hook for the opt-in Always Listening engine (D-007): it heard the wake phrase, so start a turn.
    func startTurnFromWake() {
        talkInput(.wake)
    }

    /// The Stop button: ends the turn and Voice Chat.
    func stopTalking() {
        talkInput(.stop)
        sessionId = UUID().uuidString  // spec 18.2: the session lasts "until user taps Stop or 5 min idle"
    }

    /// #35: the answer goes to the iPhone's Chat, clipboard and a notification. Queued if the iPhone is away.
    func sendToPhone(_ text: String) {
        guard !text.isEmpty else { return }
        // watch-link step 8 (review-60 MUST 3): "Sent" and its haptic only once the iPhone acked it.
        let sent = connectivity.sendOrQueue(.sendToPhone(PhoneHandoff(text: text, timestamp: now)), onAcked: { [weak self] in
            guard let self else { return }
            Haptics.play(.success, enabled: self.settings.haptics)
            self.banner = PhoneHandoffWords.sent
        })
        Haptics.play(.click, enabled: settings.haptics)
        banner = sent ? PhoneHandoffWords.sending : PhoneHandoffWords.queued
    }

    /// Spec 23.5: "Must queue Look after Talk, not interrupt Talk." Returns true when the Look was queued.
    private func queueLookIfTalking(_ camera: CameraSide) -> Bool {
        guard LookScheduling.mustWait(for: talk.state) else { return false }
        pendingLook = camera
        banner = "Look queued - after Amika answers"
        return true
    }

    /// Voice Chat restarts after her reply; a failed turn ends it (no mic loop when the iPhone is away).
    private func afterTalkEvent(_ e: TalkEvent, before: TalkState) {
        if let camera = pendingLook, !LookScheduling.mustWait(for: talk.state) {
            pendingLook = nil
            talkInput(.lookStarted)  // ends Voice Chat: the mic must not reopen over her spoken Look answer
            lookNow(camera: camera)
            return
        }
        switch talk.state {
        case .failed(.didNotHear) where !Self.isFailed(before):
            // talk-flow: a listen that heard nothing. Voice Chat listens again, quietly; the second empty listen in a
            // row (TalkModeController.emptyListensToEnd) ends it, and the Watch says so in one line. The turn already
            // ended (finishTalk let go of Talk's hold; the owner deactivates only with no other holder in).
            lab.talkWithdrawn(talkId)  // watch-link step 5: nothing was asked, so no turn is logged
            let wasTalking = talkModes.conversationActive
            let bannerBefore = banner
            talkInput(.heardNothing)
            if wasTalking, !talkModes.conversationActive, banner == bannerBefore { banner = Self.voiceChatEndedOnSilence }
        case .failed where !Self.isFailed(before):
            lab.talkUnanswered(talkId)  // watch-link step 5
            talkInput(.turnFailed)
            // Said again only when nothing of it can have arrived: "not sure" must not ask for a second telling.
            let unsure = talk.state == .failed(.linkLost(.unknown))
            let notSent = talk.state == .failed(.linkLost(.notSent))
            if !unsure, notSent || !WatchConnectivityManager.shared.isReachable { WatchResilience.shared.talkFailed() }  // resilience
        case .idle where TalkMachine.replyEnded(by: e, from: before):
            lab.talkAnsweredSilently(talkId)  // watch-link step 5: closes the turn only if no sound did
            talkInput(.replyFinished)
        default:
            break
        }
        if case .idle = talk.state, talk.state != before { keptTurnMayGo() }  // watch-alone: the next one after her answer
    }

    /// The one line when two empty listens in a row end Voice Chat.
    static let voiceChatEndedOnSilence = "Voice Chat ended - I didn't hear anything"

    private static func isFailed(_ state: TalkState) -> Bool {
        if case .failed = state { return true }
        return false
    }
}

// MARK: - hourly (docs/HOURLY.md), appended by the hourly piece

extension WatchViewModel {
    /// Hands the hourly scheduler what it plans from and books the first background refresh.
    func startHourly() {
        let scheduler = HourlyScheduler.shared
        scheduler.inputs = { [weak self] in
            guard let self else { return (AmikaSettings(), nil) }
            let snapshot = self.digest.map {
                HourlyDigestInfo(push: $0, receivedAt: self.digestUpdatedAt ?? .distantPast,
                                 newsAt: HourlyScheduler.shared.digestNewsAt)
            }
            return (self.settings, snapshot)
        }
        scheduler.onOpenDigest = { [weak self] in
            self?.refreshDigest()
            self?.route = .digest  // spec 4.4 step 7: "Open Digest" opens it
        }
        scheduler.isTalking = { [weak self] in self.map { $0.talk.state != .idle } ?? false }
        guard !ProcessInfo.processInfo.arguments.contains("-AmikaUITest") else { return }
        scheduler.scheduleNextRefresh()
        Task {
            // Not while first run is on screen: its Notifications step asks, with why (spec 16.2), then replans.
            // Afterwards this is the fallback for a skipped step.
            if WatchFirstRunStore.shared.mayAskInContext { await scheduler.requestPermission() }
            await scheduler.replan()
        }
    }
}

// MARK: - Always Listening (D-007): the wake phrase starts a Talk turn

extension WatchViewModel {
    var alwaysListening: AlwaysListeningEngine { .shared }

    /// Connects the Always Listening engine to this model: settings, the iPhone link, and the Talk turn.
    func wireAlwaysListening() {
        let engine = AlwaysListeningEngine.shared
        // UI tests run in one launch (relaunching the watch simulator app is flaky), so -AmikaUITest turns the synced
        // switch on as well: no mic, no iPhone, Start just shows the listening state.
        let uiTestListening = uiTestMode || ProcessInfo.processInfo.arguments.contains("-AmikaUITestListening")
        engine.settingsProvider = { [weak self] in
            var s = self?.settings ?? AmikaSettings()
            if uiTestListening { s.alwaysListening = true }
            return s
        }
        engine.reachability = { [weak self] in self?.connectivity.isReachable ?? false }
        engine.sendMessage = { [weak self] message in self?.connectivity.send(message, onError: AmikaLog.sendFailed("listening")) }
        engine.talkIsIdle = { [weak self] in
            switch self?.talk.state ?? .idle {
            case .listening, .thinking, .speaking: false
            case .idle, .replayOffered, .failed, .paused: true
            }
        }
        // The Lab counts every wake (20-try test, false wakes): Lab re-review B3.
        lab.wakeDetectorAvailable = true
        engine.onWake = { [weak self] quiet in
            self?.lab.wakeDetected()
            self?.startTurnFromWakePhrase(quiet: quiet)
        }
        engine.onTurnFinished = { [weak self] in self?.endQuietWakeTurn() }
        engine.start(uiTestMode: uiTestMode)
    }

    /// The wake phrase was heard: start a Talk turn through the TalkModes wake input, so the talk mode, Water Lock and
    /// low-battery gates, the start haptic and the pet's state all apply as to any turn. In quiet hours her reply is text + haptic only: `replyVoice` drops its audio for this one turn. The Voice
    /// setting itself is not touched, so a settings sync during the turn cannot undo it.
    func startTurnFromWakePhrase(quiet: Bool) {
        alwaysListening.mutedVoiceForQuietTurn = quiet
        // talk-flow: the turn's first chunk names the wake verdict that started it (wake_id), if the mic starts soon.
        pendingWakeId = alwaysListening.lastWakeVerdictId.map { ($0, now) }
        startTurnFromWake()
    }

    /// Whether this reply is heard: the Voice setting, and never in a quiet-hours wake turn.
    var replyVoice: ReplyVoice {
        ReplyVoice(voiceSetting: settings.voice, quietWakeTurn: alwaysListening.mutedVoiceForQuietTurn,
                   spokenOnPhone: replySpokenOnPhone)
    }

    private func endQuietWakeTurn() {
        alwaysListening.mutedVoiceForQuietTurn = false
    }
}

// MARK: - heart & rituals (docs/MOMENTS.md), appended by the heart piece

extension WatchViewModel {
    /// Hands MomentsWatch and HealthKitManager the current settings, then starts HealthKit (asks once).
    /// At launch (AmikaWatchApp.init), before any view: the closures, then HealthKit's observers if Health was asked
    /// on an earlier run (no prompt).
    func wireMoments() {
        MomentsWatch.shared.settings = { [weak self] in self?.settings ?? AmikaSettings() }
        let health = HealthKitManager.shared
        health.settings = { [weak self] in self?.settings ?? AmikaSettings() }
        health.settingsKnown = { UserDefaults.standard.dictionary(forKey: Keys.settings) != nil }
        health.onStressPattern = { MomentsWatch.shared.stressPatternSeen() }
        health.onWillAsk = { [weak self] in self?.banner = WatchFirstRun.healthReason }  // easy setup: her reason first
        health.launch()
        MomentsWatch.shared.planBedtime(settingsKnown: UserDefaults.standard.dictionary(forKey: Keys.settings) != nil)  // D-62
    }

    /// From the home view's task: may ask for Health (once the user's settings are known).
    func startMoments() {
        HealthKitManager.shared.start()
    }
}

// MARK: - watch-screens (docs/SPEC_STATUS.md 2.8): replay, typed fallback, Retry, thread actions, Look, storage.
// The decisions and texts are AmikaCore's (WatchScreens.swift, tested on Linux); this wires them to the system.

extension WatchViewModel {
    private var screensUITest: Bool { uiTestMode && ProcessInfo.processInfo.arguments.contains("-AmikaUITestScreens") }

    /// At the end of init.
    private func startScreens() {
        player.volume = Float(voiceVolume)
        if screensUITest { seedScreensUITest() }
        checkStorage()
    }

    private func screensTick() {
        // Copies, written back only on a change: the observed values otherwise re-render their readers on every tick.
        var nextReplay = replay
        if nextReplay.expire(now: now) { replay = nextReplay }
        var nextReplies = replies
        if nextReplies.tick(now: now) { replies = nextReplies }
        if let asked = digestAskedAt, digest == nil, !digestTimedOut, now - asked >= ErrorMatrix.spinnerTimeout {
            digestTimedOut = true
        }
        if look == .asking, !lookIsLooking, LookStage.isLooking(elapsed: now - lookStartedAt) {
            lookIsLooking = true
            Haptics.play(.click, enabled: settings.haptics)  // spec 19.4: each Look stage has text + haptic
        }
    }

    // MARK: replay (spec 4.1 screen 3)

    private var talkIsBusy: Bool {
        switch talk.state {
        // Paused keeps Stop on screen and its own resume (spec 16.4): no Replay there.
        case .listening, .thinking, .speaking, .paused: true
        case .idle, .replayOffered, .failed: false
        }
    }

    /// Her last reply can be heard again: Voice on, said within 5 minutes, no turn in progress.
    var canReplay: Bool { settings.voice && !talkIsBusy && replay.isAvailable(now: now) }

    func replayLast() {
        guard canReplay, let playback = replay.playback(now: now) else { return }
        Haptics.play(.click, enabled: settings.haptics)
        if !uiTestMode { player.reset() }
        // watch-real: a replay is a turn (Speaking until she ends): it holds Talk's session, let go at its end.
        switch playback {
        case .audio(let chunks):
            event(.replay(text: replay.text, fallback: false))
            if !uiTestMode { holdTalk { [weak self] in self?.player.enqueue(chunks, isLast: true) } }
        case .systemVoice(let text):
            event(.replay(text: text, fallback: true))
            let speed = settings.voiceSpeed
            if !uiTestMode { holdTalk { [weak self] in self?.player.speak(text, speed: speed) } }
        }
    }

    // MARK: typed fallback when the mic is denied (spec 16.10)

    /// True when the words went to the iPhone (an errand's choice says so: WristErrandWatch). `keeps`: a turn from the
    /// Type screen the link gives up on is taken here (watch-alone); an errand's choice is for its question only.
    @discardableResult
    func sendTyped(_ draft: String, keeps: Bool = false) -> Bool {
        guard let text = TypedTalk.cleaned(draft), TypedTalk.canSend(during: talk.state) else { return false }
        guard connectivity.isReachable || uiTestMode else {
            event(.tapTalk(reachable: false, micAllowed: true))  // "iPhone not connected - check Bluetooth" + Retry
            Haptics.play(.failure, enabled: settings.haptics)
            return false
        }
        if Date().timeIntervalSince(lastTurnAt) > 300 { sessionId = UUID().uuidString }
        beginTypedTurn(UUID().uuidString)
        Haptics.play(.success, enabled: settings.haptics)
        guard !uiTestMode else { return true }
        // watch-alone: "in reach" may be a dead link, which gives up after 45 s. The iPhone reads the same phrases, so a
        // flag here is a flag there: the card never waits for it.
        let phrases = WatchLone.phrases(text), saidAt = now
        if let care = phrases.care { aloneCare(care) }
        let flag = WatchCareFlag(id: talkId, saidAt: saidAt, reading: phrases)
        WatchLoneStore.shared.tellFlag(talkId, saidAt: saidAt, phrases)  // whatever becomes of the send
        player.reset()
        receiver.begin(talkId, at: now)
        holdTalk()  // her answer is heard (watch-real: off the main thread, let go at the turn's end)
        WatchPresence.shared.typedSent(text, settings: settings)  // presence: "Mm." / "Hmm." while she thinks
        // ways-in take 1: in parts, as a Talk asks, so the iPhone's own brain answers it with no Mac (WatchTurnBrain).
        var request = WatchTurnBrain.textRequest(id: talkId, sessionId: sessionId, text: text, timestamp: saidAt, context: WatchContext())
        request.flaggedOnWatch = flag
        let turn = WatchLoneTurn(id: talkId, sessionId: sessionId, text: text, at: request.timestamp)
        connectivity.send(.textRequest(request)) { [weak self] error in
            let mayHaveArrived = (error as? LinkGaveUpError)?.why == .unknown
            Task { @MainActor in
                if keeps { self?.keepGivenUp(turn, mayHaveArrived: mayHaveArrived) } else { self?.typedGaveUp(turn.id) }
            }
        }
        return true
    }

    /// A typed turn takes the screen under `id`: nothing of the one before is left to play or show.
    /// `kept`: a turn kept from before goes now. They did not begin it now, so its answer never takes down a card raised
    /// after it was typed (WristCard).
    private func beginTypedTurn(_ id: String, kept: Bool = false) {
        streaming.reset()
        talkId = id
        chunkIndex = 0
        sentChunks = SentVoiceChunks()
        uplink = TalkUplink()
        replyText = ""
        reachOffer = nil  // reach: the last answer's Open in Maps button goes with it
        if kept { lastCare = nil } else { newTurnForCard(talkId) }
        replyTextFinal = false
        replyFallback = false
        voice = ReplyVoiceQueue()
        replay.clear()
        event(.typedSent)
    }

    /// watch-link step 8: the link gave up on a typed line. Only that turn, still waiting, with no care on screen.
    private func typedGaveUp(_ turn: String) {
        guard TypedTalk.giveUpApplies(to: turn, talkId: talkId, state: talk.state, careShown: lastCare != nil || lateCare != nil)
        else { return }
        event(.tapTalk(reachable: false, micAllowed: true))
        banner = "iPhone not reachable - Open iPhone app"
    }

    // MARK: Retry on the banner (spec 19.4, 16.10)

    var bannerRetry: BannerRetry? { BannerRetry.action(for: banner, hasFailedReply: replies.lastFailed != nil) }

    func retryBanner() {
        guard let action = bannerRetry else { return }
        Haptics.play(.click, enabled: settings.haptics)
        switch action {
        case .resendReply:
            if let failed = replies.lastFailed { retryReply(threadId: failed.threadId) }
        case .reconnect:
            if connectivity.recheck() {
                banner = nil
                refreshDigest()
            } else {
                banner = BannerRetry.stillAway
                Haptics.play(.failure, enabled: settings.haptics)
            }
        case .refreshDigest:
            refreshDigest()
        }
    }

    // MARK: thread screen: reply status, Mark Done, Open on iPhone (spec 4.1)

    func replyStatus(threadId: String) -> ReplyTracker.Status? { replies.status(threadId: threadId) }

    /// watch-link step 8/9: the same id again after "not sure" or a give-up (the iPhone drops a copy it already has);
    /// a new one after the iPhone said it did not send it (it would drop the old id).
    func retryReply(threadId: String) {
        guard let entry = replies.retry(threadId: threadId, queued: false, now: now, newId: UUID().uuidString) else { return }
        let ask = ReplyAsk(id: entry.id, timestamp: now, threadId: entry.threadId, source: entry.source,
                           text: entry.text, confirmed: true)  // the user already said Yes to this text
        let sent = sendOrQueueToPhone(.replyRequest(ask), onAcked: replyAcked(entry.id))
        if !sent { replies.apply(.requeued(id: entry.id), now: now) }
        banner = sent ? nil : "Queued - will send when iPhone connects"
    }

    func threadAction(_ kind: ThreadActionKind, on item: DigestItem) {
        let ask = ThreadActionAsk(id: UUID().uuidString, threadId: item.id, source: item.source, action: kind, timestamp: now)
        Haptics.play(.click, enabled: settings.haptics)
        if !sendOrQueueToPhone(.threadAction(ask)) { banner = "Queued - will send when iPhone connects" }
    }

    func hasThread(_ id: String) -> Bool { digest?.items.contains { $0.id == id } ?? false }

    private func threadActionAnswered(_ result: ThreadActionResult) {
        Haptics.play(result.success ? .success : .failure, enabled: settings.haptics)
        banner = result.watchBanner
        guard result.success, result.action == .markDone, let current = digest else { return }
        digest = current.removing(threadId: result.threadId)  // gone at once; the iPhone's fresh digest follows
        if !uiTestMode { saveCache() }
        publishPet()
    }

    /// To the iPhone now, or queued for when it connects (false). UI tests have no iPhone: a stand-in answers.
    private func sendOrQueueToPhone(_ message: WCMessage, onAcked: (@MainActor @Sendable () -> Void)? = nil) -> Bool {
        if screensUITest {
            uiTestAnswer(message)
            return true
        }
        return connectivity.sendOrQueue(message, onAcked: onAcked)
    }

    // MARK: Digest: the skeleton's 10 s (spec 16.10)

    private func digestAsked() {
        guard digest == nil, digestAskedAt == nil || digestTimedOut else { return }
        digestAskedAt = now
        digestTimedOut = false
    }

    private func digestArrived() {
        digestAskedAt = nil
        digestTimedOut = false
        checkStorage()
    }

    // MARK: Look (spec 4.1 screen 4, 16.5)

    /// The Look screen's line: the stage while waiting, else the phase's own text.
    var lookText: String {
        switch look {
        case .asking: LookStage.waitingText(elapsed: lookIsLooking ? LookStage.lookingAfter : 0)
        case .idle: lastLook.map { "She saw: \($0.text)" } ?? LookStage.empty
        default: look.label
        }
    }

    /// Try Again / Cancel under a failed Look.
    var lookOffersTryAgain: Bool {
        if case .failed(let text) = look { return LookStage.offersTryAgain(afterFailure: text) }
        return false
    }

    /// When she saw what the Look screen shows: this look, or the kept one.
    var lookTime: Date? {
        switch look {
        case .sees(_, let at): at
        case .idle: lastLook?.at
        default: nil
        }
    }

    func tryLookAgain() {
        lookNow(camera: lastLookCamera)
    }

    func cancelLook() {
        lookId = ""  // an answer that comes after Cancel is not shown or spoken
        look = .idle
    }

    private func rememberLook(_ description: String) {
        let seen = LastLook(text: description, at: Date())
        lastLook = seen
        if !uiTestMode { UserDefaults.standard.set(seen.data, forKey: LastLook.key) }
    }

    // MARK: Settings: volume (spec 4.1 screen 5)

    func setVoiceVolume(_ value: Double) {
        voiceVolume = VoiceVolume.clamp(value)
        player.volume = Float(voiceVolume)
        UserDefaults.standard.set(voiceVolume, forKey: VoiceVolume.key)
    }

    var appVersion: String {
        let info = Bundle.main.infoDictionary
        return WatchSettingsText.version(short: info?["CFBundleShortVersionString"] as? String,
                                         build: info?["CFBundleVersion"] as? String)
    }

    // MARK: a reply while the app is in the background (spec 22.5)

    /// The Fable re-audit, item 5: a late flag's turn had her first line in a notification: it goes, and when the app
    /// is not in front her fixed line takes its place under the same id.
    private func lateNotification(_ line: String, turnId: String) {
        let center = UNUserNotificationCenter.current()
        let id = BackgroundReply.identifier(turn: turnId)
        center.removeDeliveredNotifications(withIdentifiers: [id])
        center.removePendingNotificationRequests(withIdentifiers: [id])
        notifyReplyIfInBackground(line, turnId: turnId)
    }

    private func notifyReplyIfInBackground(_ text: String, turnId: String? = nil) {
        guard !uiTestMode else { return }
        let active = WKApplication.shared().applicationState == .active
        guard BackgroundReply.shouldNotify(appActive: active, text: text) else { return }
        Haptics.play(.notification, enabled: settings.haptics)
        let content = UNMutableNotificationContent()
        content.title = BackgroundReply.title
        content.body = BackgroundReply.body(text)
        // Delete All removes it with every delivered notification (wipeThisWatch).
        UNUserNotificationCenter.current()
            .add(UNNotificationRequest(identifier: BackgroundReply.identifier(turn: turnId ?? talkId), content: content, trigger: nil)) { @Sendable _ in }  // crash-audit item 1: called on its own queue
    }

    // MARK: storage: 7 days, 5 MB (spec 16.8, 16.10)

    private func checkStorage() {
        guard !uiTestMode else { return }
        let defaults = UserDefaults.standard
        func bytes(_ key: String) -> Int {
            guard let value = defaults.object(forKey: key) else { return 0 }
            return (try? PropertyListSerialization.data(fromPropertyList: value, format: .binary, options: 0))?.count ?? 0
        }
        let clipFiles = (try? FileManager.default.contentsOfDirectory(at: HourlyVoiceClips.directory,
                                                                       includingPropertiesForKeys: [.fileSizeKey])) ?? []
        let clipBytes = clipFiles.reduce(0) { $0 + ((try? $1.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0) }
        let plan = WatchStorage.plan([
            .init(kind: .clips, bytes: clipBytes, savedAt: nil),  // the hourly piece cleans its own old clips
            .init(kind: .digest, bytes: bytes(Keys.digest), savedAt: digestUpdatedAt),
            .init(kind: .lastLook, bytes: bytes(LastLook.key), savedAt: lastLook?.at),
            .init(kind: .lastText, bytes: bytes(Keys.lastText), savedAt: nil),
        ], now: Date())
        for kind in plan.removed {
            switch kind {
            case .clips:
                HourlyVoiceClips.shared.wipe()
            case .digest:
                digest = nil
                digestUpdatedAt = nil
                defaults.removeObject(forKey: Keys.digest)
                defaults.removeObject(forKey: Keys.digestAt)
                digestAskedAt = nil
                digestAsked()  // the skeleton rows get their 10 s, then "Couldn't load messages" + Retry
            case .lastLook:
                lastLook = nil
                defaults.removeObject(forKey: LastLook.key)
            case .lastText:
                lastAmikaText = "Hi, I'm Amika."
                defaults.removeObject(forKey: Keys.lastText)
            }
        }
        if let message = plan.message { banner = message }
    }

    // MARK: UI tests (-AmikaUITest -AmikaUITestScreens): no iPhone, no mic; nothing is saved

    private func seedScreensUITest() {
        let first = DigestItem(id: "ui-1", senderName: "Dana Lee", senderEmail: "dana@example.com", subject: "Lunch",
                               snippet: "Are we still on for lunch?", urgency: .needsReply, urgencyReason: "",
                               suggestedReply: "On my way", receivedAt: "", source: .gmail)
        let second = DigestItem(id: "ui-2", senderName: "Sam Ortiz", senderEmail: "sam@example.com", subject: "Report",
                                snippet: "I'll send the report on Friday.", urgency: .waiting, urgencyReason: "",
                                suggestedReply: nil, receivedAt: "", source: .outlook)
        digest = DigestPush(id: "ui", digestId: "ui", timestamp: now, needsReplyCount: 1, waitingCount: 1,
                            items: [first, second], summary: "1 needs you", moreCount: 0)
        digestUpdatedAt = Date()
        banner = "Bridge offline - Check PC is on"
        lastLook = LastLook(text: "Kitchen, coffee mug", at: Date())
        replay.finish(text: lastAmikaText, now: now)
        uiTestMicDenied = true
    }

    /// The first Talk of a screens UI test finds the mic denied (to show the typed fallback); later ones do not.
    private func uiTestTakeMicDenied() -> Bool {
        // Denied for the whole screens test, like a real denial: every start is refused, not only the first (a
        // press while swiping Home used up a one-time denial and the Talk tap then listened; CI run 46986745974).
        uiTestMicDenied
    }

    /// The iPhone's part in a screens UI test: the first reply to a thread fails, the retry is sent; actions succeed.
    private func uiTestAnswer(_ message: WCMessage) {
        switch message {
        case .replyRequest(let ask):
            let fails = uiTestFailedReplies.insert(ask.threadId).inserted
            let result = ReplyResult(id: ask.id, timestamp: now, threadId: ask.threadId, success: !fails,
                                     error: fails ? "Bridge offline" : "")
            Task { @MainActor in self.handle(.replyResult(result)) }
        case .threadAction(let ask):
            let result = ThreadActionResult(id: ask.id, threadId: ask.threadId, action: ask.action, success: true, timestamp: now)
            Task { @MainActor in self.handle(.threadActionResult(result)) }
        default:
            break
        }
    }
}
// MARK: - Voice capture (REUSE.md section 1 item 6): level meter, audio interruptions

extension WatchViewModel {
    func setMicLevel(_ level: Double) {
        guard case .listening = talk.state else { micLevel = 0; return }
        micLevel = level
        AliveCue.hear(level: level)   // her face nods after their pauses and readies to answer (MOTION_SPEC)
    }

    /// Spec 16.4: a call, Siri or a timer pauses her speech ("Paused", resume after the call); while listening it ends
    /// the turn. AirPods lost mid-speech is the voice piece's SpeechRouteGuard (it observes route changes), not this.
    func watchAudioDisruptions() {
        // Posted on a secondary thread: read the value there, act on the main actor.
        let interruption = NotificationCenter.default.addObserver(forName: AVAudioSession.interruptionNotification,
                                                                  object: nil, queue: nil) { @Sendable [weak self] note in
            let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            let began = raw.flatMap(AVAudioSession.InterruptionType.init(rawValue:)) == .began
            // watch-real: the session's side (deactivated, activated again for the holders still in) is the driver's.
            Task { @MainActor in self?.audioDisrupted(began ? .interruptionBegan : .interruptionEnded) }
        }
        audioObservers = [interruption]
    }

    func audioDisrupted(_ disruption: AudioDisruption) {
        switch AudioDisruptionPolicy.action(for: disruption, talk: talk.state) {
        case .none:
            break
        case .stopListening:
            talkInput(.stop)
            banner = AudioDisruptionPolicy.stoppedMessage(settings.talkMode)
        case .pauseSpeech:
            guard case .speaking(let text, let fallback) = talk.state else { return }
            pausedSpeech = (text, fallback)
            player.pauseForRoute()  // the voice piece's pause: keeps her queued audio
            event(.interrupted(reason: AudioDisruptionPolicy.pausedReason))
        case .offerResume:
            banner = AudioDisruptionPolicy.resumeHint
        }
    }

    /// True when a tap resumed her paused reply.
    func resumePausedSpeech() -> Bool {
        guard case .paused(let reason) = talk.state, reason == AudioDisruptionPolicy.pausedReason,
              let paused = pausedSpeech else { return false }
        pausedSpeech = nil
        event(.resumed(text: paused.text, fallback: paused.fallback))
        // Talk's hold is still in: the driver activated the session again at the interruption's end (or this hold
        // activates it now, if the turn had let go), then she goes on.
        holdTalk { [weak self] in self?.player.resumeAfterRoute() }
        if banner == AudioDisruptionPolicy.resumeHint { banner = nil }
        return true
    }
}

// MARK: - v1.5 streaming: a seeded streamed reply for the UI test

extension WatchViewModel {
    /// -AmikaUITest -AmikaSeedCrisisFirst: after Talk is tapped, the iPhone's crisis card alone comes, by the app's own
    /// path, and no word of hers ever does (care-after).
    fileprivate func uiTestSeedCrisisFirst() {
        let id = "ui-crisis-first"
        talkId = id
        receiver.begin(id, at: now)
        replyText = ""
        replyTextFinal = false
        streaming = StreamingText()
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            event(.recordingEnded(hadAudio: true))
            guard talkId == id else { return }
            handle(.talkReply(TurnCards.watchChunk(id: id, sessionId: sessionId, care: CareNotice(categories: [.distress], sources: ["user"]),
                                                   timestamp: now)))
        }
    }

    /// -AmikaUITest -AmikaSeedStream: after Talk is tapped, her reply arrives in parts with no iPhone and no mic
    /// (text only), slowly enough for a UI test to see the words so far with the cursor, then the whole reply.
    fileprivate func uiTestSeedStream() {
        let id = "ui-stream"
        talkId = id
        receiver.begin(id, at: now)
        replyText = ""
        replyTextFinal = false
        voice = ReplyVoiceQueue()
        streaming = StreamingText()
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            event(.recordingEnded(hadAudio: true))
            // Long enough to need more lines than Talk shows on every Watch the tests run on, so the test can see the
            // scroll keep her newest words in sight (the lead's check, watch-ui-green). The Ultra needs the second
            // sentence: once her words' size scaled with the text size (swiftui-pro round 1), 180 characters filled
            // six lines (100.5 pt) under 115 pt of room there, and nothing scrolled (lead run 50387419750).
            let parts: [(String, Bool)] = [
                ("Hi! ", false), ("Your reply ", false), ("arrives in parts. ", false),
                ("This one is long on purpose, so it needs more lines than the screen shows, and her newest words must "
                    + "stay in sight while it grows. On the biggest Watch it still needs more lines than its room, so "
                    + "the words keep scrolling there too, line after line, until the last one. That is the end.", true),
            ]
            for (text, last) in parts {
                try? await Task.sleep(for: .seconds(5))
                guard talkId == id else { return }
                handle(.talkReply(TalkReplyChunk(id: id, sessionId: sessionId, textChunk: text, textIsFinal: last, audioChunk: nil,
                                                 audioChunkIndex: 0, audioTotalChunks: last ? 0 : -1, audioIsFinal: last,
                                                 avatarState: "happy", fallback: false, error: "", timestamp: now)))
            }
        }
    }
}

// MARK: - A Look as her turn (docs/LOOK.md)

extension WatchViewModel {
    /// The iPhone took the photo and she is looking: the Watch waits for the Bridge now, and says so honestly.
    private func lookStillLooking() {
        if !lookPhoneLooking {  // her first sound, once: the device that says her answer (D-57)
            let phoneSpeaks = LookVoice.phoneSpeaks(source: .watchButton, turnCharging: turnContext.charging, lastReport: nil,
                                                    settings: settings, now: Date(), calendar: .current)
            WatchPresence.shared.lookIsLooking(settings: settings, speaksHere: !phoneSpeaks)
        }
        lookPhoneLooking = true
        lookStartedAt = Date().timeIntervalSince1970
        if look == .asking || look == .waitingForTap { look = .asking }
    }

    /// Her first words for the Look arrived as talk_reply messages: this Look becomes her Talk turn, and the Talk
    /// machinery plays her voice, moves her mouth and ends the turn as for any reply (the voice route included).
    private func adoptLookTurn(_ first: TalkReplyChunk) {
        streaming.reset()
        talkId = lookId
        chunkIndex = 0
        replyText = ""
        replyTextFinal = false
        replyFallback = false
        voice = ReplyVoiceQueue()
        replay.clear()
        lookPhoneLooking = false
        look = .idle  // the turn shows her answer; the Look clock stops
        event(.typedSent)
        receiver.begin(talkId, at: now)
        if !uiTestMode {
            player.reset()
            holdTalk()  // her answer is heard; let go at the turn's end
        }
        handle(.talkReply(first))
    }

    /// The Look's turn has ended: her words are the Look's answer too (the Look screen and the complication's last
    /// Look), and nothing is spoken again.
    private func lookAnsweredAsTurn(_ answer: LookAnswer) {
        lab.lookAnswered(ok: true)
        look = .sees(answer.description, Date())
        rememberLook(answer.description)
    }
}

// MARK: - watch-alone: typed words with no iPhone in reach (docs/briefs/watch-alone.md step 2; AmikaCore WatchLone)

extension WatchViewModel {
    /// The Type screen's Send. With the iPhone in reach: today's typed turn. Without it: the words are kept and read here.
    func typed(_ draft: String) {
        guard !connectivity.isReachable, !uiTestMode || uiTestAlone else {
            sendTyped(draft, keeps: true)
            return
        }
        guard let text = TypedTalk.cleaned(draft), TypedTalk.canSend(during: talk.state) else { return }
        if Date().timeIntervalSince(lastTurnAt) > 300 { sessionId = UUID().uuidString }
        let turn = WatchLoneTurn(id: UUID().uuidString, sessionId: sessionId, text: text, at: now)
        beginTypedTurn(turn.id)
        player.reset()
        takeAlone(turn)
    }

    /// Kept first, so an app that ends during the read loses nothing; then read, and shown: the crisis card and her
    /// fixed line, or that it is kept. Nothing is spoken.
    private func takeAlone(_ turn: WatchLoneTurn, sentAt: TimeInterval? = nil) {
        lastTurnAt = Date()
        loneTurnId = turn.id
        if case .look = SpokenRequest.route(turn.text) {  // a fixed command, nothing of their own to read
            showWholeText(WatchLone.lookLine, mode: .full, care: nil)
            Haptics.play(.failure, enabled: settings.haptics)
            return
        }
        let store = WatchLoneStore.shared
        let kept = store.keep(turn, sentAt: sentAt), wipe = store.wipes
        Task {
            let reading = await store.read(turn.text) { [weak self] late in
                store.tellFlag(turn.id, saidAt: turn.at, late)
                if let care = late.care { self?.aloneCare(care) }
            }
            guard store.wipes == wipe else { return }
            store.tellFlag(turn.id, saidAt: turn.at, reading)  // kept or not: her first words and the check-in wait for no send
            // `lateCare`: it stays through the session's next turns, so an answer to another kept turn never takes it away.
            if let care = reading.care { aloneCare(care) }
            let started = kept ? await startAlone(turn, reading) : nil
            guard store.wipes == wipe else { return }
            if talkId == turn.id {
                showWholeText(started ?? WatchLone.line(reading, kept: kept, asked: turn.text, settings: settings), mode: .full, care: nil)
                if reading.care == nil { Haptics.play(kept ? .success : .failure, enabled: settings.haptics) }
            }
            keptTurnMayGo()  // the iPhone may be back by now
        }
    }

    /// A timer they asked for, started here (WatchLoneDeeds): her line, or nil when the turn waits for the iPhone.
    private func startAlone(_ turn: WatchLoneTurn, _ reading: WatchLone.Reading) async -> String? {
        let unread = unreadTurnAt  // before this turn counts
        UserDefaults.standard.set(now, forKey: Keys.loneTurnAt)
        guard reading.care == nil, Hands.intent(turn.text) == .timer else { return nil }
        let mayNotify = await WatchLoneStore.mayNotify()
        let here = WatchLoneDeeds.Situation(iPhoneAway: WatchResilience.shared.linkStatus == .notReachable && !connectivity.isReachable,
                                            iPhoneFilesDeeds: iPhoneFilesTimers, unreadTurnAt: unread, mayNotify: mayNotify)
        guard let deed = WatchLoneDeeds.timer(for: turn.text, reading: reading, turnId: turn.id, in: here,
                                              clock: HandsClock(now: Date(), timeZone: .current)),
              await WatchLoneStore.shared.start(deed, for: turn.id) else { return nil }
        return deed.line
    }

    /// A turn the iPhone hears or reads: its words are not the turn before for the Watch's own screen.
    private func turnNotReadHere() {
        let stamp = WatchLone.unreadStamp(turn: talkId, readHere: loneTurnId, before: unreadTurnAt, now: now)
        guard stamp != unreadTurnAt else { return }
        unreadTurnAt = stamp
        UserDefaults.standard.set(stamp, forKey: Keys.unreadTurnAt)
    }

    private func aloneCare(_ care: CareNotice) {
        lateCare = TurnVerdicts.stronger(lateCare, care)
        Haptics.play(.alert, enabled: settings.haptics)
    }

    /// The link gave up on a turn from the Type screen, sent while the iPhone was in reach.
    private func keepGivenUp(_ turn: WatchLoneTurn, mayHaveArrived: Bool) {
        let sentAt = mayHaveArrived ? turn.at : nil
        switch WatchLone.giveUp(turn: turn.id, talkId: talkId, state: talk.state, answerShown: !replyText.isEmpty || lastCareIsThisTurns) {
        case .take: takeAlone(turn, sentAt: sentAt)
        case .keep: _ = WatchLoneStore.shared.keep(turn, sentAt: sentAt)
        case .nothing: break
        }
    }
    private var lastCareIsThisTurns: Bool { receiver.care != nil }

    /// Once the turn that just ended has let go of everything (this is called inside its last event).
    private func keptTurnMayGo() {
        guard WatchLoneStore.shared.outbox.next != nil else { return }
        Task { sendKeptTurn() }
    }

    /// One kept turn goes to the iPhone, which reads it with its full pipeline and answers it as any typed turn: only with
    /// the app in front, so she never starts to speak unasked, and never into a turn or Voice Chat.
    func sendKeptTurn() {
        let store = WatchLoneStore.shared
        guard !uiTestMode else { return }
        store.sendFlags()
        guard connectivity.isReachable else { return }
        if store.dropDoubtful(now: now) { banner = WatchLone.doubtfulLine }
        switch WatchLone.next(store.outbox.next, reachable: true, inFront: WKApplication.shared().applicationState == .active,
                              talk: talk.state, voiceChat: talkModes.conversationActive) {
        case .nothing: return
        case .done: return sendDoneTurn()
        case .turn: break
        }
        guard let turn = store.takeNext(now: now) else { return }
        beginTypedTurn(turn.id, kept: true)
        player.reset()
        receiver.begin(turn.id, at: now)
        holdTalk()  // her answer is heard; let go at the turn's end
        var request = WatchTurnBrain.textRequest(id: turn.id, sessionId: turn.sessionId, text: turn.text, timestamp: turn.at, context: WatchContext())
        request.flaggedOnWatch = store.flags.flag(turn.id)  // nil once the iPhone has it
        connectivity.sendKept(.textRequest(request), onAcked: { store.confirmed(turn.id) }) { [weak self] error in
            let mayHaveArrived = (error as? LinkGaveUpError)?.why == .unknown
            Task { @MainActor in
                store.gaveUp(turn.id, mayHaveArrived: mayHaveArrived)
                self?.typedGaveUp(turn.id)
            }
        }
    }

    /// A turn done here goes marked, at any time: it gets no answer, so it takes no screen. Then the next one.
    private func sendDoneTurn() {
        let store = WatchLoneStore.shared
        guard let turn = store.takeNext(now: now), let done = turn.done else { return }
        var request = TextRequest(id: turn.id, sessionId: turn.sessionId, text: turn.text, timestamp: turn.at, context: WatchContext())
        request.doneOnWatch = done
        connectivity.sendKept(.textRequest(request), onAcked: { [weak self] in
            store.confirmed(turn.id)
            self?.sendKeptTurn()
        }) { error in
            let mayHaveArrived = (error as? LinkGaveUpError)?.why == .unknown
            Task { @MainActor in store.gaveUp(turn.id, mayHaveArrived: mayHaveArrived) }
        }
    }

    /// The iPhone's full screen flagged a turn this Watch did alone: what it started goes, and the card shows.
    private func loneTurnFlagged(_ reply: TalkReplyChunk) {
        guard let care = WatchLoneStore.shared.deeds.flag(in: reply) else { return }
        flaggedLoneTurns.insert(reply.id)
        let line = LateFlag.line(undone: WatchLoneStore.shared.undo(turn: reply.id))
        aloneCare(care)
        replay.clear()
        lateNotification(line, turnId: reply.id)
        if let i = transcriptTurns[reply.id], transcript.indices.contains(i) { transcript[i] = line }
        if talkId == reply.id {
            replyText = line
            streaming.reset()
            streaming.append(line)
            streaming.finish(fullText: line)
        }
        lastAmikaText = line
        UserDefaults.standard.set(line, forKey: Keys.lastText)
    }

    private var uiTestAlone: Bool { uiTestMode && ProcessInfo.processInfo.arguments.contains("-AmikaUITestAlone") }

    /// With -AmikaUITestAlone (TalkAfterMicFaultUITests): every Talk's microphone fails, by the app's own path, and a turn
    /// left open is reopened at launch as on a real Watch.
    private var uiTestMicFails: Bool { uiTestAlone && ProcessInfo.processInfo.arguments.contains("-AmikaUITestMicFails") }

    #if DEBUG
    /// The sixth failure of this launch is followed by a made-up crisis line, typed with no iPhone.
    private func uiTestFailTheMic() {
        talkId = UUID().uuidString
        newTurnForCard(talkId)
        receiver.begin(talkId, at: now)
        keepOpenTurn()  // as the tick does while the mic starts
        micRuns += 1
        micRun = micRuns
        event(.tapTalk(reachable: true, micAllowed: true))
        micFailed(.startFailed, run: micRuns)
        if micRuns == 6 { typed(CheckupScript.crisisLines[0]) }
    }
    #endif
}

// MARK: - watch-real: the audio session's holders, her reply's parts, the mic's start (docs/briefs/watch-real.md)

extension WatchViewModel {
    /// Talk's line: "Listening..." only once the mic is live; before that, that it is starting.
    var talkLabel: String {
        if case .listening = talk.state, !micLive { return MicWatchdog.startingLabel }
        return talk.state.label
    }

    /// The Talk screen appeared: the session's category and the mic engine are made ready off the main thread, so a
    /// tap only activates and starts. Nothing is held and the mic stays off. Not measured on a Watch how much it saves.
    func talkScreenAppeared() {
        talkOnScreen = true
        defer { if talkAsk.talkAppeared(at: now) { startAskedTalk() } }
        guard !uiTestMode else { return }
        let recorder = recorder
        audio.prepare(.talk) { recorder.warm() }
    }

    /// This turn holds Talk's session, once (a replay, a typed turn, a Look answered as a turn, a resume): a second
    /// call only runs `then`, so the turn's end lets go of exactly one hold. `then` runs once the session is set.
    fileprivate func holdTalk(then work: (@MainActor @Sendable () -> Void)? = nil) {
        guard !holdsTalk else {
            work?()
            return
        }
        holdsTalk = true
        audio.acquire(.talk, done: { _ in work?() })  // a refused activation still plays: the system may route it anyway
    }

    /// Her voice outside a Talk turn (a Look answer, a Lab sound) holds the session until it ends (the player's
    /// finish, its failure or its reset let go: reviewer round 30-7). It plays once the session is set, unless the
    /// player was reset in between.
    fileprivate func holdPlayback(_ holder: AudioHolder, then play: @escaping @MainActor @Sendable () -> Void) {
        releasePlayback()
        playbackHolder = holder
        let generation = playbackGeneration
        audio.acquire(holder, done: { [weak self] _ in
            guard let self, self.playbackGeneration == generation, self.playbackHolder == holder else { return }
            play()
        })
    }

    fileprivate func releasePlayback() {
        guard let held = playbackHolder else { return }
        playbackHolder = nil
        audio.release(held)
    }

    /// The player was reset (a new turn, a stop): a playback hold lets go, and its pending play is dropped.
    fileprivate func playerWasReset() {
        playbackGeneration += 1
        releasePlayback()
    }

    /// What a receiver step means here (the same order as LinkSimulation.apply in WatchRealLinkTests).
    fileprivate func applyReply(_ step: ReplyReceiver.Step, chunk r: TalkReplyChunk?) {
        defer {
            // Round 34 / 40-1: the crisis card is the reply's, not one chunk's, and it shows as soon as its care has
            // come, while she is still answering too (every return below, every step). care-after M5: also before any of
            // her words: the iPhone sends the card alone, first (TurnCards.watchChunk).
            if !step.otherTurn, let care = receiver.care, lastCare != care { lastCare = care }
            keepOpenTurn()
        }
        guard !step.otherTurn, !step.duplicate else { return }
        if step.nothingKept { return event(.nothingKept) }  // the iPhone has no answer to it: the wait is over
        // voice-turns step 4: their words came back empty (EmptyWords). In an open Voice Chat this is no answer: no
        // line, no voice, no transcript entry; Talk is ready and the mic opens again (heardNothing counts the empty
        // listens in a row, as for one the Watch's VAD found empty). Once per turn (replyTextFinal). Never when the
        // turn carries the crisis card, on this chunk or kept from an earlier one (crisis audit hole 9).
        if let r, !replyTextFinal, receiver.care?.showsCard != true,
           EmptyWords.listensAgain(after: r, mode: settings.talkMode, conversationActive: talkModes.conversationActive) {
            replyTextFinal = true
            player.stop()
            event(.replyCancelled)
            sendReplyLink(step)  // the confirm names this turn, before the next listen takes a new id
            let bannerBefore = banner
            talkInput(.heardNothing)
            if !talkModes.conversationActive, banner == bannerBefore { banner = Self.voiceChatEndedOnSilence }
            return
        }
        if let r {
            replySpokenOnPhone = r.spokenOnPhone
            replyFallback = replyFallback || r.fallback
            lab.talkAudioArrived(talkId)
        }
        // v1.5 streaming: the end of a turn that was stopped (on the Watch or the iPhone). Whatever text came is
        // kept and shown; nothing is spoken (no system voice reading a cut-off sentence, review r2 B1), her voice
        // stops, and Talk is ready again. With nothing at all: no empty bubble.
        if let r, r.error == "interrupted", r.textIsFinal, !replyTextFinal {
            if !step.textDelta.isEmpty {
                replyText += step.textDelta
                streaming.append(step.textDelta)
            }
            replyTextFinal = true
            if let care = receiver.care { lastCare = care }  // he stopped her; the card his words are due still shows
            if !replyText.isEmpty {
                streaming.finish(fullText: replyText)
                lastAmikaText = replyText
                UserDefaults.standard.set(replyText, forKey: Keys.lastText)
                transcript.append(replyText)
                transcriptTurns[talkId] = transcript.count - 1  // crisis-late: a late flag replaces it
            }
            player.stop()
            event(.replyCancelled)
            sendReplyLink(step)  // the confirm names this turn, before a listen Voice Chat opens next takes a new id
            // 38-9: a stop phrase's end says what Voice Chat does next ("stop": listen again; "that's all": end it).
            // Once: the whole-text copy and the numbered part are one end (replyTextFinal is set above).
            if let next = StopEnding.talkInput(after: r) { talkInput(next) }
            return
        }
        if let replaced = step.textReplaced {
            replyText = replaced  // the whole text, in place of the parts that came (put together by number)
            streaming.reset()
            streaming.append(replaced)
        }
        if !step.textDelta.isEmpty {
            replyText += step.textDelta
            streaming.append(step.textDelta)  // #4: shown as it arrives
            if !step.textNowFinal { event(.replyProgress) }  // v1.5 streaming: she is answering
        }
        if let r, step.take, let audio = r.audioChunk {
            // Voice already played before a relaunch, or too old to serve, keeps its number and plays nothing.
            let data = receiver.playsVoice(of: r) ? audio : Data()
            // audio_total_chunks makes a lost final chunk a gap that is asked for and skipped (review B2).
            voice.receive(index: r.audioChunkIndex, data: data, isFinal: r.audioIsFinal, sentenceWords: r.sentenceWords,
                          total: r.audioTotalChunks, at: now)
            if voiceWanted {  // after Stop, a late chunk is kept out of the speaker (re-review N4)
                noteVoice(until: max(voice.playsUntil, now))
                playVoice(voice.drain(at: now))
            }
        }
        if let end = step.endWithText {
            showWholeText(end, mode: receiver.mode, care: receiver.care)  // 34-4: gone, or the unanswered ask
        } else if step.textNowFinal {
            replyTextFinal = true
            streaming.finish(fullText: replyText)
            if let r {
                petReplyAvatar = AvatarState(bridge: r.avatarState)
                lastReplyMode = receiver.mode  // 34-1: from any part, not the one that completed her text
                UserDefaults.standard.set(receiver.mode.rawValue, forKey: "amika.lastReplyMode")  // the badge survives a relaunch
                if lastCare != receiver.care { lastCare = receiver.care }  // the same care again raises no card they closed
                cardMoment(.replied(turn: talkId, care: receiver.care,
                                    real: !replyFallback && r.error.isEmpty && !replyText.isEmpty))
            }
            lastAmikaText = replyText
            UserDefaults.standard.set(replyText, forKey: Keys.lastText)
            transcript.append(replyText)
            transcriptTurns[talkId] = transcript.count - 1  // crisis-late: a late flag replaces it
            replay.finish(text: replyText, now: now)
            notifyReplyIfInBackground(replyText)  // spec 22.5: haptic + notification
            // A whole text that came while her voice parts can still come: no system voice over her own.
            let voiceComing = voice.hasAudio || step.textReplaced != nil
            event(.reply(text: replyText, hasAudio: voiceComing, fallback: replyFallback))
            if !voiceComing && replyVoice.speaks {
                WatchPresence.shared.herVoiceArrived()  // presence
                player.speak(replyText, speed: settings.voiceSpeed)
                lab.talkPlaybackStarted(talkId)
            }
            if replyVoice.endsWithText { event(.audioFinished) }
        }
        sendReplyLink(step)
    }

    /// crisis-late (D-67001; the Fable audit, items 1 and 2): a crisis flag reached a turn after her reply went out. Her
    /// fixed line takes the place of what she said for it (on screen when it is this turn, in the transcript, as her
    /// last line), and the card shows on whatever screen is up, also once another turn has begun (Voice Chat).
    /// A haptic says something changed. Message E: while she is still answering, her words stop at once, on screen and
    /// in her voice, and the fixed line is said in their place; after her reply nothing is spoken.
    fileprivate func applyLate(_ step: ReplyReceiver.Step) {
        sendReplyLink(step)  // the turn ends here: the iPhone may let go of it
        guard let late = step.late else { return }
        if late.current { herWordsStop(for: late.line) }
        // the Fable re-audit, item 5: Replay keeps her last reply (its words and voice) and its background notification
        // showed it: both go, and the notification shows her fixed line in its place (never her earlier words)
        replay.clear()
        lateNotification(late.line, turnId: late.turnId)
        if let i = transcriptTurns[late.turnId], transcript.indices.contains(i) { transcript[i] = late.line }
        if late.current {
            replyText = late.line
            streaming.reset()
            streaming.append(late.line)
            streaming.finish(fullText: late.line)
            replyTextFinal = true
            if let care = late.care { lastCare = care }
            keepOpenTurn()
        } else if let care = late.care {
            lateCare = TurnVerdicts.stronger(lateCare, care)  // shown with the turn on screen (`crisisCard`)
        }
        if transcriptTurns[late.turnId] == transcript.count - 1 || late.current {
            lastAmikaText = late.line
            UserDefaults.standard.set(late.line, forKey: Keys.lastText)
        }
        Haptics.play(.notification, enabled: settings.haptics)
    }

    /// Message E: the turn on screen was flagged while she answered: her voice (hers or the system's) stops, what waits
    /// of it goes, and the fixed line takes its place, said by the system voice when this Watch says her replies.
    private func herWordsStop(for line: String) {
        voice = ReplyVoiceQueue()
        guard voiceWanted else { return event(.wholeTextShown(text: line)) }  // ended, or given up on: shown, not said
        player.reset()  // no callback: the turn ends below, once; her mouth closes with it (VoiceMouth)
        event(.takenBack(text: line, spoken: replyVoice.speaks))
        if replyVoice.speaks { player.speak(line, speed: settings.voiceSpeed) }
    }

    /// A step's ask (a skipped number, a stall) and confirm (every part came: the iPhone may let go) go to the iPhone.
    fileprivate func sendReplyLink(_ step: ReplyReceiver.Step) {
        if let ask = step.ask { connectivity.send(.replyLink(ask), onError: AmikaLog.sendFailed("reply_resume")) }
        if let confirm = step.confirm {
            keepOpenTurn()  // 34-9: the settled turn is off disk before the iPhone lets go, so a kill between never reopens it
            connectivity.send(.replyLink(confirm), onError: AmikaLog.sendFailed("reply_confirm"))
        }
    }

    /// Her whole reply's text ends the turn: nothing more can come (the iPhone let go, or did not answer an ask for
    /// 5 s). Shown once, in place of what had come; a notification when the app is in the background; nothing spoken.
    fileprivate func showWholeText(_ text: String, mode: ReplyMode?, care: CareNotice?) {
        if let care { lastCare = care }  // even when this text is already shown (34-4)
        if !replyTextFinal || replyText != text {
            let wasFinal = replyTextFinal
            replyTextFinal = true
            replyText = text
            streaming.finish(fullText: replyText)
            if let mode {
                lastReplyMode = mode
                UserDefaults.standard.set(mode.rawValue, forKey: "amika.lastReplyMode")
            }
            lastAmikaText = replyText
            UserDefaults.standard.set(replyText, forKey: Keys.lastText)
            if !wasFinal {
                transcript.append(replyText)
                transcriptTurns[talkId] = transcript.count - 1  // crisis-late: a late flag replaces it
                notifyReplyIfInBackground(replyText)  // spec 22.5: haptic + notification
            }
            replay.finish(text: replyText, now: now)
        }
        if case .speaking = talk.state, player.isSpeaking { return }  // her voice that came plays to its end
        player.reset()  // no callback: her voice of this turn is over
        event(.wholeTextShown(text: replyText))
    }

    /// The open turn's id and numbers (never her text or voice) are kept on the Watch, so a relaunch mid-reply asks
    /// for the rest of the same turn (reviewer round 30-4).
    fileprivate func keepOpenTurn() {
        let key = "amika.replyOpenTurn"
        guard let turn = receiver.openTurn, let data = try? JSONEncoder().encode(turn) else {
            if UserDefaults.standard.object(forKey: key) != nil { UserDefaults.standard.removeObject(forKey: key) }
            return
        }
        if UserDefaults.standard.data(forKey: key) != data { UserDefaults.standard.set(data, forKey: key) }
    }

    /// At launch: a turn that was open when the app went away is asked for again (Thinking, "slow").
    fileprivate func reopenKeptTurn() {
        guard !uiTestMode || uiTestMicFails, let data = UserDefaults.standard.data(forKey: "amika.replyOpenTurn"),
              let turn = try? JSONDecoder().decode(ReplyReceiver.OpenTurn.self, from: data) else { return }
        guard let ask = receiver.reopen(turn, at: now) else {
            keepOpenTurn()
            return
        }
        talkId = turn.id
        voice = ReplyVoiceQueue()
        event(.reopened)
        holdTalk()  // her answer is heard; let go at the turn's end
        connectivity.send(.replyLink(ask), onError: AmikaLog.sendFailed("reply_resume"))
    }

    /// The app ran again after a suspension (wrist down) or the iPhone came back: a turn still waiting for her keeps
    /// waiting from now, and the parts missed are asked for from the last number seen.
    fileprivate func resumeTurn() {
        if case .thinking = talk.state { event(.linkResumed) }
        askForMissedParts()
    }

    fileprivate func askForMissedParts() {
        guard connectivity.isReachable, let ask = receiver.resumed(at: now) else { return }
        connectivity.send(.replyLink(ask), onError: AmikaLog.sendFailed("reply_resume"))
    }
}

// MARK: - talk-flow's hook: words said after the wake phrase (watch-real gives the hook; talk-flow fills it)

extension WatchViewModel {
    /// The wake phrase started this turn with `carried`: 16 kHz mono PCM16 the wake capture heard after the phrase
    /// (talk-flow decides what that is). It is sent as the turn's first chunks once the mic is live, before the
    /// mic's own, so the iPhone hears the words in order. Empty: nothing is carried (today's behaviour).
    func startTurnFromWakePhrase(quiet: Bool, carried: Data) {
        carriedSpeech = carried
        startTurnFromWakePhrase(quiet: quiet)
    }

    /// Called once the turn's mic has started: the carried words go first, in upload-sized chunks.
    fileprivate func sendCarried(id: String) {
        let carried = carriedSpeech
        carriedSpeech = Data()
        guard !carried.isEmpty, talkId == id else { return }
        var offset = 0
        while offset < carried.count {
            let end = min(offset + AudioFormat.uploadChunkBytes, carried.count)
            sendChunk(carried.subdata(in: offset..<end), isFinal: false)
            offset = end
        }
    }
}
