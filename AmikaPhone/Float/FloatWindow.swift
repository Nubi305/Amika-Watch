// docs/briefs/float.md: her window over the iPhone's screen. Picture in Picture is the one way iOS lets an app show
// over the Home Screen and other apps: an AVPictureInPictureController whose content is an AVSampleBufferDisplayLayer
// fed her frames (FloatRenderer). With the person's switch on (FloatSwitch, R-016), she floats when they leave the
// app (automatic start from inline: the layer plays, small, on Home) and when they ask ("Amika, come with me").
// Tapping the window's return button brings them back to her in the app; closing the window turns floating off until
// they let her out again. Whether the system starts it from this small inline layer on a device is not measured.
import AVFoundation
import AVKit
import SwiftUI
import UIKit
import UserNotifications
import AmikaCore

/// The person's switch (Settings, Home's offer). Off until they turn it on.
enum FloatSwitch {
    static let key = "amika.float.enabled"
    /// Home's offer was shown and answered (once).
    static let offeredKey = "amika.float.offered"

    static var on: Bool { UserDefaults.standard.bool(forKey: key) }

    @MainActor
    static func set(_ on: Bool, _ defaults: UserDefaults = .standard) {
        defaults.set(on, forKey: key)
        AmikaFloat.shared.switchChanged()
    }
}

/// Her voice in the window (MouthSpeech in the app; a fake in the tests).
@MainActor
protocol FloatVoice: AnyObject {
    var speaking: Bool { get }
    func say(_ text: String)
    func hush()
}

/// The system voice with her mouth on it (MouthSpeech feeds VoiceMouth, which her life layer reads). It plays in the
/// system's own audio session (not the app's playback one, which Picture in Picture holds): whether a silenced phone
/// silences it is not measured.
@MainActor
final class FloatMouthVoice: FloatVoice {
    private let mouth = MouthSpeech()
    var speaking: Bool { mouth.isSpeaking }

    func say(_ text: String) {
        mouth.synthesizer.usesApplicationAudioSession = false
        mouth.speak(AVSpeechUtterance(string: text))
    }

    func hush() { mouth.stopSpeaking(at: .immediate) }
}

@MainActor
@Observable
final class AmikaFloat: NSObject {
    static let shared = AmikaFloat()

