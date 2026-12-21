import Foundation

// Desk life (docs/briefs/desk-life.md, R-27800): on the Mac she lives on the screen. She breathes where she stands,
// wanders now and then along the bottom of the screen, settles at an edge, looks at the cursor, steps aside when she
// is in the way, peeks in with a small bubble when something new arrived, sleeps when nobody is there and hides
// when a full-screen app, a presentation or screen sharing is on.
//
// Pure and deterministic: the Mac app reads the world (screen geometry, seconds since the last key, the cursor,
// Focus) once a frame and passes it to `tick`; the engine answers where her window goes, which clip plays, where she
// looks and what bubble shows. Its randomness is seeded, so the tests repeat exactly.
//
// Ideas, not code (R-017): walking the screen's bottom edge and perching at its corners (Shimeji-style desktop
// mascots), the head following the cursor (oneko's cat), sleeping when nobody is there (VPet-style moods), leaning in
// from the edge when something arrives (the assistants that peek in). Nothing was copied.
//
// Rules this file keeps, each tested in DeskLifeTests:
// - She never leaves her display's visible frame (macOS's visibleFrame leaves out the menu bar and the Dock).
// - She never moves while they type or drag (a key in the last `typingQuiet` seconds, or a mouse button held).
// - She is hidden while a full-screen app, a presentation or screen sharing is on.
// - In a care episode or the check-in window after a flagged turn (D-31, D-68, R-2200, D-27801) nothing she raises
//   on her own shows: no bubble, and what was waiting is dropped.
// - Glances have their own budget (`glancesPerHour` bubbles in any hour), batched when several arrive together.
//   Bubbles are silent; anything she would say aloud unprompted goes through the proactive gate (D-27803).

/// A point in AppKit screen points (origin bottom-left, y grows upward).
public struct DeskPoint: Sendable, Equatable {
    public var x: Double
    public var y: Double
    public init(x: Double, y: Double) { (self.x, self.y) = (x, y) }
}

extension DeskRect {
    /// True when `other` lies wholly inside this rectangle (a hair of rounding allowed).
    public func contains(_ other: DeskRect, tolerance: Double = 0.001) -> Bool {
        other.x >= x - tolerance && other.y >= y - tolerance
            && other.x + other.width <= x + width + tolerance && other.y + other.height <= y + height + tolerance
    }

    public func contains(_ point: DeskPoint) -> Bool {
        point.x >= x && point.x <= x + width && point.y >= y && point.y <= y + height
    }
}

/// How often she wanders ("Calm / Lively" in Settings).
public enum DeskPace: String, Codable, Sendable, CaseIterable {
    case calm, lively

    /// Seconds between two wanders, drawn at random in this range.
    public var wanderGap: ClosedRange<TimeInterval> {
        switch self {
        case .calm: 360...720
        case .lively: 150...300
        }
    }

    /// Her walking speed, points a second.
    public var speed: Double {
        switch self {
        case .calm: 70
        case .lively: 105
        }
    }
}

/// What she is doing.
public enum DeskLifeState: String, Sendable, Equatable, CaseIterable {
    case idle, wander, perch, look, stepAside, peek, sleep, hidden
}

public enum DeskFacing: String, Sendable, Equatable { case left, right }

/// Which of her clips plays. `walk` only when the pack has one; otherwise she glides with `idle`.
public enum DeskClip: String, Sendable, Equatable { case idle, walk }

/// Where something new came from. Each has its own switch (DeskLifeSettings).
public enum DeskSource: String, Codable, Sendable, CaseIterable {
    case mail, messages, calendar, reminders, updates
}

