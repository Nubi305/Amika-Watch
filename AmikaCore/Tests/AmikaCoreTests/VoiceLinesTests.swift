import Foundation
import Testing
@testable import AmikaCore

// docs/briefs/voice-motion.md, the wiring: what the players tell (VoiceLines), what a face makes of it (LineFollower),
// and that Stop, care, Reduce Motion and Low Power hold through it. Made-up lines and clips; every time is made up (R-024).

private final class Player {}
private let timings: [BodyClipName: ClipTiming] = [
    .talkBoth: ClipTiming(length: 1.7, stroke: 0.93), .talkLeft: ClipTiming(length: 1.8, stroke: 0.83),
    .talkRight: ClipTiming(length: 1.7, stroke: 0.7), .shrug: ClipTiming(length: 1.6, stroke: 0.6),
    .laugh: ClipTiming(length: 2.4, stroke: 0.5), .chin: ClipTiming(length: 1.9, stroke: 0.7),
]
private let story = """
    I walked to the market this morning, and the baker had saved a loaf for me. We talked about the rain for a while, \
    then I came home along the river and watched the boats. The big red one was back, with a new flag on its mast.
    """
private let hz = 60.0

extension VoiceLines {
    fileprivate mutating func make(_ text: String) {
        let n = build(text)
        built(SpokenLine(systemVoice: text), number: n)
    }
}

/// One face as AliveDirectorBox runs it: the follower, then the director's frame.
private struct Face {
    var director: AliveDirector
    var follower: LineFollower
    var conditions = AliveConditions(hour: 15)

    init(_ lines: VoiceLines, seed: UInt64 = 7) {
        director = AliveDirector(seed: seed, start: 0)
        director.clipTimings = timings
        director.speechFace = SpeechFace(raisedBrows: true, wideEyes: true)
        follower = LineFollower(lines)
    }

    mutating func frame(_ lines: VoiceLines, at t: Double, talking: Bool = true, voice: MouthShape? = nil) -> AliveFrame {
        follower.follow(lines, &director, at: t)
        return director.frame(at: t, state: talking ? .talking : .idle, speech: voice, conditions: conditions)
    }
}

/// How far the body and head are from the frame before: a jump shows as a big step.
private func step(_ a: AliveFrame, _ b: AliveFrame) -> Double {
    max(abs(a.headRoll - b.headRoll), abs(a.headX - b.headX), abs(a.headY - b.headY), abs(a.body.torsoRoll - b.body.torsoRoll))
}

@Suite("Her body hears her voice")
struct VoiceLinesTests {
    private let phone = Player(), other = Player()
    private var me: ObjectIdentifier { ObjectIdentifier(phone) }

    // MARK: the players' side

    @Test func aLineMeasuredAfterItBeganIsStillFollowed() throws {
        var lines = VoiceLines()
        let n = lines.build(story)
        #expect(lines.has(story))
        lines.began(story, owner: me, timed: true, at: 5)
        #expect(lines.told(at: 5) == nil)
        lines.built(SpokenLine(systemVoice: story), number: n)
        let told = try #require(lines.told(at: 5.2))
        #expect(told.start == 5 && told.line.text == story)
    }

    @Test func aRepeatedSentenceIsMeasuredOnceAndSaidTwice() throws {
        var lines = VoiceLines()
        lines.make("Yes.")
        lines.waits("Yes.", owner: me)
        lines.waits("Yes.", owner: me)
        lines.began("Yes.", owner: me, timed: true, at: 1)
        let first = try #require(lines.told(at: 1)).id
        lines.began("Yes.", owner: me, timed: true, at: 3)
        #expect(try #require(lines.told(at: 3)).id != first)
    }