    /// Her frames go here; Home holds it, small, in its view tree (FloatLayerHost).
    let layer = AVSampleBufferDisplayLayer()
    @ObservationIgnored private var controller: AVPictureInPictureController?
    @ObservationIgnored let renderer = FloatRenderer()
    /// Uptime, not the wall clock: the clock being set back never stops her frames (review-61).
    @ObservationIgnored private var clock = FloatClock(start: ProcessInfo.processInfo.systemUptime)
    /// The next wake of her frame loop: a one-shot timer on the main run loop, set again after each frame (no thread
    /// or task sleeps; lint_crash).
    @ObservationIgnored private var driver: Timer?
    @ObservationIgnored private var memoryWatch: NSObjectProtocol?
    @ObservationIgnored private var defaultsWatch: NSObjectProtocol?
    @ObservationIgnored private var memoryLowUntil = Date.distantPast
    /// The care state, read from the book at most every 10 s or after a defaults write (not on each frame).
    @ObservationIgnored private var careCache = FloatCareCache()
    /// What she is doing (Home sets it from the model's pet state).
    @ObservationIgnored var state: PetState = .idle
    /// Her voice is on (Home sets it from the person's setting).
    @ObservationIgnored var voiceOn = false
    /// Step 3: the lines booked to reach them (read from the pending notifications while she floats), and which she
    /// has said in the window.
    @ObservationIgnored var lines: [FloatLine] = []
    @ObservationIgnored var readLines: @MainActor @Sendable () async -> [FloatLine] = { await FloatLines.pending() }
    @ObservationIgnored private var attention = FloatAttention()
    @ObservationIgnored private var linesRead = Date.distantPast
    @ObservationIgnored var voice: any FloatVoice = FloatMouthVoice()
    /// Step 4: the frame budget (drawing slow: the calm rate).
    @ObservationIgnored private var budget = FloatBudget()
    /// The status line: what the app knows now, read twice a second while she floats (never each frame), the items it
    /// makes, and whose turn it is. Closures, so the tests hand in made-up facts.
    @ObservationIgnored var read: @MainActor (Date) -> FloatReading? = { FloatFactsSource.read($0) }
    @ObservationIgnored var refreshMessages: @MainActor () -> Void = { FloatFactsSource.refreshMessages() }
    /// The proactive gate for a spoken update, and whether her voice may sound at all.
    @ObservationIgnored var admit: @MainActor (ProactiveItem, Bool) -> Bool = { FloatFactsSource.admit($0, care: $1) }
    @ObservationIgnored var voiceMayPlay: @MainActor (Bool, Date) -> Bool = { FloatFactsSource.voiceMayPlay(care: $0, at: $1) }
    @ObservationIgnored private var statusItems: [FloatStatusItem] = []
    @ObservationIgnored private var ticker = FloatTicker()
    @ObservationIgnored private var screened = FloatScreened()
    @ObservationIgnored private var readAt: TimeInterval?
    @ObservationIgnored private var messagesAt: TimeInterval = 0
    static let readEvery: TimeInterval = 0.5
    static let messagesEvery: TimeInterval = 5 * 60
    /// Plugged in, read every few seconds.
    @ObservationIgnored private var power: (at: TimeInterval, on: Bool)?
    /// The window is up (the system said it started).
    private(set) var floating = false
    /// The return button was tapped, or the app came back: the window closes without turning the switch off.
    @ObservationIgnored private var returning = false
    /// Home's inline layer is on screen, and the app is not in the background (review-61: the loop runs only then,
    /// or while she floats).
    @ObservationIgnored private(set) var inlineShown = false
    @ObservationIgnored private(set) var appActive = true
    /// "Come with me" while the system could not open the window yet: when it was asked (uptime), and where her
    /// answer goes if it never can.
    @ObservationIgnored private var startAskedAt: TimeInterval?
    @ObservationIgnored private var tell: (@MainActor @Sendable (String) -> Void)?
    /// What floating did on this phone, for her checkup (FloatRecord): kept per build, written on its events.
    @ObservationIgnored private(set) var record = FloatRecord(build: "")
    /// While she floats on battery: when (uptime) and at what level the stretch began.
    @ObservationIgnored private var batteryStart: (at: TimeInterval, level: Double)?
    static let recordKey = "amika.float.record"
    /// The layer holds an image (a paused window is cleared, not left showing its last bubble).
    @ObservationIgnored private(set) var showsImage = false

    /// Picture in Picture is offered on this device.
    var supported: Bool { AVPictureInPictureController.isPictureInPictureSupported() }

    /// Her frames are being fed to the layer.
    var driving: Bool { driver != nil }

    /// Frames drawn so far (the UI test's probe).
    var framesDrawn: Int { renderer.frames }

    override private init() {
        super.init()
        // UI tests start with the switch off and the offer unanswered (FloatUITests).
        if ProcessInfo.processInfo.arguments.contains("-AmikaUITestFloatReset") {
            UserDefaults.standard.removeObject(forKey: FloatSwitch.key)
            UserDefaults.standard.removeObject(forKey: FloatSwitch.offeredKey)
        }
        layer.videoGravity = .resizeAspectFill  // edge to edge: no bars
        record = Self.loadRecord()
    }

    // MARK: her checkup's record