/// One new thing she would bring them: a count and who, never content (the bubble's words are made in DeskBubbleText).
public struct DeskGlance: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var source: DeskSource
    /// When it was seen.
    public var at: Date
    /// After this it is no longer worth a bubble (an event that has started, an hour-old mail count).
    public var expires: Date
    /// How many (unread mails, new messages, updates).
    public var count: Int
    /// Who, by their name in Contacts, or a title (the event's, the reminder's, the update's). Never mail or
    /// message content.
    public var names: [String]
    /// Minutes until it starts, for an event.
    public var minutesUntil: Int?
    /// How many of them are from someone not in Contacts (never named).
    public var unnamed: Int
    /// With "Show previews" on only: a mail's subject, an event's title or a reminder's name, cleaned by the Bridge.
    public var preview: String?

    public init(id: String, source: DeskSource, at: Date, expires: Date? = nil, count: Int = 1, names: [String] = [],
                minutesUntil: Int? = nil, unnamed: Int = 0, preview: String? = nil) {
        (self.id, self.source, self.at, self.count, self.names, self.minutesUntil) = (id, source, at, count, names, minutesUntil)
        (self.unnamed, self.preview) = (unnamed, preview)
        self.expires = expires ?? at.addingTimeInterval(DeskLife.glanceLasts)
    }
}

/// The bubble she brings: one or several glances that arrived together.
public struct DeskBubble: Sendable, Equatable {
    public var glances: [DeskGlance]
    public var shownAt: Date
}

/// Their switches for desk life (Settings, "On the desk").
public struct DeskLifeSettings: Codable, Sendable, Equatable {
    public var wander = true
    public var pace = DeskPace.calm
    public var sleepAtNight = true
    /// Bubbles show sender names only unless this is on.
    public var showPreviews = false
    /// Mail, Messages and Updates are off until they turn them on (the brief). Calendar and Reminders follow the
    /// existing switches, so the app fills them in from those.
    public var checks: Set<DeskSource> = []

    public init() {}

    public func checks(_ source: DeskSource) -> Bool { checks.contains(source) }
}

/// What the Mac app reads each frame.
public struct DeskWorld: Sendable, Equatable {
    public var now: Date
    /// Her display's visible frame (NSScreen.visibleFrame: the menu bar and the Dock left out).
    public var visibleFrame: DeskRect
    /// The cursor, or nil when it is on another display.
    public var cursor: DeskPoint?
    /// Seconds since the last key (CGEventSource, combined session state).
    public var secondsSinceKey: TimeInterval = .infinity
    /// Seconds since any input.
    public var secondsSinceInput: TimeInterval = 0
    /// A mouse button is held: a drag may be on.
    public var mouseDown = false
    /// She is listening, thinking or talking. Her walk carries its own head (art pack v9, `own_head`), with no mouth
    /// to move: she stops where she is before she says anything, and sets off on no walk while it lasts.
    public var speaking = false
    /// How long the cursor has rested on her.
    public var cursorOnHerFor: TimeInterval = 0
    /// Another app's window is being dragged over her.
    public var windowOverHer = false
    public var fullScreen = false
    public var presenting = false
    public var screenSharing = false
    /// Focus or Do Not Disturb.
    public var focus = false
    public var quietUntilTomorrow = false
    /// A care episode or the check-in window after a flagged turn (DeskCareHold).
    public var careHold = false
    public var lowPower = false
    public var reduceMotion = false
    /// Inside quiet hours.
    public var night = false
    /// The pack has a `walk` clip.
    public var hasWalkClip = false

    public init(now: Date, visibleFrame: DeskRect) { (self.now, self.visibleFrame) = (now, visibleFrame) }
}

/// Where she looks: degrees through the neck, and the eyes' shift (-1...1).
public struct DeskGaze: Sendable, Equatable {
    public var yaw: Double
    public var pitch: Double
    public var eyeX: Double
    public var eyeY: Double
    public static let ahead = DeskGaze(yaw: 0, pitch: 0, eyeX: 0, eyeY: 0)
}

