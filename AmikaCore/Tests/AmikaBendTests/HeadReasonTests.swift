import Foundation
import Testing
@testable import AmikaBendKit
@testable import AmikaCore

/// Every move of her head has a reason (docs/ALIVE.md; MoveReason, HeadLook, HeadWords). Made-up lines, a made-up
/// figure, times counted from 0 (D-009, R-024), fixed seeds.
@Suite struct HeadReasonTests {
    struct Seen {
        var t: Double
        var frame: AliveFrame
        var pose: BodyBend.Pose
    }

    /// Runs her from 0 to `seconds`: `state` at each time, and `act` before each frame.
    static func run(seed: UInt64 = 5, seconds: Double, conditions: (Double) -> AliveConditions = { _ in AliveConditions() },
                    state: (Double) -> PetState, act: (inout AliveDirector, Double) -> Void = { _, _ in })
        throws -> (frames: [Seen], moves: [ReasonedMove]) {
        let manifest = try #require(BendFigure.manifest())
        let measures = try #require(BodyBend.Measures(manifest: manifest))
        var director = AliveDirector(seed: seed, start: 0)
        director.headTurnLimit = manifest.headTurnLimit
        director.turnsHead = true
        var driver = BodyBend.Driver(measures: measures, headTurnLimit: manifest.headTurnLimit, seed: seed)
        var out: [Seen] = [], moves: [ReasonedMove] = []
        for i in 0..<Int(seconds * 60) {
            let t = Double(i) / 60, c = conditions(t), s = state(t)
            act(&director, t)
            let shape: MouthShape? = s == .talking ? MouthShape(mouth: .a, open: 0.4 + 0.3 * sin(t * 15)) : nil
            let frame = director.frame(at: t, state: s, speech: shape, conditions: c)
            out.append(Seen(t: t, frame: frame, pose: driver.pose(for: frame, at: t, breathOnly: BodyBend.Driver.breathOnly(c))))
            for m in director.moves.suffix(4) where !moves.suffix(8).contains(m) { moves.append(m) }
        }
        return (out, moves)
    }

    static func once(_ at: Double, _ t: Double) -> Bool { t >= at && t < at + 1.0 / 60 - 1e-9 }

    /// She says `text`, its audio from `at` on, told half a second before.
    static func says(_ text: String, at: Double, seed: UInt64 = 5, care: Bool = false, seconds: Double = 8)
        throws -> (frames: [Seen], moves: [ReasonedMove], plan: SpeechPlan) {
        let plan = SpokenLine(systemVoice: text).starting(at: at)
        let r = try run(seed: seed, seconds: seconds, conditions: { _ in AliveConditions(care: care) },
                        state: { $0 < at ? .thinking : ($0 < plan.end ? .talking : .idle) },
                        act: { d, t in if once(at - 0.5, t) { d.speak(plan, at: t) } })
        return (r.frames, r.moves, plan)
    }

    // MARK: her words

    @Test func whichWordsHerHeadGoesWith() {
        let cases: [(String, Int?, MoveReason?)] = [
            ("Yes, let's do that.", 0, .agree), ("Oh yes, that one.", 1, .agree), ("Of course you can.", 0, .agree),
            ("No, not today.", 0, .disagree), ("Nope.", 0, .disagree), ("Well, no, it closes at five.", 1, .disagree),
            ("No, one more is too many.", 0, .disagree), ("Not really.", 0, .disagree),
            ("Maybe the blue one.", 0, .unsure), ("Hmm, I'm not sure about that.", 0, .unsure), ("It could rain, I guess.", 3, .unsure),
            ("That is great news!", 2, .goodNews), ("You did it!", 0, .goodNews),
            // None of these is hers to nod or shake at.
            ("No problem at all.", nil, nil), ("No worries!", nil, nil), ("No one came.", nil, nil), ("Never mind that.", nil, nil),
            ("Is there no milk left?", nil, nil), ("They said yes to the plan.", nil, nil), ("The bus is at nine.", nil, nil),
            ("That is not great news.", nil, nil), ("", nil, nil),
            // Sad or soft: her head stays with them, whatever the words.
            ("No, I'm so sorry.", nil, nil), ("Yes, that sounds so lonely.", nil, nil), ("No rush, take your time.", nil, nil),
            ("No, you are not alone, I'm here with you.", nil, nil),
        ]
        for (text, word, reason) in cases {
            let found = HeadWords.of(text)
            #expect(found?.reason == reason, "\(text)")
            #expect(found?.word == word, "\(text)")
        }
    }