    @Test func aLaterBuildOfTheSameWordsWins() throws {
        var lines = VoiceLines()
        let old = lines.build("Hi there."), new = lines.build("Hi there.")
        lines.built(SpokenLine(systemVoice: "Hi there.", lettersPerSecond: 7), number: new)
        lines.built(SpokenLine(systemVoice: "Hi there.", lettersPerSecond: 28), number: old)
        lines.began("Hi there.", owner: me, timed: true, at: 0)
        #expect(try #require(lines.told(at: 0)).line == SpokenLine(systemVoice: "Hi there.", lettersPerSecond: 7))
    }

    @Test func theNextSentenceIsToldAheadOfItsTurn() throws {
        var lines = VoiceLines()
        let first = "The bus comes at nine.", second = "We could walk along the river instead."
        lines.make(first); lines.make(second)
        lines.waits(first, owner: me)
        lines.began(first, owner: me, timed: true, at: 10)
        lines.waits(second, owner: me)
        let plan = SpokenLine(systemVoice: first).plan
        #expect(try #require(lines.told(at: 10 + plan.wordsEnd - VoiceLines.overlap - 0.01)).line.text == first)
        let ahead = try #require(lines.told(at: 10 + plan.wordsEnd - VoiceLines.overlap + 0.21))
        #expect(ahead.line.text == second && abs(ahead.start - 10 - plan.end) < 1e-9)
        lines.began(second, owner: me, timed: true, at: 10 + plan.end + 0.06)
        let now = try #require(lines.told(at: 10 + plan.end + 0.06))
        #expect(now.id == ahead.id && now.start == 10 + plan.end + 0.06)
        // The system voice's length is a guess: nothing is told ahead of its end.
        lines.began(first, owner: me, timed: false, at: 30)
        lines.waits(second, owner: me)
        #expect(try #require(lines.told(at: 60)).line.text == first)
    }

    @Test func stopDropsWhatWaitsAndOnlyItsOwn() throws {
        var lines = VoiceLines()
        lines.make("One is here."); lines.make("Two is here.")
        lines.began("One is here.", owner: me, timed: true, at: 0)
        lines.waits("Two is here.", owner: me)
        lines.stopped(owner: ObjectIdentifier(other))
        lines.ended(owner: ObjectIdentifier(other))
        #expect(lines.cuts == 0 && lines.ends == 0 && lines.told(at: 0.1) != nil)
        lines.stopped(owner: me)
        #expect(lines.cuts == 1 && lines.told(at: 0.1) == nil)
        lines.ended(owner: me)          // the player's own ending, after its Stop: still a Stop
        lines.stopped(owner: me)        // a second Stop with nothing playing
        #expect(lines.cuts == 1 && lines.ends == 0)
        lines.began("Two is here.", owner: me, timed: true, at: 4)
        #expect(try #require(lines.told(at: 4)).start == 4)
        lines.stopped(owner: me)        // the first line of a turn that never played
        lines.waits("One is here.", owner: me)
        lines.stopped(owner: me)
        lines.began("Two is here.", owner: me, timed: true, at: 9)
        #expect(try #require(lines.told(at: 30)).line.text == "Two is here.")   // "One" does not come back
    }

    @Test func aSentenceThatCouldNotPlayIsPassedOver() throws {
        var lines = VoiceLines()
        for s in ["Red one.", "Blue one.", "Green one."] { lines.make(s); lines.waits(s, owner: me) }
        lines.began("Blue one.", owner: me, timed: true, at: 2)
        #expect(try #require(lines.told(at: 30)).line.text == "Green one.")
    }

    @Test func audioWithNoWordsKnownLeavesHerAsSheWas() {
        var lines = VoiceLines()
        lines.make(story)
        lines.began(story, owner: me, timed: true, at: 0)
        lines.began("", owner: me, timed: true, at: 3)
        #expect(lines.told(at: 3) == nil)
    }