/// The engine's answer for one frame.
public struct DeskFrame: Sendable, Equatable {
    public var state: DeskLifeState
    /// Where her window goes. Always inside the visible frame.
    public var rect: DeskRect
    public var visible: Bool
    /// She faces the way she goes, or went.
    public var facing: DeskFacing
    /// Lean, degrees (positive toward where she faces).
    public var lean: Double
    /// Bob, points upward (drawn inside her window, which has room above her head).
    public var bob: Double
    public var clip: DeskClip
    public var gaze: DeskGaze
    /// 0 awake, up to `DeskLife.sleepDim` asleep.
    public var dim: Double
    /// Breaths a minute' worth, as a rate: 1 awake, `DeskLife.sleepBreath` asleep.
    public var breathRate: Double
    public var bubble: DeskBubble?
    /// Frames a second to draw at.
    public var fps: Int

    /// The app draws her mirrored: only her walk clip, drawn facing right (a three-quarter view), on a walk to the
    /// left. Her idle figure faces front and is never mirrored (its details would swap sides).
    public var mirrored: Bool { facing == .left && clip == .walk }
}

/// The care hold for desk life: from a flagged turn until both the care episode's hour is over and a later turn of
/// theirs came back clear (R-2200's window ends at a turn the full screen reads as clear). Delete All clears it.
public struct DeskCareHold: Codable, Sendable, Equatable {
    /// The Bridge's care episode lasts this long after each flag (docs/MAC_HANDS.md).
    public static let episode: TimeInterval = 60 * 60

    public private(set) var flaggedAt: Date?
    public private(set) var clearedAt: Date?

    public init() {}

    /// A flagged turn (a reply with a card, or the backstop's verdict).
    public mutating func flag(at date: Date) { (flaggedAt, clearedAt) = (date, nil) }

    /// A later turn of theirs came back clear.
    public mutating func clear(at date: Date) {
        if let flaggedAt, date > flaggedAt { clearedAt = date }
    }

    /// A turn of theirs ended: one the crisis screen flagged (a care notice with a crisis category, from the Bridge or
    /// the Mac's backstop) starts or renews the hold; one with none is a clear turn. The medical note alone is not a flag.
    public mutating func turn(_ care: CareNotice?, at date: Date) {
        if let care, !care.categories.isEmpty { flag(at: date) } else { clear(at: date) }
    }

    public func holds(at now: Date) -> Bool {
        guard let flaggedAt else { return false }
        return clearedAt == nil || now < flaggedAt.addingTimeInterval(Self.episode)
    }

    public mutating func forget() { (flaggedAt, clearedAt) = (nil, nil) }
}

public struct DeskLife: Sendable {
    // MARK: Numbers

    /// A key in the last this-many seconds counts as typing.
    public static let typingQuiet: TimeInterval = 3
    /// A wander starts only after this long with no key, so she does not set off the moment they pause.
    public static let wanderAfterKeys: TimeInterval = 10
    /// No input for this long and she sleeps.
    public static let sleepAfter: TimeInterval = 15 * 60
    /// The cursor resting on her this long makes her step aside.
    public static let lingerToStep: TimeInterval = 4
    /// Bubbles in any hour.
    public static let glancesPerHour = 4
    /// A glance waits this long for others to join its bubble.
    public static let batchWait: TimeInterval = 20
    /// This many waiting fill a bubble at once.
    public static let batchFull = 3
    /// A bubble shows this long unless clicked.
    public static let bubbleShows: TimeInterval = 20
    /// A glance with no expiry of its own is worth a bubble this long.
    public static let glanceLasts: TimeInterval = 60 * 60
    /// The cursor nearer than this many of her heights draws her eyes.
    public static let lookReach = 3.0
    /// The cursor moved in the last this-many seconds for her to follow it.
    public static let lookFresh: TimeInterval = 2
    public static let maxYaw = 25.0
    public static let maxPitch = 12.0
    public static let walkLean = 4.0
    public static let peekLean = 8.0
    /// Bob height as a share of her height, and steps a second.
    public static let bobShare = 0.012
    public static let stepsPerSecond = 1.6
    public static let sleepDim = 0.35
    public static let sleepBreath = 0.5
    /// Gap from the screen's side edges when she perches.
    public static let edgeMargin = 8.0
    /// The default height: a third of the visible frame; her window is narrower than tall.
    public static let heightShare = 1.0 / 3.0
    public static let aspect = 0.55
    /// The narrowest her window is, so the Talk button and her menu fit under her.
    public static let minWidth = 170.0

