import Foundation
import Testing
@testable import AmikaCore

// She moves and shows what she feels with the art a person has (2026-12-22: "she is not really moving or showing real
// emotions", with her whole-body art in build 51). Made-up manifests and lines only; no art is read (D-009).

/// A whole body in one picture (AliveFullBodyTests) that also carries the rig's head and gestures, as her packs do.
enum PaintedBodyPack {
    static func manifest() throws -> AliveManifest {
        var m = try AliveFullBodyTests.manifest()
        let rig = try BodyRigFramesTests.manifest()
        m.body = rig.body
        m.clips = rig.clips
        return m
    }

    static let clips: [BodyClipName: TimeInterval] = [.wave: 4.2, .chest: 1.3, .hair: 4.4, .chin: 1.3, .shrug: 1.3,
                                                      .hips: 1.1, .clasped: 4]
}

@Suite("Her gestures over her painted whole body")
struct PaintedClipTests {
    private func frame(_ clip: BodyClipName, at elapsed: TimeInterval) -> AliveFrame {
        var f = AliveDirector.still(.idle)
        f.body.clip = ClipNow(name: clip, elapsed: elapsed)
        return f
    }

    @Test func aGestureIsDrawnOverHerPaintedBodyWithHerLiveHeadOnIt() throws {
        let m = try PaintedBodyPack.manifest()
        #expect(m.isFullBody && m.drawnGroups != nil)
        #expect(m.paintedClip(for: AliveDirector.still(.idle)) == nil)
        let clip = try #require(m.clip(.wave)), length = clip.length
        let middle = try #require(m.paintedClip(for: frame(.wave, at: length / 2)))
        #expect(middle.covers)
        let first = try #require(middle.draws.first)
        #expect(clip.frames.contains { $0.file == first.file } && first.opacity == 1)
        #expect(first.rect == VRect(x: 0, y: 0, width: m.canvas.width, height: m.canvas.height))
        let heads = try #require(m.body).parts.filter { $0.bone == "head" }.map(\.file)
        #expect(!heads.isEmpty && heads.allSatisfy { h in middle.draws.contains { $0.file == h } })
    }

    @Test func itFadesInOverHerBodyAndNothingJumpsAsItStarts() throws {
        var m = try PaintedBodyPack.manifest()
        // Her packs stand at the same place in both drawings: the clip's first neck point is her painted neck.
        let neck = try #require(m.body?.joint("neck"))
        m.head?.pivot = AliveManifest.Point(x: neck.x, y: neck.y)
        let wave = try #require(m.clips?.firstIndex { $0.name == "wave" })
        let small = try #require(m.clips?[wave].canvas)
        for i in m.clips![wave].neckTrack.indices {
            m.clips![wave].neckTrack[i] = .init(x: neck.x * small.width / m.canvas.width, y: neck.y * small.height / m.canvas.height, angle: 0)
        }
        let start = try #require(m.paintedClip(for: frame(.wave, at: 0.001)))
        #expect(!start.covers)                       // her painted body still shows under it
        #expect(start.draws[0].opacity < 1)
        // Her head on the clip starts where her painted head is drawn, turned as it is turned.
        var turned = frame(.wave, at: 0.001)
        turned.headRoll = 1.5
        turned.headX = 1
        let place = m.headPlacement(turned)
        let head = try #require(m.paintedClip(for: turned)?.draws.first { d in m.body?.parts.contains { $0.bone == "head" && $0.file == d.file } == true })
        let about = VPoint(place.about.x, place.about.y)
        let there = head.transform.apply(about)
        // Her own head's place, given up only as far as the clip has faded in.
        let left = 1 - start.draws[0].opacity
        #expect(place.dx != 0 && place.roll != 0)
        #expect(abs(there.x - (about.x + place.dx * left)) < 1e-6 && abs(there.y - (about.y + place.dy * left)) < 1e-6)
        #expect(abs(head.transform.b - VTransform.rotation(place.roll).b) < 1e-9)
    }