    @Test func aPauseHoldsTheLineWhereItWas() throws {
        var lines = VoiceLines()
        lines.make(story)
        lines.began(story, owner: me, timed: true, at: 10)
        lines.paused(owner: me, at: 12)
        #expect(lines.told(at: 12) == nil && lines.cuts == 1)
        lines.resumed(owner: me, at: 40)
        #expect(try #require(lines.told(at: 40)).start == 38)
        lines.resumed(owner: me, at: 41)
        #expect(try #require(lines.told(at: 41)).start == 38)
        lines.paused(owner: me, at: 42)
        lines.stopped(owner: me)
        lines.resumed(owner: me, at: 50)
        #expect(lines.told(at: 50) == nil)
    }

    @Test func theSystemVoiceIsFollowedFromWhenItIsHeard() throws {
        var lines = VoiceLines()
        lines.make("The bus comes at nine.")
        lines.began("The bus comes at nine.", owner: me, timed: false, at: 1)
        lines.heard("Another voice's words.", at: 1.2)
        #expect(try #require(lines.told(at: 2)).start == 1)
        lines.heard("The bus comes at nine.", at: 1.4)
        #expect(try #require(lines.told(at: 2)).start == 1.4)
    }

    @Test func onlyAFewLinesAreKept() {
        var lines = VoiceLines()
        for i in 0..<30 { lines.make("Line \(i).") }
        #expect((0..<30).filter { lines.has("Line \($0).") } == Array(30 - VoiceLines.kept..<30))
    }

    // MARK: a face

    @Test func aFaceThatAppearsMidLineJoinsIt() {
        var lines = VoiceLines()
        lines.make(story)
        lines.began(story, owner: me, timed: true, at: 0)
        var face = Face(lines)
        _ = face.frame(lines, at: 3)
        #expect(face.director.follows(at: 3) && face.director.clipsAhead.allSatisfy { $0.start > 3 })
        // And one that appears after a Stop is not hushed for it, nor told the old line.
        lines.stopped(owner: me)
        var late = Face(lines)
        _ = late.frame(lines, at: 4)
        #expect(!late.director.follows(at: 4))
    }

