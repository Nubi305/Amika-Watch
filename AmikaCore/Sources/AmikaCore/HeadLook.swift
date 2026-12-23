import Foundation

// Where she turns her head, and why (docs/ALIVE.md "Every move has a reason"). A drawing can turn a little (BodyBend's
// dome); this decides when it does. Nothing here is random movement: every turn, nod or tilt bigger than breathing is
// asked for by something that happened (`MoveReason`), is kept with its time in `log`, and is over when that is over.
//
//   - Her eyes go first. Her head follows them `headAfter` later through springs, her shoulders last (BodyBend.Driver).
//   - One pose at a time: the more important reason has her head, a less important one waits for its own next time. A nod
//     or a shake lies on top of it. Whatever adds up is held inside `limits`.
//   - Care, Reduce Motion, Low Power and Always On: facing them, nothing turns.
//
// AliveDirector feeds it what it knows already (ListenCues, BodyLife's attention, DrawnSpeech, BodyCue): it reads the
// person's voice, her line and the screen, and this is told.

/// Why she moves her head.
public enum MoveReason: String, Sendable, CaseIterable, Codable {
    /// They start to talk: eyes and head come to them.
    case theyTalk
    /// They pause after a stretch of speech: a nod or two.
    case theyPause
    /// They asked her something: a small tilt while she takes it in.
    case theyAsk
    /// She thinks: up and to one side.
    case thinking
    /// She starts to answer: back to them.
    case answering
    /// Her own words: yes, no, not sure, good news, a word she leans on.
    case agree, disagree, unsure, goodNews, stress
    /// Something new shows on the screen: she looks where it is, then back at them.
    case newOnScreen
    /// A touch or a finger moving on her, or the way she walks.
    case touched
    /// They are back.
    case cameBack
    /// Nothing asks anything of her: a look around.
    case idle

    /// Which one has her head when two want it.
    var weight: Int {
        switch self {
        case .touched: 6
        case .newOnScreen: 5
        case .cameBack, .theyAsk: 4
        case .agree, .disagree, .unsure, .goodNews: 3
        case .stress: 2
        case .theyTalk, .theyPause, .thinking, .answering: 1
        case .idle: 0
        }
    }
}

/// Her head beside facing them, degrees: turned to screen right, nodded down, rolled clockwise.
public struct HeadTurn: Sendable, Equatable {
    public var turn = 0.0
    public var nod = 0.0
    public var roll = 0.0

    public init(turn: Double = 0, nod: Double = 0, roll: Double = 0) { (self.turn, self.nod, self.roll) = (turn, nod, roll) }

    public static let front = HeadTurn()

    /// The most one drawing can turn before it looks bent (BodyBend.Pose.limits are the same).
    public static let limits = HeadTurn(turn: 12, nod: 9, roll: 5)

    public var held: HeadTurn {
        func hold(_ v: Double, _ l: Double) -> Double { min(l, max(-l, v)) }
        return HeadTurn(turn: hold(turn, Self.limits.turn), nod: hold(nod, Self.limits.nod), roll: hold(roll, Self.limits.roll))
    }

    static func + (a: HeadTurn, b: HeadTurn) -> HeadTurn { HeadTurn(turn: a.turn + b.turn, nod: a.nod + b.nod, roll: a.roll + b.roll) }
    static func * (a: HeadTurn, k: Double) -> HeadTurn { HeadTurn(turn: a.turn * k, nod: a.nod * k, roll: a.roll * k) }
}

/// One move she made: when, why, and where her head went (its aim, not the way there).
public struct ReasonedMove: Sendable, Equatable {
    public var at: TimeInterval
    public var reason: MoveReason
    public var aim: HeadTurn

    public init(at: TimeInterval, reason: MoveReason, aim: HeadTurn) { (self.at, self.reason, self.aim) = (at, reason, aim) }
}