    @Test func aPlayerOfHerHeadAndShouldersPlaysNone() throws {
        let m = try PaintedBodyPack.manifest()
        #expect(!m.playerClips(square: false).isEmpty)
        #expect(m.playerClips(square: true).isEmpty)
    }

    /// The hole that kept her still on a phone: the player of a whole body never handed the director her clips, and the
    /// layers never drew one. Both are app files no Linux test compiles, so their text is read.
    @Test func everyPlayerHandsTheDirectorHerClips() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        var calls = 0
        for path in ["Shared/AliveAvatar.swift", "Shared/AliveBodyView.swift", "AmikaPhone/Float/FloatRenderer.swift"] {
            let text = try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
            for part in text.components(separatedBy: ".frame(at: ").dropFirst() where part.contains("conditions:") {
                let call = part.prefix { $0 != "{" && $0 != ";" }.prefix(420)
                guard call.hasPrefix("context.date") || call.hasPrefix("date, state") else { continue }
                calls += 1
                #expect(call.contains("clips:"), "\(path): a player that hands over no clips leaves her still")
            }
        }
        #expect(calls >= 3)
        let layers = try String(contentsOf: root.appendingPathComponent("Shared/HerLook.swift"), encoding: .utf8)
        #expect(layers.contains("BodySprites.overPainted(art: art, frame: frame)") && layers.contains("figureLean(frame)"))
    }
}

@Suite("Her weight and small sway on her painted whole body")
struct FigureLeanTests {
    private func leans(_ state: PetState, care: Bool = false, seed: UInt64 = 3) throws -> [Double] {
        let m = try PaintedBodyPack.manifest()
        var d = AliveDirector(seed: seed, start: 0)
        return (0..<(60 * 120)).map { i in
            m.figureLean(d.frame(at: Double(i) / 60, state: state, conditions: AliveConditions(hour: 14, care: care)))
        }
    }

    @Test func sheLeansFromLegToLegSlowlyAndNeverFar() throws {
        for seed: UInt64 in 1...6 {
            let all = try leans(.idle, seed: seed)
            #expect((all.max() ?? 0) - (all.min() ?? 0) >= 1, "seed \(seed): she stands like a post")
            #expect(all.allSatisfy { abs($0) <= AliveManifest.leanLimit })
            let step = zip(all, all.dropFirst()).map { abs($1 - $0) }.max() ?? 0
            #expect(step < 0.05, "seed \(seed): a jump of \(step) degrees in a frame")
        }
    }

    @Test func inCareAndAsAStillSheDoesNotLean() throws {
        #expect(try leans(.idle, care: true).dropFirst(300).allSatisfy { abs($0) < 0.02 })
        #expect(try PaintedBodyPack.manifest().figureLean(AliveDirector.still(.idle)) == 0)
    }
}

@Suite("She settles while nobody asks anything of her")
struct IdleGestureTests {
    private func starts(_ state: PetState, minutes: Double, seed: UInt64, conditions: AliveConditions = AliveConditions(hour: 14),
                        clips: [BodyClipName: TimeInterval] = PaintedBodyPack.clips) -> [(t: Double, name: BodyClipName)] {
        var d = AliveDirector(seed: seed, start: 0)
        d.clipLengths = clips
        var out: [(t: Double, name: BodyClipName)] = [], last: BodyClipName?
        for i in 0..<Int(minutes * 60 * 20) {
            let clip = d.frame(at: Double(i) / 20, state: state, conditions: conditions).body.clip
            if let name = clip?.name, last != name { out.append((Double(i) / 20, name)) }
            last = clip?.name
        }
        return out
    }

