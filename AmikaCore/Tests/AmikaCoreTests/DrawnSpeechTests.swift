import Foundation
import Testing
@testable import AmikaCore

// docs/briefs/voice-motion.md, the drawn figure: her head, brows, blinks, breath, lean and talking clips follow the line
// she says. Made-up lines, a made-up pack and the committed stock-voice recording; every time is made up (R-024).

private let seeds: [UInt64] = [1, 7, 42, 1234, 98765]

/// Clips of different lengths, each with its stroke off its middle.
private let timings: [BodyClipName: ClipTiming] = [
    .talkBoth: ClipTiming(length: 1.7, stroke: 0.93), .talkLeft: ClipTiming(length: 1.8, stroke: 0.83),
    .talkRight: ClipTiming(length: 1.7, stroke: 0.7), .shrug: ClipTiming(length: 1.6, stroke: 0.6),
    .laugh: ClipTiming(length: 2.4, stroke: 0.5), .chin: ClipTiming(length: 1.9, stroke: 0.7),
]
private let allFace = SpeechFace(raisedBrows: true, wideEyes: true)

private let story = """
    I walked to the market this morning, and the baker had saved a loaf for me. We talked about the rain for a while, \
    then I came home along the river and watched the boats. The big red one was back, with a new flag on its mast. \
    I sat on the wall until my tea was cold, and now I want to draw all of it before I forget.
    """

private struct Played {
    var frames: [(t: Double, frame: AliveFrame)] = []
    var plans: [SpeechPlan] = []
    var stresses: [Double] { plans.flatMap(\.stresses) }
    var starts: [(t: Double, name: BodyClipName)] { BodyClipTests.starts(frames) }
}

/// The lines one after the other, `gap` apart, the first at 3 s, each told `lead` ahead of its voice; talking while one
/// is said, idle else.
private func play(_ lines: [String], seed: UInt64, told: Bool = true, gap: Double = 0.2, lead: Double = SpokenLine.headStart,
                  hz: Double = 60, conditions: (Double) -> AliveConditions = { _ in AliveConditions(hour: 15) },
                  timings own: [BodyClipName: ClipTiming] = timings, face: SpeechFace = allFace, hushAt: Double = .infinity,
                  after: Double = 3) -> Played {
    var director = AliveDirector(seed: seed, start: 0)
    director.clipTimings = own
    director.speechFace = face
    var out = Played()
    var at = 3.0
    for l in lines {
        let plan = SpokenLine(systemVoice: l).starting(at: at)
        out.plans.append(plan)
        at = plan.end + gap
    }
    var next = 0, hushed = false
    for i in 0...Int((at + after) * hz) {
        let t = Double(i) / hz
        if told, next < out.plans.count, t >= out.plans[next].start - lead { director.speak(out.plans[next], at: t); next += 1 }
        if !hushed, t >= hushAt { director.hush(at: t); hushed = true }
        let talking = t < hushAt && out.plans.contains { t >= $0.start && t < $0.end }
        out.frames.append((t, director.frame(at: t, state: talking ? .talking : .idle, conditions: conditions(t))))
    }
    return out
}

@Suite("Her drawn figure follows her words")
struct DrawnSpeechTests {
    // MARK: what she means

    @Test(arguments: [
        ("Did you sleep any better last night?", LineMeaning.question), ("I bought eggs, flour, milk, and a lemon.", .list),
        ("First we wash it, then we cut it.", .list), ("You did it, I knew you could!", .goodNews),
        ("I don't know, maybe it moved.", .dontKnow), ("I\u{2019}m not sure about that one.", .dontKnow),
        ("I'm so sorry, that must have hurt.", .sad), ("Take your time, there is no rush.", .soft),
        ("The bus comes at nine.", .plain), ("Eggs, flour, and milk.", .list), ("So, I looked at your week, and it is busy.", .plain), ("That was not amazing.", .plain), ("Are you okay? \u{201D}", .question),
        ("", .plain),
    ])
    func aSentenceLeansItsWay(_ sentence: String, _ meaning: LineMeaning) {
        #expect(LineMeaning.of(sentence) == meaning, "\(sentence)")
    }

    @Test func eachSentenceHasItsOwnTimeAndMeaning() {
        let plan = SpokenLine(systemVoice: "The bus comes at nine. Do you want to walk? You did it!").starting(at: 10)
        #expect(plan.sentences.map(\.meaning) == [.plain, .question, .goodNews])
        #expect(plan.sentences[0].start == plan.phrases[0].start && plan.sentences[1].start == plan.phrases[1].start)
        #expect(plan.meaning(at: plan.phrases[1].end - 0.1) == .question && plan.meaning(at: 9) == .plain)
        #expect(plan.sentences.last?.end == plan.end)
        #expect(LineMeaning.sentences("It is 3.5 km. Go!").map(\.words) == [4, 1])
        #expect(LineMeaning.sentences("... !").isEmpty && SpokenLine(systemVoice: "").plan.sentences.isEmpty)
    }

