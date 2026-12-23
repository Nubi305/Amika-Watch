import Foundation
import Testing
@testable import AmikaCore

// Where a clip takes over from her living body, and hands back to it (docs/ALIVE.md "Clips"): a clip is drawn upright, she leans and
// sways, so she eases to its stance first, its picture is moved to where her hips and shoulders are, and only one body shows. The lengths are those of the talking and resting clips her packs
// draw, the strokes their middles; the lines are made up and so is every time (R-024).

/// How far two poses of her are apart at her shoulders, hips and feet, in parts of her height.
private func apart(_ a: BodyJoints, _ b: BodyJoints) -> Double {
    let height = 400.0   // the top of her head to her ankles, body units
    return ["shoulder_left", "shoulder_right", "hip_left", "hip_right", "ankle_left", "ankle_right"].map { name in
        let p = a.point(name)!, q = b.point(name)!
        return hypot(p.x - q.x, p.y - q.y) / height
    }.max()!
}

/// Where a clip's picture shows her in this frame: the drawn stance, moved with her (AliveManifest.clipShifts).
private func drawnClip(_ f: AliveFrame) throws -> [String: VPoint] {
    let m = try BodyRigFramesTests.manifest(), rig = m.body!, shifts = m.clipShifts(f.body)
    return Dictionary(uniqueKeysWithValues: jointNames.map { n in
        let by = AliveManifest.shift(shifts, at: rig.joint(n)!.y)
        return (n, BodyJoints.rest.point(n)! + VPoint(by.x / rig.scale, by.y / rig.scale))
    })
}

private let jointNames = ["shoulder_left", "shoulder_right", "hip_left", "hip_right", "ankle_left", "ankle_right"]

/// How far her living body in one frame is from the clip's picture in another, the furthest joint, in parts of her height;
/// and her feet alone, body units.
private func seamGap(_ body: AliveFrame, clip: AliveFrame) throws -> (all: Double, feet: Double) {
    let j = BodyJoints.posed(body), c = try drawnClip(clip)
    let off = Dictionary(uniqueKeysWithValues: jointNames.map { ($0, (j.point($0)! - c[$0]!).length) })
    return (off.values.max()! / 400, max(off["ankle_left"]!, off["ankle_right"]!))
}

private let lengths: [BodyClipName: TimeInterval] = [
    .hair: 2.1, .chest: 1.8, .wave: 2, .chin: 2, .shrug: 1.7, .hips: 2, .clasped: 2,
    .talkBoth: 1.7, .talkLeft: 1.8, .talkRight: 1.7, .laugh: 2.4,
]

private struct Seam {
    var name: BodyClipName
    /// Her last living frame and the first after the clip, and when the clip showed first.
    var before: AliveFrame, after: AliveFrame
    /// The clip's first and last frames.
    var first: AliveFrame, last: AliveFrame
    var start: TimeInterval
}

private func seams(seed: UInt64, hz: Double = 60, own: [BodyClipName: TimeInterval] = lengths) -> (seams: [Seam], frames: [(t: Double, frame: AliveFrame)], stresses: [Double]) {
    var d = AliveDirector(seed: seed, start: 0)
    d.clipLengths = own
    d.clipTimings = own.mapValues { ClipTiming(length: $0, stroke: $0 / 2) }
    var plans: [SpeechPlan] = [], at = 8.0
    for l in ["I walked to the market this morning, and the baker had saved a loaf for me. We talked about the rain for a while, then I came home along the river and watched the boats. The big red one was back, with a new flag on its mast.",
              "I don't know if the bakery opens early tomorrow, but I can look it up. You did it, I knew you could! Then we went up the hill and counted the lights."] {
        plans.append(SpokenLine(systemVoice: l).starting(at: at))
        at = plans.last!.end + 9
    }
    var out: [(t: Double, frame: AliveFrame)] = [], next = 0, found: [Seam] = [], open: Seam?
    let cues: [(Double, BodyCue)] = [(3.2, .greeting), (plans[0].end + 4, .touched), (plans[1].end + 5, .teased)]
    var cued = 0
    for i in 0..<Int((at + 6) * hz) {
        let t = Double(i) / hz
        if cued < cues.count, t >= cues[cued].0 { d.cue(cues[cued].1, at: t); cued += 1 }
        if next < plans.count, t >= plans[next].start - SpokenLine.headStart { d.speak(plans[next], at: t); next += 1 }
        let on = plans.contains { t >= $0.start && t < $0.end }
        let f = d.frame(at: t, state: on ? .talking : .idle, conditions: AliveConditions(hour: 15))
        if let c = f.body.clip, open == nil, let last = out.last { open = Seam(name: c.name, before: last.frame, after: f, first: f, last: f, start: t) }
        if f.body.clip != nil { open?.last = f }
        if f.body.clip == nil, var s = open { s.after = f; found.append(s); open = nil }
        out.append((t, f))
    }
    return (found, out, plans.flatMap(\.stresses))
}

@Suite("Only one body shows where a clip starts and ends")
struct ClipSeamTests {
    @Test(arguments: [1, 7, 42, 1234, 98765] as [UInt64])
    func sheStandsWhereTheClipShowsHerOnBothSides(seed: UInt64) throws {
        let run = seams(seed: seed)
        #expect(run.seams.count >= 5, "\(run.seams.map(\.name))")
        for s in run.seams {
            for (f, c) in [(s.before, s.first), (s.after, s.last)] {
                let gap = try seamGap(f, clip: c)
                #expect(gap.all < 0.01, "\(s.name) at \(s.start): \(gap.all)")
                // No foot jumps: they are planted on both sides.
                #expect(gap.feet < 1, "\(gap.feet)")
                // Her arms hang there too: neither hand is caught on its way.
                #expect((f.body.handLeft - BodyPose.rest.handLeft).length < 4 && (f.body.handRight - BodyPose.rest.handRight).length < 4)
            }
        }
    }

