import Foundation
import Testing
@testable import AmikaCore

// docs/briefs/motion.md step 3: her head moves on her shoulders. The director's head pose (AliveFrame.headRoll,
// headX, headY, jaw) and how the grouped art draws it.
@Suite("AliveDirector head")
struct AliveHeadTests {
    static func run(_ director: inout AliveDirector, from: Double, seconds: Double, fps: Double = 30, state: PetState,
                    speech: ((Double) -> MouthShape?)? = nil, conditions: AliveConditions = AliveConditions()) -> [AliveFrame] {
        (0..<Int(seconds * fps)).map {
            let t = from + Double($0) / fps
            return director.frame(at: t, state: state, speech: speech?(t), conditions: conditions)
        }
    }

    @Test func everyPoseStaysInItsLimits() {
        for state in PetState.allCases {
            for seed in [1, 2, 3] as [UInt64] {
                var director = AliveDirector(seed: seed, start: 0)
                // A loud, choppy voice as the worst case for the speaking motion.
                let frames = Self.run(&director, from: 0, seconds: 40, state: state,
                                      speech: { t in MouthShape(mouth: .a, open: sin(t * 9) > 0 ? 1 : 0) })
                for f in frames {
                    #expect(abs(f.headRoll) <= HeadMotion.rollLimit && abs(f.headX) <= HeadMotion.xLimit
                            && abs(f.headY) <= HeadMotion.yLimit, "\(state)")
                    #expect(f.jaw >= 0 && f.jaw <= 1)
                }
            }
        }
    }

    @Test func idleDriftIsAliveButSmallAndNeverRepeatsWithinAMinute() {
        var director = AliveDirector(seed: 11, start: 0)
        let fps = 20.0
        let frames = Self.run(&director, from: 0, seconds: 75, fps: fps, state: .idle)
        let roll = frames.map(\.headRoll)
        // It moves: a range of a couple of degrees, never still for long.
        #expect(roll.max()! - roll.min()! > 1.5 && roll.max()! - roll.min()! < 2 * HeadMotion.rollLimit)
        let steps = zip(roll, roll.dropFirst()).map { abs($0 - $1) }
        #expect(steps.max()! < 0.5, "no jumps: \(steps.max()!) degrees in one frame")
        // Never the same movement again: every 3 s stretch differs from every later one (shifted 1...60 s) by more
        // than 0.15 degrees somewhere.
        let window = Int(3 * fps)
        var closest = Double.infinity
        for start in stride(from: 0, to: Int(10 * fps), by: 5) {
            for lag in Int(1 * fps)...Int(60 * fps) where start + lag + window <= roll.count {
                var worst = 0.0
                for k in 0..<window { worst = max(worst, abs(roll[start + k] - roll[start + lag + k])) }
                closest = min(closest, worst)
            }
        }
        #expect(closest > 0.15, "closest repeat differs by only \(closest) degrees")
    }

    @Test func listeningTiltsAndLeansThenSettlesBackToRest() {
        var director = AliveDirector(seed: 5, start: 0)
        let idle = Self.run(&director, from: 0, seconds: 10, state: .idle)
        let listening = Self.run(&director, from: 10, seconds: 4, state: .listening)
        let after = Self.run(&director, from: 14, seconds: 6, state: .idle)
        func mean(_ f: ArraySlice<AliveFrame>, _ k: KeyPath<AliveFrame, Double>) -> Double { f.map { $0[keyPath: k] }.reduce(0, +) / Double(f.count) }
        let tilt = mean(listening[60...], \.headRoll)
        #expect(abs(tilt) > 3.5, "a clear tilt while listening: \(tilt)")
        #expect(mean(listening[60...], \.headY) > 0.2, "leans in")
        #expect(abs(mean(idle[...], \.headRoll)) < 2.5 && abs(mean(after[90...], \.headRoll)) < 2.5, "back to rest")
        // Settling: no jump at either change.
        let all = idle + listening + after
        let steps = zip(all, all.dropFirst()).map { abs($0.headRoll - $1.headRoll) }
        #expect(steps.max()! < 0.5)
    }

    @Test func aNodDipsTheHeadOnceAndComesBack() {
        var still = AliveDirector(seed: 8, start: 0)
        var nodding = still
        let plain = Self.run(&still, from: 0, seconds: 3, state: .listening)
        _ = Self.run(&nodding, from: 0, seconds: 1, state: .listening)
        nodding.nod(at: 1)
        let nod = Self.run(&nodding, from: 1, seconds: 2, state: .listening)
        let dip = zip(nod, plain[30...]).map { $0.headY - $1.headY }
        #expect(dip.max()! > 1.2 && dip.max()! <= HeadMotion.nodDepth + 0.01, "\(dip.max()!)")
        #expect(dip.firstIndex(of: dip.max()!)! < 15, "down within half a second")
        #expect(dip[(Int(HeadMotion.nodTime * 30) + 2)...].allSatisfy { abs($0) < 0.01 }, "and back")
        // A calm still does not nod.
        var calm = AliveDirector(seed: 8, start: 0)
        calm.nod(at: 0)
        #expect(Self.run(&calm, from: 0, seconds: 1, state: .listening, conditions: AliveConditions(reduceMotion: true))
                    .allSatisfy { $0.headY == 0 && $0.headRoll == 0 && $0.headX == 0 })
    }

    @Test func speakingMovesTheHeadWithHerVoiceAndNodsAtSentenceEnds() {
        var quiet = AliveDirector(seed: 9, start: 0)
        var loud = quiet
        // Two sentences of syllables (5 a second) with a pause between them.
        func voice(_ t: Double) -> MouthShape? {
            let inSentence = (t >= 0.5 && t < 2.5) || (t >= 3.2 && t < 5)
            return inSentence ? MouthShape(mouth: .a, open: 0.5 + 0.5 * sin(t * 2 * .pi * 5)) : .closed
        }
        let spoken = Self.run(&loud, from: 0, seconds: 6, state: .talking, speech: voice)
        let silent = Self.run(&quiet, from: 0, seconds: 6, state: .talking, speech: { _ in .closed })
        let diff = zip(spoken, silent).map { abs($0.headY - $1.headY) + abs($0.headRoll - $1.headRoll) }
        #expect(diff[20..<75].max()! > 0.5, "the voice moves her head")
        // After the first sentence (ends 2.5 s) the settling nod comes once the quiet passes 0.25 s.
        let afterFirst = spoken[78..<100].map(\.headY).max()! - silent[78..<100].map(\.headY).max()!
        #expect(afterFirst > 0.3, "a settling nod: \(afterFirst)")
        // The jaw follows the mouth.
        #expect(spoken.allSatisfy { $0.jaw == AliveDirector.jaw($0.mouth == .closed ? .closed : .a, open: $0.mouthOpen) || $0.mouthFrom != nil })
        #expect(spoken[30].jaw > 0.2 && silent[30].jaw == 0)
    }

    @Test func theHeadTurnsAfterHerEyesAndSettles() {
        // Two identical heads; one's eyes glance right at 1 s.
        var ahead = HeadMotion(seed: 21)
        var plain = ahead
        var diff: [Double] = []
        for i in 0..<90 {
            let t = Double(i) / 30
            let a = ahead.pose(at: t, state: .idle, gazeX: t >= 1 ? 0.45 : 0, gazeY: 0, speech: nil)
            let b = plain.pose(at: t, state: .idle, gazeX: 0, gazeY: 0, speech: nil)
            diff.append(a.x - b.x)
        }
        #expect(diff[..<30].allSatisfy { $0 == 0 })
        #expect(diff[32] > 0 && diff[32] < 0.15, "it lags the eyes: \(diff[32])")
        let full = 1.1 * 0.45
        #expect(abs(diff[89] - full) < 0.05, "and settles where they look: \(diff[89])")
        #expect(diff.max()! < full * 1.02, "without overshoot")
    }

    @Test func calmConditionsKeepTheHeadStill() {
        for conditions in [AliveConditions(reduceMotion: true), AliveConditions(luminanceReduced: true), AliveConditions(lowPower: true)] {
            for state in PetState.allCases {
                var director = AliveDirector(seed: 3, start: 0)
                let frames = Self.run(&director, from: 0, seconds: 5, state: state,
                                      speech: { t in MouthShape(mouth: .o, open: sin(t * 7) > 0 ? 0.8 : 0) }, conditions: conditions)
                // Reduce Motion and Low Power keep her breath (scale), nothing else.
                #expect(frames.allSatisfy { $0.headRoll == 0 && $0.headX == 0 && $0.headY == 0
                    && ($0.scale == 1 || (!conditions.luminanceReduced && state != .sleeping)) })
            }
        }
        // Coming back from a calm still eases out of rest; it does not jump.
        var director = AliveDirector(seed: 3, start: 0)
        _ = Self.run(&director, from: 0, seconds: 2, state: .listening, conditions: AliveConditions(reduceMotion: true))
        let back = Self.run(&director, from: 2, seconds: 2, state: .listening)
        #expect(abs(back[0].headRoll) < 0.5 && abs(back.last!.headRoll) > 3)
    }

    @Test func mouthShapesHoldAndCrossFade() {
        var blend = MouthBlend()
        #expect(blend.apply(.closed, at: 0) == (.closed, nil, 1))
        // Opening from closed: at once, fading in.
        var r = blend.apply(.a, at: 1)
        #expect(r.mouth == .a && r.from == .closed && r.mix == 0)
        // Another open shape inside the hold waits...
        r = blend.apply(.o, at: 1.03)
        #expect(r.mouth == .a)
        // ...then replaces it, fading over the old one.
        r = blend.apply(.o, at: 1 + MouthBlend.hold + 0.001)
        #expect(r.mouth == .o && r.from == .a && r.mix < 0.1)
        r = blend.apply(.o, at: 1.2)
        #expect(r.mouth == .o && r.from == nil && r.mix == 1)
        // Closing never waits and does not fade: lips snap shut.
        r = blend.apply(.e, at: 1.3)
        r = blend.apply(.closed, at: 1.31)
        #expect(r.mouth == .closed && r.from == nil && r.mix == 1)
    }
}