    // MARK: clips

    @Test func everyClipsStrokeLandsOnAStressedWordWithRestBetween() {
        var all = 0, kinds: Set<BodyClipName> = []
        for seed in seeds {
            let p = play([story], seed: seed)
            #expect((2...6).contains(p.starts.count), "seed \(seed): \(p.starts.count)")
            for (at, name) in p.starts {
                let stroke = at + timings[name]!.stroke
                let near = p.stresses.map { abs($0 - stroke) }.min()!
                #expect(near <= 1.0 / 60 + 1e-6, "seed \(seed): \(name) \(near)")
                #expect(at + timings[name]!.length <= p.plans[0].end + DrawnSpeech.tail + 0.02)
            }
            for (a, b) in zip(p.starts, p.starts.dropFirst()) {
                #expect(a.name != b.name)
                #expect(b.t - a.t - timings[a.name]!.length >= DrawnSpeech.rest.lowerBound - 0.02)
            }
            all += p.starts.count
            kinds.formUnion(p.starts.map(\.name))
        }
        #expect(all >= 15 && kinds.isSuperset(of: BodyClipName.talking))
        #expect(kinds.isSubset(of: BodyClipName.talking), "a plain story draws only talking moves")
    }

    @Test func theFrameAtTheWordIsTheStrokeFrame() throws {
        var c = try BodyClipTests.clip(.wave)   // holds 2, 2, 3, 3, 2, 2
        #expect(c.timing == ClipTiming(length: 14.0 / 24, stroke: 7.0 / 24))   // the middle frame, 3
        c.strokeFrame = 2
        #expect(c.timing.stroke == 4.0 / 24 && c.play(elapsed: c.timing.stroke + 1e-6)?.frame == 2)
        #expect(c.problem() == nil)
        let copy = try JSONDecoder().decode(AliveManifest.BodyClip.self, from: JSONEncoder().encode(c))
        #expect(copy == c && copy.strokeFrame == 2)
        c.strokeFrame = 6
        #expect(c.problem() != nil)
        c.strokeFrame = -1
        #expect(c.problem() != nil)
        let still = AliveManifest.BodyClip(name: "wave", frames: [], canvas: c.canvas, neckTrack: [])
        #expect(still.timing == ClipTiming(length: 0, stroke: 0))
    }

    @Test func aPackSaysWhatItsClipsAndFaceCanDo() throws {
        var m = try BodyRigFramesTests.manifest()
        #expect(m.clipTimings == [.wave: ClipTiming(length: 14.0 / 24, stroke: 7.0 / 24), .chest: ClipTiming(length: 0.5, stroke: 0.25)])
        #expect(m.speechFace == SpeechFace())
        m.clips?[0].ownHead = true
        #expect(m.clipTimings[.wave] == nil && m.clipTimings[.chest] != nil)
        m.clips?[1].name = "talk_both_hands"
        #expect(m.clipTimings[.talkBoth] != nil && m.clips?[1].problem() == nil)
        let patch = m.layers["eyes"]!.states["closed"]!
        m.layers["eyes"]?.states["surprised"] = patch
        m.layers["brows"] = AliveManifest.Layer(default: nil, states: ["raised": patch])
        #expect(m.speechFace == allFace)
        // The brows are drawn as solid as the frame says.
        var frame = AliveDirector.still(.talking)
        (frame.brows, frame.browMix) = (.focused, 0.4)
        #expect(m.drawnPatches(for: frame).contains { $0.patch == patch && $0.opacity == 0.4 })
    }

    @Test func shortRepliesHaveNoClipButALaterSentenceCan() {
        for seed in seeds {
            #expect(play(["Sure, the blue one is lovely."], seed: seed).starts.isEmpty)
            // Said apart, each is its own short reply; said together they are one long one.
            let parts = ["The baker kept a loaf for me.", "We talked about the rain for a while.", "The red boat was back on the river.",
                         "It had a new flag on the mast.", "I want to draw it before I forget."]
            #expect(play(parts, seed: seed, gap: 2.5).starts.isEmpty)
        }
        let parts = ["The baker kept a loaf for me.", "We talked about the rain for a while.", "The red boat was back on the river.",
                     "It had a new flag on the mast.", "I want to draw it before I forget."]
        let together = seeds.map { play(parts, seed: $0) }
        #expect(together.reduce(0) { $0 + $1.starts.count } >= seeds.count)
        for p in together {
            #expect(p.starts.allSatisfy { $0.t >= p.plans[1].start - SpokenLine.headStart })
            #expect(zip(p.starts, p.starts.dropFirst()).allSatisfy { $0.name != $1.name && $1.t - $0.t > 3 })
        }
    }