    public enum Fps {
        public static let moving = 30
        public static let looking = 20
        public static let still = 10
        public static let asleep = 5
        public static let hidden = 0
    }

    /// Her window size for a visible frame, at a height share (Settings' sizes: small, medium, large).
    public static func size(for frame: DeskRect, heightShare: Double = DeskLife.heightShare) -> (width: Double, height: Double) {
        let height = min(max(frame.height * heightShare, DeskLayout.minSide), frame.height)
        return (min(max(height * aspect, minWidth), frame.width), height)
    }

    // MARK: State

    private struct Motion: Sendable {
        var from: DeskRect
        var to: DeskRect
        var start: Date
        var duration: TimeInterval
        var kind: DeskLifeState
        var perchesOnArrival: Bool
    }

    public var settings: DeskLifeSettings
    /// Her window's height as a share of the visible frame.
    public var heightShare: Double
    /// Seconds between wanders instead of the pace's: only for the Mac's CPU measurement (a minute of wandering).
    public var wanderGapOverride: ClosedRange<TimeInterval>?
    public private(set) var state: DeskLifeState = .idle
    public private(set) var rect: DeskRect?
    public private(set) var facing: DeskFacing = .left
    public private(set) var bubble: DeskBubble?
    /// Waiting for a bubble.
    public private(set) var pending: [DeskGlance] = []
    /// When bubbles were shown, for the hourly budget.
    public private(set) var shown: [Date] = []
    /// Glances dropped for care (counted for the tests and the lab, never shown).
    public private(set) var droppedForCare = 0
    private var motion: Motion?
    private var nextWander: Date?
    private var perched = false
    private var rng: AliveRandom

    public init(settings: DeskLifeSettings = DeskLifeSettings(), heightShare: Double = DeskLife.heightShare, seed: UInt64 = 1) {
        self.settings = settings
        self.heightShare = heightShare
        rng = AliveRandom(seed: seed)
    }

    // MARK: Events

    /// Something new arrived. A glance already waiting or showing with the same id is replaced (a newer count).
    public mutating func arrive(_ glance: DeskGlance) {
        pending.removeAll { $0.id == glance.id }
        if var shown = bubble, let i = shown.glances.firstIndex(where: { $0.id == glance.id }) {
            shown.glances[i] = glance
            bubble = shown
            return
        }
        pending.append(glance)
    }

    /// They clicked the bubble away, or chose "later".
    public mutating func dismissBubble() { bubble = nil }

    /// They dragged her to `rect`: she stays there, and her next wander waits a full gap.
    public mutating func placed(_ placed: DeskRect, now: Date) {
        rect = placed
        motion = nil
        perched = false
        nextWander = now.addingTimeInterval(gap())
    }

    /// A flag landed (their turn on the Mac, or the Bridge's desk check answering `care`): the bubble showing and what
    /// waits go now, not at the next frame. The lead's crisis-late ruling (D-67001, saved as D-27801): what she raised
    /// on her own does not stay up beside a flagged turn.
    public mutating func careBegan() {
        droppedForCare += pending.count + (bubble?.glances.count ?? 0)
        pending = []
        bubble = nil
    }

    /// Delete All: everything desk life holds goes.
    public mutating func forgetAll() {
        pending = []
        bubble = nil
        shown = []
        droppedForCare = 0
    }

    // MARK: The frame

