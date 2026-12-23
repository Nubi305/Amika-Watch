import Foundation
import Testing
@testable import AmikaCore

/// Her gestures as whole-figure clips with her live head on top, and her contrapposto weight shifts (alive-body step 5,
/// re-aimed by the lead; docs/research/POSE_RULES.md). Made-up clips only (BodyRigFramesTests.manifest); no art.
@Suite("Body clips and contrapposto")
struct BodyClipTests {
    static func run(_ state: PetState, seconds: Double, seed: UInt64 = 5, care: Bool = false) -> [AliveFrame] {
        var director = AliveDirector(seed: seed, start: 0)
        return AliveBodyTests.run(&director, seconds: seconds, state: state,
                                  conditions: AliveConditions(hour: 15, care: care))
    }

    /// 30 fps from 0 for `seconds`, cues given at their times (and touches), every clip drawn 2 s long.
    static func play(_ state: PetState = .talking, seconds: Double, cues: [(Double, BodyCue)] = [],
                     touches: [Double] = [], states: [(Double, PetState)] = [],
                     conditions: AliveConditions = AliveConditions(hour: 15),
                     lengths: [BodyClipName: TimeInterval] = Dictionary(uniqueKeysWithValues: BodyClipName.allCases.map { ($0, 2.0) }),
                     seed: UInt64 = 5) -> [(t: Double, frame: AliveFrame)] {
        var director = AliveDirector(seed: seed, start: 0)
        director.clipLengths = lengths
        var out: [(Double, AliveFrame)] = []
        var shown = state
        for i in 0..<Int(seconds * 30) {
            let t = Double(i) / 30
            for (at, cue) in cues where abs(at - t) < 1.0 / 60 { director.cue(cue, at: t) }
            for at in touches where abs(at - t) < 1.0 / 60 { director.attend(x: 0.1, y: 0.2, at: t) }
            for (at, s) in states where abs(at - t) < 1.0 / 60 { shown = s }
            out.append((t, director.frame(at: t, state: shown, conditions: conditions)))
        }
        return out
    }

    /// When each clip started, and its name.
    static func starts(_ frames: [(t: Double, frame: AliveFrame)]) -> [(t: Double, name: BodyClipName)] {
        var out: [(Double, BodyClipName)] = []
        var before: ClipNow?
        for (t, f) in frames {
            if let c = f.body.clip, before == nil || before!.name != c.name || c.elapsed < before!.elapsed { out.append((t, c.name)) }
            before = f.body.clip
        }
        return out
    }

    // MARK: contrapposto

    @Test func herHipRisesOnTheWeightLegAndHerShouldersTiltTheOtherWay() {
        let frames = Self.run(.idle, seconds: 40)
        var checked = 0
        // Where she stands on it: on the way there her shoulders come after her hips.
        for (i, f) in frames.enumerated() where i > 15 && abs(f.body.weight) > 0.4 && abs(f.body.weight - frames[i - 15].body.weight) < 0.05 {
            let j = BodyJoints.posed(f)
            let side = f.body.weight > 0 ? 1.0 : -1   // 1: weight on her screen-right leg
            // y down: the weight side's hip is higher (smaller y), its shoulder lower (larger y).
            #expect((j.hipRight.y - j.hipLeft.y) * side < 0)
            #expect((j.shoulderRight.y - j.shoulderLeft.y) * side > 0)
            // The relaxed knee bends: it sits further off the hip-to-ankle line than the weight knee.
            func bend(_ hip: VPoint, _ knee: VPoint, _ ankle: VPoint) -> Double { abs((knee - hip.mix(ankle, 0.5)).x) }
            let left = bend(j.hipLeft, j.kneeLeft, j.ankleLeft), right = bend(j.hipRight, j.kneeRight, j.ankleRight)
            #expect((side > 0 ? left : right) > (side > 0 ? right : left))
            checked += 1
        }
        #expect(checked > 300)
    }