    @Test func itsTimeIsTheWordsTime() throws {
        let plan = SpokenLine(systemVoice: "The shop is near the park. No, it closes at five. Yes, we can go now.").starting(at: 10)
        #expect(plan.headWords.map(\.reason) == [.disagree, .agree])
        #expect(plan.sentences.count == 3)
        for (word, sentence) in zip(plan.headWords, plan.sentences.dropFirst()) { #expect(abs(word.at - sentence.start) < 0.35) }
        let longer = plan.stretched(to: 2 * (plan.end - plan.start))
        for (a, b) in zip(plan.headWords, longer.headWords) { #expect(abs((b.at - 10) - 2 * (a.at - 10)) < 1e-9) }
        #expect(plan.moved(to: 4).headWords.map { $0.at + 6 } == plan.headWords.map(\.at))
    }

    @Test func aYesIsANodAndANoIsASmallShake() throws {
        let yes = try Self.says("Yes, the blue one is nice.", at: 2)
        let word = try #require(yes.plan.headWords.first?.at)
        let nods = yes.frames.filter { abs($0.t - word) < 0.45 }.map { $0.frame.look.nod }
        #expect((nods.max() ?? 0) > 4)
        #expect(yes.moves.contains { $0.reason == .agree && abs($0.at - word) < 0.2 })

        let no = try Self.says("No, it closes at five.", at: 2)
        let at = try #require(no.plan.headWords.first?.at)
        let during = no.frames.filter { $0.t >= at - 0.15 && $0.t <= at + 1 }.map { $0.frame.look.turn }
        #expect((during.max() ?? 0) > 2.5 && (during.min() ?? 0) < -2.5)
        // Two swings, over in under 0.9 s, 5 to 6 degrees at most.
        #expect(HeadLook.shakeTime < 0.9 && (5...6).contains(HeadLook.shakeSize))
        #expect(no.moves.contains { $0.reason == .disagree })
        // It bites: a line that says neither has neither.
        let plain = try Self.says("The shop is near the park.", at: 2)
        #expect(!plain.moves.contains { $0.reason == .agree || $0.reason == .disagree })
    }

    @Test func aNoInACareTurnOrACrisisLineNeverShakesHerHead() throws {
        for (text, care) in [("No, it closes at five.", true), ("No, you are not alone, I'm here with you.", false),
                             ("No, I'm so sorry. Please call someone now.", false), ("No. Yes. Maybe. Great news!", true)] {
            let r = try Self.says(text, at: 2, care: care)
            #expect(!r.moves.contains { [.agree, .disagree, .unsure, .goodNews].contains($0.reason) }, "\(text)")
            if care { #expect(r.moves.isEmpty && r.frames.allSatisfy { $0.pose.turn == 0 && $0.pose.nod == 0 && $0.pose.roll == 0 }) }
        }
    }

    // MARK: each reason, in time

    @Test func whenTheyTalkSheComesToThemAndNodsAtTheirPause() throws {
        // She looks away to a touch as they start; 1.6 s of voice, then quiet.
        let r = try Self.run(seconds: 9, state: { $0 < 3 ? .idle : .listening }, act: { d, t in
            if Self.once(2.6, t) { d.show(x: 1, y: 0, at: t) }
            if t >= 3 { d.hear(level: t > 3.3 && t < 4.9 ? 0.6 : 0, at: t) }
        })
        let talk = try #require(r.moves.first { $0.reason == .theyTalk })
        #expect(abs(talk.at - 3) < 0.05 && talk.aim == .front)
        #expect(abs(try #require(r.frames.first { $0.t >= 6 }).frame.look.turn) < 5)
        let nod = try #require(r.moves.first { $0.reason == .theyPause })
        #expect(nod.at > 4.9 && nod.at < 4.9 + ListenCues.pause + 0.8)
        #expect((r.frames.filter { $0.t >= nod.at && $0.t < nod.at + 0.5 }.map { $0.frame.look.nod }.max() ?? 0) > 3)
        // Listening she leans in and tilts, and her head is a little turned to them.
        let late = try #require(r.frames.first { $0.t >= 8 })
        #expect(late.frame.body.leanIn > 0.3 && abs(late.frame.look.roll) > 3)
        // It bites: with nobody talking there is no nod.
        let silent = try Self.run(seconds: 9, state: { $0 < 3 ? .idle : .listening }, act: { d, t in if t >= 3 { d.hear(level: 0, at: t) } })
        #expect(!silent.moves.contains { $0.reason == .theyPause })
    }

    @Test func aQuestionTiltsHerThenSheThinksThenComesBackToAnswer() throws {
        let plan = SpokenLine(systemVoice: "The shop is near the park, just past the old bridge.").starting(at: 7)
        let r = try Self.run(seconds: 10, state: { $0 < 3 ? .listening : ($0 < 7 ? .thinking : .talking) }, act: { d, t in
            if Self.once(3, t) { d.asked(at: t) }
            if Self.once(6.5, t) { d.speak(plan, at: t) }
        })
        let ask = try #require(r.moves.first { $0.reason == .theyAsk }), think = try #require(r.moves.first { $0.reason == .thinking })
        #expect(abs(ask.at - 3) < 0.05)
        #expect((r.frames.filter { $0.t > 3.3 && $0.t < 3.9 }.map { abs($0.frame.look.roll) }.max() ?? 0) > 2.5)
        #expect(think.at > ask.at && think.at < ask.at + 1.1)
        // Up and to one side; her eyes first, her head 80 to 150 ms after them.
        #expect(abs(think.aim.turn) > 9 && think.aim.nod < -3)
        let eyes = try #require(r.frames.first { $0.t >= think.at && abs($0.frame.gazeX) > 0.3 && $0.frame.gazeX * think.aim.turn > 0 })
        let from = try #require(r.frames.first { $0.t >= think.at }).frame.look.turn
        let head = try #require(r.frames.first { $0.t >= think.at && abs($0.frame.look.turn - from) > 0.5 && abs($0.frame.look.turn) > 0.5 })
        #expect(eyes.t < head.t)
        #expect(head.t - think.at >= 0.08 && head.t - think.at < 0.35)
        // The answer is there: back to them half a second before her voice, and facing them at its first word.
        let answer = try #require(r.moves.first { $0.reason == .answering })
        #expect(answer.at > 6.45 && answer.at < 6.6 && r.moves.filter { $0.reason == .answering }.count == 1)
        #expect(abs(try #require(r.frames.first { $0.t >= 7.02 }).frame.look.turn) < 2.5)
        #expect(abs(try #require(r.frames.first { $0.t >= 6.65 }).frame.gazeY) < 0.35)
    }

    /// Each thought has its own side: over many, both, and never one way three times running.
    @Test func herThoughtsDoNotAllGoOneWay() throws {
        for seed in [UInt64(1), 2, 3] {
            let r = try Self.run(seed: seed, seconds: 180, state: { $0.truncatingRemainder(dividingBy: 6) < 4 ? .idle : .thinking })
            let ways = r.moves.filter { $0.reason == .thinking }.map { $0.aim.turn > 0 }
            #expect(ways.count >= 25)
            let right = Double(ways.filter { $0 }.count) / Double(max(1, ways.count))
            #expect(right > 0.25 && right < 0.75, "seed \(seed): \(right)")
            for i in ways.indices.dropFirst(2) { #expect(!(ways[i] == ways[i - 1] && ways[i] == ways[i - 2])) }
        }
    }

    @Test func somethingNewIsLookedAtAndThenThem() throws {
        for side in [-1.0, 1] {
            let r = try Self.run(seconds: 6, state: { _ in .idle }, act: { d, t in if Self.once(1, t) { d.show(x: side, y: 0.4, at: t) } })
            let move = try #require(r.moves.first { $0.reason == .newOnScreen })
            #expect(move.aim.turn * side > 0 && move.aim.nod > 0)
            let there = r.frames.filter { $0.frame.look.turn * side > 4 }
            #expect(try #require(there.first).t < 1.5)
            // 0.6 to 1.2 s of looking, and the way there and back.
            let first = there.filter { $0.t < 3 }
            #expect((first.last?.t ?? 9) < 2.7 && Double(first.count) / 60 > 0.3)
            #expect(abs(try #require(r.frames.first { $0.t >= 3 }).frame.look.turn) < 2)
        }
        let care = try Self.run(seconds: 3, conditions: { _ in AliveConditions(care: true) }, state: { _ in .idle },
                                act: { d, t in if Self.once(1, t) { d.show(x: 1, y: 0, at: t) } })
        #expect(care.moves.isEmpty)
    }

    @Test func theyComeBackAndATouch() throws {
        let r = try Self.run(seconds: 7, state: { _ in .idle }, act: { d, t in
            if Self.once(1, t) { d.cue(.greeting, at: t) }
            if Self.once(4, t) { d.attend(x: 0.8, y: 0, at: t) }
        })
        #expect(abs(try #require(r.moves.first { $0.reason == .cameBack }).at - 1) < 0.05)
        let touch = try #require(r.moves.first { $0.reason == .touched })
        #expect(abs(touch.at - 4) < 0.6 && touch.aim.turn > 4)
    }

    /// Her words' nods and shakes, whatever she was at before them, on her drawing: no point of her jumps.
    @Test func herWordsMoveHerSmoothly() throws {
        let manifest = try #require(BendFigure.manifest())
        let measures = try #require(BodyBend.Measures(manifest: manifest))
        let marks = BendBars.landmarks(measures)
        var most = (px: 0.0, at: "")
        for text in ["No, it closes at five.", "Yes, the blue one is nice.", "Maybe. No, it closes at five. I'm not sure."] {
            for seed in UInt64(1)...16 {
                let r = try Self.says(text, at: 2, seed: seed, seconds: 6)
                for (a, b) in zip(r.frames, r.frames.dropFirst()) {
                    let (f, g) = (BodyBend.Field(measures: measures, pose: a.pose), BodyBend.Field(measures: measures, pose: b.pose))
                    for (name, p) in marks {
                        let step = (g.drawn(p) - f.drawn(p)).length
                        if step > most.px { most = (step, "\(name) \(b.t) \(text)") }
                    }
                }
            }
        }
        print("MEASURE head-reasons words max_step_px=\(most.px) at=\(most.at) bar=4")
        #expect(most.px <= 4)
    }

    // MARK: the whole

    /// Ten minutes of a made-up day with her: her head is never turned over 3 degrees with nothing to say why.
    @Test(arguments: [UInt64(1), 2, 3]) func noTurnWithoutAReason(seed: UInt64) throws {
        let manifest = try #require(BendFigure.manifest())
        var run = try #require(BendRun(manifest: manifest, seed: seed, script: .conversation))
        var turned = 0, unexplained = 0
        for _ in 0..<(600 * 60) {
            let (t, frame, pose) = run.next()
            guard abs(pose.turn) > 3 else { continue }
            turned += 1
            if frame.lookReason == nil {
                unexplained += 1
                print("UNEXPLAINED seed=\(seed) t=\(t) turn=\(pose.turn) look=\(frame.look)")
            }
        }
        print("MEASURE head-reasons seed=\(seed) frames_turned_over_3deg=\(turned) without_a_reason=\(unexplained)")
        #expect(turned > 1000)
        #expect(unexplained == 0)
    }

    /// Everything at once, again and again: never past the drawing's limits, and no jump.
    @Test func manyReasonsAtOnceNeverAddUpPastTheLimits() throws {
        let words: [MoveReason] = [.agree, .disagree, .unsure, .goodNews]
        var look = HeadLook(seed: 8), most = HeadTurn.front, step = 0.0, last = HeadTurn.front
        for i in 0..<(60 * 60) {
            let t = Double(i) / 60
            if i % 40 == 0 { look.seen(x: i % 80 == 0 ? 1 : -1, y: 1, at: t) }
            if i % 13 == 0 { look.pauseNod(at: t) }
            if i % 17 == 0 { look.said(words[(i / 17) % 4], at: t) }
            if i % 29 == 0 { look.stress(side: 1, size: 1, at: t) }
            let now = look.step(at: t, state: .talking, side: 1, touch: nil, free: false, care: false).head
            most = HeadTurn(turn: max(most.turn, abs(now.turn)), nod: max(most.nod, abs(now.nod)), roll: max(most.roll, abs(now.roll)))
            step = max(step, abs(now.turn - last.turn))
            last = now
        }
        #expect(most.turn <= 12 && most.nod <= 9 && most.roll <= 5)
        #expect(most.nod > 8.99)   // it bites: without the hold it would be past it
        #expect(step <= HeadLook.fastestShown / 60 + 1e-9)
        print("MEASURE head-reasons all_at_once most_turn=\(most.turn) most_nod=\(most.nod) most_roll=\(most.roll) turn_step_deg=\(step)")
    }

    /// Sixty seconds of a made-up talk, a line a move, to be read like a script.
    @Test func sixtySecondsReadLikeAScript() throws {
        let lines: [(at: Double, text: String)] = [
            (13, "Yes, the shop near the park. It opens at nine."),
            (32, "No, it closes at five on Sundays. The one by the bridge stays open."),
            (46, "Hmm, I'm not sure. Maybe the blue one goes with it. That is great news about the race!"),
        ]
        let plans = lines.map { SpokenLine(systemVoice: $0.text).starting(at: $0.at) }
        func state(_ t: Double) -> PetState {
            for p in plans where t >= p.start && t < p.end { return .talking }
            switch t {
            case 6..<10, 24..<29, 41..<44: return .listening
            case 10..<13, 29..<32, 44..<46: return .thinking
            default: return .idle
            }
        }
        let r = try Self.run(seed: 3, seconds: 60, state: state, act: { d, t in
            if Self.once(0.5, t) { d.cue(.greeting, at: t) }
            if state(t) == .listening { d.hear(level: t.truncatingRemainder(dividingBy: 2) < 1.4 ? 0.6 : 0, at: t) }
            for at in [10.0, 29, 44] where Self.once(at, t) { d.asked(at: t) }
            if Self.once(56.5, t) { d.show(x: -0.8, y: 0.3, at: t) }
            for p in plans where Self.once(p.start - 0.5, t) { d.speak(p, at: t) }
        })
        for m in r.moves {
            print("SCRIPT \(String(format: "%05.2f", m.at)) \(m.reason.rawValue) turn=\(String(format: "%.1f", m.aim.turn)) "
                + "nod=\(String(format: "%.1f", m.aim.nod)) roll=\(String(format: "%.1f", m.aim.roll))")
        }
        let seen = Set(r.moves.map(\.reason))
        for reason in [MoveReason.cameBack, .theyTalk, .theyPause, .theyAsk, .thinking, .answering, .agree, .disagree, .unsure, .newOnScreen] {
            #expect(seen.contains(reason), "\(reason)")
        }
    }
}