    public mutating func tick(_ world: DeskWorld) -> DeskFrame {
        let now = world.now
        let area = world.visibleFrame
        let size = Self.size(for: area, heightShare: heightShare)

        // Where she is now (mid-move, or resting), kept inside her display's visible frame.
        var here = rect ?? DeskRect(x: area.x + area.width - size.width - Self.edgeMargin, y: area.y,
                                    width: size.width, height: size.height)
        if let motion { here = position(of: motion, at: now) }
        here = Self.clamp(DeskRect(x: here.x, y: here.y, width: size.width, height: size.height), in: area)
        rect = here
        if let motion, !area.contains(motion.to) { self.motion = nil } // the screen changed under a move
        if nextWander == nil { nextWander = now.addingTimeInterval(gap()) }

        // What waits goes stale; in care, nothing she raises goes out.
        pending.removeAll { $0.expires <= now }
        shown.removeAll { now.timeIntervalSince($0) >= 3600 }
        if let b = bubble, now.timeIntervalSince(b.shownAt) >= Self.bubbleShows { bubble = nil }
        if world.careHold {
            droppedForCare += pending.count + (bubble?.glances.count ?? 0)
            pending = []
            bubble = nil
        }

        // Hidden: a full-screen app, a presentation, screen sharing. She stops where she is.
        if world.fullScreen || world.presenting || world.screenSharing {
            motion = nil
            state = .hidden
            return frame(world, here, fps: Fps.hidden, visible: false)
        }

        let busy = world.secondsSinceKey < Self.typingQuiet || world.mouseDown || world.speaking
        let quiet = world.focus || world.quietUntilTomorrow
        let asleep = world.secondsSinceInput >= Self.sleepAfter || (settings.sleepAtNight && world.night)

        // Typing, dragging, or she is about to speak: she stops where she is, at once.
        if busy, motion != nil { motion = nil; rect = here }

        if asleep {
            motion = nil
            state = .sleep
            return frame(world, here, fps: Fps.asleep)
        }

        // A move under way.
        if let m = motion {
            if now >= m.start.addingTimeInterval(m.duration) {
                motion = nil
                rect = Self.clamp(m.to, in: area)
                here = rect!
                perched = m.perchesOnArrival
                nextWander = now.addingTimeInterval(gap())
            } else {
                state = m.kind
                return frame(world, here, fps: Fps.moving, moving: m)
            }
        }

        // Out of the way: the cursor rests on her, or a window is dragged over her.
        if !busy, bubble == nil, world.cursorOnHerFor >= Self.lingerToStep || world.windowOverHer {
            let to = stepAsideTarget(from: here, area: area, cursor: world.cursor)
            if to != here {
                start(to: to, from: here, now: now, kind: .stepAside, perch: false, instant: world.reduceMotion,
                      pace: .lively)
                if let m = motion {
                    state = .stepAside
                    return frame(world, here, fps: Fps.moving, moving: m)
                }
                state = .idle
                return frame(world, rect!, fps: Fps.still)
            }
        }

        // Something new: a bubble, when quiet allows it, they are not typing, and the hour's budget has room.
        if bubble == nil, !quiet, !busy, let batch = readyBatch(now: now), shown.count < Self.glancesPerHour {
            bubble = DeskBubble(glances: batch, shownAt: now)
            pending.removeAll { g in batch.contains { $0.id == g.id } }
            shown.append(now)
        }
        if bubble != nil {
            state = .peek
            return frame(world, here, fps: Fps.still)
        }

        // A calm wander, rarely.
        if settings.wander, !busy, world.secondsSinceKey >= Self.wanderAfterKeys, !quiet, !world.lowPower, !world.reduceMotion, let next = nextWander, now >= next {
            let (to, perch) = wanderTarget(from: here, area: area)
            start(to: to, from: here, now: now, kind: .wander, perch: perch, instant: false, pace: settings.pace)
            if let m = motion {
                state = .wander
                return frame(world, here, fps: Fps.moving, moving: m)
            }
        }

        // Still: she looks at the cursor when it is near and moving, else she breathes where she is.
        if let cursor = world.cursor, world.secondsSinceInput < Self.lookFresh, near(cursor, here) {
            state = .look
            return frame(world, here, fps: Fps.looking)
        }
        state = perched ? .perch : .idle
        return frame(world, here, fps: Fps.still)
    }

    // MARK: Pieces