    /// Runs a face over the story and stops it `into` seconds after a talking clip has begun. Returns the frames after the Stop.
    private func stopped(seed: UInt64, into: Double, told: (inout VoiceLines, ObjectIdentifier) -> Void)
        -> (before: AliveFrame, after: [(t: Double, frame: AliveFrame)], face: Face)? {
        var lines = VoiceLines()
        lines.make(story); lines.make("And there is more to say after it, quite a lot more.")
        var face = Face(lines, seed: seed)
        lines.waits(story, owner: me)
        lines.waits("And there is more to say after it, quite a lot more.", owner: me)
        lines.began(story, owner: me, timed: true, at: 1)
        var clipSince: Double?, last: AliveFrame?
        for i in 0...Int(20 * hz) {
            let t = Double(i) / hz
            if let since = clipSince, t - since >= into, let before = last {
                told(&lines, me)
                var after: [(Double, AliveFrame)] = []
                for k in 0...Int(20 * hz) {
                    let u = t + Double(k) / hz
                    after.append((u, face.frame(lines, at: u, talking: false)))
                    if k == 0 { #expect(!face.director.follows(at: u) && face.director.clipsAhead.isEmpty) }
                }
                return (before, after, face)
            }
            let f = face.frame(lines, at: t)
            if clipSince == nil, f.body.clip != nil { clipSince = t }
            last = f
        }
        return nil
    }

    @Test(arguments: [1, 7, 42, 1234, 98765] as [UInt64], [0.1, 0.5, 1.3]) func stopHushesHerWithinAFrame(seed: UInt64, into: Double) throws {
        let run = try #require(stopped(seed: seed, into: into) { $0.stopped(owner: $1) })
        let at = run.after[0].t
        let shown = try #require(run.before.body.clip)
        let first = try #require(run.after[0].frame.body.clip)
        // No jump in the frame itself, and in the next she is on her way back, faster than the clip plays.
        #expect(first.name == shown.name && abs(first.elapsed - shown.elapsed) < 1.5 / hz)
        let moves = zip(run.after, run.after.dropFirst()).prefix { $0.1.frame.body.clip != nil }
            .map { $0.1.frame.body.clip!.elapsed - $0.0.frame.body.clip!.elapsed }
        #expect(!moves.isEmpty && moves.allSatisfy { abs(abs($0) - BodyLife.hushSpeed / hz) < 1e-6 })
        // Taken back to an end of the clip, where she is upright and only one body shows; still well under a second later.
        let left = try #require(run.after.last { $0.frame.body.clip != nil }), end = left.frame.body.clip!.elapsed
        #expect(end < 2 * BodyLife.hushSpeed / hz || end > timings[shown.name]!.length - 2 * BodyLife.hushSpeed / hz, "\(end)")
        #expect(run.after.allSatisfy { $0.t < at + 0.5 || $0.frame.body.clip == nil })
        var last = run.before
        for (t, f) in run.after {
            #expect(step(last, f) < 0.8, "seed \(seed): she jumps at \(t - at)")
            last = f
        }
    }

    @Test func herVoiceEndingByItselfLetsTheClipEnd() throws {
        let run = try #require(stopped(seed: 7, into: 0.5) { $0.ended(owner: $1) })
        let at = run.after[0].t
        #expect(run.after.contains { $0.t > at + 0.5 && $0.frame.body.clip != nil })
    }

    @Test func aNewLineAfterStopIsFollowed() throws {
        var run = try #require(stopped(seed: 7, into: 0.3) { $0.stopped(owner: $1) })
        var lines = VoiceLines()
        lines.make(story)
        run.face.follower = LineFollower(lines)
        lines.began(story, owner: me, timed: true, at: 60)
        _ = run.face.frame(lines, at: 60)
        #expect(run.face.director.follows(at: 60) && !run.face.director.clipsAhead.isEmpty)
    }

    // MARK: care

    @Test(arguments: [1, 7, 42] as [UInt64]) func aCrisisFlagStillsHerInThatFrame(seed: UInt64) {
        var lines = VoiceLines()
        lines.make(story); lines.make("I am here with you.")
        var face = Face(lines, seed: seed)
        lines.began(story, owner: me, timed: true, at: 1)
        lines.waits("I am here with you.", owner: me)
        var clipSince: Double?, flagged: Double?, heads: [AliveFrame] = []
        for i in 0...Int(40 * hz) {
            let t = Double(i) / hz
            if flagged == nil, let since = clipSince, t - since > 0.4 {
                flagged = t
                face.conditions.care = true
                face.director.cue(.greeting, at: t)
            }
            // Her voice goes on, and the queue with it: a made-up mouth, loud and quiet.
            if t == 20 { lines.began("I am here with you.", owner: me, timed: true, at: t) }
            let open = 0.5 + 0.5 * sin(t * 9)
            let f = face.frame(lines, at: t, voice: MouthShape(mouth: .a, open: open))
            if clipSince == nil, f.body.clip != nil { clipSince = t }
            guard let flagged else { continue }
            #expect(f.body.clip == nil && f.body.fidget == nil && !face.director.follows(at: t), "seed \(seed) at \(t)")
            #expect(face.director.clipsAhead.isEmpty && f.brows == .none && f.eyes != .surprised)
            if t > flagged + 3 { heads.append(f) }
        }
        #expect(clipSince != nil && !heads.isEmpty)
        // Settled: only the slow drift is left, no dip on her words.
        let y = heads.map(\.headY)
        #expect(y.max()! - y.min()! < 1.3, "seed \(seed): \(y.max()! - y.min()!)")
        #expect(zip(heads, heads.dropFirst()).allSatisfy { step($0, $1) < 0.06 })
        #expect(heads.allSatisfy { abs($0.body.leanIn) < 0.01 && abs($0.body.weight) < 0.05 })
    }

    // MARK: Reduce Motion, Low Power, Always On

    @Test(arguments: ["reduceMotion", "lowPower", "luminanceReduced"]) func aCalmStillNeverFollowsALine(_ name: String) {
        var lines = VoiceLines()
        lines.make(story)
        var told = Face(lines), quiet = Face(lines)
        var c = AliveConditions(hour: 15)
        switch name {
        case "reduceMotion": c.reduceMotion = true
        case "lowPower": c.lowPower = true
        default: c.luminanceReduced = true
        }
        told.conditions = c
        quiet.conditions = c
        lines.began(story, owner: me, timed: true, at: 1)
        for i in 0...Int(16 * hz) {
            let t = Double(i) / hz
            let a = told.frame(lines, at: t), b = quiet.frame(VoiceLines(), at: t)
            #expect(a == b, "\(name) at \(t): the line moved her")   // her breath, blinks and mouth as without a line
            #expect(a.body.clip == nil && a.headRoll == 0 && a.headY == 0 && a.body.torsoRoll == 0)
        }
    }

    // MARK: the UI test's own sentences

    @Test func theMadeUpSentencesOfTheUITestMoveHer() {
        let text = MadeUpSpeech.uiTestSentence, pcm = PCM16.samples(MadeUpSpeech.uiTestClip(syllables: 10))
        #expect(!text.contains("Amika") && text.split(separator: " ").count == 7)
        var lines = VoiceLines()
        let n = lines.build(text)
        let line = SpokenLine(text: text, samples: pcm, rate: 24_000)
        lines.built(line, number: n)
        for _ in 0..<3 { lines.waits(text, owner: me) }
        var face = Face(lines), moved = 0.0, begun = 0
        var next = 1.0
        for i in 0...Int(24 * hz) {
            let t = Double(i) / hz
            if t >= next {
                if begun < 3 { lines.began(text, owner: me, timed: true, at: t); next = t + line.plan.end } else if begun == 3 { lines.ended(owner: me); next = .infinity }
                begun += 1
            }
            _ = face.frame(lines, at: t)
            moved = max(moved, face.director.lineMove(at: t))
        }
        #expect(moved > 0.6, "\(moved)")   // the UI test asks for half of it
        #expect(face.follower.told == 3 && face.follower.cutOff == 0)
        #expect(!face.director.follows(at: 24) && face.director.lineMove(at: 24) == 0)
    }
}

/// Source scan (like VoiceRouteTests): the players make their one call at each point, in the order that matters. The app's
/// Swift is not compiled on Linux; the simulator's test is VoiceBodyUITests.
@Suite("Her players tell her body")
struct VoiceLinesWiringTests {
    private static let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()

