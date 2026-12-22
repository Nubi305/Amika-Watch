import Foundation

// docs/briefs/float.md: her small window over the iPhone's screen, through Picture in Picture (the one way iOS lets an
// app show over the Home Screen and other apps). What she does in it each frame and how often a frame is drawn are
// decided here, on Linux and tested (FloatLifeTests); the iPhone only renders it (AmikaPhone/Float). Every hour here
// is passed in: tests never read the clock (R-024).

/// How hot the phone is (ProcessInfo.ThermalState, mirrored so the logic is Foundation only on every platform).
public enum FloatHeat: Int, Sendable, Comparable, CaseIterable {
    case nominal, fair, serious, critical

    public static func < (a: FloatHeat, b: FloatHeat) -> Bool { a.rawValue < b.rawValue }
}

/// What the window's rendering depends on besides her state.
public struct FloatConditions: Sendable, Equatable {
    public var lowPower: Bool
    public var heat: FloatHeat
    /// A care episode or the check-in window after a flagged turn (R-2200): calm, breathing only.
    public var care: Bool
    /// The system said memory is low: no frames until it passes.
    public var memoryLow: Bool
    /// The local hour, 0...24 (asleep late at night); nil: no time of day.
    public var hour: Double?
    /// Plugged in: she may move at 60 frames a second.
    public var onPower: Bool
    /// The person's Reduce Motion: she stands, blinks and talks, no walks and no waves.
    public var reduceMotion: Bool

    public init(lowPower: Bool = false, heat: FloatHeat = .nominal, care: Bool = false, memoryLow: Bool = false,
                hour: Double? = nil, onPower: Bool = false, reduceMotion: Bool = false) {
        self.onPower = onPower
        self.reduceMotion = reduceMotion
        self.lowPower = lowPower
        self.heat = heat
        self.care = care
        self.memoryLow = memoryLow
        self.hour = hour
    }

    /// She stays where she stands: no walks, no waves, no proactive lines (care), or she is asleep, or the phone is
    /// saving power or warm, or they reduce motion.
    public var still: Bool { care || reduceMotion || FloatSleep.asleep(hour: hour) || saving }

    /// The phone is saving power, or is warm.
    public var saving: Bool { lowPower || heat >= .serious }

    /// The life layer's conditions for her director: care keeps her soft; low power and heat calm her.
    public var alive: AliveConditions {
        AliveConditions(reduceMotion: reduceMotion, lowPower: saving, hour: hour, care: care)
    }
}

/// Late at night she sleeps in her window.
public enum FloatSleep {
    public static func asleep(hour: Double?) -> Bool {
        guard let h = hour.map({ $0.truncatingRemainder(dividingBy: 24) }) else { return false }
        return h >= 23 || h < 6
    }
}

/// How many frames a second her window gets (the field report on build 51: at 15 she looked like a video). 60 on
/// power and 30 otherwise while she moves, 15 when she only breathes (asleep, in care, Reduce Motion), 5 on Low Power
/// Mode or a warm phone, none on a critical heat or low memory.
public enum FloatCadence {
    public static let powered = 60.0
    public static let lively = 30.0
    public static let calm = 15.0
    /// Also Home's small inline copy, which nobody watches.
    public static let saving = 5.0
    /// Every rate, fastest first (FloatBudget steps down them).
    public static let rates = [powered, lively, calm, saving]

    /// Frames per second, or nil: paused.
    public static func fps(_ c: FloatConditions) -> Double? {
        if c.memoryLow || c.heat == .critical { return nil }
        if c.saving { return saving }
        if c.still { return calm }
        return c.onPower ? powered : lively
    }
}

/// Which frames to draw: one per 1/fps from an anchor, never two in one slot, re-anchored when the rate changes. The
/// driver asks it on each wake; it answers with the frame's presentation time, or nil when no new frame is due.
public struct FloatClock: Sendable, Equatable {
    public private(set) var anchor: TimeInterval
    public private(set) var fps: Double?
    /// Frames handed out so far.
    public private(set) var drawn = 0
    private var lastIndex = -1