    static var build: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "" }

    /// The kept record when it is this build's, else a new one.
    static func loadRecord() -> FloatRecord {
        let kept = UserDefaults.standard.data(forKey: recordKey).flatMap { try? JSONDecoder().decode(FloatRecord.self, from: $0) }
        guard let kept, kept.build == build else { return FloatRecord(build: build) }
        return kept
    }

    private func saveRecord() {
        UserDefaults.standard.set(try? JSONEncoder().encode(record), forKey: Self.recordKey)
    }

    /// The battery's level while unplugged, else nil (charging says nothing about her).
    private func batteryOnBattery() -> Double? {
        let device = UIDevice.current
        device.isBatteryMonitoringEnabled = true
        guard device.batteryState == .unplugged, device.batteryLevel >= 0 else { return nil }
        return Double(device.batteryLevel)
    }

    /// The stretch on battery so far goes into the record (at the window's end, or when it was plugged in).
    private func closeBatteryStretch() {
        guard let start = batteryStart else { return }
        batteryStart = nil
        guard let level = batteryOnBattery() else { return }
        record.floatedOnBattery(seconds: ProcessInfo.processInfo.systemUptime - start.at, from: start.level, to: level)
    }

    /// Called once Home's layer host is in the view tree.
    func attach() {
        watch()
        if controller == nil, supported {
            let source = AVPictureInPictureController.ContentSource(sampleBufferDisplayLayer: layer, playbackDelegate: self)
            let made = AVPictureInPictureController(contentSource: source)
            made.delegate = self
            made.requiresLinearPlayback = true
            controller = made
        }
        switchChanged()
    }

    /// The switch moved: let the system float her when they leave, and run or stop the frame loop.
    func switchChanged() {
        let on = FloatSwitch.on
        controller?.canStartPictureInPictureAutomaticallyFromInline = on
        if on {
            // On every path (review-61): automatic start from inline needs the playback session too.
            PlaybackSession.ready()
        } else {
            hush()
            stop()
            startAskedAt = nil
            renderer.release()
            clear()
        }
        updateLoop()
    }

    /// "Amika, come with me", or Home's offer accepted: the switch on, and the window now. When the system can't open
    /// it this moment it is waited for (FloatStartWait); if it never can, `tell` gets her words saying why.
    func start(tell: (@MainActor @Sendable (String) -> Void)? = nil) {
        if !FloatSwitch.on { FloatSwitch.set(true) }
        guard supported else {
            tell?(FloatSwitchText.cannotFloat)
            return
        }
        guard !floating else { return }
        self.tell = tell
        startAskedAt = ProcessInfo.processInfo.systemUptime
        tryStart(at: ProcessInfo.processInfo.systemUptime)
        // Step 7: the wait is retried only by the frame loop. When it isn't running (asked from Chat, Home's layer off
        // screen) she gives up now, with her line, so the window never opens later without their tap.
        if driver == nil { giveUpStart() }
    }

    /// Asked to come and the window can't open now: no later start; she says she'll float when they leave.
    private func giveUpStart() {
        guard startAskedAt != nil else { return }
        startAskedAt = nil
        tellOnce(FloatSwitchText.comingWhenYouLeave)
    }

    /// A "come with me" still waiting for the window (tests).
    var startPending: Bool { startAskedAt != nil }

    private func tryStart(at t: TimeInterval) {
        guard let asked = startAskedAt else { return }
        let possible = controller.map { $0.isPictureInPicturePossible && !$0.isPictureInPictureActive } ?? false
        switch FloatStartWait.outcome(possible: possible, askedAt: asked, now: t) {
        case .start:
            startAskedAt = nil
            PlaybackSession.ready()
            controller?.startPictureInPicture()
        case .wait:
            break
        case .giveUp:
            giveUpStart()
        }
    }

    private func tellOnce(_ words: String) {
        let answer = tell
        tell = nil
        answer?(words)
    }

    /// The window goes away (the switch, or the person is back in the app). Not "closed by them": the switch stays.
    func stop() {
        guard let controller, controller.isPictureInPictureActive else { return }
        returning = true
        controller.stopPictureInPicture()
    }

    /// The app is in front again: she comes back into it, and stops talking out there.
    func appBecameActive() {
        hush()
        if floating { stop() }
    }

    /// The scene's phase (every phase, not only active): in the background the loop runs only while she floats.
    func sceneChanged(background: Bool) {
        // Left the app with the switch on: did the window come with them? (her checkup's float line)
        if background, appActive, FloatSwitch.on, supported {
            record.left(floating: floating, at: ProcessInfo.processInfo.systemUptime)
            saveRecord()
        }
        if background, appActive { FloatFactsSource.left(at: Date()) }
        appActive = !background
        updateLoop()
    }

    /// Home's inline layer appeared or went away.
    func inlineChanged(shown: Bool) {
        inlineShown = shown
        updateLoop()
    }

    /// Her voice stops: care cleared the bubble, the window closed or paused, the app came forward, the switch went off.
    func hush() {
        if voice.speaking { voice.hush() }
    }

    /// The layer shows nothing (a paused or switched-off window keeps no old bubble).
    private func clear() {
        layer.sampleBufferRenderer.flush(removingDisplayedImage: true, completionHandler: nil)
        renderer.redraw()
        showsImage = false
    }

    // MARK: frames

    /// Run the loop only when she can be seen (FloatRun).
    func updateLoop() {
        let runs = FloatRun.runs(switchOn: FloatSwitch.on, floating: floating, inlineShown: inlineShown,
                                 appActive: appActive)
        if runs {
            if driver == nil { schedule(after: 0) }
        } else {
            driver?.invalidate()
            driver = nil
            giveUpStart()  // nothing will retry it: never open the window later (step 7)
        }
    }

    private func schedule(after wait: TimeInterval) {
        driver?.invalidate()
        let timer = Timer(timeInterval: wait, repeats: false) { @Sendable _ in
            Task { @MainActor in AmikaFloat.shared.wake() }
        }
        timer.tolerance = min(0.01, wait / 4)
        RunLoop.main.add(timer, forMode: .common)
        driver = timer
    }

    /// The timer fired: a frame if one is due, then the next wake, while the loop should run.
    private func wake() {
        guard driver != nil,
              FloatRun.runs(switchOn: FloatSwitch.on, floating: floating, inlineShown: inlineShown, appActive: appActive)
        else {
            driver = nil
            return
        }
        schedule(after: tick(Date()))
    }

    /// One wake of the driver: a frame if one is due. Returns how long to sleep.
    func tick(_ date: Date) -> TimeInterval {
        let uptime = ProcessInfo.processInfo.systemUptime
        return tick(date, uptime: uptime, now: conditions(date, uptime: uptime))
    }

    /// `date` is for her life (the hour, her lines); `uptime` paces the frames.
    func tick(_ date: Date, uptime: TimeInterval, now: FloatConditions) -> TimeInterval {
        tryStart(at: uptime)
        var rate = FloatCadence.fps(now)
        // Inline on Home (only so the system can float her when they leave): the slowest rate.
        if !floating, rate != nil { rate = FloatCadence.saving }
        rate = budget.fps(rate)
        // In care her bubble goes, and her voice with it (R-2200); a paused window says nothing either.
        if now.care || rate == nil { hush() }
        if clock.pauses(to: rate) { clear() }
        if floating, rate != nil { listen(at: date, care: now.care) }
        let bubble = floating && rate != nil ? attention.bubble(at: date, care: now.care) : nil
        let status = floating && rate != nil ? statusLine(at: date, uptime: uptime, care: now.care) : nil
        if clock.due(at: uptime, fps: rate) != nil {
            let started = ProcessInfo.processInfo.systemUptime
            if let sample = renderer.sampleBuffer(at: date, state: state, conditions: now, bubble: bubble,
                                                  status: status, reacting: ticker.reacting(at: uptime)) {
                if layer.sampleBufferRenderer.status == .failed { layer.sampleBufferRenderer.flush() }
                layer.sampleBufferRenderer.enqueue(sample)
                showsImage = true
                let took = ProcessInfo.processInfo.systemUptime - started
                budget.record(took)
                if floating {
                    record.drew(ms: took * 1000)
                    if let used = renderer.lastSource { record.showed(used, home: HerLookSource.now(on: .home).look) }
                    if record.frames % 600 == 0 { saveRecord() }
                }
            }
        }
        return clock.wait(after: ProcessInfo.processInfo.systemUptime)
    }

    /// Step 3: a line now due starts her wave and bubble, and is spoken when her voice is on. The crisis screen reads
    /// it first (R-022); in care nothing is said (R-2200). Her booked lines are read again each minute.
    private func listen(at date: Date, care: Bool) {
        if date.timeIntervalSince(linesRead) > 60 || date < linesRead {
            linesRead = date
            let read = readLines
            Task { @MainActor in AmikaFloat.shared.lines = await read() }
        }
        guard let line = attention.next(lines, now: date, care: care,
                                        flagged: { ChatQueue.screen($0, cardEnabled: true) != nil }) else { return }
        AliveCue.gesture(.greeting)
        if voiceOn, voiceMayPlay(care, date) { voice.say(line.text) }
    }

    /// The line along the bottom: the app is read twice a second, the line turns by itself. Something new makes her
    /// look up and wave, and is said aloud when her voice is on and the proactive gate lets it (D-27809). In care
    /// nothing shows and nothing is said (R-2200).
    private func statusLine(at date: Date, uptime: TimeInterval, care: Bool) -> FloatStatusFrame? {
        if readAt.map({ uptime - $0 >= Self.readEvery || uptime < $0 }) ?? true {
            readAt = uptime
            // Read here, not through a view: SwiftUI need not update while the app is in the background.
            if let now = read(date) {
                state = now.state
                voiceOn = now.voiceOn
                statusItems = FloatStatus.items(now.facts, care: care, now: date, calendar: .current) { text in
                    screened.flagged(text) { ChatQueue.screen($0, cardEnabled: true) != nil }
                }
            } else {
                statusItems = FloatStatus.items(FloatFacts(), care: care, now: date, calendar: .current) { _ in false }
            }
        }
        if uptime - messagesAt >= Self.messagesEvery {
            messagesAt = uptime
            refreshMessages()
        }
        let line = ticker.frame(care ? [] : statusItems, at: uptime)
        if let arrived = ticker.takeArrival() {
            AliveCue.gesture(.greeting)
            if voiceOn, !voice.speaking, let item = FloatSpoken.item(arrived, now: date), admit(item, care) {
                voice.say(item.text)
            }
        }
        return line
    }

    func conditions(_ date: Date) -> FloatConditions {
        conditions(date, uptime: ProcessInfo.processInfo.systemUptime)
    }

    private func conditions(_ date: Date, uptime: TimeInterval) -> FloatConditions {
        let info = ProcessInfo.processInfo
        let heat: FloatHeat = switch info.thermalState {
        case .nominal: .nominal
        case .fair: .fair
        case .serious: .serious
        case .critical: .critical
        @unknown default: .serious
        }
        let care = careCache.care(at: uptime) { SpeaksFirstPhone.book.careEpisode(turn: nil, at: date) }
        return FloatConditions(lowPower: info.isLowPowerModeEnabled, heat: heat, care: care,
                               memoryLow: date < memoryLowUntil, hour: AliveHour.now(date), onPower: onPower(uptime),
                               reduceMotion: UIAccessibility.isReduceMotionEnabled)
    }

    private func onPower(_ uptime: TimeInterval) -> Bool {
        if let power, uptime >= power.at, uptime - power.at < 5 { return power.on }
        UIDevice.current.isBatteryMonitoringEnabled = true
        let state = UIDevice.current.batteryState
        let on = state == .charging || state == .full
        power = (uptime, on)
        return on
    }

    /// Memory low: no frames for a minute, the pixel buffers and the clip cache let go (AliveMemoryWarning empties
    /// the image caches too); defaults written: care is read again on the next frame.
    private func watch() {
        if memoryWatch == nil {
            memoryWatch = NotificationCenter.default.addObserver(
                forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main) { @Sendable _ in
                Task { @MainActor in AmikaFloat.shared.memoryLow() }
            }
        }
        if defaultsWatch == nil {
            defaultsWatch = NotificationCenter.default.addObserver(
                forName: UserDefaults.didChangeNotification, object: nil, queue: .main) { @Sendable _ in
                Task { @MainActor in AmikaFloat.shared.careChanged() }
            }
        }
    }

    func careChanged() { careCache.invalidate() }

    /// Memory low: no frames for a minute, nothing held, and the window shows nothing (not its last bubble).
    func memoryLow(at date: Date = Date()) {
        memoryLowUntil = date.addingTimeInterval(60)
        hush()
        renderer.release()
        clear()
        AliveClipCache.clear()
    }

    func started() {
        record.windowOpened(at: ProcessInfo.processInfo.systemUptime)
        if let level = batteryOnBattery() {
            batteryStart = (at: ProcessInfo.processInfo.systemUptime, level: level)
        } else {
            batteryStart = nil
        }
        saveRecord()
        floating = true
        linesRead = .distantPast
        readAt = nil
        ticker.reset()
        startAskedAt = nil
        tell = nil
        updateLoop()
    }

    func stopped() {
        closeBatteryStretch()
        saveRecord()
        floating = false
        hush()
        // Closed by them (not the return button, not the app coming back): floating is off until they let her out.
        if !returning { FloatSwitch.set(false) }
        returning = false
        updateLoop()
    }

    /// The system could not open the window: say why, once, if they asked.
    func failedToStart() {
        startAskedAt = nil
        tellOnce(FloatSwitchText.comingWhenYouLeave)
    }

    fileprivate func returningToApp() { returning = true }
}

