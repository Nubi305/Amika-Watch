// Desk life on the Mac (docs/briefs/desk-life.md): each frame this reads the world (her display's visible frame, the
// cursor, seconds since the last key, a full-screen window, Low Power Mode, Reduce Motion, quiet) and hands it to
// DeskLife (AmikaCore, tested on Linux), then moves her window and tells the view what to draw. No permission beyond
// what the app has: CGEventSource's idle seconds and CGWindowList's window bounds need none (window names would).
//
// Not readable without an entitlement this app does not have: Focus (INFocusStatusCenter needs the Communication
// Notifications capability, as on the Watch) and another app's screen sharing (no public API). For those she keeps
// quiet hours and "Quiet until tomorrow", hides for any window that covers her whole display (full-screen apps,
// presentations), and her window is left out of screen captures and shares (NSWindow.sharingType = .none).
import AppKit
import CoreGraphics
import Observation
import AmikaCore

@MainActor
@Observable
final class MacDeskLife {
    /// What to draw now (nil before the first frame).
    private(set) var frame: DeskFrame?
    private(set) var settings: DeskLifeSettings
    private(set) var heightShare: Double
    /// Her window is on screen but wholly covered (another window, the screen asleep or locked): nothing is drawn.
    private(set) var covered = false

    @ObservationIgnored private var life: DeskLife
    @ObservationIgnored private weak var panel: NSWindow?
    @ObservationIgnored private let model: MacModel
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var loop: Task<Void, Never>?
    @ObservationIgnored private var cursorOnSince: Date?
    @ObservationIgnored private var lastScan = Date.distantPast
    @ObservationIgnored private var coveredByFullScreen = false
    @ObservationIgnored private var windowBounds: [Int: CGRect] = [:]
    @ObservationIgnored private var windowOverHer = false
    /// What is new on the Mac (step 3): the ids seen per source, when each was last asked, one check at a time.
    @ObservationIgnored private var inbox = DeskInbox()
    @ObservationIgnored private var lastAsked: [DeskSource: Date] = [:]
    @ObservationIgnored private var lastLook = Date.distantPast
    @ObservationIgnored private var checking = false
    /// Set while this class moves the panel, so the window delegate does not take it for the person's drag.
    @ObservationIgnored private(set) var moving = false

    static let systemOwners: Set<String> = ["Dock", "Window Server", "WindowManager", "Control Center", "Notification Center",
                                            "SystemUIServer", "Spotlight"]

    /// The Settings sizes (share of the display's visible height).
    static let sizes: [(title: String, share: Double)] = [("Small", 0.22), ("Medium", DeskLife.heightShare), ("Large", 0.45)]

    init(model: MacModel, defaults: UserDefaults = .standard) {
        self.model = model
        self.defaults = defaults
        let settings = Self.forTests(defaults.data(forKey: MacDefaults.deskLife)
            .flatMap { try? JSONDecoder().decode(DeskLifeSettings.self, from: $0) } ?? DeskLifeSettings(), model: model)
        self.settings = settings
        let share = defaults.object(forKey: MacDefaults.deskHeight) as? Double ?? DeskLife.heightShare
        heightShare = share
        life = DeskLife(settings: settings, heightShare: share, seed: model.isUITest ? 1 : UInt64.random(in: 1...UInt64.max))
        // The CPU measurement (AmikaMacUITests): a wander every few seconds for a minute. UI tests only.
        let arguments = ProcessInfo.processInfo.arguments
        if model.isUITest, let i = arguments.firstIndex(of: "-AmikaDeskWanderEvery"), i + 1 < arguments.count,
           let every = Double(arguments[i + 1]), every > 0 {
            life.wanderGapOverride = every...every
        }
    }

    /// UI tests: she stands still unless a test asks her to wander, so every screenshot is the same.
    private static func forTests(_ settings: DeskLifeSettings, model: MacModel) -> DeskLifeSettings {
        var s = settings
        if model.isUITest, !ProcessInfo.processInfo.arguments.contains("-AmikaDeskWander") { s.wander = false }
        return s
    }

    // MARK: Running

    func attach(_ panel: NSWindow, saved: DeskRect?) {
        self.panel = panel
        if let saved { life.placed(saved, now: Date()) }
    }