    public init(start: TimeInterval) { anchor = start }

    public mutating func due(at t: TimeInterval, fps rate: Double?) -> TimeInterval? {
        if rate != fps {
            fps = rate
            anchor = t
            lastIndex = -1
        }
        guard let rate, rate > 0, t >= anchor else { return nil }
        let index = Int(((t - anchor) * rate).rounded(.down))
        guard index > lastIndex else { return nil }
        lastIndex = index
        drawn += 1
        return anchor + Double(index) / rate
    }

    /// A frame was being drawn and now none will be (critical heat, memory low): the window must not keep showing
    /// its last image (a bubble's words). Ask before `due`, which takes the new rate.
    public func pauses(to rate: Double?) -> Bool { rate == nil && fps != nil }

    /// How long the driver should sleep before asking again: the next slot, or a second while paused (to see the
    /// conditions change).
    public func wait(after t: TimeInterval) -> TimeInterval {
        guard let fps, fps > 0 else { return 1 }
        let next = anchor + Double(lastIndex + 1) / fps
        return min(1, max(0.005, next - t))
    }
}

/// Where she is in the window this frame.
public struct FloatStrollFrame: Sendable, Equatable {
    /// Her offset from the window's middle, as a fraction of its width (-reach...reach).
    public var x: Double
    public var walking: Bool
    /// 0..<1 through the current pair of steps (only while walking).
    public var step: Double
    /// Up from the ground, design units: each footfall lifts her a little.
    public var lift: Double
    /// -1: weight on her left leg, 1: right (BodyPose.weight), while walking.
    public var weight: Double

    public init(x: Double = 0, walking: Bool = false, step: Double = 0, lift: Double = 0, weight: Double = 0) {
        self.x = x
        self.walking = walking
        self.step = step
        self.lift = lift
        self.weight = weight
    }
}

/// Her walks in the window: she rests in the middle, walks a few steps to one side, lingers, and walks back. Seeded
/// (the same seed walks the same way). When `still`, she stands where she is and starts no walk.
public struct FloatStroll: Sendable, Equatable {
    /// How far from the middle she goes, as a fraction of the window's width.
    public static let reach = 0.18
    public static let nearest = 0.08
    /// Window widths a second.
    public static let speed = 0.06
    /// Pairs of steps a second.
    public static let stepRate = 1.0
    public static let rest: ClosedRange<Double> = 6...14
    public static let linger: ClosedRange<Double> = 2...5
    public static let liftHeight = 3.0

    enum Leg: Sendable, Equatable {
        case resting(until: TimeInterval)
        case walking(from: Double, to: Double, start: TimeInterval, end: TimeInterval)
    }

    private var random: AliveRandom
    private(set) var leg: Leg
    /// Where she stands (or stood when the walk began).
    public private(set) var x = 0.0

    public init(seed: UInt64, start: TimeInterval) {
        random = AliveRandom(seed: seed)
        leg = .resting(until: start)
        leg = .resting(until: start + random.uniform(Self.rest))
    }

    public mutating func frame(at t: TimeInterval, still: Bool) -> FloatStrollFrame {
        if case .walking(let from, let to, let start, let end) = leg {
            let k = end > start ? min(1, max(0, (t - start) / (end - start))) : 1
            let here = from + (to - from) * k
            if still {
                // Calm: she stops where she is.
                x = here
                leg = .resting(until: t + random.uniform(Self.rest))
                return FloatStrollFrame(x: x)
            }
            if k < 1 {
                let step = ((t - start) * Self.stepRate).truncatingRemainder(dividingBy: 1)
                let phase = step * 2 * Double.pi
                return FloatStrollFrame(x: here, walking: true, step: step, lift: abs(sin(phase)) * Self.liftHeight,
                                        weight: sin(phase))
            }
            x = to
            // Back home: a long rest; away: a short linger, then home.
            let pause = abs(x) < 0.001 ? Self.rest : Self.linger
            leg = .resting(until: t + random.uniform(pause))
            return FloatStrollFrame(x: x)
        }
        if case .resting(let until) = leg, t >= until {
            if still {
                leg = .resting(until: t + random.uniform(Self.rest))
                return FloatStrollFrame(x: x)
            }
            let to: Double
            if abs(x) > 0.001 {
                to = 0
            } else {
                let side: Double = random.unit() < 0.5 ? -1 : 1
                to = side * random.uniform(Self.nearest...Self.reach)
            }
            leg = .walking(from: x, to: to, start: t, end: t + abs(to - x) / Self.speed)
            return frame(at: t, still: false)
        }
        return FloatStrollFrame(x: x)
    }
}