struct HeadLook: Sendable, Equatable {
    /// Her head starts this long after her eyes.
    static let headAfter: ClosedRange<Double> = 0.08...0.15
    /// Nothing going on: a look around this often (start to start), this far, for this long.
    static let idleFirst: ClosedRange<Double> = 3...6
    static let idleEvery: ClosedRange<Double> = 6...10
    static let idleTurn: ClosedRange<Double> = 7...11
    static let idleHold: ClosedRange<Double> = 0.9...1.9
    /// The way she looks as she listens, and as she thinks.
    static let listening = HeadTurn(turn: 3.5, nod: 0, roll: 4)
    static let settleToListen: TimeInterval = 0.7
    static let thinking = HeadTurn(turn: 11, nod: -5, roll: 0)
    /// Thinking for long she looks somewhere else, not at one spot on the ceiling.
    static let thinkingEvery: ClosedRange<Double> = 2.6...4.2
    /// She takes a question in this long, before she thinks about it.
    static let askedFor: TimeInterval = 0.9
    static let seenFor: ClosedRange<Double> = 0.6...1.2
    /// A shake is two swings, this wide and this long; a nod is one dip.
    static let shakeSize = 5.2
    static let shakeTime: TimeInterval = 0.89
    static let nodTime: TimeInterval = 0.42
    /// The second of two nods starts this long after the first.
    static let nodAgain: TimeInterval = 0.35
    /// Her head is asked to go no faster than this (degrees a second), however far it has to: a big turn takes longer.
    static let fastest = HeadTurn(turn: 58, nod: 55, roll: 45)
    /// Whatever adds up (a shake on the way back from a look), her head is drawn no faster than this, degrees a second.
    static let fastestShown = 53.0
    /// She comes back to them this long before her first word, when she was told that early.
    static let backBeforeWords: TimeInterval = 0.5
    /// A turn this big brings a blink with it.
    static let blinkTurn = 6.0

    /// A pose she takes for a reason, from her eyes' start to their end; her head runs `late` behind both.
    private struct Act: Sendable, Equatable {
        var reason: MoveReason
        var from: TimeInterval
        var to: TimeInterval
        var late: TimeInterval
        var aim: HeadTurn
        /// Where her eyes go; nil: where they are.
        var eyes: VPoint?
    }

    private struct Beat: Sendable, Equatable {
        var reason: MoveReason
        var at: TimeInterval
        var size: Double
        var shake = false
        var length: TimeInterval { shake ? HeadLook.shakeTime : HeadLook.nodTime }

        func value(_ t: TimeInterval) -> Double {
            let p = (t - at) / length
            guard p > 0, p < 1 else { return 0 }
            guard shake else { return size * pow(sin(.pi * p), 2) }
            let edge = min(1, min(p, 1 - p) / 0.15)
            return size * sin(4 * .pi * p) * edge * edge * (3 - 2 * edge)
        }
    }

    private var random: AliveRandom
    private var act: Act?
    private var beats: [Beat] = []
    private var state: PetState?
    /// The pose of the state she is in (listening, thinking), and why.
    private var stance = Stance()
    private struct Stance: Sendable, Equatable {
        var aim = HeadTurn.front
        var reason: MoveReason?
        var eyes: VPoint?
        /// When her head goes there, and where it is until then; nil: where it was.
        var at: TimeInterval = -.infinity
        var until: HeadTurn?
    }
    private var nextThought: TimeInterval = .infinity
    private var nextIdle: TimeInterval?
    /// How often she looked to the right rather than the left, and the last two ways.
    private var looks = 0
    private var rights = 0
    private var ways: [Double] = []
    /// The side she looked to in her last two thoughts.
    private var thoughts: [Double] = []
    private var turn = BodySpring(omega: 13, zeta: 0.78)
    private var nod = BodySpring(omega: 15, zeta: 0.72)
    private var roll = BodySpring(omega: 10, zeta: 0.8)
    /// How much of a nod or shake shows: it runs out in a moment when care begins in the middle of one.
    private var beating = 1.0
    private var aimed = HeadTurn.front
    /// What asked for `aimed`: it is still the reason while a newer one has only her eyes.
    private var aimedFor: MoveReason?
    /// Where the springs are pulled: on its way to `aimed`, at most at `fastest`.
    private var pull = HeadTurn.front
    private var last: TimeInterval?
    /// How her head was drawn last frame.
    private var drawn = HeadTurn.front
    /// The way she tilted at her last word (-1 or 1), and when: the next one soon after goes the other way.
    private var tiltWay = 1.0
    private var tiltAt: TimeInterval = -.infinity
    /// Why her head is where it is now; nil: she faces them and nothing asks for more.
    private(set) var reason: MoveReason?
    /// When she was last away from facing them for a reason: her drawing comes back a moment after her head's springs.
    private var awayAt: TimeInterval = -.infinity
    static let comesBackIn: TimeInterval = 0.25
    /// The latest moves, oldest first (at most `logged`).
    private(set) var log: [ReasonedMove] = []
    static let logged = 128
    /// A turn over `blinkTurn` started at this time.
    private(set) var blinkAt: TimeInterval = -.infinity
    /// Her eyes came back from somewhere at this time: they stay on them for a moment.
    private(set) var backAt: TimeInterval = -.infinity