    private func source(_ path: String) throws -> String {
        try String(contentsOf: Self.repo.appendingPathComponent(path), encoding: .utf8)
    }

    /// The text from `start` to the next `end`.
    private func part(_ text: String, _ start: String, to end: String) throws -> String {
        let a = try #require(text.range(of: start), "\(start)")
        let b = try #require(text.range(of: end, range: a.upperBound..<text.endIndex), "\(end) after \(start)")
        return String(text[a.lowerBound..<b.lowerBound])
    }

    private func inOrder(_ text: String, _ marks: [String]) {
        var from = text.startIndex
        for m in marks {
            guard let r = text.range(of: m, range: from..<text.endIndex) else { Issue.record("no \(m), or out of order"); return }
            from = r.upperBound
        }
    }

    @Test func theStreamedReplyTellsHerBody() throws {
        let all = try source("AmikaPhone/Services/StreamingRelay.swift")
        let voice = try part(all, "final class PhoneStreamVoice", to: "final class StreamingRelay")
        inOrder(try part(voice, "func enqueue(text: String", to: "\n    }"), ["AliveVoice.shared.waits(text, rate:", "playNext()"])
        inOrder(try part(voice, "func enqueue(_ pcm: Data", to: "\n    }"), ["AliveVoice.shared.waits(text, pcm: pcm", "playNext()"])
        inOrder(try part(voice, "func playNext()", to: "\n    }"),
                ["next.play()", "if played {", "AliveVoice.shared.starts(text, pcm: pcm", "speech.speak(utterance)", "AliveVoice.shared.starts(text, rate: utterance.rate"])
        #expect(try part(voice, "func pause()", to: "\n    }").contains("AliveVoice.shared.paused(owner: self)"))
        #expect(try part(voice, "func resume()", to: "\n    }").contains("AliveVoice.shared.resumed(owner: self)"))
        // Stop: the sentences that wait are dropped, her body stops, then releaseWaiters (whose "ended" is then nothing).
        inOrder(try part(voice, "    func stop()", to: "\n    }"),
                ["waiting.removeAll()", "AliveVoice.shared.stopped(owner: self)", "releaseWaiters()"])
        #expect(try part(voice, "private func releaseWaiters()", to: "\n    }").contains("AliveVoice.shared.ended(owner: self)"))
        #expect(all.contains("voice.enqueue(audio, words: BrainHeard.words(sentence.text), text: sentence.text, feeling: feeling)"))
    }

