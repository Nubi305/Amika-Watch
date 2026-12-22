import Foundation

// Crash-hunt review-62 MUST 1: the system voice's work runs on one queue off main (Shared/MouthSpeech.swift), so for a
// moment after `speak` the synthesizer has not been told yet. What a caller asks then has to hold all the same: a Stop
// drops the sentence that waits, a pause keeps it from starting, a resume lets it start. So what was asked is kept
// here, at the call, and each job looks at it again when its turn on the queue comes.

/// What was asked of one system voice, in order: `speak`, `stop`, `pause`, `resume`. `run` is the queue its work runs
/// on, one job at a time. Every call returns at once; the acts handed over run on the queue, never under the lock.
public final class SpeechLine: @unchecked Sendable {
    /// A sentence, by its utterance (alive from `speak` until it ended or was dropped).
    public typealias Key = ObjectIdentifier
    public typealias Act = @Sendable () -> Void

    private struct Sentence {
        let key: Key
        let start: Act
        let dropped: Act
        /// The voice has it (its `start` ran).
        var begun = false
        /// Its turn on the queue came while she was asked to pause: it starts at the resume.
        var held = false
    }

    private let lock = NSLock()
    private let run: @Sendable (@escaping Act) -> Void
    private var line: [Sentence] = []
    private var askedPaused = false
    /// The system paused her (nobody here asked): said by `isPaused`, holds nothing back.
    private var systemPaused = false
    /// A pause the voice took that has not come through yet (a pause at a word's end comes later).
    private var pauseOnItsWay = false
    /// A resume came while a pause was on its way: the pause is undone when it lands.
    private var undoPause = false

    public init(run: @escaping @Sendable (@escaping Act) -> Void) { self.run = run }

    /// Something was asked and has not ended: queued, being said, or paused.
    public var isSpeaking: Bool { lock.withLock { !line.isEmpty } }
    /// She was asked to pause (or the system paused her) with something still to say.
    public var isPaused: Bool { lock.withLock { !line.isEmpty && (askedPaused || systemPaused) } }

    /// `start` hands the sentence to the voice when its turn comes. `dropped` is called instead when it never starts
    /// (stopped first), or when the voice turns out to have lost it: its owner must not wait for it.
    public func speak(_ key: Key, start: @escaping Act, dropped: @escaping Act) {
        lock.withLock { line.append(Sentence(key: key, start: start, dropped: dropped)) }
        run { [self] in
            enum Turn { case start, hold, drop }
            let turn: Turn = lock.withLock {
                guard let i = line.firstIndex(where: { $0.key == key }) else { return .drop }
                if askedPaused || line.contains(where: \.held) {
                    line[i].held = true
                    return .hold
                }
                line[i].begun = true
                return .start
            }
            switch turn {
            case .start: start()
            case .hold: break
            case .drop: dropped()
            }
        }
    }

    /// Everything asked so far is over, what waits included; `act` stops the voice.
    public func stop(_ act: @escaping Act) {
        let held: [Act] = lock.withLock {
            let held = line.filter(\.held).map(\.dropped)
            line = []
            clearPause()
            return held
        }
        run {
            act()
            held.forEach { $0() }
        }
    }

    /// `act` pauses the voice and says whether it took it. Nothing to say: nothing to pause.
    public func pause(_ act: @escaping @Sendable () -> Bool) {
        let asked: Bool = lock.withLock {
            guard !line.isEmpty else { return false }
            askedPaused = true
            return true
        }
        guard asked else { return }
        pauseNow(act)
    }

    private func pauseNow(_ act: @escaping @Sendable () -> Bool) {
        run { [self] in
            guard lock.withLock({ askedPaused && line.contains(where: \.begun) }) else { return }  // resumed, stopped or not begun
            lock.withLock { pauseOnItsWay = true; undoPause = false }
            if !act() { lock.withLock { pauseOnItsWay = false } }
        }
    }

    /// `act` continues the voice and says whether it is saying something. The sentences held back start after it. A
    /// sentence the voice had and lost is dropped, so its owner goes on.
    public func resume(_ act: @escaping @Sendable () -> Bool) {
        let asked: Bool = lock.withLock {
            guard !line.isEmpty else { return false }
            askedPaused = false
            systemPaused = false
            return true
        }
        guard asked else { return }
        run { [self] in
            let had: [Key]? = lock.withLock {
                guard !askedPaused else { return nil }  // paused again meanwhile
                if pauseOnItsWay { undoPause = true }
                return line.filter(\.begun).map(\.key)
            }
            guard let had else { return }
            let going = had.isEmpty || act()
            let next: (lost: [Act], start: [Act]) = lock.withLock {
                let lost = going ? [] : line.filter { had.contains($0.key) }.map(\.dropped)
                if !going { line.removeAll { had.contains($0.key) } }
                var start: [Act] = []
                for i in line.indices where line[i].held && !askedPaused {
                    line[i].held = false
                    line[i].begun = true
                    start.append(line[i].start)
                }
                return (lost, start)
            }
            next.lost.forEach { $0() }
            next.start.forEach { $0() }
        }
    }

    // What the voice says about itself (its callbacks, any thread).

    /// A sentence started. Asked to pause meanwhile (the voice may not take a pause before it starts): paused now.
    public func began(_ key: Key, pause act: @escaping @Sendable () -> Bool) {
        if lock.withLock({ askedPaused && line.contains { $0.key == key } }) { pauseNow(act) }
    }

    /// A pause landed. Resumed meanwhile: continued again.
    public func paused(again act: @escaping @Sendable () -> Bool) {
        let undo: Bool = lock.withLock {
            let undo = undoPause && !askedPaused && !line.isEmpty
            if !undo, !askedPaused, !line.isEmpty { systemPaused = true }
            pauseOnItsWay = false
            undoPause = false
            return undo
        }
        if undo { run { [self] in if lock.withLock({ !askedPaused && !line.isEmpty }) { _ = act() } } }
    }

    /// She goes on after a pause of the system's.
    public func continued() { lock.withLock { systemPaused = false } }

    /// A sentence is over (said, or cancelled).
    public func ended(_ key: Key) {
        lock.withLock {
            line.removeAll { $0.key == key }
            pauseOnItsWay = false
            undoPause = false
            if line.isEmpty { clearPause() }
        }
    }

    /// Under the lock.
    private func clearPause() {
        askedPaused = false
        systemPaused = false
        pauseOnItsWay = false
        undoPause = false
    }
}