@Suite("Grouped art at every pose")
struct AliveGroupedPoseTests {
    /// Every patch is drawn with the head's own movement, and no patch lies where the jaw moves the head's pixels
    /// by more than a pixel: at any pose and any jaw, on every target, a patch never drifts off the head by > 1 px.
    @Test func patchesStayOnTheHeadAtEveryPoseOnEveryTarget() throws {
        let all = try GroupedFixture.all()
        var director = AliveDirector(seed: 2, start: 0)
        var poses = AliveHeadTests.run(&director, from: 0, seconds: 20, fps: 10, state: .talking,
                                       speech: { t in MouthShape(mouth: .a, open: abs(sin(t * 3))) })
        for roll in [-HeadMotion.rollLimit, HeadMotion.rollLimit] {
            var f = AliveDirector.still(.talking)
            f.headRoll = roll; f.headX = HeadMotion.xLimit; f.headY = -HeadMotion.yLimit; f.jaw = 1; f.scale = 1.03
            poses.append(f)
        }
        for (target, manifest) in all {
            let headGroup = try #require(manifest.drawnGroups?.first { $0.name == "head" })
            for frame in poses {
                let head = manifest.headPlacement(frame)
                for layer in manifest.layers.values {
                    for patch in layer.states.values where patch.file != nil {
                        for u in stride(from: 0.0, through: 1, by: 0.25) {
                            for v in stride(from: 0.0, through: 1, by: 0.25) {
                                let p = AliveManifest.Point(x: patch.x + u * patch.width, y: patch.y + v * patch.height)
                                // Where the head's pixel under it goes: the head's movement plus the jaw's.
                                let jaw = manifest.jawShift(at: p, frame: frame)
                                var under = head.apply(p)
                                under.y += jaw
                                let drawn = manifest.patchPlacement(frame).apply(p)
                                let drift = hypot(under.x - drawn.x, under.y - drawn.y)
                                #expect(drift <= 1, "\(target) drift \(drift)")
                                // And the patch is inside the head layer.
                                #expect(p.x >= headGroup.x && p.x <= headGroup.x + headGroup.width
                                        && p.y >= headGroup.y && p.y <= headGroup.y + headGroup.height)
                            }
                        }
                    }
                }
            }
        }
    }

    @Test func theBodyStaysWhileTheHeadMoves() throws {
        let manifest = try #require(try GroupedFixture.all()["watch-40"])
        var frame = AliveDirector.still(.idle)
        frame.headRoll = 5
        frame.headX = 2
        let shoulder = AliveManifest.Point(x: 20, y: 230)
        let body = manifest.placement(follow: 0, frame: frame).apply(shoulder)
        #expect(body == shoulder)
        let crown = AliveManifest.Point(x: 120, y: 30)
        let moved = manifest.headPlacement(frame).apply(crown)
        #expect(hypot(moved.x - crown.x, moved.y - crown.y) > 10)
    }
}