/// The window's shape: portrait, 3:4. Laid out in points; drawn at `scale` pixels a point, so she is sharp when they
/// make the window big.
public enum FloatWindowSize {
    public static let width = 300
    public static let height = 400
    public static let scale = 2
    public static var pixelsWide: Int { width * scale }
    public static var pixelsHigh: Int { height * scale }
}

/// How she fills her window: no bars, no small figure in the middle of a frame. Everything in the window's points.
public enum FloatFraming {
    public enum Shape: Sendable, Equatable {
        /// Head and shoulders, whatever its canvas's shape.
        case bust
        /// Her whole body: shown from about the knees up, so she is large.
        case body
    }

    public static let window = VRect(x: 0, y: 0, width: Double(FloatWindowSize.width), height: Double(FloatWindowSize.height))
    /// Room over her head.
    static let top = 0.05
    /// How much of a whole body shows below the top margin.
    static let bodyShown = 0.72

    /// Where a figure whose canvas is `aspect` (width over height) goes: a bust as wide as the window and a little
    /// more, standing on the bottom edge; a body from the knees up, never narrower than most of the window.
    public static func rect(_ shape: Shape, aspect: Double) -> VRect {
        let aspect = aspect.isFinite && aspect > 0 ? aspect : 1
        let room = window.height * (1 - top)
        switch shape {
        case .bust:
            let height = max(room, window.width / aspect)
            let width = height * aspect
            return VRect(x: (window.width - width) / 2, y: window.height - room, width: width, height: height)
        case .body:
            let height = room / bodyShown
            let width = height * aspect
            return VRect(x: (window.width - width) / 2, y: window.height - room, width: width, height: height)
        }
    }

    /// How far to either side she may walk without a cut edge showing: a figure wider than the window by its overhang,
    /// a narrower one until her canvas touches the side.
    public static func slack(_ rect: VRect) -> Double { abs(window.width - rect.width) / 2 }

    /// Her walk's offset in points: FloatStroll's x (-reach...reach) over the room she has, never more than her walk.
    public static func offset(_ x: Double, in rect: VRect) -> Double {
        let far = min(slack(rect), FloatStroll.reach * window.width)
        return x / FloatStroll.reach * far
    }

    /// The part of a figure's canvas the whole window shows when `canvas` (the part framed) is drawn at `rect`: so
    /// nothing of her (a raised hand) is cut at the frame's edge, only at the window's.
    public static func canvas(_ canvas: VRect, at rect: VRect) -> VRect {
        guard rect.height > 0, canvas.height > 0 else { return canvas }
        let k = rect.height / canvas.height
        return VRect(x: canvas.x - rect.x / k, y: canvas.y - rect.y / k, width: window.width / k, height: window.height / k)
    }
}

public enum FloatLookText {
    /// Her 3D model is imported and no art pack is: the window cannot draw the model.
    public static let only3D = "My 3D look is in the app"
}

