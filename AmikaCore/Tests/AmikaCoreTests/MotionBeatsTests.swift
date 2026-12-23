import Foundation
import Testing
@testable import AmikaCore

// Her hands (motion-clips item 4): which shape goes with which words, how she thinks, her clasped hands and her laughs.
// Times are made up (R-024).

private let seeds: [UInt64] = [1, 7, 42, 1234, 98765]
private let arms = MotionSide.left.arm + MotionSide.right.arm

private func gap(_ a: MotionPose, _ b: MotionPose, _ bones: [MotionBone] = arms) -> Double {
    bones.map { max(abs(a[$0].pitch - b[$0].pitch), abs(a[$0].yaw - b[$0].yaw), abs(a[$0].roll - b[$0].roll)) }.max() ?? 0
}

private func frames(_ seed: UInt64, _ state: PetState, seconds: Double, hz: Double = 20,
                    conditions: (Double) -> MotionConditions = { _ in MotionConditions() }) -> [MotionFrame] {
    var director = MotionDirector(seed: seed, start: 0)
    return (0..<Int(seconds * hz)).map {
        let t = Double($0) / hz
        return director.frame(at: t, input: MotionInput(state: state, conditions: conditions(t)))
    }
}

@Suite("Her hands go with her words")
struct MotionBeatsTests {
    /// Every stroke of many lines of one meaning, with `words` stressed in each.
    private func strokes(_ meaning: LineMeaning, words: [WordCue.Word] = [], seed: UInt64 = 4) -> [VoicePerformance.Stroke] {
        var p = VoicePerformance(seed: seed), out: [VoicePerformance.Stroke] = []
        for k in 0..<60 {
            let start = Double(k) * 12, stresses = (0..<9).map { start + 1 + Double($0) }
            p.set(SpeechPlan(start: start + 0.5, end: start + 10, stresses: stresses,
                             sentences: [SpokenSentence(start: start + 0.5, end: start + 10, meaning: meaning)],
                             cues: words.enumerated().map { WordCue(time: stresses[2 + 3 * $0], word: $1) }), now: start, busy: [])
            out += p.strokes
        }
        return out
    }

    private func share(_ kind: VoicePerformance.Kind, _ all: [VoicePerformance.Stroke]) -> Double {
        Double(all.filter { $0.kind == kind }.count) / Double(max(1, all.count))
    }

    @Test func theSentencePicksTheShape() {
        let plain = strokes(.plain)
        #expect(share(.count, strokes(.list)) > 0.25 && share(.count, plain) == 0)
        #expect(share(.shrug, strokes(.dontKnow)) > 0.08 && share(.shrug, plain) == 0)
        #expect(share(.you, strokes(.question)) > 0.03 && share(.you, plain) == 0)
        #expect(share(.open, strokes(.goodNews)) > share(.open, plain))
        // Sad or soft words have small hands only.
        for meaning in [LineMeaning.sad, .soft] {
            let few = strokes(meaning)
            #expect(Set(few.map(\.kind)).isSubset(of: [.small, .herself]))
            #expect(few.map(\.size).max() ?? 0 < 0.7)
        }
    }

    @Test(arguments: [(WordCue.Word.herself, VoicePerformance.Kind.herself), (.you, .you), (.no, .aside), (.unsure, .shrug), (.count, .count)])
    func aWordSheStressesPicksItsOwn(word: WordCue.Word, kind: VoicePerformance.Kind) {
        // The strokes at the word itself: the third stress of each line, 3 s into its 12.
        func there(_ all: [VoicePerformance.Stroke]) -> [VoicePerformance.Stroke] {
            all.filter { abs($0.time.truncatingRemainder(dividingBy: 12) - 3) < 0.01 }
        }
        let with = there(strokes(.plain, words: [word])), without = there(strokes(.plain))
        #expect(with.count > 30 && share(kind, with) > share(kind, without) + 0.25, "\(share(kind, with)) against \(share(kind, without))")
    }