// The lead's finding on real art: her head turned up to 8 degrees, too far for grouped art with long hair. The art
// sets the cap (head.max_turn_deg, 1.8 when absent) and the director never passes it, whatever she is doing.
@Suite("Head turn cap")
struct HeadTurnCapTests {
    @Test func theDirectorNeverTurnsHerHeadPastTheArtsCap() {
        for limit in [1.8, 1.2, 4.0] {
            var widest = 0.0
            for seed in [1, 2, 3, 4] as [UInt64] {
                var director = AliveDirector(seed: seed, start: 0)
                director.headTurnLimit = limit
                var t = 0.0
                // Every state, with a loud choppy voice, and a nod every 2 s on top: the worst case for the turn.
                for state in PetState.allCases {
                    for k in 0..<(20 * 30) {
                        if k % 60 == 0 { director.nod(at: t) }
                        let speech = MouthShape(mouth: .a, open: sin(t * 9) > 0 ? 1 : 0)
                        let f = director.frame(at: t, state: state, speech: speech, conditions: AliveConditions())
                        #expect(abs(f.headRoll) <= limit + 1e-9, "\(state) at \(t): \(f.headRoll) > \(limit)")
                        widest = max(widest, abs(f.headRoll))
                        t += 1.0 / 30
                    }
                }
            }
            // and she still turns her head: most of the way to the cap
            #expect(widest > 0.6 * limit, "widest turn \(widest) under a cap of \(limit)")
        }
    }

