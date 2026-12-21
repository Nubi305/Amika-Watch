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

@MainActor
@Observable
final class AmikaFloat: NSObject {
    static let shared = AmikaFloat()

    /// Her frames go here; Home holds it, small, in its view tree (FloatLayerHost).
    let layer = AVSampleBufferDisplayLayer()
    @ObservationIgnored private var controller: AVPictureInPictureController?
    @ObservationIgnored private let renderer = FloatRenderer()
    @ObservationIgnored private var clock = FloatClock(start: Date().timeIntervalSinceReferenceDate)
    /// The next wake of her frame loop: a one-shot timer on the main run loop, set again after each frame (no thread
    /// or task sleeps; lint_crash).
    @ObservationIgnored private var driver: Timer?
    @ObservationIgnored private var memoryWatch: NSObjectProtocol?
    @ObservationIgnored private var memoryLowUntil = Date.distantPast
    /// What she is doing (Home sets it from the model's pet state).
    @ObservationIgnored var state: PetState = .idle
    /// Her voice is on (Home sets it from the person's setting).
    @ObservationIgnored var voiceOn = false
    /// Step 3: the lines booked to reach them (read from the pending notifications while she floats), and which she
    /// has said in the window.
    @ObservationIgnored var lines: [FloatLine] = []
    @ObservationIgnored private var attention = FloatAttention()
    @ObservationIgnored private var linesRead = Date.distantPast
    @ObservationIgnored private let voice = MouthSpeech()
    /// Step 4: the frame budget (drawing slow: the calm rate).
    @ObservationIgnored private var budget = FloatBudget()
    /// The window is up (the system said it started).
    private(set) var floating = false
    /// The return button was tapped, or the app came back: the window closes without turning the switch off.
    @ObservationIgnored private var returning = false

    /// Picture in Picture is offered on this device.
    var supported: Bool { AVPictureInPictureController.isPictureInPictureSupported() }