    @Test func theFirstComesSoonThenOneNowAndThenNeverTheSameTwiceRunning() {
        for seed: UInt64 in 1...8 {
            let all = starts(.idle, minutes: 10, seed: seed)
            #expect((all.first?.t ?? 999) <= 19, "seed \(seed)")
            #expect((10...26).contains(all.count), "seed \(seed): \(all.count) in ten minutes")
            #expect(all.allSatisfy { BodyLife.idleClips.contains($0.name) })
            #expect(Set(all.map(\.name)).count == 3, "seed \(seed)")
            for (a, b) in zip(all, all.dropFirst()) {
                #expect(b.name != a.name && b.t - a.t >= 20, "seed \(seed) at \(b.t)")
            }
        }
    }

    @Test func noneWhileSheIsInATurnOrInCareOrAStill() {
        for state in [PetState.listening, .talking, .sleeping] { #expect(starts(state, minutes: 4, seed: 2).isEmpty, "\(state)") }
        #expect(starts(.idle, minutes: 4, seed: 2, conditions: AliveConditions(hour: 14, care: true)).isEmpty)
        #expect(starts(.idle, minutes: 4, seed: 2, conditions: AliveConditions(reduceMotion: true)).isEmpty)
        #expect(starts(.idle, minutes: 4, seed: 2, conditions: AliveConditions(lowPower: true)).isEmpty)
        #expect(starts(.idle, minutes: 4, seed: 2, clips: [.wave: 4]).isEmpty)   // a pack without them
    }

    @Test func aGreetingIsStillAnsweredRightAfterOne() {
        var d = AliveDirector(seed: 4, start: 0)
        d.clipLengths = PaintedBodyPack.clips
        var ended: Double?, t = 0.0, playing = false
        while ended == nil, t < 60 {
            let clip = d.frame(at: t, state: .idle, conditions: AliveConditions(hour: 14)).body.clip
            if clip == nil, playing { ended = t }
            playing = clip != nil
            t += 1.0 / 20
        }
        let over = ended ?? 0
        #expect(over > 0)
        d.cue(.greeting, at: over + 0.5)
        var waved = false
        for i in 1...80 {
            waved = waved || d.frame(at: over + 0.5 + Double(i) / 20, state: .idle, conditions: AliveConditions(hour: 14)).body.clip?.name == .wave
        }
        #expect(waved)
    }
}

@Suite("What she feels shows on her face")
struct FeelingTests {
    /// Every tag her mind may use has an answer, and the Watch and widgets get the Bridge's own (bridge/emotion.py).
    @Test func everyTagIsKnownAndAgreesWithTheBridge() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let python = try String(contentsOf: root.appendingPathComponent("amika-watch-bridge/bridge/emotion.py"), encoding: .utf8)
        let table = try #require(python.components(separatedBy: "_AVATAR_BY_EMOTION = {").dropFirst().first?.components(separatedBy: "}").first)
        var bridge: [String: String] = [:]
        for pair in table.split(separator: ",") {
            let words = pair.split(separator: "\"").map(String.init)
            if words.count >= 4 { bridge[words[1]] = words[3] }
        }
        #expect(bridge.count >= 25)
        for (register, emotions) in BrainRules.emotionSets {
            for emotion in emotions {
                let tag = "\(register)_\(emotion)"
                #expect(Feeling.avatarState(tone: tag) == bridge[Feeling.emotion(tag)] ?? "talking", "\(tag)")
                let plain = Feeling.of(tone: tag, text: "It is on the table.") == nil
                #expect(plain == ["neutral", "mumbling"].contains(Feeling.emotion(tag)), "\(tag)")
            }
        }
        #expect(Feeling.avatarState(tone: "") == "talking" && Feeling.of(tone: "", text: "It is on the table.") == nil)
    }

    @Test func sheNeverSmilesAtSomethingSad() {
        for line in ["I'm so sorry you had to go through that!", "That sounds hard.", "Oh no, a rough day?"] {
            #expect(Feeling.of(tone: "casual_happy", text: line) == .sad, "\(line)")
        }
        #expect(Feeling.of(tone: "casual_happy", text: "You did it!") == .happy)
    }