    init(seed: UInt64) { random = AliveRandom(seed: seed ^ 0x100C) }

    // MARK: what happened

    /// Takes a pose for `reason` unless something more important has her head; false then.
    @discardableResult
    mutating func pose(_ reason: MoveReason, _ aim: HeadTurn, eyes: VPoint? = nil, for length: TimeInterval, at t: TimeInterval) -> Bool {
        if let now = act, t < now.to, now.reason.weight > reason.weight { return false }
        act = Act(reason: reason, from: t, to: t + length, late: eyes == nil ? 0 : random.uniform(Self.headAfter), aim: aim.held, eyes: eyes)
        note(reason, aim.held, at: t)
        return true
    }

    /// They have paused: a nod, sometimes two.
    mutating func pauseNod(at t: TimeInterval) {
        beats.append(Beat(reason: .theyPause, at: t, size: random.uniform(3.4...4.6)))
        if random.unit() < 0.4 { beats.append(Beat(reason: .theyPause, at: t + Self.nodAgain, size: random.uniform(2.4...3.2))) }
        note(.theyPause, HeadTurn(nod: beats.last?.size ?? 0), at: t)
    }

    /// They asked something.
    mutating func asked(at t: TimeInterval, side: Double) {
        pose(.theyAsk, HeadTurn(turn: 0, nod: 1, roll: 4.2 * side), eyes: VPoint(0, 0), for: Self.askedFor, at: t)
    }

    /// Something new shows at (x, y), -1...1 across the screen from where she stands.
    mutating func seen(x: Double, y: Double, at t: TimeInterval) {
        let x = min(1, max(-1, x)), y = min(1, max(-1, y))
        pose(.newOnScreen, Self.toward(x, y), eyes: VPoint(x, y), for: random.uniform(Self.seenFor), at: t)
    }

    /// They are back.
    mutating func back(at t: TimeInterval, side: Double) {
        pose(.cameBack, HeadTurn(turn: 0, nod: 1, roll: 3 * side), eyes: VPoint(0, 0), for: 1.4, at: t)
        beats.append(Beat(reason: .cameBack, at: t + 0.3, size: 4))
    }

    /// A word of hers that a head goes with, said at `t`.
    mutating func said(_ word: MoveReason, at t: TimeInterval) {
        var side = random.unit() < 0.5 ? -1.0 : 1.0
        if t - tiltAt < 5 { side = -tiltWay }
        if word == .unsure || word == .goodNews { (tiltWay, tiltAt) = (side, t) }
        switch word {
        case .agree:
            beats.append(Beat(reason: word, at: t, size: 6.5))
            note(word, HeadTurn(nod: 6.5), at: t)
        case .disagree:
            beats.append(Beat(reason: word, at: t, size: side * Self.shakeSize, shake: true))
            note(word, HeadTurn(turn: side * Self.shakeSize), at: t)
        case .unsure: pose(word, HeadTurn(turn: 2 * side, nod: 0.5, roll: 4.5 * side), for: 1.5, at: t)
        case .goodNews: pose(word, HeadTurn(turn: 0, nod: -2.5, roll: 3 * side), for: 1.1, at: t)
        default: break
        }
    }

    /// The beat of a phrase she leans on: a small turn to `side`, as big as the move of her shoulders it goes with (0...1).
    mutating func stress(side: Double, size: Double, at t: TimeInterval) {
        let k = min(1, max(0, size))
        pose(.stress, HeadTurn(turn: side * (2 + 3 * k), nod: 1.5, roll: side * 1), for: 0.8 + 0.5 * k, at: t)
    }

    /// Where a point on her frame has her head turn.
    static func toward(_ x: Double, _ y: Double) -> HeadTurn {
        HeadTurn(turn: x == 0 ? 0 : (x < 0 ? -1 : 1) * (4 + 6 * abs(x)) * min(1, abs(x) / 0.15), nod: 5 * y)
    }

    private mutating func note(_ reason: MoveReason, _ aim: HeadTurn, at t: TimeInterval) {
        log.append(ReasonedMove(at: t, reason: reason, aim: aim))
        if log.count > Self.logged { log.removeFirst(log.count - Self.logged) }
    }

    // MARK: a frame