    @Test func whatSheMeansLeansTheClip() {
        func drawn(_ text: String) -> [BodyClipName: Int] {
            var out: [BodyClipName: Int] = [:]
            for seed in 1...40 as ClosedRange<UInt64> { for s in play([text], seed: seed, hz: 24, after: 0).starts { out[s.name, default: 0] += 1 } }
            return out
        }
        func share(_ d: [BodyClipName: Int], _ names: [BodyClipName]) -> Double {
            Double(names.reduce(0) { $0 + (d[$1] ?? 0) }) / Double(max(1, d.values.reduce(0, +)))
        }
        let question = drawn("Would you rather walk along the river this evening or stay at home and finish the drawing we started?")
        #expect(share(question, LineMeaning.question.clips) > 0.6 && (question[.shrug] ?? 0) == 0)
        let good = drawn("That is wonderful, you finished the whole drawing before the evening and everyone at the table loved it!")
        #expect(share(good, LineMeaning.goodNews.clips) > 0.4 && (good[.laugh] ?? 0) == 0)
        // She laughs only at a joke.
        let joke = drawn("Haha, the red boat had its flag on upside down, and the baker told everyone at the market it was a new fashion.")
        #expect(share(joke, [.laugh]) > 0.4)
        let list = drawn("We need flour for the bread, butter for the pan, lemons for the cake, and a candle for the table.")
        #expect(share(list, [.talkRight]) > 0.45)
        let unsure = drawn("I don't know where the red boat went after the storm, nobody at the river has seen it in days.")
        #expect(share(unsure, [.shrug]) > 0.4)
        // Two sentences: nothing plays over the soft one.
        for seed in seeds {
            let p = play([story + " Take your time tonight, and get some rest."], seed: seed)
            let soft = p.plans[0].sentences.last!
            #expect(soft.meaning == .soft && p.starts.allSatisfy { $0.t + timings[$0.name]!.length <= soft.start + 0.02 })
        }
    }