    @Test func herWeightMovesEveryFewSecondsNeverSymmetric() {
        let frames = Self.run(.working, seconds: 600)   // no fidget or clip holds the weight here
        let w = frames.map(\.body.weight)
        // MOTION_SPEC: leg to leg every 10-25 s, never within 8 s: three to six a minute.
        var crossings: [Int] = []
        for i in 1..<w.count where (w[i - 1] < 0) != (w[i] < 0) { crossings.append(i) }
        let perMinute = Double(crossings.count) / 10
        print(String(format: "MOTION-SPEC weight shifts: %.1f/min", perMinute))
        #expect(perMinute >= 3 && perMinute <= 6, "\(perMinute) shifts a minute")
        let gaps = zip(crossings, crossings.dropFirst()).map { Double($1 - $0) / 30 }
        #expect(gaps.allSatisfy { $0 >= 7 && $0 <= 27 }, "gaps \(gaps)")
        // Never back to both feet: after the first shift, hardly a frame near the middle (only passing through).
        let afterStart = w.dropFirst(4 * 30)
        #expect(Double(afterStart.filter { abs($0) < 0.1 }.count) / Double(afterStart.count) < 0.15)
        // Not a metronome: the deepest share on each leg differs from one shift to the next.
        var peaks: [Double] = []
        var current = 0.0
        for x in w { if (x < 0) != (current < 0), current != 0 { peaks.append(abs(current)); current = 0 }; if abs(x) > abs(current) { current = x } }
        #expect(Set(peaks.map { ($0 * 100).rounded() }).count >= peaks.count / 2)
    }

    // MARK: what she gestures at

