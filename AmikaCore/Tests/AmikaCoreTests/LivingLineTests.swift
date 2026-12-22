import Foundation
import Testing
@testable import AmikaCore

// She lives while she speaks (docs/ALIVE.md "Clips", "Her words move her body"): her weight, breath, torso and skirt go on through
// a clip, and a plain reply moves her standing body even with a pack that draws no talking clip. Every line, seed and time is made up.

/// The clips of a pack that draws none for talking.
private let quietPack: [BodyClipName: TimeInterval] = [.hair: 2.1, .chest: 1.8, .wave: 2, .chin: 2, .shrug: 1.7, .hips: 2, .clasped: 2]
private let fullPack = quietPack.merging([.talkBoth: 1.7, .talkLeft: 1.8, .talkRight: 1.7, .laugh: 2.4]) { a, _ in a }

/// Body units for a point count on a phone where she stands 700 points tall, the top of her head to her ankles.
private func units(points: Double) -> Double { points * 400 / 700 }

/// About 20 seconds each, nothing in them to gesture at.
private let plainLines = [
    "The market was busy this morning, and the baker had kept a loaf for the neighbours. They talked about the rain for a while, and somebody had brought a dog that slept under the table. On the way back the river was high, and the red boat was tied up by the bridge with a new flag on its mast.",
    "The train leaves from the far platform, so there is time to walk along the front. The museum has moved its maps upstairs, and the old lamps are in the hall. There is a bench by the window where the light comes in, and the tea room stays open until the evening.",
]

private struct Shot {
    var t: TimeInterval
    var frame: AliveFrame
}

private func run(_ line: String, seed: UInt64, pack: [BodyClipName: TimeInterval], state: PetState = .talking,
                 conditions: AliveConditions = AliveConditions(hour: 15), hz: Double = 60, ahead: TimeInterval = 1.6) -> (shots: [Shot], plan: SpeechPlan) {
    var d = AliveDirector(seed: seed, start: 0)
    d.clipLengths = pack
    d.clipTimings = pack.mapValues { ClipTiming(length: $0, stroke: $0 / 2) }
    let plan = SpokenLine(systemVoice: line).starting(at: 6)
    var shots: [Shot] = [], told = false
    for i in 0..<Int((plan.end + 2) * hz) {
        let t = Double(i) / hz
        if !told, t >= plan.start - ahead { d.speak(plan, at: t); told = true }
        shots.append(Shot(t: t, frame: d.frame(at: t, state: t >= plan.start && t < plan.end ? state : .idle, conditions: conditions)))
    }
    return (shots, plan)
}

/// Where her body is, as drawn: her neck, shoulders, waist and hips, her hem and her feet (body units), a clip's picture moved with it.
private func places(_ f: AliveFrame, _ m: AliveManifest) -> [String: VPoint] {
    let inClip = f.body.clip != nil
    let j = inClip ? BodyJoints.rest : BodyJoints.posed(f), rig = m.body!, k = rig.scale
    let hipY = BodySkeleton.hipLeft.y + AliveManifest.hemShare * BodySkeleton.thigh
    var out: [String: VPoint] = [:]
    for name in ["neck", "shoulder_left", "shoulder_right", "waist", "hip_left", "hip_right", "ankle_left", "ankle_right"] {
        out[name] = name == "neck" ? j.upper.apply(BodySkeleton.neck) : j.point(name)!
    }
    out["hem"] = VTransform.rotation((inClip ? 0 : f.body.skirtSwing), about: BodySkeleton.waist).then(j.lower).apply(VPoint(120, hipY))
    guard inClip else { return out }
    let shifts = m.clipShifts(f.body)
    for name in Array(out.keys) {
        let hem = rig.joint("hip_left")!.y + AliveManifest.hemShare * (rig.joint("knee_left")!.y - rig.joint("hip_left")!.y)
        let by = AliveManifest.shift(shifts, at: name == "hem" ? hem : rig.joint(name)!.y)
        out[name] = out[name]! + VPoint(by.x / k, by.y / k)
    }
    return out
}

/// How far each place of her travels over these frames.
private func travelled(_ shots: [Shot], _ m: AliveManifest) -> [String: Double] {
    var out: [String: Double] = [:]
    for (a, b) in zip(shots, shots.dropFirst()) where b.t - a.t < 0.1 {
        let p = places(a.frame, m), q = places(b.frame, m)
        for (n, at) in p { out[n, default: 0] += (q[n]! - at).length }
    }
    return out
}

/// The longest she goes, in these frames, before some place of her body has moved `least` units from any instant on.
private func longestStill(_ shots: [Shot], _ m: AliveManifest, least: Double) -> TimeInterval {
    let all = shots.map { places($0.frame, m) }
    var longest = 0.0
    for i in stride(from: 0, to: shots.count, by: 6) {
        var j = i
        while j < shots.count, !all[i].contains(where: { (all[j][$0.key]! - $0.value).length >= least }) { j += 1 }
        longest = max(longest, shots[min(j, shots.count - 1)].t - shots[i].t)
    }
    return longest
}