    struct Now: Sendable, Equatable {
        var head: HeadTurn
        /// Where her eyes are drawn to, nil: the director's own gaze.
        var eyes: VPoint?
    }

    /// `side`: the side she tilts to as she listens (HeadMotion). `touch`: where a touch or a finger has her eyes
    /// (BodyLife.attentionGaze). `words`: when her first word is said, if she has a line; she faces them by then. `free`: nothing is asked of her and no gesture plays, so she may look around.
    mutating func step(at t: TimeInterval, state now: PetState, side: Double, touch: VPoint?, words: TimeInterval? = nil,
                       free: Bool, care: Bool) -> Now {
        let dt = last.map { t - $0 } ?? -1
        last = t
        let unseen = dt > BlinkSchedule.catchUp || dt < 0
        if unseen { act = nil; beats = [] }
        if now != state || unseen { enter(now, from: unseen ? nil : state, side: side, quiet: care, at: t) }

        if care {
            act = nil
            stance = Stance()
            nextIdle = nil
        } else {
            if state == .thinking, stance.reason != .answering, let words, words > t, words - t <= Self.backBeforeWords {
                // The answer is there: her eyes are back on them, then her head, then she speaks.
                if let a = act, a.reason.weight < MoveReason.newOnScreen.weight { act = nil }
                stance = Stance(reason: .answering, eyes: VPoint(0, 0), at: t + random.uniform(Self.headAfter))
                nextThought = .infinity
                backAt = t
                note(.answering, .front, at: t)
            }
            think(at: t)
            follow(touch, at: t)
            lookAround(at: t, free: free)
        }
        if let a = act, t >= a.to + a.late {
            act = nil
            if a.eyes != nil, a.eyes != VPoint(0, 0) { backAt = max(backAt, a.to) }
        }
        beats.removeAll { t >= $0.at + $0.length }

        // Her eyes are there at once, her head `late` after them, on the way out and on the way back.
        var aim = stance.aim, eyes = stance.eyes, why = stance.reason
        if t < stance.at { (aim, why) = (stance.until ?? aimed, why ?? aimedFor) }
        if let a = act {
            if t < a.to { eyes = a.eyes ?? eyes }
            if t >= a.from + a.late { (aim, why) = (a.aim, a.reason) } else { (aim, why) = (aimed, aimedFor) }
        }
        if abs(aim.turn - aimed.turn) >= Self.blinkTurn { blinkAt = t }
        (aimed, aimedFor) = (aim, why)
        if dt > 0, dt < 1 {
            func on(_ from: Double, _ to: Double, _ most: Double) -> Double { from + min(most * dt, max(-most * dt, to - from)) }
            pull = HeadTurn(turn: on(pull.turn, aim.turn, Self.fastest.turn), nod: on(pull.nod, aim.nod, Self.fastest.nod),
                            roll: on(pull.roll, aim.roll, Self.fastest.roll))
            turn.step(toward: pull.turn, dt: dt)
            nod.step(toward: pull.nod, dt: dt)
            roll.step(toward: pull.roll, dt: dt)
            beating = care ? max(0, beating - dt / 0.2) : 1
        } else {
            pull = care ? .front : aim
            turn.snap(care ? 0 : aim.turn)
            nod.snap(care ? 0 : aim.nod)
            roll.snap(care ? 0 : aim.roll)
            beating = care ? 0 : 1
        }
        if care, beating == 0 { beats = [] }
        var head = HeadTurn(turn: turn.value, nod: nod.value, roll: roll.value)
        for b in beats {
            let v = beating * b.value(t)
            if b.shake { head.turn += v } else { head.nod += v }
        }
        head = head.held
        if dt > 0, dt < 1, !care {
            // All three together: a shake while she comes out of a tilt moves her face by both.
            let way = head + drawn * -1
            let far = (way.turn * way.turn + way.nod * way.nod + way.roll * way.roll).squareRoot()
            if far > Self.fastestShown * dt { head = drawn + way * (Self.fastestShown * dt / far) }
        }
        drawn = head
        let away = abs(head.turn) > 0.3 || abs(head.nod) > 0.3 || abs(head.roll) > 0.3
        if away { awayAt = t }
        if let w = why {
            reason = w
        } else if let b = beats.first(where: { t >= $0.at }) {
            reason = b.reason
        } else if t < awayAt || t - awayAt > Self.comesBackIn {
            reason = nil
        }
        return Now(head: head, eyes: eyes)
    }