    @Test func sheEasesThereAndNothingJumps() {
        for seed in [1, 7, 42] as [UInt64] {
            let run = seams(seed: seed)
            // Away from the clips she still leans and sways: the easing is only around them.
            let far = run.frames.filter { x in !run.seams.contains { x.t > $0.start - 1 && x.t < $0.start + (lengths[$0.name] ?? 0) + 1 } }
            #expect(far.contains { apart(BodyJoints.posed($0.frame), .rest) > 0.01 })
            for (a, b) in zip(run.frames, run.frames.dropFirst()) {
                #expect(apart(BodyJoints.posed(a.frame), BodyJoints.posed(b.frame)) < 0.004, "at \(b.t)")
            }
        }
    }

    @Test func theStrokeStillLandsOnItsWord() {
        for seed in [1, 7, 42, 1234] as [UInt64] {
            let run = seams(seed: seed)
            let inLine = run.seams.filter { s in run.stresses.contains { $0 > s.start && $0 < s.start + lengths[s.name]! } && s.start > 8 }
            #expect(!inLine.isEmpty)
            for s in inLine where s.start < (run.stresses.last ?? 0) {
                #expect(run.stresses.contains { abs(s.start + lengths[s.name]! / 2 - $0) <= 0.05 }, "\(s.name) at \(s.start)")
            }
        }
    }

    @Test func aClipCutByACareTurnEasesBackToo() {
        var d = AliveDirector(seed: 3, start: 0)
        d.clipLengths = lengths
        var last: AliveFrame?, cut = false
        for i in 0..<600 {
            let t = Double(i) / 60, care = t > 5
            if i == 240 { d.cue(.greeting, at: t) }
            let f = d.frame(at: t, state: .idle, conditions: AliveConditions(hour: 15, care: care))
            if care { #expect(f.body.clip == nil) }
            if let l = last { #expect(apart(BodyJoints.posed(l), BodyJoints.posed(f)) < 0.004); cut = cut || (l.body.clip != nil && care) }
            last = f
        }
        #expect(cut)
    }

    @Test func stopTakesAClipBackToWhereOneBodyShows() throws {
        for (after, rewinds) in [(-0.1, true), (0.3, true), (0.3, false), (1.2, true)] {
            var d = AliveDirector(seed: 3, start: 0)
            d.clipLengths = lengths
            d.clipTimings = lengths.mapValues { ClipTiming(length: $0, stroke: $0 / 2, rewinds: rewinds) }
            var frames: [(t: Double, frame: AliveFrame)] = [], stopAt = 4 + BodyLife.settleTime + after
            stopAt = (stopAt * 60).rounded() / 60
            for i in 0..<480 {
                let t = Double(i) / 60
                if i == 240 { d.cue(.greeting, at: t) }
                if abs(t - stopAt) < 1e-6 { d.hush(at: t) }
                frames.append((t, d.frame(at: t, state: .idle, conditions: AliveConditions(hour: 15))))
            }
            for (a, b) in zip(frames, frames.dropFirst()) { #expect(apart(BodyJoints.posed(a.frame), BodyJoints.posed(b.frame)) < 0.006, "at \(b.t)") }
            let shown = frames.filter { $0.frame.body.clip != nil }
            guard after > 0 else { #expect(shown.isEmpty, "she only eased toward it"); continue }
            let last = try #require(shown.last), end = try #require(last.frame.body.clip).elapsed
            #expect(last.t - stopAt < 0.5)
            // Back to its start before the stroke, on to its end after it; a video is never asked backwards.
            #expect(after < 1 && rewinds ? end < 0.1 : end > 2 - 0.1, "\(after) \(rewinds): \(end)")
            #expect(try seamGap(try #require(frames.first { $0.t > last.t }).frame, clip: last.frame).all < 0.01)
        }
    }

    @Test func itsFadeIsNeverLongerThanTwoFrames() throws {
        var c = try BodyClipTests.clip(.wave)
        for asked in [nil, 0, 1, 2, 4, 24] as [Int?] {
            (c.fadeIn, c.fadeOut) = (asked, asked)
            #expect(c.play(elapsed: 1.5 / 24)?.opacity == 1 && c.play(elapsed: c.length - 1.5 / 24)?.opacity == 1)
        }
    }

    @Test func herHeadStaysWhereItWasAsTheClipTakesOver() throws {
        let m = try BodyRigFramesTests.manifest()
        let rig = try #require(m.body)
        let neck = VPoint(rig.joints["neck"]!.x, rig.joints["neck"]!.y)
        var f = AliveDirector.still(.talking)
        (f.headX, f.headY) = (2, 1.5)   // turned and nodding as it starts
        func at(_ f: AliveFrame) throws -> VPoint { try #require(m.bodyDrawList(for: f)?.first { $0.file == "head.png" }).transform.apply(neck) }
        let live = try at(f)
        f.body.clip = ClipNow(name: .chest, elapsed: 1.5 / 24)   // solid, still near its first frame
        let on = try at(f)
        let moved = try #require(m.clip(.chest)).neckTrack[try #require(m.playingClipFrame(for: f)).index]
        // As far off the frame's neck point as she was off her own: nothing jumps, and the nod goes on.
        #expect(abs(on.x - (live.x + moved.x - neck.x)) < 1e-6 && abs(on.y - (live.y + moved.y - neck.y)) < 1e-6)
    }
}