private func dump(_ s: String) { if ProcessInfo.processInfo.environment["AMIKA_MEASURE"] != nil { print("MEASURE " + s) } }

@Suite("She lives while she speaks")
struct LivingLineTests {
    @Test(arguments: [1, 7, 42, 1234, 98765] as [UInt64])
    func aPlainReplyMovesHerWithAPackThatDrawsNoTalkingClip(seed: UInt64) throws {
        let m = try BodyRigFramesTests.manifest()
        for line in plainLines {
            let r = run(line, seed: seed, pack: quietPack)
            let spoken = r.shots.filter { $0.t >= r.plan.start && $0.t < r.plan.end }
            #expect(r.plan.end - r.plan.start > 15)
            // The clips it has stand in for talking ones, each on a stressed word.
            let starts = zip(r.shots, r.shots.dropFirst()).compactMap { a, b in
                b.frame.body.clip.flatMap { c in a.frame.body.clip == nil && b.t > r.plan.start - 0.5 && b.t < r.plan.end ? (t: b.t, name: c.name) : nil }
            }
            #expect(starts.count >= 2, "\(starts)")
            for c in starts { #expect(r.plan.stresses.contains { abs(c.t + quietPack[c.name]! / 2 - $0) < 0.05 }) }
            let still = longestStill(spoken, m, least: units(points: 6))
            dump("bar seed \(seed) \(r.plan.end - r.plan.start) s: longest still \(still)")
            #expect(still < 6, "\(still) s")
            // Her feet never leave their place.
            for s in spoken { let p = places(s.frame, m); #expect((p["ankle_left"]! - BodySkeleton.ankleLeft).length < 0.01 && (p["ankle_right"]! - BodySkeleton.ankleRight).length < 0.01) }
        }
    }

    @Test func noneOfItInACareTurnReduceMotionOrLowPower() throws {
        let m = try BodyRigFramesTests.manifest(), least = units(points: 6)
        for line in plainLines {
            for c in [AliveConditions(hour: 15, care: true), AliveConditions(reduceMotion: true, hour: 15), AliveConditions(lowPower: true, hour: 15)] {
                let r = run(line, seed: 7, pack: fullPack, conditions: c)
                let spoken = r.shots.filter { $0.t >= r.plan.start && $0.t < r.plan.end }
                #expect(longestStill(spoken, m, least: least) > 15)
                #expect(!r.shots.contains { $0.frame.body.clip != nil })
                #expect(!spoken.contains { abs($0.frame.body.weight) > 0.01 || abs($0.frame.body.torsoRoll) > 0.01 || $0.frame.gazeY < -0.01 })
            }
        }
        // A sad line: she is still in it, the slow weight shift of standing aside.
        var d = DrawnSpeech(seed: 7)
        d.set(SpokenLine(systemVoice: "I'm so sorry about your grandfather. That was an awful week, and you were there for all of it.").starting(at: 1), now: 0,
              timings: [:], face: SpeechFace(), last: nil, free: 0)
        #expect(d.moves.isEmpty && d.lookUp(at: 0.5) == 0)
    }

    @Test func aCareTurnDropsAMoveHalfWayThroughTheLine() {
        var d = AliveDirector(seed: 7, start: 0)
        let plan = SpokenLine(systemVoice: plainLines[0]).starting(at: 1)
        d.speak(plan, at: 0.4)
        var last = 0.0
        for i in 0..<Int(14 * 60) {
            let t = Double(i) / 60
            let f = d.frame(at: t, state: .talking, conditions: AliveConditions(hour: 15, care: t >= 6))
            if t > 5.9, t < 6 { last = max(last, abs(f.body.weight)) }
            if t > 9.5 { #expect(abs(f.body.weight) < 0.02 && abs(f.body.torsoRoll) < 0.05 && f.body.leanIn < 0.02, "\(t) \(f.body.weight) \(f.body.torsoRoll)") }
        }
        #expect(last > 0.1)
    }

    @Test func herBodyGoesOnThroughAClip() throws {
        let m = try BodyRigFramesTests.manifest()
        var on: [String: Double] = [:], off: [String: Double] = [:], clips = 0
        var allOn: [String: Double] = [:], allOff: [String: Double] = [:], flat = 0.0
        for seed in [1, 7, 42, 1234, 98765] as [UInt64] {
            for line in plainLines {
                let a = run(line, seed: seed, pack: fullPack).shots, b = run(line, seed: seed, pack: [:]).shots
                // Between a clip's ends, a settling time in from each: against the same instants without clips.
                let inside = Set(a.indices.filter { i in
                    let n = Int(BodyLife.settleTime * 60) + 1
                    return i >= n && i + n < a.count && a[i - n].frame.body.clip != nil && a[i + n].frame.body.clip != nil
                })
                clips += inside.isEmpty ? 0 : 1
                for (n, v) in travelled(inside.sorted().map { a[$0] }, m) { on[n, default: 0] += v }
                for (n, v) in travelled(inside.sorted().map { b[$0] }, m) { off[n, default: 0] += v }
                for (n, v) in travelled(a, m) { allOn[n, default: 0] += v }
                for (n, v) in travelled(b, m) { allOff[n, default: 0] += v }
                // No stretch where her shoulders and head stand still inside a clip.
                var since: TimeInterval?
                for i in inside.sorted() {
                    let d = (places(a[i].frame, m)["shoulder_left"]! - places(a[i - 1].frame, m)["shoulder_left"]!).length
                        + abs(a[i].frame.headX - a[i - 1].frame.headX) + abs(a[i].frame.headY - a[i - 1].frame.headY)
                    if d < 0.004 { since = since ?? a[i].t; flat = max(flat, a[i].t - since!) } else { since = nil }
                }
            }
        }
        #expect(clips >= 8)
        for n in ["neck", "shoulder_left", "shoulder_right", "waist", "hip_left", "hem"] {
            dump("\(n): in clips \(on[n]! / off[n]!), whole run on/off \(allOn[n]! / allOff[n]!)")
            #expect(on[n]! > 0.8 * off[n]!, "\(n): \(on[n]!) of \(off[n]!)")
        }
        dump("flat \(flat)")
        #expect(flat < 0.2)
    }

    @Test func aClipsPictureMeetsHerBodyAtItsEndsAndItsBandsMeetEachOther() throws {
        let m = try BodyRigFramesTests.manifest()
        let a = run(plainLines[0], seed: 42, pack: fullPack).shots
        var worst = 0.0, step = 0.0
        for (p, q) in zip(a, a.dropFirst()) {
            let from = places(p.frame, m), to = places(q.frame, m)
            for (n, at) in from {
                step = max(step, (to[n]! - at).length)
                if (p.frame.body.clip == nil) != (q.frame.body.clip == nil) { worst = max(worst, (to[n]! - at).length) }
            }
        }
        dump("seam \(worst) units, largest step \(step)")
        #expect(worst < 3 && step < 3, "\(worst) \(step)")   // under a hundredth of her height
        let life = BodyPose(hipX: 4, hipDrop: 3, weight: 1, torsoRoll: 3, breath: 1, leanIn: 1, skirtSwing: 6)
        let shifts = m.clipShifts(life)
        #expect(shifts.count >= 6 && shifts.last!.by == VPoint(0, 0))
        let whole = AliveManifest.BodyDraw(file: "a.png", rect: VRect(x: 0, y: 0, width: m.canvas.width, height: m.canvas.height), transform: .identity, opacity: 1)
        let bands = AliveManifest.inBands(whole, shifts)
        #expect(bands.first!.band!.lowerBound == 0 && bands.last!.band!.upperBound == m.canvas.height)
        for (x, y) in zip(bands, bands.dropFirst()) {
            #expect(abs(x.band!.upperBound - y.band!.lowerBound - AliveManifest.bandOverlap) < 1e-9)
            let p = VPoint(100, y.band!.lowerBound)
            #expect((x.transform.apply(p) - y.transform.apply(p)).length < 1e-9)
        }
        #expect(AliveManifest.inBands(whole, []) == [whole])
    }

    /// A clip is one flat picture, her legs in it: moving its hem with the skirt must not break them at the knee or the hem.
    @Test func herLegsNeverKinkInAMovedClip() throws {
        let m = try BodyRigFramesTests.manifest(), hip = m.body!.joint("hip_left")!.y
        let kneeY = (m.body!.joint("knee_left")!.y + m.body!.joint("knee_right")!.y) / 2
        // At the hem the skirt's edge covers the turn; at her knee nothing does.
        var most = (hem: 0.0, knee: 0.0), seen = 0
        func bend(_ pose: BodyPose, _ m: AliveManifest) {
            let below = m.clipShifts(pose).filter { $0.y > hip - 1 }
            let turns = zip(below, below.dropFirst()).map { a, b in (y: a.y, deg: atan2(b.by.x - a.by.x, b.y - a.y) * 180 / .pi) }
            for (a, b) in zip(turns, turns.dropFirst()) {
                if b.y > kneeY - 1 { most.knee = max(most.knee, abs(b.deg - a.deg)) } else { most.hem = max(most.hem, abs(b.deg - a.deg)) }
            }
            seen += 1
        }
        for seed in [1, 7, 42, 1234, 98765] as [UInt64] {
            for line in plainLines { for s in run(line, seed: seed, pack: fullPack).shots where s.frame.body.clip != nil { bend(s.frame.body, m) } }
        }
        #expect(seen > 1000)
        dump("bend \(most)")
        #expect(most.hem < 18 && most.knee < 3, "\(most)")
        // No skirt in the rig: nothing swings at her thighs.
        var bare = m
        bare.body!.parts.removeAll { $0.bone == "skirt" }
        most = (0, 0)
        for side in [-1.0, 1] { bend(BodyPose(hipX: -4 * side, hipDrop: 5, weight: -side, torsoRoll: 3 * side, leanIn: 1, skirtSwing: 6 * side), bare) }
        dump("bend without a skirt \(most)")
        #expect(most.hem < 3 && most.knee < 3, "\(most)")
    }

    @Test func movesStartOnPhrasesAndHerShouldersFollowHerHead() {
        var on = 0, all = 0, kinds: Set<Int> = []
        for seed in [1, 7, 42] as [UInt64] {
            for line in plainLines {
                var d = DrawnSpeech(seed: seed)
                let plan = SpokenLine(systemVoice: line).starting(at: 2)
                d.set(plan, now: 0.5, timings: [:], face: SpeechFace(), last: nil, free: 0)
                let starts = VoicePerformance.phrases(of: plan).map(\.start) + plan.stresses
                #expect(d.moves.count >= 4)
                for x in d.moves { all += 1; if starts.contains(where: { abs($0 - DrawnSpeech.moveAhead - x.at) < 0.02 }) { on += 1 }; kinds.insert(x.weight < 0 ? -1 : 1) }
                for (x, y) in zip(d.moves, d.moves.dropFirst()) {
                    #expect(DrawnSpeech.travel(x, y) >= DrawnSpeech.moveLeast - 1e-9)
                    #expect(y.at - x.at >= DrawnSpeech.moveEvery.lowerBound - 1e-6 && y.at - x.at <= DrawnSpeech.moveEvery.upperBound + 1e-6)
                }
                // She looks up before her voice and is back as it is under way.
                #expect(d.lookUp(at: 1.3) > 0.9 && d.lookUp(at: 2.2) == 0)
            }
        }
        #expect(on * 10 >= all * 8 && kinds.count == 2, "\(on) of \(all)")
        // A turn: her head is half way there before her shoulders are.
        var b = BodyLife(seed: 3, start: 0)
        func frame(_ t: Double) -> BodyPose { b.pose(at: t, state: .talking, breath: 0, headX: 0, headRoll: 0, hour: 15) }
        var head: Double?, shoulders: Double?
        let still = (0..<30).map { frame(Double($0) / 60) }.last!.torsoRoll
        b.step(DrawnSpeech.Move(at: 0.5, weight: 0, roll: 6), at: 0.5)
        for i in 31..<180 {
            let t = Double(i) / 60, p = frame(t)
            if head == nil, b.headWithBody.roll > BodyLife.headLead.roll * 3 { head = t }
            if shoulders == nil, p.torsoRoll - still > 3 { shoulders = t }
        }
        #expect(head != nil && shoulders != nil && shoulders! - head! > 0.15, "\(head ?? 0) \(shoulders ?? 0)")
    }

    @Test func meaningBringsTheClipsThePackHas() {
        func names(_ line: String, pack: [BodyClipName: TimeInterval] = quietPack) -> Set<BodyClipName> {
            Set((1...12).flatMap { seed in
                var d = DrawnSpeech(seed: UInt64(seed))
                d.set(SpokenLine(systemVoice: line).starting(at: 1), now: 0, timings: pack.mapValues { ClipTiming(length: $0, stroke: $0 / 2) },
                      face: SpeechFace(), last: nil, free: 0)
                return d.clips.map(\.name)
            })
        }
        #expect(names("Thank you for telling me about the garden. It means a lot that you kept the seeds for me all winter.") == [.chest, .clasped])
        #expect(names("Which way round the lake would you like to walk along with your friends tomorrow?") == [.chin])
        #expect(names("You did it, that is wonderful news about the exam! Everyone at the table will want to hear about it.") == [.chest])
        #expect(names(plainLines[0]).isSubset(of: [.chest, .chin, .hips, .clasped]) && names(plainLines[0]).count >= 3)
        #expect(names("I'm so sorry, that was an awful day at the river for you and for everyone who was there.").isEmpty)
        #expect(names("Take your time tonight, and get some rest, there is no rush with any of it.").isEmpty)
    }

    @Test func aPackNamesTheTalkingClipsItLacks() throws {
        var m = try BodyRigFramesTests.manifest()
        m.clips = []
        #expect(m.missingTalkingClips == [BodyClipName.talkRight, .talkLeft, .talkBoth, .laugh, .chin, .shrug, .chest, .clasped])
    }
}