    @Test func herWordsAndYoursGiveTheCue() {
        let cases: [(String?, String?, BodyCue?)] = [
            ("Hi Amika!", "Hi! How was your day?", .greeting),
            ("good morning", "Morning, sleepyhead.", .greeting),
            ("Thank you so much", "Any time.", .thanked),
            ("thanks!", "Of course!", .thanked),
            ("You\u{2019}re so cute", "Stop it...", .shy),
            ("haha you're such a dork", "Hey!", .teased),
            ("what's 2+2", "Four. Hehe, too easy.", .playful),
            ("what is the capital of Peru?", "Hmm, I don't know that one.", .dontKnow),
            ("what's on today", "I\u{2019}m not sure, want me to check?", .dontKnow),
            ("I had a long day", "Do you want to talk about it?", .askBack),
            ("set a timer for ten minutes", "Done, ten minutes.", nil),
            ("this is a typo", "Thinking...", nil),
            (nil, nil, nil),
        ]
        for (heard, reply, cue) in cases { #expect(BodyCue.of(heard: heard, reply: reply) == cue, "\(heard ?? "-")") }
        // Words, not pieces of words: "this" is not "hi", "they" is not "hey".
        #expect(BodyCue.of(heard: "this and they", reply: "ok") == nil)
    }

    @Test func eachCueHasTheClipsTheLeadAskedFor() {
        #expect(BodyCue.greeting.clips == [.wave])
        #expect(BodyCue.touched.clips == [.chest] && BodyCue.thanked.clips == [.chest])
        #expect(Set(BodyCue.shy.clips) == [.hair, .clasped] && Set(BodyCue.teased.clips) == [.hair, .hips])
        #expect(BodyCue.playful.clips == [.hips] && BodyCue.dontKnow.clips == [.shrug])
        #expect(BodyCue.thinking.clips == [.chin] && BodyCue.askBack.clips == [.chin])
        #expect(BodyCue.listening.clips == [.listenNod])
        // Every clip but the walk (Home's wander plays that one while she walks) answers some cue.
        #expect(Set(BodyCue.allCases.flatMap(\.clips)) == Set(BodyClipName.allCases).subtracting([.walk, .laugh, .standShift] + BodyClipName.talking))
    }

    // MARK: the director

    @Test func aCuePlaysItsClipOnceAndOnlyWhenThePackDrawsIt() {
        let frames = Self.play(seconds: 6, cues: [(1, .greeting)])
        let s = Self.starts(frames)
        #expect(s.count == 1 && s[0].name == .wave && abs(s[0].t - 1 - BodyLife.settleTime) < 0.05)
        let playing = frames.filter { $0.frame.body.clip != nil }
        #expect(abs(Double(playing.count) / 30 - 2) < 0.1)   // as long as the pack's clip
        // No cue, no clip; a pack without the clip, none.
        #expect(Self.play(seconds: 30).allSatisfy { $0.frame.body.clip == nil })
        #expect(Self.play(seconds: 6, cues: [(1, .greeting)], lengths: [.chest: 2]).allSatisfy { $0.frame.body.clip == nil })
        // Of two clips that suit, only the one the pack has.
        let shy = Self.starts(Self.play(seconds: 4, cues: [(1, .shy)], lengths: [.clasped: 1.5]))
        #expect(shy.map(\.name) == [.clasped])
    }

    @Test func atMostOneClipEveryEightToSixteenSeconds() {
        for seed in [1, 2, 3] as [UInt64] {
            let cues = stride(from: 0.5, to: 150, by: 1.0).map { ($0, BodyCue.greeting) }
            let s = Self.starts(Self.play(seconds: 150, cues: cues, seed: seed))
            #expect(s.count >= 9 && s.count <= 19, "seed \(seed)")
            for (a, b) in zip(s, s.dropFirst()) {
                #expect(b.t - a.t >= 8 - 0.05 && b.t - a.t <= 17.1, "seed \(seed)")
            }
        }
    }

    @Test func aCueThatCannotPlayIsDroppedAfterThreeSeconds() {
        // The first clip at 1 s; a cue at 5 s finds none allowed and is gone long before the next is.
        let s = Self.starts(Self.play(seconds: 60, cues: [(1, .greeting), (5, .thanked)]))
        #expect(s.map(\.name) == [.wave])
    }

    @Test func touchesThanksAndThinkingBringTheirClips() {
        #expect(Self.starts(Self.play(.idle, seconds: 4, touches: [1])).map(\.name) == [.chest])
        let thinking = Self.starts(Self.play(.idle, seconds: 6, states: [(1, .thinking)]))
        #expect(thinking.map(\.name) == [.chin] && abs(thinking[0].t - (1 + BodyLife.thinkingCueAfter + BodyLife.settleTime)) < 0.05)
        // A short think (an answer in a second) brings nothing.
        #expect(Self.play(.idle, seconds: 6, states: [(1, .thinking), (2, .talking)]).allSatisfy { $0.frame.body.clip == nil })
        #expect(Self.starts(Self.play(seconds: 4, cues: [(1, .dontKnow)])).map(\.name) == [.shrug])
        #expect(Self.starts(Self.play(seconds: 4, cues: [(1, .playful)])).map(\.name) == [.hips])
    }

    @Test func noClipInCareOrAsACalmStill() {
        let care = AliveConditions(hour: 15, care: true)
        #expect(Self.play(seconds: 6, cues: [(1, .greeting)], touches: [2], conditions: care)
            .allSatisfy { $0.frame.body.clip == nil })
        for calm in [AliveConditions(reduceMotion: true, luminanceReduced: false, lowPower: false),
                     AliveConditions(reduceMotion: false, luminanceReduced: true, lowPower: false),
                     AliveConditions(reduceMotion: false, luminanceReduced: false, lowPower: true)] {
            #expect(Self.play(seconds: 6, cues: [(1, .greeting)], conditions: calm).allSatisfy { $0.frame.body.clip == nil })
        }
        // A care turn starting mid-clip ends it.
        var director = AliveDirector(seed: 5, start: 0)
        director.clipLengths = [.wave: 3]
        _ = director.frame(at: 0, state: .talking)
        director.cue(.greeting, at: 0.5)
        _ = director.frame(at: 0.6, state: .talking)
        #expect(director.frame(at: 0.9, state: .talking).body.clip?.name == .wave)
        #expect(director.frame(at: 1.0, state: .talking, conditions: AliveConditions(care: true)).body.clip == nil)
    }