    /// Back to facing them at once (a calm still).
    mutating func rest() {
        (act, beats, state, reason, last, nextIdle) = (nil, [], nil, nil, nil, nil)
        stance = Stance()
        (awayAt, aimedFor) = (-.infinity, nil)
        (aimed, pull, drawn) = (.front, .front, .front)
        turn.snap(0); nod.snap(0); roll.snap(0)
    }

    /// She goes into a state: what it asks of her head.
    private mutating func enter(_ now: PetState, from before: PetState?, side: Double, quiet: Bool, at t: TimeInterval) {
        state = now
        nextIdle = nil
        nextThought = .infinity
        let old = stance
        // Her eyes are on them at once; her head comes after.
        stance = Stance(at: before == nil ? t : t + random.uniform(Self.headAfter))
        switch now {
        case .listening:
            // To them first, then into the way she listens.
            let way = Self.listening
            stance = Stance(aim: HeadTurn(turn: way.turn * side, nod: way.nod, roll: way.roll * side), reason: .theyTalk,
                            at: t + Self.settleToListen, until: .front)
            if let a = act, a.reason.weight < MoveReason.newOnScreen.weight { act = nil }
            if before != nil, !quiet { note(.theyTalk, .front, at: t) }
        case .thinking:
            nextThought = max(t, act.map { $0.reason == .theyAsk ? $0.to : t } ?? t)
        case .talking:
            if let a = act, a.reason.weight < MoveReason.newOnScreen.weight { act = nil }
            if before != nil, !quiet, old.reason == .thinking || old.reason == .theyTalk || old.reason == .theyAsk { note(.answering, .front, at: t) }
        default: break
        }
    }

    /// Up and to one side, and after a while somewhere else.
    private mutating func think(at t: TimeInterval) {
        guard state == .thinking, t >= nextThought else { return }
        let first = stance.reason != .thinking
        // One thought goes one way, the next may go the other: never one way three times running.
        var way = stance.aim.turn < 0 ? 1.0 : -1.0
        if first {
            way = random.unit() < 0.5 ? -1 : 1
            if thoughts.count == 2, thoughts.allSatisfy({ $0 == way }) { way = -way }
            thoughts = thoughts.suffix(1) + [way]
        }
        let k = first ? 1 : random.uniform(0.6...0.9)
        let aim = HeadTurn(turn: way * Self.thinking.turn * k, nod: Self.thinking.nod * k, roll: 0)
        // Her eyes now, her head a moment after.
        stance = Stance(aim: aim, reason: .thinking, eyes: VPoint(way * 0.5 * k, -0.7), at: t + random.uniform(Self.headAfter))
        nextThought = t + random.uniform(Self.thinkingEvery)
        note(.thinking, aim, at: t)
    }

    /// A touch or a moving finger has her head for as long as it has her eyes.
    private mutating func follow(_ touch: VPoint?, at t: TimeInterval) {
        guard let p = touch else {
            if act?.reason == .touched, let a = act, t < a.to { act?.to = t }
            return
        }
        let aim = Self.toward(p.x, p.y).held
        if var a = act, a.reason == .touched, t < a.to {
            (a.aim, a.eyes, a.to) = (aim, p, t + 1)
            act = a
        } else {
            pose(.touched, aim, eyes: p, for: 1, at: t)
        }
    }

    /// Nothing going on: she looks about, left and right about as often, never one way three times running, and comes back.
    private mutating func lookAround(at t: TimeInterval, free: Bool) {
        guard free else { nextIdle = nil; return }
        if nextIdle == nil { nextIdle = t + random.uniform(Self.idleFirst) }
        guard let at = nextIdle, t >= at, act == nil else { return }
        let lead = Double(2 * rights - looks)
        var way = random.unit() < 0.5 - 0.12 * max(-3, min(3, lead)) ? 1.0 : -1.0
        if ways.count == 2, ways.allSatisfy({ $0 == way }) { way = -way }
        ways = ways.suffix(1) + [way]
        looks += 1
        if way > 0 { rights += 1 }
        let turn = way * random.uniform(Self.idleTurn)
        let nod = random.uniform(-2.5...2.5)
        pose(.idle, HeadTurn(turn: turn, nod: nod, roll: way * random.uniform(0...1.2)),
             eyes: VPoint(turn / 17, nod / 12), for: random.uniform(Self.idleHold), at: t)
        nextIdle = t + random.uniform(Self.idleEvery)
    }
}