    /// One frame, then a wait at the frame's rate: 30 a second while she moves, fewer while she is still, one a second
    /// while she is hidden (to notice when she may come back).
    func start() {
        guard loop == nil else { return }
        loop = Task { [weak self] in
            while !Task.isCancelled, let fps = self?.step() {
                let interval = fps > 0 ? 1 / Double(fps) : 1
                try? await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
            }
        }
    }

    func stop() {
        loop?.cancel()
        loop = nil
    }

    /// The person dragged her somewhere: she stays there.
    func placed(_ rect: DeskRect) { life.placed(rect, now: Date()) }

    func dismissBubble() {
        life.dismissBubble()
        step()
    }

    /// A flag landed: the bubble showing and what waits go now (DeskLife.careBegan).
    func careBegan() {
        life.careBegan()
        step()
    }

    /// Delete All: what desk life holds goes, and her switches go back to their defaults.
    func forgetAll() {
        life.forgetAll()
        inbox.forget()
        lastAsked = [:]
        let model = self.model
        update { $0 = Self.forTests(DeskLifeSettings(), model: model) }
        setHeight(DeskLife.heightShare)
    }

    // MARK: Their switches

    func update(_ change: (inout DeskLifeSettings) -> Void) {
        change(&settings)
        life.settings = settings
        defaults.set(try? JSONEncoder().encode(settings), forKey: MacDefaults.deskLife)
    }

    func setHeight(_ share: Double) {
        heightShare = share
        life.heightShare = share
        defaults.set(share, forKey: MacDefaults.deskHeight)
        step()
    }

    // MARK: A frame

    /// Reads the world, asks desk life, moves her. Answers the frame's rate, or nil with no window.
    @discardableResult
    private func step() -> Int? {
        guard let panel else { return nil }
        let world = read(panel)
        checkIfDue(world)
        let next = life.tick(world)
        if next != frame { frame = next }
        apply(next, to: panel)
        let hidden = panel.isVisible && !panel.occlusionState.contains(.visible)
        if hidden != covered { covered = hidden }
        // Covered: one look a second, to notice when she can be seen again.
        return hidden ? min(next.fps, 1) : next.fps
    }

    private func apply(_ f: DeskFrame, to panel: NSWindow) {
        let target = NSRect(x: f.rect.x, y: f.rect.y, width: f.rect.width, height: f.rect.height)
        let now = panel.frame
        if abs(now.minX - target.minX) > 0.25 || abs(now.minY - target.minY) > 0.25
            || abs(now.width - target.width) > 0.25 || abs(now.height - target.height) > 0.25 {
            moving = true
            panel.setFrame(target, display: f.visible)
            moving = false
        }
        let shouldShow = f.visible && model.onDesk
        if shouldShow, !panel.isVisible { panel.orderFrontRegardless() }
        if !shouldShow, panel.isVisible { panel.orderOut(nil) }
    }

    // MARK: What is new

    /// Every few seconds: the sources that are on and due (DeskPolling) are asked of the Bridge in one POST /hands/desk.
    /// Nothing is asked in care; a source turned off is forgotten. What comes back is only counts and names
    /// (bridge/hands/desk.py), and nothing of it is logged or kept on disk.
    private func checkIfDue(_ world: DeskWorld) {
        let now = world.now
        guard !checking, now.timeIntervalSince(lastLook) >= 5 || now < lastLook else { return }
        lastLook = now
        guard model.isPaired, !world.careHold else { return }
        let on = DeskSource.allCases.filter { DeskChecks.isOn($0, desk: settings, shared: model.shared) }
        for source in DeskSource.allCases where !on.contains(source) && lastAsked[source] != nil {
            inbox.drop(source)
            lastAsked[source] = nil
        }
        let due = DeskPolling.due(on, last: lastAsked, now: now)
        guard !due.isEmpty else { return }
        for source in due { lastAsked[source] = now }
        checking = true
        let request = DeskCheckRequest(sources: due, previews: settings.showPreviews)
        Task { [weak self] in
            let answer = await self?.model.deskCheck(request)
            self?.checked(answer)
        }
    }

    private func checked(_ answer: DeskCheckResponse?) {
        checking = false
        guard let answer else { return }
        // The Bridge is in a care episode (a flagged turn from the Watch or the iPhone through it, or a late flag): a
        // bubble showing goes. The Mac's own hold is not set from here: it ends only with a clear turn on the Mac, and
        // the Bridge says "care" for as long as its episode lasts.
        if answer.care { careBegan() }
        for glance in inbox.glances(from: answer, at: Date()) { life.arrive(glance) }
    }