    @Test func sadCareAndStillnessHaveNone() {
        for seed in seeds {
            let sad = play([story + " I'm sorry, I know it hurts."], seed: seed)
            #expect(sad.starts.isEmpty && sad.frames.allSatisfy { $0.frame.brows == .none && $0.frame.eyes != .surprised })
            #expect(sad.frames.allSatisfy { $0.frame.body.leanIn < 1e-9 })
            for c in [AliveConditions(reduceMotion: true), AliveConditions(lowPower: true), AliveConditions(luminanceReduced: true)] {
                let calm = play([story], seed: seed, conditions: { _ in c })
                #expect(calm.starts.isEmpty && calm.frames.allSatisfy { $0.frame.headRoll == 0 && $0.frame.headY == 0 && $0.frame.brows == .none })
            }
            // Care: exactly as without the line, whether she was in it from the start or it came in the middle.
            let always: (Double) -> AliveConditions = { _ in AliveConditions(hour: 15, care: true) }
            #expect(play([story], seed: seed, conditions: always).frames.map(\.frame)
                    == play([story], seed: seed, told: false, conditions: always).frames.map(\.frame))
            let turned = play([story], seed: seed, conditions: { AliveConditions(hour: 15, care: $0 >= 9) })
            #expect(turned.frames.allSatisfy { $0.t < 9 || ($0.frame.body.clip == nil && $0.frame.brows == .none && $0.frame.body.leanIn < 0.05) })
        }
        var plan = SpokenLine(systemVoice: story).starting(at: 0)
        #expect(!plan.isSad)
        plan.face = .sad   // her mind's own tag
        #expect(plan.isSad)
    }

    @Test func aCueAndHerLineNeverPlayTheSameClipTwice() {
        let line = "I don't know where the red boat went after the storm, nobody at the river has seen it in days."
        for seed in seeds {
            var director = AliveDirector(seed: seed, start: 0)
            director.clipTimings = timings
            director.clipLengths = timings.mapValues(\.length)
            let plan = SpokenLine(systemVoice: line).starting(at: 3)
            var frames: [(t: Double, frame: AliveFrame)] = []
            for i in 0..<600 {
                let t = Double(i) / 60
                if i == 150 { director.speak(plan, at: t); director.cue(.dontKnow, at: t) }
                frames.append((t, director.frame(at: t, state: t >= 3 && t < plan.end ? .talking : .idle, conditions: AliveConditions(hour: 15))))
            }
            let starts = BodyClipTests.starts(frames)
            #expect(starts.filter { $0.name == .shrug }.count <= 1)
            #expect(zip(starts, starts.dropFirst()).allSatisfy { $1.t - $0.t - timings[$0.name]!.length >= DrawnSpeech.rest.lowerBound - 0.05 })
        }
    }

    @Test func aMissedStartIsSkippedAndAWalkIsLeftAlone() {
        var speech = DrawnSpeech(seed: 3)
        let plan = SpokenLine(systemVoice: story).starting(at: 1)
        speech.set(plan, now: 0.5, timings: timings, face: allFace, last: nil, free: -.infinity)
        let first = speech.clips[0]
        var copy = speech
        #expect(speech.clipDue(at: first.start + 0.5) == nil && speech.clips.count == copy.clips.count - 1)
        #expect(copy.clipDue(at: first.start - 0.01) == nil && copy.clipDue(at: first.start + 0.01) == first && copy.clipDue(at: first.start + 0.02) == nil)
        var body = BodyLife(seed: 1, start: 0)
        body.walking = true
        body.play(.talkBoth, length: 2, start: 1, at: 1)
        #expect(body.clipNow(at: 1.1) == nil)
    }

    // MARK: head, face, breath

    /// Her head's clear low points while she speaks: when, and how deep.
    private func dips(_ p: Played) -> [(t: Double, depth: Double)] {
        let y = p.frames.map(\.frame.headY)
        return p.plans.flatMap { plan in
            p.frames.indices.compactMap { i -> (t: Double, depth: Double)? in
                guard p.frames[i].t > plan.start, p.frames[i].t < plan.end, i > 30, i < y.count - 31,
                      y[i] == y[i - 6...i + 6].max(), y[i] > y[i - 1] else { return nil }
                let depth = min(y[i] - y[i - 30...i].min()!, y[i] - y[i...i + 30].min()!)
                return depth > 0.2 ? (p.frames[i].t, depth) : nil
            }
        }
    }

    /// Her head dips on stressed words, but on few of them (people do not nod at every stress): one in a phrase, or two,
    /// or none, some deep and some light, never a row of them.
    @Test func herHeadDipsOnAFewStressesAndNeverAllOfThem() {
        var on = 0, all = 0, hit = 0, stresses = 0, phrases = 0, bare = 0, row = 0, depths: [Double] = [], seconds = 0.0
        for seed in 1...12 as ClosedRange<UInt64> {
            let p = play([story], seed: seed), found = dips(p)
            func dipped(_ s: Double) -> Bool { found.contains { abs($0.t - s) <= 0.05 } }
            all += found.count
            on += found.filter { d in p.stresses.contains { abs($0 - d.t) <= 0.05 } }.count
            depths += found.map(\.depth)
            stresses += p.stresses.count
            hit += p.stresses.filter(dipped).count
            seconds += p.plans[0].end - p.plans[0].start
            var run = 0
            for s in p.stresses { run = dipped(s) ? run + 1 : 0; row = max(row, run) }
            phrases += p.plans[0].phrases.count
            bare += p.plans[0].phrases.filter { q in !found.contains { $0.t > q.start - 0.05 && $0.t < q.end + 0.05 } }.count
        }
        depths.sort()
        #expect(Double(on) > 0.75 * Double(all), "\(on) of \(all) on a stress")
        #expect((0.08...0.45).contains(Double(hit) / Double(stresses)), "\(hit) of \(stresses) stresses")
        #expect((8...32).contains(Double(all) / seconds * 60), "\(Double(all) / seconds * 60) a minute")
        #expect(row <= 3, "\(row) stresses in a row")
        #expect((0.1...0.6).contains(Double(bare) / Double(phrases)), "\(bare) of \(phrases) phrases without")
        #expect(depths[depths.count * 9 / 10] > 2 * depths[depths.count / 10])
    }

    /// The strongest stress of the line always has its dip, and two are never close together.
    @Test func theLinesStrongestStressAlwaysDips() {
        let plan = SpokenLine(systemVoice: story).starting(at: 1)
        for seed in 1...30 as ClosedRange<UInt64> {
            var speech = DrawnSpeech(seed: seed)
            speech.set(plan, now: 0.5, timings: [:], face: allFace, last: nil, free: -.infinity)
            let dips = speech.performance.dips, top = speech.performance.accents.max { $0.strength < $1.strength }!
            #expect(dips.contains { $0.bump.at == top.time })
            #expect(zip(dips, dips.dropFirst()).allSatisfy { $1.bump.at - $0.bump.at >= VoicePerformance.dipGap })
        }
    }

    // MARK: the packs people have: no talking clip

    /// The seven gestures of a pack made before the talking clips stand in for them, on her stresses; with a pack that has
    /// none at all, head, brows and breath follow her words alone.
    @Test func aPackWithNoTalkingClipStillFollowsHerWords() {
        let old = Dictionary(uniqueKeysWithValues: ([.hair, .chest, .wave, .chin, .shrug, .hips, .clasped] as [BodyClipName])
            .map { ($0, ClipTiming(length: 2, stroke: 1)) })
        for seed in seeds {
            for own in [[:], old] {
                for face in [allFace, SpeechFace()] {
                    let p = play([story], seed: seed, timings: own, face: face), still = play([story], seed: seed, told: false, timings: own)
                    if own.isEmpty {
                        #expect(p.starts.isEmpty && p.frames.allSatisfy { $0.frame.body.clip == nil })
                    } else {
                        #expect(!p.starts.isEmpty && p.starts.allSatisfy { c in
                            BodyClipName.insteadOfTalking.contains(c.name) && p.stresses.contains { abs(c.t + 1 - $0) < 0.05 }
                        }, "\(p.starts)")
                    }
                    #expect(dips(p).count >= 2)
                    #expect(p.frames.contains { $0.frame.brows == .focused } == face.raisedBrows)
                    #expect(p.frames.contains { $0.frame.body.leanIn > 1 })
                    // What her hands and mouth do is as it was; the scale is her breath.
                    #expect(zip(p.frames, still.frames).allSatisfy { $0.frame.mouth == $1.frame.mouth && $0.frame.body.handLeft == $1.frame.body.handLeft })
                }
            }
            let asked = play(["The boat is back at the river again, and the flag is new. Do you want to come and see it with me tomorrow?"],
                             seed: seed, timings: old)
            #expect(asked.starts.allSatisfy { BodyClipName.insteadOfTalking.contains($0.name) })
        }
    }

    /// Tucking her hair, hands on hips or clasped: never begun while she talks; they wait for a short line to end.
    @Test func restingGesturesWaitUntilSheIsQuiet() {
        #expect(BodyClipName.allCases.filter { !$0.playsWhileTalking } == [.hair, .hips, .clasped, .walk, .standShift, .listenNod])
        for seed in seeds {
            for (cue, text) in [(BodyCue.shy, "Oh, that is kind of you to say."), (.teased, story), (.greeting, "Hey, there you are, the kettle is on.")] {
                var director = AliveDirector(seed: seed, start: 0)
                director.clipLengths = Dictionary(uniqueKeysWithValues: BodyClipName.allCases.filter { $0 != .walk }.map { ($0, 2) })
                let plan = SpokenLine(systemVoice: text).starting(at: 3)
                var frames: [(t: Double, frame: AliveFrame)] = []
                for i in 150..<Int((plan.end + 4) * 60) {
                    let t = Double(i) / 60
                    if i == 150 { director.speak(plan, at: t) }
                    if i == 190 { director.cue(cue, at: t) }
                    frames.append((t, director.frame(at: t, state: t >= 3 && t < plan.end ? .talking : .idle, conditions: AliveConditions(hour: 15))))
                }
                let starts = BodyClipTests.starts(frames)
                switch cue {
                case .greeting: #expect(starts.map(\.name) == [.wave] && starts[0].t < 3.5)
                case .shy: #expect(starts.count == 1 && starts[0].t >= plan.end && [.hair, .clasped].contains(starts[0].name))
                default: #expect(starts.isEmpty, "a long line: too late for it")
                }
            }
        }
    }

    @Test func inATalkACueDoesNotPlayTheSameMoveAgainWithinAMinute() {
        let line = SpokenLine(systemVoice: "The boat is back at the river again, and the flag is new.").starting(at: 20)
        for (cue, talks, times) in [(BodyCue.askBack, true, 1), (.askBack, false, 2), (.touched, true, 2)] {
            var director = AliveDirector(seed: 9, start: 0)
            director.clipLengths = [.chin: 2, .chest: 2]
            var frames: [(t: Double, frame: AliveFrame)] = []
            for i in 0..<3000 {
                let t = Double(i) / 60
                if talks, i == 1190 { director.speak(line, at: t) }
                if i == 60 || i == 2640 { director.cue(cue, at: t) }   // 43 s apart
                frames.append((t, director.frame(at: t, state: talks && line.start...line.end ~= t ? .talking : .idle, conditions: AliveConditions(hour: 15))))
            }
            // Her answers, not the moves she makes by herself when nobody asks anything (BodyClipName.idle).
            let answers = BodyClipTests.starts(frames).filter { s in [1.0, 44].contains { s.t >= $0 && s.t < $0 + 4 } }
            #expect(answers.count == times, "\(cue) \(talks)")
        }
    }

    @Test func herHeadStaysInItsLimitsAndNothingJumps() {
        for seed in seeds {
            let runs = [play([story, "You did it, that is wonderful news for all of us!"], seed: seed), play([story], seed: seed, hushAt: 8.3),
                        play([story, story], seed: seed, gap: 0, lead: 0)]
            for p in runs {
                for ((_, a), (t, b)) in zip(p.frames, p.frames.dropFirst()) {
                    #expect(abs(b.headRoll) <= HeadMotion.rollLimit && abs(b.headX) <= HeadMotion.xLimit && abs(b.headY) <= HeadMotion.yLimit)
                    #expect(b.scale >= 1 && b.scale <= 1 + AliveDirector.breathAmplitude + 1e-9)
                    let ok = abs(b.headRoll - a.headRoll) < 0.35 && abs(b.headY - a.headY) < 0.5 && abs(b.headX - a.headX) < 0.2
                        && abs(b.scale - a.scale) < 0.0025 && abs(b.body.torsoRoll - a.body.torsoRoll) < 0.135 && abs(b.body.leanIn - a.body.leanIn) < 0.15
                    #expect(ok, "seed \(seed) at \(t): roll \(b.headRoll - a.headRoll) y \(b.headY - a.headY) torso \(b.body.torsoRoll - a.body.torsoRoll)")
                }
                // A quick lean is smooth when its speed changes little by little: that is what a jerk breaks first.
                let torso = p.frames.map(\.frame.body.torsoRoll)
                for i in 2..<torso.count {
                    let change = torso[i] - 2 * torso[i - 1] + torso[i - 2]
                    #expect(abs(change) < 0.03, "seed \(seed) at \(p.frames[i].t): torso change of step \(change)")
                }
            }
        }
    }

    /// Care, or the person speaking, in the middle of a line: her head and lean go back to rest from where they are.
    @Test func aLineCutOffEasesAway() {
        for seed in seeds {
            for listens in [false, true] {
                for cut in [6.4, 8.1, 9.7, 12.3] {
                    var director = AliveDirector(seed: seed, start: 0)
                    let plan = SpokenLine(systemVoice: story).starting(at: 3)
                    var before: AliveFrame?, rolled = 0.0
                    for i in 150..<1000 {
                        let t = Double(i) / 60
                        if i == 150 { director.speak(plan, at: t) }
                        let f = director.frame(at: t, state: listens && t >= cut ? .listening : .talking,
                                               conditions: AliveConditions(hour: 15, care: !listens && t >= cut))
                        if let b = before {
                            #expect(abs(f.headRoll - b.headRoll) < 0.36 && abs(f.headX - b.headX) < 0.2 && abs(f.headY - b.headY) < 0.35
                                    && abs(f.body.leanIn - b.body.leanIn) < 0.15, "seed \(seed) cut \(cut) at \(t): \(f.headRoll - b.headRoll) \(f.headX - b.headX) \(f.headY - b.headY)")
                            // Its speed changes little by little too: a quick roll is no jerk.
                            let step = f.headRoll - b.headRoll
                            if i > 151 { #expect(abs(step - rolled) < 0.07, "seed \(seed) cut \(cut) at \(t): change of step \(step - rolled)") }
                            rolled = step
                        }
                        before = f
                    }
                }
            }
        }
    }

    @Test func herBrowsLiftWhereThePackDrawsThem() {
        var lifted = 0.0, talked = 0.0
        for seed in seeds {
            let p = play(["The baker kept a loaf for me. Do you want to share it with me tomorrow?"], seed: seed)
            for (t, f) in p.frames {
                #expect(f.brows == .none ? f.browMix == 1 : f.brows == .focused && f.browMix > 0 && f.browMix <= 1 && f.state == .talking)
                #expect(f.eyes != .surprised, "raised brows do it")
                if t > 3 && t < p.plans[0].end { talked += 1; lifted += f.brows == .focused ? 1 : 0 }
            }
            let end = p.plans[0].phrases.last!.end
            #expect(p.frames.contains { abs($0.t - end + 0.05) < 0.02 && $0.frame.brows == .focused }, "up at the question's end")
            // Up or not: never more than 0.15 s half-way, where two pairs would show.
            var half = 0, most = 0
            for (_, f) in p.frames { half = f.brows == .focused && f.browMix < 0.9 ? half + 1 : 0; most = max(most, half) }
            #expect(most <= 9, "seed \(seed): \(most) frames")
            // No raised brows drawn: her eyes widen at its end instead; neither drawn: neither.
            let eyes = play(["Do you want to share it with me tomorrow?"], seed: seed, face: SpeechFace(wideEyes: true))
            #expect(eyes.frames.contains { $0.frame.eyes == .surprised } && eyes.frames.allSatisfy { $0.frame.brows == .none })
            let none = play(["Do you want to share it with me tomorrow?"], seed: seed, face: SpeechFace())
            #expect(none.frames.allSatisfy { $0.frame.eyes != .surprised && $0.frame.brows == .none })
        }
        #expect(lifted / talked > 0.1 && lifted / talked < 0.65)
        let good = play(["That is wonderful, you finished the whole drawing!"], seed: 7)
        #expect(good.frames.contains { $0.frame.eyes == .surprised })
    }

    @Test func sheBreathesInBeforeSheSpeaksAndAtHerPace() {
        for seed in seeds {
            let p = play([story], seed: seed)
            func scale(_ t: Double) -> Double { p.frames.min { abs($0.t - t) < abs($1.t - t) }!.frame.scale }
            // Full, or breathing in, as her voice starts.
            #expect(scale(3) > scale(2.9) || scale(3) > 1 + 0.8 * AliveDirector.breathAmplitude, "seed \(seed)")
            // Never panting: breaths begin at least 3 s apart once she talks.
            let talk = p.frames.filter { $0.t > 3 && $0.t < p.plans[0].end }.map(\.frame.scale)
            var lows: [Int] = []
            for i in 1..<talk.count - 1 where talk[i] < talk[i - 1] && talk[i] <= talk[i + 1] { lows.append(i) }
            #expect(zip(lows, lows.dropFirst()).allSatisfy { $1 - $0 > 170 }, "seed \(seed): \(lows)")
        }
    }

    @Test func sheBlinksAtHerPausesAndNotTooOften() {
        var near = 0.0, all = 0.0, nearToday = 0.0, allToday = 0.0, seconds = 0.0
        for seed in 1...12 as ClosedRange<UInt64> {
            for told in [true, false] {
                let p = play([story], seed: seed, told: told, after: 0)
                let pauses = zip(p.plans[0].phrases, p.plans[0].phrases.dropFirst()).filter { $1.start - $0.end >= 0.12 }.map { $0.0.end }
                var shut = false
                for (t, f) in p.frames where t > 3 && t < p.plans[0].end {
                    let now = f.eyeOpenness < 0.5
                    if now, !shut {
                        let close = pauses.contains { t - $0 > -0.1 && t - $0 < 0.35 } ? 1.0 : 0
                        if told { all += 1; near += close } else { allToday += 1; nearToday += close }
                    }
                    shut = now
                }
                if told { seconds += p.plans[0].end - 3 }
            }
        }
        #expect(near / all > 1.5 * nearToday / allToday)
        #expect((20...30).contains(all / seconds * 60), "\(all / seconds * 60) a minute")
    }

    /// A blink pulled to a pause is one she was about to make: over a long time she blinks no more often for it.
    @Test func pulledBlinksDoNotAddUp() {
        func count(pull: Bool) -> Double {
            var n = 0
            for seed in 1...20 as ClosedRange<UInt64> {
                var b = BlinkSchedule(seed: seed, start: 0), shut = false
                for i in 0..<18_000 {
                    let t = Double(i) / 60
                    if pull, i % 150 == 149 { b.pull(to: t) }
                    let now = b.openness(at: t, talking: true) < 0.5
                    if now, !shut { n += 1 }
                    shut = now
                }
            }
            return Double(n) / 100
        }
        let pulled = count(pull: true), free = count(pull: false)
        #expect(abs(pulled - free) < 1.2 && (24...27).contains(pulled), "\(pulled) and \(free) a minute")
    }

    @Test func sheLeansInOnceOnAStress() {
        for seed in seeds {
            let p = play([story], seed: seed)
            let lean = p.frames.map(\.frame.body.leanIn)
            let most = lean.max()!
            #expect(most > 1 && most <= DrawnSpeech.leanSize + 1e-9)
            let at = p.frames[lean.firstIndex(of: most)!].t
            #expect(p.stresses.contains { abs($0 - at) < 0.05 })
            #expect(lean.filter { $0 > 0.01 }.count < 100, "under 1.7 s of it")
        }
    }

    // MARK: with the audio

    @Test func aLineIsMeasuredOnceAndMovesToItsAudio() throws {
        let r = try LipSyncRecording.load()
        let tokens = r.tokens.map(\.p), durations = r.tokens.map { Int((($0.e - $0.s) / SpeechPlanner.kokoroFrame).rounded()) }
        let line = SpokenLine(text: "", tokens: tokens, durations: durations, samples: r.samples, rate: 24_000)
        #expect(line.plan.start == 0 && abs(line.plan.end - r.seconds) < 0.01 && line.plan.voice != nil)
        let later = line.starting(at: 100)
        #expect(later.voice?.start == 100 && later.voice?.loudness == line.plan.voice?.loudness)
        #expect(zip(later.stresses, line.plan.stresses).allSatisfy { abs($0 - $1 - 100) < 1e-9 } && later.phrases.count == line.plan.phrases.count)
        let spelled = SpokenLine(text: "The baker kept a loaf for me.", samples: r.samples, rate: 24_000)
        #expect(abs(spelled.plan.end - r.seconds) < 0.01 && spelled.plan.voice != nil && !spelled.plan.sentences.isEmpty)
        #expect(SpokenLine(text: "Hi.", tokens: [], durations: [], samples: [], rate: 24_000).plan.end == 0)
    }

    @Test func audioThatStartsLateTakesHerWithIt() {
        for seed in seeds {
            var director = AliveDirector(seed: seed, start: 0)
            director.clipTimings = timings
            let plan = SpokenLine(systemVoice: story).starting(at: 3)
            director.speak(plan, at: 2.5)
            let before = director.clipsAhead
            director.voiceStarted(at: 3.4)
            #expect(!before.isEmpty && zip(before, director.clipsAhead).allSatisfy { abs($1.stroke - $0.stroke - 0.4) < 1e-9 && abs($1.start - $0.start - 0.4) < 1e-9 })
            director.hush(at: 4)
            #expect(director.clipsAhead.isEmpty)
            director.voiceStarted(at: 9)   // after the end of it all: nothing to move, nothing breaks
        }
    }

    @Test func theSameWordsTwiceDoNotLookTheSame() {
        let p = play([story, story], seed: 42, gap: 3)
        let a = p.starts.filter { $0.t < p.plans[0].end }, b = p.starts.filter { $0.t > p.plans[1].start - 1 }
        let d = p.plans[1].start - p.plans[0].start
        #expect(a.map(\.name) != b.map(\.name) || zip(a, b).contains { abs($1.t - $0.t - d) > 0.1 })
        #expect(play([story], seed: 42).frames.map(\.frame) == play([story], seed: 42).frames.map(\.frame))
    }
}