/// The person's switch and the words around it (docs/briefs/float.md step 2; R-016: a switch they control).
public enum FloatSwitchText {
    public static let title = "Let her float over your screen"
    public static let footer = "When you leave the app she comes with you, in a small window you can drag anywhere. Tap it to come back to her; close it and she stays in the app until you let her out again."
    public static let offer = "She can float over your screen in a small window when you leave the app."
    public static let offerYes = "Let her out"
    public static let offerNo = "Not now"
    /// "Come with me" when the window can't open this moment (the system isn't ready yet): the switch is on, so she
    /// floats when they leave the app.
    public static let comingWhenYouLeave = "I'll float along as soon as you leave the app."
    /// "Come with me" on a phone without Picture in Picture.
    public static let cannotFloat = "I can't float over the screen on this phone, but I'm right here."
}

/// "Amika, come with me": a closed set of whole sayings (nothing else starts floating). The crisis screen never sees
/// these as anything but what they are: they hold no words it screens for.
public enum FloatAsk {
    static let sayings: Set<String> = [
        "come with me", "come with me amika", "amika come with me", "hey amika come with me",
        "float", "float with me", "amika float", "come out", "come out amika", "amika come out",
    ]

    public static func matches(_ text: String) -> Bool {
        let words = text.lowercased()
            .map { $0.isLetter || $0 == " " ? $0 : " " }
        let said = String(words).split(separator: " ").joined(separator: " ")
        return sayings.contains(said)
    }
}

// MARK: step 3, she wants their attention

/// A line she has to say while she floats: something already booked to reach them (a reminder due, a follow-up, a
/// thought her budget allowed: ProactiveGate decided it when it was booked, D-27809), at the time it is due.
public struct FloatLine: Sendable, Equatable {
    public var id: String
    public var text: String
    public var at: Date

    public init(id: String, text: String, at: Date) {
        self.id = id
        self.text = text
        self.at = at
    }
}

/// What her window shows of a line now: the bubble's words, and whether she is waving.
public struct FloatBubble: Sendable, Equatable {
    public var text: String
    public var waving: Bool
    /// 0..1 through her wave (her hand goes side to side).
    public var wave: Double

    public init(text: String, waving: Bool, wave: Double) {
        self.text = text
        self.waving = waving
        self.wave = wave
    }
}

/// When a line is due she waves for a moment and shows it in a bubble, one line at a time, each once. Never in care
/// or the check-in window (R-2200: calm, no waving, no lines), never a line the crisis screen flags (R-022), never
/// one more than `stale` old (a line missed while she was paused is not said late).
public struct FloatAttention: Sendable, Equatable {
    public static let waveSeconds = 2.4
    public static let bubbleSeconds = 9.0
    public static let stale: TimeInterval = 5 * 60
    /// Waves a second while she waves.
    public static let waveRate = 1.6
    public static let textMax = 160

    public private(set) var said: Set<String> = []
    public private(set) var current: (line: FloatLine, since: TimeInterval)?

    public init() {}

    public static func == (a: FloatAttention, b: FloatAttention) -> Bool {
        a.said == b.said && a.current?.line == b.current?.line && a.current?.since == b.current?.since
    }

    /// A newly due line to start saying at `now`, if one is: the earliest due, unsaid, not stale, not flagged.
    /// `flagged` is the crisis screen. In care, due lines are passed over (marked, so they are not said later).
    public mutating func next(_ lines: [FloatLine], now: Date, care: Bool,
                              flagged: (String) -> Bool) -> FloatLine? {
        let t = now.timeIntervalSinceReferenceDate
        if let current, t - current.since < Self.bubbleSeconds { return nil }
        current = nil
        let due = lines.filter { !said.contains($0.id) && $0.at <= now }.sorted { $0.at < $1.at }
        for line in due {
            said.insert(line.id)
            if care { continue }
            if now.timeIntervalSince(line.at) > Self.stale { continue }
            let text = line.text.trimmingCharacters(in: .whitespacesAndNewlines)
            if text.isEmpty || flagged(text) { continue }
            let shown = FloatLine(id: line.id, text: String(text.prefix(Self.textMax)), at: line.at)
            current = (shown, t)
            return shown
        }
        return nil
    }