    @Test func careFromTheRealLedgerStopsEveryClipAndCue() {
        // The iPhone's ledger as a flagged turn leaves it, then as a clear one does.
        var ledger = SpeaksFirstLedger()
        let t0 = Date(timeIntervalSinceReferenceDate: 800_000_000)
        var now = t0.addingTimeInterval(30)
        ledger.turnEnded(.flagged, at: t0)
        #expect(AliveConditions.care(ledger: ledger, at: now))
        let held = AliveConditions(hour: 15, care: AliveConditions.care(ledger: ledger, at: now))
        let frames = Self.play(.idle, seconds: 8, cues: [(1, .greeting), (2, .thanked)], touches: [3],
                               states: [(4, .thinking)], conditions: held)
        #expect(frames.allSatisfy { $0.frame.body.clip == nil && $0.frame.body.fidget == nil })
        // A clear turn the same evening ends the hold, not the episode (care-after); one after the check-in's morning does.
        ledger.turnEnded(.clear, at: t0.addingTimeInterval(60))
        now = t0.addingTimeInterval(90)
        #expect(!ledger.careHold && AliveConditions.care(ledger: ledger, at: now))
        ledger.turnEnded(.clear, at: t0.addingTimeInterval(3 * 86400))
        now = t0.addingTimeInterval(3 * 86400 + 30)
        #expect(!AliveConditions.care(ledger: ledger, at: now))
        let clear = AliveConditions(hour: 15, care: AliveConditions.care(ledger: ledger, at: now))
        #expect(Self.starts(Self.play(seconds: 4, cues: [(1, .greeting)], conditions: clear)).map(\.name) == [.wave])
        // A cue given in care does not wait for care to lift.
        var director = AliveDirector(seed: 5, start: 0)
        director.clipLengths = [.wave: 2]
        director.cue(.greeting, at: 0)
        _ = director.frame(at: 0.1, state: .talking, conditions: held)
        #expect(director.frame(at: 0.2, state: .talking, conditions: clear).body.clip == nil)
    }

    @Test func aClipHoldsHerWeightWhereItWas() {
        let frames = Self.play(seconds: 5, cues: [(1, .greeting)])
        let during = frames.filter { $0.frame.body.clip != nil }.map(\.frame.body.weight)
        let first = during.first!
        // The spring may still settle a little; no new shift starts (it stays on the same leg, nearly the same).
        #expect(during.allSatisfy { ($0 < 0) == (first < 0) || abs($0) < 0.05 })
    }

    // MARK: clips in a pack

    static func clip(_ name: BodyClipName) throws -> AliveManifest.BodyClip {
        try #require(try BodyRigFramesTests.manifest().clip(name))
    }

    @Test func aClipPlaysItsFramesOnceFadingInAndOut() throws {
        let c = try Self.clip(.wave)   // holds 2, 2, 3, 3, 2, 2; fades 4 and 4, played as 2 and 2
        #expect(abs(c.length - 14.0 / 24) < 1e-12)
        func at(_ frame: Int) -> (frame: Int, opacity: Double)? { c.play(elapsed: (Double(frame) + 0.5) / 24) }
        #expect(at(0)?.frame == 0 && at(0)?.opacity == 0.5 && at(1)?.opacity == 1)
        #expect(at(2)?.frame == 1 && at(4)?.frame == 2 && at(7)?.frame == 3 && at(10)?.frame == 4 && at(12)?.frame == 5)
        #expect(at(13)?.frame == 5 && at(13)?.opacity == 0.5)
        #expect(at(14) == nil && c.play(elapsed: -0.1) == nil)
        let m = try BodyRigFramesTests.manifest()
        #expect(m.clipLengths == [.wave: 14.0 / 24, .chest: 0.5])
    }