    /// Her frames are being fed to the layer (the switch is on).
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
        layer.videoGravity = .resizeAspect
    }

    /// Called once Home's layer host is in the view tree.
    func attach() {
        watchMemory()
        if controller == nil, supported {
            let source = AVPictureInPictureController.ContentSource(sampleBufferDisplayLayer: layer, playbackDelegate: self)
            let made = AVPictureInPictureController(contentSource: source)
            made.delegate = self
            made.requiresLinearPlayback = true
            controller = made
        }
        switchChanged()
    }

    /// The switch moved: start or stop feeding the layer, and let the system float her when they leave.
    func switchChanged() {
        let on = FloatSwitch.on
        controller?.canStartPictureInPictureAutomaticallyFromInline = on
        if on {
            drive()
        } else {
            stop()
            driver?.invalidate()
            driver = nil
            renderer.release()
            layer.sampleBufferRenderer.flush(removingDisplayedImage: true, completionHandler: nil)
        }
    }

    /// "Amika, come with me", or Home's offer accepted: the switch on, and the window now.
    func start() {
        if !FloatSwitch.on { FloatSwitch.set(true) }
        guard let controller, controller.isPictureInPicturePossible, !controller.isPictureInPictureActive else { return }
        PlaybackSession.ready()
        controller.startPictureInPicture()
    }

    /// The window goes away (the switch, or the person is back in the app). Not "closed by them": the switch stays.
    func stop() {
        guard let controller, controller.isPictureInPictureActive else { return }
        returning = true
        controller.stopPictureInPicture()
    }

    /// The app is in front again: she comes back into it.
    func appBecameActive() {
        if floating { stop() }
    }

    // MARK: frames

    private func drive() {
        guard driver == nil else { return }
        schedule(after: 0)
    }

    private func schedule(after wait: TimeInterval) {
        let timer = Timer(timeInterval: wait, repeats: false) { @Sendable _ in
            Task { @MainActor in AmikaFloat.shared.wake() }
        }
        timer.tolerance = min(0.01, wait / 4)
        RunLoop.main.add(timer, forMode: .common)
        driver = timer
    }

    /// The timer fired: a frame if one is due, then the next wake, while the switch is on.
    private func wake() {
        guard driver != nil, FloatSwitch.on else { return }
        schedule(after: tick(Date()))
    }

    /// One wake of the driver: a frame if one is due. Returns how long to sleep.
    func tick(_ date: Date) -> TimeInterval {
        let t = date.timeIntervalSinceReferenceDate
        let now = conditions(date)
        var rate = FloatCadence.fps(now)
        // Inline on Home (only so the system can float her when they leave): the calm rate.
        if !floating, rate != nil { rate = FloatCadence.calm }
        rate = budget.fps(rate)
        if floating, rate != nil { listen(at: date, care: now.care) }
        let bubble = floating && rate != nil ? attention.bubble(at: date, care: now.care) : nil
        if clock.due(at: t, fps: rate) != nil {
            let started = Date()
            if let sample = renderer.sampleBuffer(at: date, state: state, conditions: now, bubble: bubble) {
                if layer.sampleBufferRenderer.status == .failed { layer.sampleBufferRenderer.flush() }
                layer.sampleBufferRenderer.enqueue(sample)
                budget.record(Date().timeIntervalSince(started))
            }
        }
        return clock.wait(after: Date().timeIntervalSinceReferenceDate)
    }

    /// Step 3: a line now due starts her wave and bubble, and is spoken when her voice is on. The crisis screen reads
    /// it first (R-022); in care nothing is said (R-2200). Her booked lines are read again each minute.
    private func listen(at date: Date, care: Bool) {
        if date.timeIntervalSince(linesRead) > 60 {
            linesRead = date
            Task { @MainActor in AmikaFloat.shared.lines = await FloatLines.pending() }
        }
        guard let line = attention.next(lines, now: date, care: care,
                                        flagged: { ChatQueue.screen($0, cardEnabled: true) != nil }) else { return }
        AliveCue.gesture(.greeting)
        if voiceOn { say(line.text) }
    }

    /// Her voice for a line in the window: the system voice with her mouth on it (MouthSpeech feeds VoiceMouth, which
    /// her life layer reads). It plays in the system's own audio session (not the app's playback one, which Picture in
    /// Picture holds): whether a silenced phone silences it is not measured.
    private func say(_ text: String) {
        let utterance = AVSpeechUtterance(string: text)
        voice.synthesizer.usesApplicationAudioSession = false
        voice.speak(utterance)
    }

    func conditions(_ date: Date) -> FloatConditions {
        let info = ProcessInfo.processInfo
        let heat: FloatHeat = switch info.thermalState {
        case .nominal: .nominal
        case .fair: .fair
        case .serious: .serious
        case .critical: .critical
        @unknown default: .serious
        }
        return FloatConditions(lowPower: info.isLowPowerModeEnabled, heat: heat,
                               care: SpeaksFirstPhone.book.careEpisode(turn: nil, at: date),
                               memoryLow: date < memoryLowUntil, hour: AliveHour.now(date))
    }

    /// Memory low: no frames for a minute, the pixel buffers and the clip cache let go (AliveMemoryWarning empties
    /// the image caches too).
    private func watchMemory() {
        guard memoryWatch == nil else { return }
        memoryWatch = NotificationCenter.default.addObserver(forName: UIApplication.didReceiveMemoryWarningNotification,
                                                             object: nil, queue: .main) { @Sendable _ in
            Task { @MainActor in AmikaFloat.shared.memoryLow() }
        }
    }

    func memoryLow(at date: Date = Date()) {
        memoryLowUntil = date.addingTimeInterval(60)
        renderer.release()
        AliveClipCache.clear()
    }

    fileprivate func started() {
        floating = true
        linesRead = .distantPast
    }

    fileprivate func stopped() {
        floating = false
        // Closed by them (not the return button, not the app coming back): floating is off until they let her out.
        if !returning { FloatSwitch.set(false) }
        returning = false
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

/// Her booked lines: the app's pending notifications with their next fire time (each was let through by her
/// proactive budget when it was booked). Her words are the body, else the title.
enum FloatLines {
    static func pending() async -> [FloatLine] {
        let requests = await UNUserNotificationCenter.current().pendingNotificationRequests()
        return requests.compactMap { request in
            let next: Date?
            if let calendar = request.trigger as? UNCalendarNotificationTrigger {
                next = calendar.nextTriggerDate()
            } else if let interval = request.trigger as? UNTimeIntervalNotificationTrigger {
                next = interval.nextTriggerDate()
            } else {
                next = nil
            }
            guard let next else { return nil }
            let words = request.content.body.isEmpty ? request.content.title : request.content.body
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
    }
}