    /// The bubble at `now` (nil once it has gone, or at once when care starts).
    public mutating func bubble(at now: Date, care: Bool) -> FloatBubble? {
        guard let current else { return nil }
        let age = now.timeIntervalSinceReferenceDate - current.since
        if care || age >= Self.bubbleSeconds || age < 0 {
            if care || age >= Self.bubbleSeconds { self.current = nil }
            return nil
        }
        let waving = age < Self.waveSeconds
        let wave = waving ? (age * Self.waveRate).truncatingRemainder(dividingBy: 1) : 0
        return FloatBubble(text: current.line.text, waving: waving, wave: wave)
    }
}

// MARK: step 4, cheap

/// Holds the frame budget: a rate is kept only while drawing a frame takes at most half of its time on average;
/// slower drawing steps her down to the next rate that fits (60, 30, 15, 5), until it is cheap again.
public struct FloatBudget: Sendable, Equatable {
    /// The share of a frame's time drawing it may take.
    public static let share = 0.5
    /// Seconds a lively frame may take to draw, on average (her checkup's bar).
    public static let limit = share / FloatCadence.lively
    public static let window = 30

    public private(set) var times: [Double] = []

    public init() {}

    public mutating func record(_ seconds: Double) {
        times.append(max(0, seconds))
        if times.count > Self.window { times.removeFirst(times.count - Self.window) }
    }

    public var average: Double { times.isEmpty ? 0 : times.reduce(0, +) / Double(times.count) }

    /// The rate after the budget: the fastest one no faster than `rate` that the measured time allows.
    public func fps(_ rate: Double?) -> Double? {
        guard let rate else { return nil }
        guard times.count >= Self.window / 2 else { return rate }
        let fits = FloatCadence.rates.first { $0 <= rate && average <= Self.share / $0 }
        return fits ?? min(rate, FloatCadence.saving)
    }
}

/// Step 6 (review-61): when her frame loop runs. Only while the window is up, or while Home's inline layer is on
/// screen with the app in front (so the system can float her when they leave); never with the switch off.
public enum FloatRun {
    public static func runs(switchOn: Bool, floating: Bool, inlineShown: Bool, appActive: Bool) -> Bool {
        switchOn && (floating || (inlineShown && appActive))
    }
}

/// Step 6: the care state read for her window, cached (the book is decoded from UserDefaults). Read again when the
/// defaults change, and at most `fresh` seconds after the last read (an episode ends with time, not a write).
public struct FloatCareCache: Sendable, Equatable {
    public static let fresh: TimeInterval = 10
    public private(set) var value = false
    public private(set) var readAt: TimeInterval?
    public private(set) var reads = 0

    public init() {}

    /// The defaults changed: the next ask reads again.
    public mutating func invalidate() { readAt = nil }

    /// `t` is uptime (systemUptime), not the wall clock.
    public mutating func care(at t: TimeInterval, read: () -> Bool) -> Bool {
        if let readAt, t >= readAt, t - readAt < Self.fresh { return value }
        value = read()
        readAt = t
        reads += 1
        return value
    }
}

/// How the person shows notification previews (UNNotificationSettings.showPreviewsSetting).
public enum FloatPreviews: Sendable, Equatable { case always, whenUnlocked, never }

/// Step 6: which pending notifications are her lines for the window, and what the bubble may say.
public enum FloatLineFilter {
    /// What she says when previews are off: that something waits, not what.
    public static let hidden = "I have something for you."

    /// Hers: her reminders (ReminderPlan's prefix) and what her proactive ledger booked. Not check-ins: those are the
    /// fixed care check-in (R-2200), never a bubble line.
    public static func isHers(_ id: String, booked: Set<String>) -> Bool {
        id.hasPrefix(ReminderPlan.prefix) || booked.contains(id)
    }

    /// The bubble's words: her words when previews show (the window shows only on an unlocked phone), else `hidden`.
    public static func text(body: String, title: String, previews: FloatPreviews) -> String {
        guard previews != .never else { return hidden }
        return body.isEmpty ? title : body
    }
}