    @Test(arguments: seeds)
    func whatSaysSomethingByItselfComesSeldom(seed: UInt64) {
        let all = strokes(.dontKnow, words: [.herself, .you], seed: seed)
        for kind in VoicePerformance.Kind.allCases where kind.marked {
            let times = all.filter { $0.kind == kind }.map(\.time)
            for (a, b) in zip(times, times.dropFirst()) { #expect(b - a >= VoicePerformance.markedGap, "\(kind) twice in \(b - a) s") }
        }
    }

    @Test func herWordsAreFoundInWhatSheSays() {
        let cues = SpeechPlanner.systemVoice(text: "I'd say no. Do you want two, or maybe three?", start: 3).cues
        #expect(cues.map(\.word) == [.herself, .no, .you, .count, .unsure, .count])
        #expect(zip(cues, cues.dropFirst()).allSatisfy { $0.time < $1.time } && cues.allSatisfy { $0.time >= 3 })
        #expect(WordCue.of("DON\u{2019}T!") == .no && WordCue.of("42,") == .count && WordCue.of("\u{2026}") == nil && WordCue.of("your") == .you)
        let slow = SpeechPlanner.systemVoice(text: "Not you.", start: 1)
        #expect(slow.moved(to: 3).cues == slow.cues.map { WordCue(time: $0.time + 2, word: $0.word) })
    }

    /// No joint of her arms turns faster than a person's does in talk, whichever shape follows which.
    @Test(arguments: seeds)
    func theHandsNeverSnap(seed: UInt64) {
        var p = VoicePerformance(seed: seed)
        let rest = MotionClip.rest.pose(at: 0)
        for (k, meaning) in LineMeaning.allCases.enumerated() {
            let start = Double(k) * 12
            p.set(SpeechPlan(start: start + 0.5, end: start + 11, stresses: (0..<20).map { start + 0.8 + 0.5 * Double($0) },
                             sentences: [SpokenSentence(start: start, end: start + 11, meaning: meaning)]), now: start, busy: [])
            var last = p.handsPose(at: start, over: rest)
            for i in 1..<1200 {
                let now = p.handsPose(at: start + Double(i) / 100, over: rest)
                #expect(gap(now, last) < 4.5, "\(gap(now, last) * 100) degrees a second, \(meaning)")
                last = now
            }
        }
    }

    @Test func aHandUnderTheOtherWaitsForIt() {
        var p = VoicePerformance(seed: 3)
        p.set(SpeechPlan(start: 1, end: 30, stresses: (0..<28).map { 1.5 + Double($0) }), now: 0, busy: [])
        let clasped = MotionClip.handsFront.pose(at: 0)
        for k in 0..<320 {
            let t = Double(k) / 10, added = p.handsPose(at: t, over: clasped, holding: HandHold(leftUnder: 1))
            // Her left hand lies under her right one: it never goes up through it alone.
            if gap(added, .zero, MotionSide.left.arm) > 1 { #expect(gap(added, .zero, MotionSide.right.arm) > 1, "at \(t)") }
        }
    }
}

@Suite("Thinking, her clasped hands, her laughs")
struct MotionShapesTests {
    @Test(arguments: seeds)
    func sheThinksWithAHandAndPutsItDown(seed: UInt64) {
        var layer = ThinkLayer(seed: seed, start: 0)
        var seen: [Int] = [], sides = Set<Bool>(), was = 0.0, downs = 0
        for i in 0..<12_000 {
            layer.advance(to: Double(i) / 20, thinking: true)
            let w = layer.weight
            #expect(abs(w - was) < 0.12, "her arms jumped")
            if was == 0, w > 0 { seen.append(layer.shape); sides.insert(layer.mirrored) }
            if was > 0, w == 0 { downs += 1 }
            was = w
        }
        #expect(Set(seen).count == ThinkLayer.shapes.count && sides.count == 2)
        #expect(zip(seen, seen.dropFirst()).allSatisfy { $0 != $1 }, "the same one twice running")
        #expect(downs >= seen.count - 1 && (24...55).contains(seen.count), "\(seen.count) times in ten minutes")
    }

    @Test(arguments: seeds)
    func herHandComesUpAsSheThinksAndLeavesWhenSheStops(seed: UInt64) {
        var director = MotionDirector(seed: seed, start: 0), other = director
        var most = 0.0, after = 0.0
        for i in 0..<600 {
            let t = Double(i) / 20
            let a = director.frame(at: t, input: MotionInput(state: t < 12 ? .thinking : .idle)).pose
            let b = other.frame(at: t, input: MotionInput(state: .idle)).pose
            if t < 12 { most = max(most, gap(a, b)) } else if t > 12 + ThinkLayer.goes + 0.2 { after = max(after, gap(a, b)) }
        }
        #expect(most > 40, "her hand moved \(most) degrees")
        #expect(after < 3, "\(after) degrees left of it")
    }

    /// In care and under Reduce Motion her arms do what they do when she is idle: no hand to her face.
    @Test(arguments: seeds)
    func inCareAndUnderReduceMotionNoHandGoesUp(seed: UInt64) {
        for held in [MotionConditions(care: true), MotionConditions(reduceMotion: true)] {
            let thinking = frames(seed, .thinking, seconds: 60) { _ in held }, idle = frames(seed, .idle, seconds: 60) { _ in held }
            for (a, b) in zip(thinking, idle) { #expect(gap(a.pose, b.pose) < 1e-9) }
        }
    }

    /// No shrug of a shoulder or turn of a hand in care: she stands as she does while she speaks, when there is none.
    @Test(arguments: seeds)
    func inCareSheDoesNotFidget(seed: UInt64) {
        var quiet = MotionDirector(seed: seed, start: 0), speaking = quiet
        let input = MotionInput(state: .idle, conditions: MotionConditions(care: true))
        for i in 0..<2400 {
            let t = Double(i) / 20
            if i == 1 { speaking.speak(SpeechPlan(start: t, end: 130), now: t) }
            let a = quiet.frame(at: t, input: input).pose, b = speaking.frame(at: t, input: input).pose
            for bone in [MotionBone.leftShoulder, .rightShoulder, .leftUpperArm, .rightUpperArm, .leftHand, .rightHand] {
                #expect(a[bone] == b[bone], "\(bone) at \(t)")
            }
        }
    }

    @Test(arguments: seeds)
    func careArrivingTakesHerHandDownForGood(seed: UInt64) {
        let at = 6.0
        let thinking = frames(seed, .thinking, seconds: 40) { MotionConditions(care: $0 >= at) }
        let idle = frames(seed, .idle, seconds: 40) { MotionConditions(care: $0 >= at) }
        #expect(gap(thinking[Int(at * 20) - 1].pose, idle[Int(at * 20) - 1].pose) > 30)
        for i in Int((at + ThinkLayer.goes + 0.1) * 20)..<thinking.count { #expect(gap(thinking[i].pose, idle[i].pose) < 3) }
    }

    @Test func aMirroredPoseHasItsFingersOnTheOtherHand() {
        let p = MotionClip.index.pose(at: MotionClip.index.stroke), m = p.mirrored()
        #expect(p.rightFingers != p.leftFingers && m.leftFingers == p.rightFingers && m.rightFingers == p.leftFingers)
        #expect(MotionPose.mix(p, m, 0.5).leftFingers == MotionPose.mix(p, m, 0.5).rightFingers)
    }

    @Test(arguments: [MotionClip.giggle, .laugh])
    func aLaughShakesHerShouldersAndIsOver(clip: MotionClip) {
        var turns = 0, last = 0.0, way = 0.0
        for i in 0...Int(clip.length * 60) {
            let up = clip.pose(at: Double(i) / 60)[.leftShoulder].roll
            let now = up - last
            if i > 1, abs(now) > 1e-3, now * way < 0 { turns += 1 }
            if abs(now) > 1e-3 { way = now }
            last = up
        }
        #expect(turns >= 5, "\(turns) turns of her shoulders")
        // Her head and back start and end level, and both arms are the clip's: the left hand has somewhere to be.
        for t in [0, clip.length] { #expect(gap(clip.pose(at: t), .zero, ArmShape.trunk) < 0.5) }
        #expect(clip.owns == MotionClip.armBones)
    }

    @Test func writtenLaughterIsASmallLaughAndTalkOfItIsNot() {
        #expect(GestureRules.intent(of: GestureRules.words("Haha, you did what?")).intent == .laughing && ReplyIntent.laughing.gesture == .giggle)
        #expect(GestureRules.intent(of: GestureRules.words("That made them laugh out loud.")).intent != .laughing)
    }
}