    @Test func theCapScalesTheWholeTurnAndKeepsItsShape() {
        var free = AliveDirector(seed: 9, start: 0)
        var capped = AliveDirector(seed: 9, start: 0)
        capped.headTurnLimit = 1.8
        let a = AliveHeadTests.run(&free, from: 0, seconds: 20, state: .listening)
        let b = AliveHeadTests.run(&capped, from: 0, seconds: 20, state: .listening)
        for (f, g) in zip(a, b) {
            #expect(abs(g.headRoll - f.headRoll * 1.8 / HeadMotion.rollLimit) < 1e-9)
            #expect(f.headX == g.headX && f.headY == g.headY)   // only the turn is capped
        }
    }

    @Test func theDrawnFaceKeepsItsOwnLimitAndABadCapIsClamped() {
        var director = AliveDirector(seed: 1, start: 0)
        #expect(director.headTurnLimit == HeadMotion.rollLimit)
        director.headTurnLimit = 30
        #expect(director.headTurnLimit == HeadMotion.rollLimit)
        director.headTurnLimit = .nan
        #expect(director.headTurnLimit == HeadMotion.rollLimit)
        director.headTurnLimit = -1
        #expect(director.headTurnLimit == 0)
    }

    @Test func theManifestSaysHowFarHerHeadTurns() throws {
        var json = try GroupedFixture.json()
        #expect(try GroupedFixture.decode(json).headTurnLimit == 1.8)          // absent: 1.8
        var head = try #require(json["head"] as? [String: Any])
        head["max_turn_deg"] = 1.2
        json["head"] = head
        let set = try GroupedFixture.decode(json)
        #expect(set.groupProblem == nil && set.head?.maxTurnDeg == 1.2 && set.headTurnLimit == 1.2)
        for bad in [0.0, -1, 9] {
            head["max_turn_deg"] = bad
            json["head"] = head
            let wrong = try GroupedFixture.decode(json)
            #expect(wrong.groupProblem == "head.max_turn_deg")
            #expect(wrong.headTurnLimit == HeadMotion.rollLimit)   // drawn flat: the head does not move at all
        }
        json.removeValue(forKey: "groups")
        json.removeValue(forKey: "head")
        #expect(try GroupedFixture.decode(json).headTurnLimit == HeadMotion.rollLimit)
    }