extension AmikaFloat: AVPictureInPictureSampleBufferPlaybackDelegate {
    nonisolated func pictureInPictureController(_ pictureInPictureController: AVPictureInPictureController,
                                                setPlaying playing: Bool) {}

    nonisolated func pictureInPictureControllerTimeRangeForPlayback(
        _ pictureInPictureController: AVPictureInPictureController) -> CMTimeRange {
        // Live: no timeline, no scrubbing.
        CMTimeRange(start: .negativeInfinity, duration: .positiveInfinity)
    }

    nonisolated func pictureInPictureControllerIsPlaybackPaused(
        _ pictureInPictureController: AVPictureInPictureController) -> Bool { false }

    nonisolated func pictureInPictureController(_ pictureInPictureController: AVPictureInPictureController,
                                                didTransitionToRenderSize newRenderSize: CMVideoDimensions) {}

    nonisolated func pictureInPictureController(_ pictureInPictureController: AVPictureInPictureController,
                                                skipByInterval skipInterval: CMTime,
                                                completion completionHandler: @escaping () -> Void) {
        completionHandler()
    }
}

extension AmikaFloat: AVPictureInPictureControllerDelegate {
    nonisolated func pictureInPictureControllerDidStartPictureInPicture(
        _ pictureInPictureController: AVPictureInPictureController) {
        Task { @MainActor in AmikaFloat.shared.started() }
    }