    /// `r` moved (not resized) to lie inside `area`; a window bigger than the area is shrunk to it.
    public static func clamp(_ r: DeskRect, in area: DeskRect) -> DeskRect {
        let w = min(r.width, area.width), h = min(r.height, area.height)
        let x = min(max(r.x, area.x), area.x + area.width - w)
        let y = min(max(r.y, area.y), area.y + area.height - h)
        return DeskRect(x: x, y: y, width: w, height: h)
    }

    private mutating func gap() -> TimeInterval {
        let range = wanderGapOverride ?? settings.pace.wanderGap
        return range.lowerBound + rng.unit() * (range.upperBound - range.lowerBound)
    }

    private func position(of m: Motion, at now: Date) -> DeskRect {
        guard m.duration > 0 else { return m.to }
        let t = min(max(now.timeIntervalSince(m.start) / m.duration, 0), 1)
        let ease = t * t * (3 - 2 * t) // smoothstep: a calm start and stop
        return DeskRect(x: m.from.x + (m.to.x - m.from.x) * ease, y: m.from.y + (m.to.y - m.from.y) * ease,
                        width: m.to.width, height: m.to.height)
    }

    private mutating func start(to: DeskRect, from: DeskRect, now: Date, kind: DeskLifeState, perch: Bool, instant: Bool,
                                pace: DeskPace) {
        if to.x != from.x { facing = to.x < from.x ? .left : .right }
        perched = false
        let distance = abs(to.x - from.x) + abs(to.y - from.y)
        if instant || distance < 1 {
            rect = to
            perched = perch
            motion = nil
            nextWander = now.addingTimeInterval(gap())
            return
        }
        motion = Motion(from: from, to: to, start: now, duration: distance / pace.speed, kind: kind, perchesOnArrival: perch)
    }

    /// Along the bottom of the visible frame (above the Dock): a spot a body or more away, or one of the bottom
    /// corners, where she perches.
    private mutating func wanderTarget(from here: DeskRect, area: DeskRect) -> (DeskRect, Bool) {
        let leftMost = area.x + Self.edgeMargin
        let rightMost = area.x + area.width - here.width - Self.edgeMargin
        let floor = area.y
        if rng.unit() < 1.0 / 3.0 {
            let x = abs(here.x - leftMost) > abs(here.x - rightMost) ? leftMost : rightMost
            return (Self.clamp(DeskRect(x: x, y: floor, width: here.width, height: here.height), in: area), true)
        }
        let reach = max(area.width * 0.4, here.width)
        let lo = max(leftMost, here.x - reach), hi = min(rightMost, here.x + reach)
        var x = lo + rng.unit() * max(hi - lo, 0)
        if abs(x - here.x) < here.width { // at least a body away, toward the side with more room
            x = here.x - leftMost > rightMost - here.x ? max(leftMost, here.x - here.width) : min(rightMost, here.x + here.width)
        }
        return (Self.clamp(DeskRect(x: x, y: floor, width: here.width, height: here.height), in: area), false)
    }

    /// A body's width (and a margin) to the side away from the cursor, or toward the side with more room.
    private func stepAsideTarget(from here: DeskRect, area: DeskRect, cursor: DeskPoint?) -> DeskRect {
        let shift = here.width + Self.edgeMargin * 2
        let roomLeft = here.x - area.x, roomRight = area.x + area.width - (here.x + here.width)
        var goLeft = roomLeft > roomRight
        if let cursor {
            let cursorOnRight = cursor.x >= here.x + here.width / 2
            if cursorOnRight, roomLeft >= shift { goLeft = true }
            if !cursorOnRight, roomRight >= shift { goLeft = false }
        }
        let to = DeskRect(x: here.x + (goLeft ? -shift : shift), y: here.y, width: here.width, height: here.height)
        return Self.clamp(to, in: area)
    }

    /// The glances that make a bubble now: once the oldest waited `batchWait`, or `batchFull` are waiting.
    private func readyBatch(now: Date) -> [DeskGlance]? {
        guard let oldest = pending.map(\.at).min() else { return nil }
        if pending.count >= Self.batchFull || now.timeIntervalSince(oldest) >= Self.batchWait { return pending }
        return nil
    }