    @Test func badClipsAreRefused() throws {
        let good = try Self.clip(.chest)
        var bad: [AliveManifest.BodyClip] = []
        var c = good; c.name = "dance"; bad.append(c)
        c = good; c.frames = []; c.neckTrack = []; bad.append(c)
        c = good; c.frames[0].hold = 0; bad.append(c)
        c = good; c.frames[1].hold = 7; bad.append(c)
        c = good; c.neckTrack.removeLast(); bad.append(c)
        c = good; c.neckTrack[0].angle = 60; bad.append(c)
        c = good; c.canvas.width = 0; bad.append(c)
        c = good; c.fadeIn = 30; bad.append(c)
        c = good; c.feather = -1; bad.append(c)
        #expect(good.problem() == nil)
        for clip in bad { #expect(clip.problem() != nil, "\(clip)") }
        // In a pack: refused without a body, twice the same name, or a frame file that is not a plain name.
        var m = try BodyRigFramesTests.manifest()
        #expect(throws: Never.self) { try m.validate() }
        m.clips?.append(good)
        #expect(throws: (any Error).self) { try m.validate() }
        m = try BodyRigFramesTests.manifest()
        m.clips?[1].frames[0].file = "../c.png"
        #expect(throws: (any Error).self) { try m.validate() }
        m = try BodyRigFramesTests.manifest()
        m.body = nil
        #expect(throws: (any Error).self) { try m.validate() }
    }

    @Test func aPlayingClipCoversHerBodyAndHerLiveHeadRidesItsNeck() throws {
        let m = try BodyRigFramesTests.manifest()
        let rig = try #require(m.body)
        let neck = VPoint(rig.joints["neck"]!.x, rig.joints["neck"]!.y)
        var f = AliveDirector.still(.talking)
        f.mouth = .a
        f.headRoll = 6
        let idle = try #require(m.bodyDrawList(for: f))
        let idleHead = try #require(idle.first { $0.file == "head.png" })
        f.body.clip = ClipNow(name: .chest, elapsed: 0.25)   // frame 2 (index 2), fully in
        let list = try #require(m.bodyDrawList(for: f))
        let files = list.map(\.file)
        let clipAt = try #require(files.firstIndex(of: "c_chest_3.png"))
        // The clip covers the canvas, solid; everything of the idle body under it is gone; the head and face on top.
        #expect(list[clipAt].rect == VRect(x: 0, y: 0, width: 600, height: 1000) && list[clipAt].opacity == 1)
        #expect(list[..<clipAt].allSatisfy { $0.opacity == 0 })
        // The frame's front (the hand over her head) is drawn last of all, where the frame is, as solid as it.
        #expect(list.last?.file == "c_chest_3_front.png" && list.last?.rect == list[clipAt].rect)
        #expect(list.last?.opacity == list[clipAt].opacity && list.last?.transform == .identity)
        let top = list[(clipAt + 1)..<(list.count - 1)]
        #expect(top.first?.file == "head.png" && top.contains { $0.file == "mouth_a.png" })
        #expect(top.allSatisfy { $0.opacity > 0 && $0.transform == top.first!.transform })
        #expect(top.first?.feather == AliveManifest.BodyClip.defaultFeather && top.dropFirst().allSatisfy { $0.feather == 0 })
        #expect(list.count == idle.count + 2)
        // The app's clip cache is told the same frame the list draws.
        let shown = try #require(m.playingClipFrame(for: f))
        #expect(shown.clip == "chest" && shown.frames[shown.index].file == "c_chest_3.png")
        // Her neck sits on the frame's neck point; her head keeps its own tilt, plus the frame's angle.
        let head = top.first!.transform
        let at = head.apply(neck)
        #expect(abs(at.x - 294) < 1e-9 && abs(at.y - 243) < 1e-9)
        let turn = atan2(head.b, head.a) * 180 / .pi, idleTurn = atan2(idleHead.transform.b, idleHead.transform.a) * 180 / .pi
        #expect(abs(turn - (idleTurn - 5)) < 1e-9)
        // Fading in: the idle body stays whole under it, the head is half way from its idle place to the neck point.
        f.body.clip = ClipNow(name: .chest, elapsed: 0.5 / 24)   // the first frame: half solid
        let early = try #require(m.bodyDrawList(for: f))
        let clip1 = try #require(early.first { $0.file == "c_chest_1.png" })
        #expect(clip1.opacity == 0.5)
        #expect(early.filter { $0.file == "torso.png" }.allSatisfy { $0.opacity == 1 })
        let mid = early.first { $0.file == "head.png" }!.transform.apply(neck)
        let idleAt = idleHead.transform.apply(neck)
        #expect(abs(mid.x - (idleAt.x + (300 - idleAt.x) / 2)) < 1e-9 && abs(mid.y - (idleAt.y + (240 - idleAt.y) / 2)) < 1e-9)
        // The clip's own canvas is scaled to the pack's (the wave is drawn at half size).
        f.body.clip = ClipNow(name: .wave, elapsed: 0.2)   // frame index 2: neck (153, 121) -> (306, 242)
        let wave = try #require(m.bodyDrawList(for: f))
        let p = wave.first { $0.file == "head.png" }!.transform.apply(neck)
        #expect(abs(p.x - 306) < 1e-9 && abs(p.y - 242) < 1e-9)
        #expect(wave.first { $0.file == "head.png" }?.feather == 10)
        // Over, or a clip the pack does not draw: the idle body as it is.
        f.body.clip = ClipNow(name: .chest, elapsed: 0.6)
        #expect(m.bodyDrawList(for: f) == idle && m.playingClipFrame(for: f) == nil)
        f.body.clip = ClipNow(name: .shrug, elapsed: 0.2)
        #expect(m.bodyDrawList(for: f) == idle)
    }

    @Test func herHeadKeepsItsSizeAllTheWayOntoAClip() throws {
        // Mixing the matrices would shrink her head part way through a turn (cos 22.5° at half of 45°); the angle mixes.
        var m = try BodyRigFramesTests.manifest()
        m.clips?[1].neckTrack[0].angle = 45
        var f = AliveDirector.still(.talking)
        let idle = try #require(m.bodyDrawList(for: f)?.first { $0.file == "head.png" }).transform.lengthScale
        for e in [0.5, 1.5, 2.5] {
            f.body.clip = ClipNow(name: .chest, elapsed: e / 24)
            let head = try #require(m.bodyDrawList(for: f)?.first { $0.file == "head.png" })
            #expect(abs(head.transform.lengthScale - idle) < 1e-9)
        }
    }

    func frames(_ files: [String]) -> [AliveManifest.BodyClip.Frame] { files.map { .init(file: $0, hold: 1) } }

    @Test func aFrameCanCarryAFrontThatLiesOverHerHead() throws {
        // Decoded from the manifest, optional.
        let clip = try JSONDecoder().decode(AliveManifest.BodyClip.self, from: Data("""
        {"name": "hair", "canvas": {"width": 600, "height": 1000},
         "frames": [{"file": "clip_hair_04.png", "hold": 3}, {"file": "clip_hair_05.png", "hold": 6, "front": "clip_hair_05_front.png"}],
         "neck_track": [{"x": 300, "y": 240, "angle": 0}, {"x": 300, "y": 240, "angle": 2}]}
        """.utf8))
        #expect(clip.frames.map(\.front) == [nil, "clip_hair_05_front.png"])
        #expect(clip.problem() == nil)
        // A front is a plain PNG name in the pack, like a frame.
        for bad in ["../x.png", ".front.png", "a/b.png", "front.jpg", ""] {
            var c = clip
            c.frames[1].front = bad
            #expect(c.problem() == "clip hair: front of clip_hair_05.png", "\(bad)")
        }
        // A pack without the front file loses the clip whole (her hand would be lost under her head).
        let m = try BodyRigFramesTests.manifest()
        let all = Set(ArtPackImport.drawnFiles(m).files.union(ArtPackImport.drawnFiles(m).clipFrames))
        #expect(m.keepingClips { all.contains($0) }.clips?.map(\.name) == ["wave", "chest"])
        #expect(m.keepingClips { all.contains($0) && $0 != "c_chest_3_front.png" }.clips?.map(\.name) == ["wave"])
    }

    @Test func clipFramesStayWithinTheCap() {
        // 240 frames of 10 MB each against a 64 MB cap: never more than the cap, played frames gone, a few ahead.
        var cache = ClipFrameCache<String>(capBytes: 64 * 1024 * 1024, ahead: 3)
        let files = (0..<240).map { "f\($0).png" }
        var loads = 0
        for i in 0..<240 {
            let shown = cache.frame(clip: "wave", index: i, frames: frames(files)) { f in loads += 1; return (f.file, 10 * 1024 * 1024) }
            #expect(shown == files[i])
            #expect(cache.bytes <= cache.capBytes && cache.indices.first == i && cache.indices.count <= 4)
        }
        #expect(loads == 240)   // each frame decoded once
        // A frame bigger than the cap still shows, alone.
        var small = ClipFrameCache<String>(capBytes: 15, ahead: 3)
        #expect(small.frame(clip: "a", index: 0, frames: frames(["x", "y"])) { ($0.file, 20) } == "x" && small.indices == [0])
        // A frame that will not decode keeps the last good one; another clip, or clear(), empties it.
        var held = ClipFrameCache<String>(ahead: 1)
        _ = held.frame(clip: "chin", index: 0, frames: frames(["a", "b", "c"])) { $0.file == "b" ? nil : ($0.file, 1) }
        #expect(held.frame(clip: "chin", index: 1, frames: frames(["a", "b", "c"])) { $0.file == "b" ? nil : ($0.file, 1) } == "a")
        #expect(held.frame(clip: "hips", index: 0, frames: frames(["h"])) { _ in nil } == nil && held.bytes == 0)
        held.clear()
        #expect(held.clip == nil && held.indices.isEmpty)
    }

    @Test func aPackKeepsOnlyClipsWhoseFramesItHas() throws {
        let m = try BodyRigFramesTests.manifest()
        let kept = m.keepingClips { $0.hasPrefix("c_chest") }
        #expect(kept.clips?.map(\.name) == ["chest"] && kept.clipLengths.keys.sorted { $0.rawValue < $1.rawValue } == [.chest])
        // Through the store, as the apps load it.
        let store = ArtPackStore(root: FileManager.default.temporaryDirectory.appendingPathComponent("clips-\(UUID().uuidString)"))
        defer { store.deleteAll() }
        var manifest = m
        manifest.target = "watch-41"
        let json = try JSONEncoder().encode(manifest)
        let names = ["base.png"] + (1...4).map { "c_chest_\($0).png" } + ["c_chest_3_front.png", "c_wave_1.png"]
        let files = [ArtPackTests.file("manifest.json", String(decoding: json, as: UTF8.self))]
            + names.map { ArtPackTests.file($0, "made-up \($0)") }
        let target = ArtPackIndex.Target(method: "layers", files: files.map(\.0))
        let version = ArtPackTests.version("clips")
        for (file, data) in files { try store.stage(version: version, target: "watch-41", file: file, data: data) }
        try store.commit(version: version, targets: ["watch-41": target])
        let loaded = try #require(store.manifest(target: "watch-41"))
        #expect(loaded.clips?.map(\.name) == ["chest"])
    }

    @Test func aSkinnedArmIsDrawnOnlyWhereItCanReach() throws {
        let m = try BodyRigFramesTests.manifest()
        let rig = try #require(m.body)
        var part = try #require(rig.parts.first { $0.bone == "arm_right" })
        // The painting: a box around her right arm's joints (the fixture's part is a small stand-in).
        let js = ["shoulder_right", "elbow_right", "wrist_right"].compactMap { rig.joints[$0] }
        part.x = (js.map(\.x).min() ?? 0) - 30
        part.y = (js.map(\.y).min() ?? 0) - 10
        part.width = (js.map(\.x).max() ?? 0) + 30 - part.x
        part.height = (js.map(\.y).max() ?? 0) + 30 - part.y
        let arm = try #require(rig.armSkin(for: part))
        var f = AliveDirector.still(.idle)
        f.body.handRight = ArmPose.hairTuck.targets.right
        f.body.torsoRoll = 1.6
        f.body.hipX = 4
        let bones = try #require(rig.armBones(for: part, joints: BodyJoints.posed(f)))
        let reach = rig.armReach(for: part, bones: bones)
        // Every painted pixel, bent, lands inside the box; the box is far smaller than the canvas.
        for y in stride(from: part.y + 0.5, to: part.y + part.height, by: 1) {
            for x in stride(from: part.x + 0.5, to: part.x + part.width, by: 1) {
                let q = arm.forward(VPoint(x, y), bones)
                #expect(q.x >= reach.x && q.y >= reach.y && q.x <= reach.x + reach.width && q.y <= reach.y + reach.height)
            }
        }
        #expect(reach.width * reach.height < 0.25 * m.canvas.width * m.canvas.height)
    }

    @Test func herPaintedArmOnlySways() throws {
        let m = try BodyRigFramesTests.manifest()
        let rig = try #require(m.body)
        let part = try #require(rig.parts.first { $0.bone == "arm_right" })
        let arm = try #require(rig.armSkin(for: part))
        for arms in [ArmPose.raise, .stretch, .hairTuck, .clasp, .rest] {
            var f = AliveDirector.still(.idle)
            let t = arms.targets
            f.body.handLeft = t.left
            f.body.handRight = t.right
            let joints = BodyJoints.posed(f)
            let bones = try #require(rig.armBones(for: part, joints: joints))
            // Back from the bones: how far the upper arm and the forearm turned.
            func turn(_ x: VTransform, _ y: VTransform) -> Double {
                AliveManifest.BodyRig.wrapped((atan2(x.b, x.a) - atan2(y.b, y.a)) * 180 / .pi) * arm.sign
            }
            let shoulder = turn(bones.upper, bones.torso), elbow = turn(bones.forearm, bones.upper)
            #expect(ArmSkin.swayShoulder.contains(shoulder.rounded(toPlaces: 9)), "\(arms)")
            #expect(ArmSkin.swayElbow.contains(elbow.rounded(toPlaces: 9)), "\(arms)")
        }
    }
}

private extension Double {
    func rounded(toPlaces n: Int) -> Double { let k = pow(10, Double(n)); return (self * k).rounded() / k }
}