    @Test func aLargerTurnNeedsBandsAndTheirSeamCheck() throws {
        var json = try GroupedFixture.json()
        var head = try #require(json["head"] as? [String: Any])
        head["max_turn_deg"] = 2.2                                  // no bands: drawn flat
        json["head"] = head
        #expect(try GroupedFixture.decode(json).groupProblem == "head.max_turn_deg over 1.8 without a seam check")
        var groups = try #require(json["groups"] as? [[String: Any]])
        var band = groups[0]
        band["name"] = "hair_band_1"
        band["file"] = "hair_band_1.png"
        band["follow"] = 0.8
        groups.insert(band, at: 1)
        json["groups"] = groups
        json["head"] = head                                         // bands, but no seam check
        #expect(try GroupedFixture.decode(json).groupProblem == "head.max_turn_deg over 1.8 without a seam check")
        head["seam_turn_deg"] = 2.1                                 // a check that allows less
        json["head"] = head
        #expect(try GroupedFixture.decode(json).groupProblem == "head.max_turn_deg over 1.8 without a seam check")
        head["seam_turn_deg"] = 2.2                                 // a check that allows it
        json["head"] = head
        let set = try GroupedFixture.decode(json)
        #expect(set.groupProblem == nil && set.headTurnLimit == 2.2)
        head["seam_turn_deg"] = 0
        json["head"] = head
        #expect(try GroupedFixture.decode(json).groupProblem == "head.seam_turn_deg")
        head["max_turn_deg"] = 1.8                                  // the default needs no check
        head.removeValue(forKey: "seam_turn_deg")
        json["head"] = head
        #expect(try GroupedFixture.decode(json).groupProblem == nil)
    }

    @Test func longHairBandsAreGroupsInTheirOrder() throws {
        var json = try GroupedFixture.json()
        var groups = try #require(json["groups"] as? [[String: Any]])
        let body = groups[0]
        func band(_ i: Int, _ follow: Double) -> [String: Any] {
            var g = body
            g["name"] = "hair_band_\(i)"
            g["file"] = "hair_band_\(i).png"
            g["follow"] = follow
            return g
        }
        groups.insert(contentsOf: [band(2, 0.4), band(1, 0.8)], at: 1)
        json["groups"] = groups
        let banded = try GroupedFixture.decode(json)
        #expect(banded.groupProblem == nil)
        #expect(banded.drawnGroups?.map(\.name).prefix(3) == ["body", "hair_band_2", "hair_band_1"])
        groups.swapAt(1, 2)
        json["groups"] = groups
        #expect(try GroupedFixture.decode(json).groupProblem == "group order: hair_band_2")
        groups[1]["name"] = "hair_band_7"
        json["groups"] = groups
        #expect(try GroupedFixture.decode(json).groupProblem == "group order: hair_band_7")
    }
}