    private func near(_ cursor: DeskPoint, _ here: DeskRect) -> Bool {
        let dx = cursor.x - (here.x + here.width / 2), dy = cursor.y - (here.y + here.height * 0.85)
        return (dx * dx + dy * dy).squareRoot() <= here.height * Self.lookReach
    }

    private func gaze(_ world: DeskWorld, _ here: DeskRect) -> DeskGaze {
        guard let cursor = world.cursor else { return .ahead }
        let clampUnit = { (v: Double) in min(max(v, -1), 1) }
        let headX = here.x + here.width / 2, headY = here.y + here.height * 0.85
        // Screen terms: a look is never drawn mirrored (DeskFrame.mirrored), so a cursor to her left is a negative yaw.
        let ux = clampUnit((cursor.x - headX) / (here.height * 1.5))
        let uy = clampUnit((cursor.y - headY) / (here.height * 1.5))
        return DeskGaze(yaw: ux * Self.maxYaw, pitch: uy * Self.maxPitch, eyeX: ux, eyeY: uy)
    }

    private func frame(_ world: DeskWorld, _ here: DeskRect, fps: Int, visible: Bool = true, moving: Motion? = nil) -> DeskFrame {
        let awake = state != .sleep
        var lean = 0.0, bob = 0.0
        var clip = DeskClip.idle
        if let m = moving {
            let t = max(world.now.timeIntervalSince(m.start), 0)
            lean = Self.walkLean
            bob = world.reduceMotion ? 0 : here.height * Self.bobShare * abs(sin(.pi * Self.stepsPerSecond * t))
            if world.hasWalkClip { clip = .walk }
        } else if state == .peek {
            lean = Self.peekLean
        }
        return DeskFrame(state: state, rect: here, visible: visible, facing: facing, lean: lean, bob: bob, clip: clip,
                         gaze: state == .look || state == .peek ? gaze(world, here) : .ahead,
                         dim: awake ? 0 : Self.sleepDim, breathRate: awake ? 1 : Self.sleepBreath,
                         bubble: visible ? bubble : nil, fps: fps)
    }
}

/// Her body's own frame rate on the desk (step 4, energy): never faster than desk life's rate for the frame (30 while
/// she moves, 20 looking, 10 still, 5 asleep), and paused while her window is hidden or covered (`fps` 0). Talking is
/// not capped (`fps` nil): her mouth keeps its rate.
public enum DeskFrameCap {
    public static func interval(_ interval: TimeInterval?, fps: Int?) -> TimeInterval? {
        guard let fps else { return interval }
        guard fps > 0, let interval else { return nil }
        return max(interval, 1 / Double(fps))
    }
}

/// What she checks for them on the desk, and whose switch says so. Mail, Messages and Updates have desk life's own
/// switches, off until they turn them on. Calendar and Reminders follow switches that already exist: the iPhone's
/// Calendar context (the shared settings, which the Mac only reads), and the `reminders` line of AGENT.md (the Bridge
/// holds the check to it, as to every line).
public enum DeskChecks {
    public static func followsExisting(_ source: DeskSource) -> Bool { source == .calendar || source == .reminders }

    public static func title(_ source: DeskSource) -> String {
        switch source {
        case .mail: "Mail"
        case .messages: "Messages"
        case .calendar: "Calendar"
        case .reminders: "Reminders"
        case .updates: "Updates"
        }
    }

    /// Where a switch that is not desk life's own is set.
    public static func note(_ source: DeskSource) -> String? {
        switch source {
        case .calendar: "set on your iPhone"
        case .reminders: "set in what she may do"
        case .mail, .messages, .updates: nil
        }
    }

    public static func isOn(_ source: DeskSource, desk: DeskLifeSettings, shared: AmikaSettings) -> Bool {
        switch source {
        case .calendar: shared.calendarContext
        case .reminders: true
        case .mail, .messages, .updates: desk.checks(source)
        }
    }
}