/// Step 6: a fire time that stays put. A time-interval trigger's nextTriggerDate counts from the moment it is asked,
/// so it moves on each read: the first time seen is kept per notification. Calendar dates are already fixed.
public struct FloatFireMemo: Sendable, Equatable {
    public private(set) var seen: [String: Date] = [:]

    public init() {}

    public mutating func fire(id: String, next: Date, fixed: Bool) -> Date {
        if fixed { return next }
        if let first = seen[id] { return first }
        seen[id] = next
        return next
    }

    /// Forget notifications no longer pending.
    public mutating func keep(_ ids: Set<String>) { seen = seen.filter { ids.contains($0.key) } }
}

/// Step 6: "come with me" while the system can't open the window yet waits this long for it, then says why.
public enum FloatStartWait {
    public static let seconds: TimeInterval = 4

    public enum Outcome: Sendable, Equatable { case start, wait, giveUp }

    /// An ask older than `seconds` never opens the window, however possible it has become (step 7: only in
    /// response to their tap; a "come with me" typed in Chat must not open it when Home next appears).
    public static func outcome(possible: Bool, askedAt: TimeInterval, now: TimeInterval) -> Outcome {
        guard now >= askedAt, now - askedAt < seconds else { return .giveUp }
        return possible ? .start : .wait
    }
}

/// What floating did on this phone, for her checkup (the device-only questions in KNOWN_ISSUES): how often the window
/// opened when the person left the app with the switch on, how long her frames took to draw while she floated, and
/// how fast the battery fell while she floated on battery. Counts and times only, nothing of the person's. Kept per
/// app build: a new build starts it again.
public struct FloatRecord: Codable, Sendable, Equatable {
    /// Seconds after leaving the app within which the window must have opened to count.
    public static let openWithin: TimeInterval = 5
    /// Floating on battery for less than this says nothing about the battery.
    public static let batteryMinimum: TimeInterval = 10 * 60

    public var build: String
    /// Times they left the app with the switch on, and of those, times the window was up (opened within 5 s).
    public private(set) var leaves = 0
    public private(set) var opened = 0
    /// Frames drawn while floating, and their total draw time in ms.
    public private(set) var frames = 0
    public private(set) var drawMs = 0.0
    /// Seconds floated on battery, and the share of the battery used meanwhile (0...1).
    public private(set) var batterySeconds = 0.0
    public private(set) var batteryUsed = 0.0
    /// The look the window last showed, and Home's at that moment (HerLook).
    public private(set) var look: HerLook?
    public private(set) var homeLook: HerLook?
    private var leftAt: TimeInterval?

    public init(build: String) { self.build = build }

    /// They left the app with the switch on. `floating`: the window is already up.
    public mutating func left(floating: Bool, at t: TimeInterval) {
        leaves += 1
        if floating {
            opened += 1
            leftAt = nil
        } else {
            leftAt = t
        }
    }

    /// The window opened (`t` uptime): counts for the last leave when it came within `openWithin`.
    public mutating func windowOpened(at t: TimeInterval) {
        if let leftAt, t >= leftAt, t - leftAt <= Self.openWithin { opened += 1 }
        leftAt = nil
    }

    public mutating func drew(ms: Double) {
        guard ms.isFinite, ms >= 0 else { return }
        frames += 1
        drawMs += ms
    }

    public mutating func showed(_ look: HerLook, home: HerLook) { (self.look, homeLook) = (look, home) }

    /// A stretch floated on battery, with the battery level (0...1) at its start and end.
    public mutating func floatedOnBattery(seconds: TimeInterval, from start: Double, to end: Double) {
        guard seconds > 0, (0...1).contains(start), (0...1).contains(end) else { return }
        batterySeconds += seconds
        batteryUsed += max(0, start - end)
    }

    public var openedShare: Double? { leaves > 0 ? Double(opened) / Double(leaves) : nil }
    public var averageDrawMs: Double? { frames > 0 ? drawMs / Double(frames) : nil }
    public var batteryPerHour: Double? {
        batterySeconds >= Self.batteryMinimum ? batteryUsed / batterySeconds * 3600 : nil
    }
}
