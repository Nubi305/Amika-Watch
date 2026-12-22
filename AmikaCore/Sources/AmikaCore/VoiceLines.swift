import Foundation

// What her voice tells her body (docs/briefs/voice-motion.md, the wiring). A player says one thing at each point: a line
// waits, it starts, it is over, Stop. Each face reads this once a frame (`LineFollower`) and moves its own AliveDirector.
// A line's measuring takes a moment and never holds the audio: `built` may come after the line has begun.

/// The lines of the voice on this device: the one that plays, and those that wait their turn.
public struct VoiceLines: Sendable {
    /// A line as a face plays it. The same `id` with another `start`: the same line, its audio moved.
    public struct Told: Sendable, Equatable {
        public let id: Int
        public let line: SpokenLine
        public let start: TimeInterval
    }

    private struct Playing: Sendable {
        var id: Int
        var text: String
        var owner: ObjectIdentifier
        var start: TimeInterval
        /// Its length is known (audio, not the system voice), so the next line's start is too.
        var timed: Bool
        var line: SpokenLine?
    }

    private struct Waiting: Sendable {
        var id: Int
        var text: String
        var owner: ObjectIdentifier
    }

    /// Measured lines kept, newest last: a repeated sentence is measured once.
    static let kept = 8
    /// The next line may take her over this long before this one's last word is out, no sooner: its end keeps its moves.
    static let overlap: TimeInterval = 0.3

    private var lines: [SpokenLine] = []
    private var building: [String: Int] = [:]
    private var builds = 0
    private var playing: Playing?
    private var waiting: [Waiting] = []
    private var pausedAt: TimeInterval?
    private var ids = 0
    /// Counts the times she was cut off (Stop, a pause) and the times her voice came to its end.
    public private(set) var cuts = 0
    public private(set) var ends = 0

    public init() {}

    // MARK: the players' side

    /// Whether `text` is measured, or being measured.
    public func has(_ text: String) -> Bool { building[text] != nil || line(text) != nil }

    /// `text` is being measured. Returns the number to hand back with it.
    public mutating func build(_ text: String) -> Int {
        builds += 1
        building[text] = builds
        return builds
    }

    /// The line of build `number`; one that a later build of the same words replaced is dropped.
    public mutating func built(_ line: SpokenLine, number: Int) {
        guard building[line.text] == number else { return }
        building[line.text] = nil
        lines.removeAll { $0.text == line.text }
        lines.append(line)
        if lines.count > Self.kept { lines.removeFirst(lines.count - Self.kept) }
        if playing?.text == line.text, playing?.line == nil { playing?.line = line }
    }

    /// A sentence waits for the one before it: she can ready herself for it (SpokenLine.headStart).
    public mutating func waits(_ text: String, owner: ObjectIdentifier) {
        ids += 1
        waiting.append(Waiting(id: ids, text: text, owner: owner))
    }

    /// `text` is heard from `t` on. `timed`: audio of known length, not the system voice.
    public mutating func began(_ text: String, owner: ObjectIdentifier, timed: Bool, at t: TimeInterval) {
        pausedAt = nil
        waiting.removeAll { $0.owner != owner }   // another voice has taken over
        var id: Int?
        if let k = waiting.firstIndex(where: { $0.text == text }) {
            id = waiting[k].id
            waiting.removeFirst(k + 1)   // those before it could not be played
        }
        if id == nil { ids += 1 }
        playing = Playing(id: id ?? ids, text: text, owner: owner, start: t, timed: timed, line: line(text))
    }

    /// The system voice was asked for `text` and is heard only now.
    public mutating func heard(_ text: String, at t: TimeInterval) {
        guard pausedAt == nil, let p = playing, !p.timed, p.text == text else { return }
        playing?.start = t
    }

    /// `owner` has said all it had to.
    public mutating func ended(owner: ObjectIdentifier) {
        guard leave(owner) else { return }
        ends += 1
    }

    /// Stop: `owner` is silent now, and nothing it had waiting is said.
    public mutating func stopped(owner: ObjectIdentifier) {
        guard leave(owner) else { return }
        cuts += 1
    }

    /// Paused mid-line (a call, Siri): she stops moving with it. `resumed` goes on from the same word.
    public mutating func paused(owner: ObjectIdentifier, at t: TimeInterval) {
        guard pausedAt == nil, playing?.owner == owner else { return }
        pausedAt = t
        cuts += 1
    }

    public mutating func resumed(owner: ObjectIdentifier, at t: TimeInterval) {
        guard let from = pausedAt, let p = playing, p.owner == owner else { return }
        pausedAt = nil
        ids += 1
        playing?.id = ids   // told again: she was hushed
        playing?.start = t - max(0, from - p.start)
    }

    /// Returns whether anything of `owner`'s was playing or waiting.
    private mutating func leave(_ owner: ObjectIdentifier) -> Bool {
        let had = playing?.owner == owner || waiting.contains { $0.owner == owner }
        waiting.removeAll { $0.owner == owner }
        if playing?.owner == owner {
            playing = nil
            pausedAt = nil
        }
        return had
    }

    // MARK: a face's side

    /// The line to move with at `t`: the one that plays, or the one after it from `SpokenLine.headStart` before its
    /// turn (and at most `overlap` into this one's last words). nil: none, or not measured yet.
    public func told(at t: TimeInterval) -> Told? {
        guard pausedAt == nil, let p = playing else { return nil }
        if p.timed, let l = p.line, let next = waiting.first, let line = line(next.text) {
            let end = p.start + l.plan.end
            let words = l.plan.wordsEnd   // a very short line keeps most of itself
            if t >= max(end - SpokenLine.headStart, p.start + max(words - Self.overlap, 0.6 * words)) { return Told(id: next.id, line: line, start: end) }
        }
        return p.line.map { Told(id: p.id, line: $0, start: p.start) }
    }

    private func line(_ text: String) -> SpokenLine? { lines.last { $0.text == text } }
}

extension SpeechPlan {
    /// When its last word is out: the audio goes on a little after it.
    var wordsEnd: TimeInterval { min(end, visemes.last { $0.weight > 0 }?.end ?? end) }
}

/// One face's reading of VoiceLines: what it has told its director so far. A new face starts in the middle of a line.
public struct LineFollower: Sendable, Equatable {
    private var id: Int?
    private var start: TimeInterval = 0
    private var cuts: Int
    private var ends: Int
    /// How many lines this face was told, and how often it was hushed (the UI tests' probe).
    public private(set) var told = 0
    public private(set) var cutOff = 0

    public init(_ lines: VoiceLines) { (cuts, ends) = (lines.cuts, lines.ends) }

    /// Once a frame, before the director's frame at `t`.
    public mutating func follow(_ lines: VoiceLines, _ director: inout AliveDirector, at t: TimeInterval) {
        if cuts != lines.cuts {
            (cuts, ends, id) = (lines.cuts, lines.ends, nil)
            cutOff += 1
            director.hush(at: t)
        } else if ends != lines.ends {
            (ends, id) = (lines.ends, nil)
            director.voiceEnded(at: t)
        }
        guard let now = lines.told(at: t) else { return }
        if id != now.id {
            (id, start) = (now.id, now.start)
            told += 1
            director.speak(now.line.starting(at: now.start), at: t)
        } else if start != now.start {
            start = now.start
            director.voiceStarted(at: now.start)
        }
    }
}