    nonisolated func pictureInPictureController(_ pictureInPictureController: AVPictureInPictureController,
                                                failedToStartPictureInPictureWithError error: any Error) {
        Task { @MainActor in AmikaFloat.shared.failedToStart() }
    }

    nonisolated func pictureInPictureControllerDidStopPictureInPicture(
        _ pictureInPictureController: AVPictureInPictureController) {
        Task { @MainActor in AmikaFloat.shared.stopped() }
    }

    nonisolated func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController,
        restoreUserInterfaceForPictureInPictureStopWithCompletionHandler completionHandler: @escaping (Bool) -> Void) {
        // The return button: the system brings the app forward; the window closes and the switch stays on. Marked
        // before the stop's own call reaches the main actor (both go there in order).
        Task { @MainActor in AmikaFloat.shared.returningToApp() }
        completionHandler(true)
    }
}

/// Her booked lines: her own pending notifications (her reminders and what her proactive budget booked, not the
/// care check-in, not another part of the app's) with their fire time. Her words are the body, else the title, and
/// only when the person shows notification previews (else that something waits).
@MainActor
enum FloatLines {
    /// A time-interval trigger's next date counts from each read: the first seen is kept so the line's id holds.
    static var fires = FloatFireMemo()

    static func pending() async -> [FloatLine] {
        let center = UNUserNotificationCenter.current()
        let requests = await center.pendingNotificationRequests()
        let setting = await center.notificationSettings().showPreviewsSetting
        let previews: FloatPreviews = switch setting {
        case .always: .always
        case .whenAuthenticated: .whenUnlocked
        case .never: .never
        @unknown default: .never
        }
        FloatFactsSource.previews = previews
        let booked = Set(PhoneProactive.ledger.entries.filter { $0.kind != .checkIn }.map(\.id))
        let hers = requests.filter { FloatLineFilter.isHers($0.identifier, booked: booked) }
        fires.keep(Set(hers.map(\.identifier)))
        return hers.compactMap { request in
            let next: Date
            if let calendar = request.trigger as? UNCalendarNotificationTrigger, let date = calendar.nextTriggerDate() {
                next = fires.fire(id: request.identifier, next: date, fixed: true)
            } else if let interval = request.trigger as? UNTimeIntervalNotificationTrigger,
                      let date = interval.nextTriggerDate() {
                next = fires.fire(id: request.identifier, next: date, fixed: false)
            } else {
                return nil
            }
            let words = FloatLineFilter.text(body: request.content.body, title: request.content.title, previews: previews)
            return FloatLine(id: request.identifier + "@\(Int(next.timeIntervalSinceReferenceDate))", text: words, at: next)
        }
    }
}

/// Picture in Picture needs the playback audio session. She plays no sound by it: mixed with others, so music and
/// calls carry on, and her voice's own session (PhoneTalkVoice) takes over when she speaks.
enum PlaybackSession {
    static func ready() {
        let session = AVAudioSession.sharedInstance()
        if session.category != .playback && session.category != .playAndRecord {
            try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        }
        try? session.setActive(true)
    }
}

/// Home's small, inline copy of her window: the layer the system floats from. Behind Home's content.
struct FloatLayerHost: UIViewRepresentable {
    func makeUIView(context: Context) -> FloatLayerView { FloatLayerView() }
    func updateUIView(_ uiView: FloatLayerView, context: Context) {}
}

final class FloatLayerView: UIView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        accessibilityElementsHidden = true
        layer.addSublayer(AmikaFloat.shared.layer)
    }

    required init?(coder: NSCoder) { nil }

    override func layoutSubviews() {
        super.layoutSubviews()
        AmikaFloat.shared.layer.frame = bounds
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil { AmikaFloat.shared.attach() }
        AmikaFloat.shared.inlineChanged(shown: window != nil)
    }
}