/// The bounds above hold for any seed, not for the few they were set with: each phone draws its own.
@Suite("Her drawn figure is smooth whatever she draws")
struct DrawnSpeechSeedTests {
    @Test func noHeadOrShoulderJumpsOnSixtySeeds() {
        var worst: [String: (value: Double, seed: UInt64)] = [:]
        func add(_ name: String, _ v: Double, _ seed: UInt64) { if abs(v) > worst[name]?.value ?? -1 { worst[name] = (abs(v), seed) } }
        for seed in (1...60).map({ UInt64($0 * 7919) }) {
            for p in [play([story, "You did it, that is wonderful news for all of us!"], seed: seed), play([story], seed: seed, hushAt: 8.3),
                      play([story, story], seed: seed, gap: 0, lead: 0)] {
                let f = p.frames.map(\.frame)
                for i in 2..<f.count {
                    let torso = f[i].body.torsoRoll - f[i - 1].body.torsoRoll
                    add("roll", f[i].headRoll - f[i - 1].headRoll, seed)
                    add("nod", f[i].headY - f[i - 1].headY, seed)
                    add("shoulders", torso, seed)
                    add("shoulders' change of step", torso - (f[i - 1].body.torsoRoll - f[i - 2].body.torsoRoll), seed)
                }
            }
            // Cut off by the person or by care.
            for (listens, cut) in [(false, 6.4), (false, 9.7), (true, 8.1), (true, 12.3)] {
                var director = AliveDirector(seed: seed, start: 0), f: [AliveFrame] = []
                for i in 150..<1000 {
                    let t = Double(i) / 60
                    if i == 150 { director.speak(SpokenLine(systemVoice: story).starting(at: 3), at: t) }
                    f.append(director.frame(at: t, state: listens && t >= cut ? .listening : .talking,
                                            conditions: AliveConditions(hour: 15, care: !listens && t >= cut)))
                }
                for i in 2..<f.count {
                    let roll = f[i].headRoll - f[i - 1].headRoll
                    add("cut roll", roll, seed)
                    add("cut roll's change of step", roll - (f[i - 1].headRoll - f[i - 2].headRoll), seed)
                    add("cut nod", f[i].headY - f[i - 1].headY, seed)
                }
            }
        }
        let bounds = ["roll": 0.35, "nod": 0.5, "shoulders": 0.135, "shoulders' change of step": 0.03,
                      "cut roll": 0.36, "cut roll's change of step": 0.07, "cut nod": 0.35]
        #expect(worst.count == bounds.count)
        for (name, bound) in bounds {
            let w = worst[name] ?? (.infinity, 0)
            #expect(w.value < bound, "\(name) \(w.value) on seed \(w.seed)")
        }
    }
}