    @Test func herOtherVoiceOnTheIPhoneTellsHerBody() throws {
        let file = try source("AmikaPhone/Services/PhoneAlwaysListening.swift")
        let voice = try part(file, "final class PhoneVoice", to: "final class PhoneListening")
        inOrder(voice, ["AliveVoice.shared.starts(text, pcm: audio", "if p.play() { return }", "speech.speak(utterance)",
                        "AliveVoice.shared.starts(text, rate: utterance.rate", "generation.ends(number)", "AliveVoice.shared.ended(owner: self)",
                        "func stop()", "AliveVoice.shared.stopped(owner: self)", "player?.stop()", "finish(number)"])
        let lite = try source("AmikaPhone/Services/LiteVoice.swift")
        inOrder(lite, ["if !CheckupSeal.active {", "AliveVoice.shared.made(text, tokens: speech.tokens", "return (speech.pcm16"])
    }

    @Test func aFaceReadsCareAndTheLinesBeforeItsFrame() throws {
        let file = try source("Shared/AliveAvatar.swift")
        let frame = try part(file, "func frame(at date: Date, state: PetState", to: "/// A touch on her (AliveCue.touch)")
        inOrder(frame, ["AliveCareSource.now { conditions.care = true }", "director.clipTimings = speechArt.clips",
                        "director.speechFace = speechArt.face", "follower.follow(AliveVoice.shared.lines", "director.frame(at:"])
        // Safe Mode's one still picture asks no director for a frame, on a face and in the floating window.
        #expect(file.contains("let alive = resting ? AliveDirector.still(state)"))
        let float = try source("AmikaPhone/Float/FloatRenderer.swift")
        #expect(float.contains("speech: still || !floating ? nil : drawn?.speechArt)") && float.contains("if resting || conditions.heat >= .serious { alive = AliveDirector.still(shown, care: conditions.care) }"))
        // A crisis flag is read at the next frame, not up to a second later.
        let flag = try part(try source("AmikaPhone/Interaction/HeartRelay.swift"), "static func turnRead(", to: "\n    }")
        #expect(flag.contains("AliveCareSource.refresh()"))
    }

    @Test func theWatchAndTheMacDoNotTellHerBody() throws {
        for dir in ["AmikaWatch", "AmikaMac"] {
            let files = FileManager.default.enumerator(at: Self.repo.appendingPathComponent(dir), includingPropertiesForKeys: nil)
            for case let url as URL in try #require(files) where url.pathExtension == "swift" {
                #expect(!(try String(contentsOf: url, encoding: .utf8)).contains("AliveVoice"), "\(url.lastPathComponent)")
            }
        }
    }
}