    private func face(_ feeling: Feeling, state: PetState = .idle, at u: Double, conditions: AliveConditions = AliveConditions(hour: 14))
        -> (plain: AliveFrame, felt: AliveFrame) {
        var d = AliveDirector(seed: 9, start: 0)
        var plain = d.frame(at: 0, state: state, conditions: conditions)
        for i in 1...Int((5 + u) * 60) { plain = d.frame(at: Double(i) / 60, state: state, conditions: conditions) }
        let t = Double(Int((5 + u) * 60)) / 60
        return (plain, FeltFace(feeling, at: 5, for: 2).apply(to: plain, at: t, calm: conditions.calm, turnLimit: 1.8))
    }

    @Test func eachFeelingChangesHerFaceAndHeadAndEachIsItsOwn() {
        func eyes(_ f: Feeling) -> Set<AliveEyes> { Set((0..<50).compactMap { FeltFace(f, at: 0, for: 2).eyes(at: Double($0) / 10) }) }
        #expect(eyes(.happy).contains(.happyClosed) && eyes(.laughing).contains(.happyClosed) && eyes(.smile).contains(.happyClosed))
        #expect(eyes(.tender) == [.half] && eyes(.sad) == [.half] && eyes(.surprised) == [.surprised])
        for feeling in Feeling.allCases {
            let (plain, felt) = face(feeling, at: 0.8)
            #expect(felt != plain, "\(feeling)")
            #expect(felt.headRoll != plain.headRoll || felt.headY != plain.headY, "\(feeling) moves nothing")
            #expect(abs(felt.headRoll) <= 1.8 && abs(felt.headY) <= HeadMotion.yLimit && abs(felt.headX) <= HeadMotion.xLimit)
        }
        #expect(face(.sad, at: 0.8).felt.mouth == .frown && face(.happy, at: 0.8).felt.mouth == .smile)
        #expect(face(.surprised, at: 0.8).felt.mouth == .o)
    }

    @Test func herVoiceKeepsHerMouthAndCareAndCalmKeepHerStill() {
        let talking = face(.happy, state: .talking, at: 0.8)
        #expect(talking.felt.mouth == talking.plain.mouth && talking.felt.eyes == .happyClosed)
        let calm = face(.laughing, at: 0.8, conditions: AliveConditions(reduceMotion: true))
        #expect(calm.felt.headRoll == calm.plain.headRoll && calm.felt.bobY == calm.plain.bobY && calm.felt.eyes == .happyClosed)
        #expect(!FeltFace(.happy, at: 0, for: 2).kept(care: true))
    }