    // MARK: Reading the world

    private func read(_ panel: NSWindow) -> DeskWorld {
        let now = Date()
        let screen = panel.screen ?? NSScreen.main ?? NSScreen.screens.first
        let visible = screen?.visibleFrame ?? panel.frame
        var w = DeskWorld(now: now, visibleFrame: DeskRect(x: visible.minX, y: visible.minY, width: visible.width, height: visible.height))
        w.careHold = model.deskCare.holds(at: now)
        w.quietUntilTomorrow = model.isQuiet
        w.night = model.shared.quietHours.contains(now, calendar: .current)
        w.lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        w.reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        w.hasWalkClip = AliveArtLibrary.shared.art?.manifest.clipLengths[.walk] != nil
        w.speaking = model.phase != .idle  // she stops walking before she says anything (DeskWorld.speaking)
        if model.isUITest {
            // UI tests: a fixed, still world (R-024): nobody typing, the cursor elsewhere, awake.
            w.secondsSinceInput = 1
            w.night = false
            return w
        }
        let anyInput = CGEventType(rawValue: ~0) ?? .null
        w.secondsSinceKey = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown)
        w.secondsSinceInput = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
        w.mouseDown = NSEvent.pressedMouseButtons != 0
        let mouse = NSEvent.mouseLocation
        if let screen, screen.frame.contains(mouse) { w.cursor = DeskPoint(x: mouse.x, y: mouse.y) }
        if panel.isVisible, panel.frame.contains(mouse) {
            cursorOnSince = cursorOnSince ?? now
        } else {
            cursorOnSince = nil
        }
        w.cursorOnHerFor = cursorOnSince.map { now.timeIntervalSince($0) } ?? 0
        scanWindows(panel: panel, screen: screen, now: now, mouseDown: w.mouseDown)
        w.fullScreen = coveredByFullScreen
        w.windowOverHer = windowOverHer
        return w
    }

    /// Other apps' windows, by bounds only (no names, no permission): once a second for a window that covers her whole
    /// display, and five times a second while a mouse button is held for a window being dragged over her.
    private func scanWindows(panel: NSWindow, screen: NSScreen?, now: Date, mouseDown: Bool) {
        let every: TimeInterval = mouseDown ? 0.2 : 1
        guard now.timeIntervalSince(lastScan) >= every, let screen else {
            if !mouseDown { windowOverHer = false }
            return
        }
        lastScan = now
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
                as? [[String: Any]] else { return }
        // CGWindowList is in top-left-origin coordinates of the main display; AppKit's are bottom-left.
        let mainHeight = NSScreen.screens.first?.frame.height ?? screen.frame.height
        func flipped(_ r: NSRect) -> CGRect { CGRect(x: r.minX, y: mainHeight - r.maxY, width: r.width, height: r.height) }
        let display = flipped(screen.frame)
        let her = flipped(panel.frame)
        let me = Int(getpid())
        var covered = false
        var over = false
        var seen: [Int: CGRect] = [:]
        for info in list {
            // The system's own full-display windows (the Dock's, the window server's, Stage Manager's) and
            // invisible ones are not an app in full screen.
            guard (info[kCGWindowOwnerPID as String] as? Int) != me,
                  !Self.systemOwners.contains(info[kCGWindowOwnerName as String] as? String ?? ""),
                  (info[kCGWindowAlpha as String] as? Double ?? 1) > 0,
                  let layer = info[kCGWindowLayer as String] as? Int, layer >= 0,
                  let dict = info[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: dict as CFDictionary),
                  let number = info[kCGWindowNumber as String] as? Int else { continue }
            if layer < Int(CGWindowLevelForKey(.screenSaverWindow)), bounds.insetBy(dx: -1, dy: -1).contains(display) {
                covered = true
            }
            if layer == 0 {
                seen[number] = bounds
                if mouseDown, let before = windowBounds[number], before.origin != bounds.origin, bounds.intersects(her) { over = true }
            }
        }
        coveredByFullScreen = covered
        windowOverHer = over
        windowBounds = seen
    }
}