    @Test func itComesAndGoesAndLetsGo() {
        // Whole while she says it and 0.9 s after, then down to a trace that stays (face-life; FaceLifeTests has the rest).
        var felt = FeltFace(.happy, at: 10, for: 2)
        #expect(felt.strength(at: 9.9) == 0 && felt.strength(at: 11) == 1 && felt.strength(at: 12.8) == 1)
        #expect(abs(felt.strength(at: 14) - FeltFace.traceLevel) < 1e-9 && !felt.done(at: 15.3))
        #expect(felt.done(at: 12 + FeltFace.lingers) && felt.strength(at: 12 + FeltFace.lingers) == 0)
        // Nobody holds one face: her eyes are open again between two smiles.
        let long = FeltFace(.happy, at: 0, for: 12)
        let eyes = (0..<120).map { long.eyes(at: Double($0) / 10) }
        #expect(eyes.contains(nil) && eyes.contains(.happyClosed))
        // On the way her lids pass half shut.
        for f in [Feeling.happy, .laughing] {
            let run = (0..<300).map { FeltFace(f, at: 0, for: 2).eyes(at: Double($0) / 60) }
            for (a, b) in zip(run, run.dropFirst()) where a != b { #expect(a == .half || b == .half, "\(f)") }
        }
        felt.letGo(at: 11)
        #expect(!felt.done(at: 11.3) && abs(felt.strength(at: 11 + FeltFace.settle) - FeltFace.traceLevel) < 1e-9)
        #expect(felt.done(at: 11 + FeltFace.settle + FeltFace.traceLasts))
    }

    @Test func herMindsTagsTravelWithEachSentence() async throws {
        let tones = LineTones()
        let spoken = SpokenSoFar(tones: tones)
        _ = spoken.take(.surface(mode: "chat", reply: "You did it!", tone: "casual_very_happy"))
        _ = spoken.take(.deep(segments: [BrainSegment("I knew you would. Shall we celebrate?", "intimate_caring")], raw: ""))
        let events = Locked<[StreamEvent]>([])
        func run(care: StreamCare?, tone: @escaping @Sendable (String) -> String?) async {
            events.set([])
            let (stream, go) = AsyncThrowingStream<String, Error>.makeStream()
            go.yield("You did it!")
            go.yield("You did it! I knew you would. Shall we celebrate?")
            go.finish()
            _ = await PhoneBrainTurn.run(snapshots: stream, tone: tone, voice: { _ in nil }, care: { care },
                                         emit: { event in events.update { $0.append(event) } })
        }
        await run(care: nil) { tones.tone(of: $0) }
        let sentences = events.get().compactMap { if case .sentence(let s) = $0 { s } else { nil } }
        #expect(sentences.map(\.emotion) == ["casual_very_happy", "intimate_caring", "intimate_caring"])
        #expect(sentences.allSatisfy { $0.avatarState == "happy" })
        #expect(events.get().contains { if case .done(let d) = $0 { d.avatarState == "happy" && d.emotion == "intimate_caring" } else { false } })
        // A flagged turn is said plainly.
        await run(care: StreamCare(kind: "crisis", categories: ["self_harm"], sources: ["phrase"])) { _ in Feeling.neutralTone }
        #expect(events.get().allSatisfy {
            switch $0 {
            case .sentence(let s): s.emotion.isEmpty && s.avatarState == "talking"
            case .done(let d): d.emotion.isEmpty && d.avatarState == "talking"
            default: true
            }
        })
    }
}

@Suite("She is never a frozen picture while someone looks at her")
struct NeverFrozenTests {
    @Test func inLowPowerSheStillBreathesAndBlinks() {
        let low = AliveConditions(lowPower: true, hour: 14)
        #expect(AliveDirector.frameInterval(state: .idle, speaking: false, conditions: low) == 1.0 / 15)
        #expect(AliveDirector.bodyFrameInterval(state: .idle, speaking: false, conditions: low) == 1.0 / 15)
        #expect(WatchAlive.frameInterval(state: .idle, speaking: false, conditions: low, wristDown: false) == nil)
        var d = AliveDirector(seed: 7, start: 0)
        let frames = (0..<450).map { d.frame(at: Double($0) / 15, state: .idle, conditions: low) }
        #expect(frames.contains { $0.eyes == .closed })
        #expect((frames.map(\.scale).max() ?? 1) > 1.02 && frames.allSatisfy { $0.swayDegrees == 0 && $0.headRoll == 0 })
    }

    @Test func listeningSheIsWithThemNotStartled() {
        var d = AliveDirector(seed: 7, start: 0)
        _ = d.frame(at: 0, state: .idle)
        #expect(d.frame(at: 1, state: .listening).eyes == .surprised)       // she turns to them
        let later = (20..<200).map { d.frame(at: 1 + Double($0) / 20, state: .listening) }
        #expect(!later.contains { $0.eyes == .surprised } && later.contains { $0.eyes == .open })
        #expect(later.allSatisfy { $0.mouth == .closed })
    }

    @Test func happyHerEyesOpenAgain() {
        var d = AliveDirector(seed: 7, start: 0)
        let frames = (0..<200).map { d.frame(at: Double($0) / 20, state: .happy) }
        #expect(frames.contains { $0.eyes == .happyClosed } && frames.contains { $0.eyes == .open })
        #expect(frames.allSatisfy { $0.mouth == .smile })
    }
}
