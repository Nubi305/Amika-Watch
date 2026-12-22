import Foundation

/// Drives her live 3D look (docs/briefs/live-3d.md step 2): each frame, her state in, bone rotations and expression
/// weights out, to docs/research/MOTION_SPEC.md.
///
/// A base idle (crossfading between idles, never the same one twice in a row; a rare variant every 1-4 minutes) with
/// additive layers on top, each on its own random timing: breath, sway noise, weight shifts, fidgets, gaze, blinks.
/// Listening, she nods after the person's low-pitch pauses and reacts within 250 ms of their finishing; speaking, her
/// hands, head, brows and breath follow her own voice and words (VoicePerformance), and a gesture meets its word.
///
/// Deterministic: a seed and the times passed in decide everything (tests pass made-up times, R-024). Hold one per
/// stage and call `frame(at:input:)` with time moving forward.
public struct MotionDirector: Sendable, Equatable {
    /// Beyond this many seconds unseen (an app suspended), the schedules restart from now.
    public static let catchUp: TimeInterval = 30
    /// The person's low-pitch pause to her nod (Ward & Tsukahara 2000).
    public static let nodDelay: TimeInterval = 0.7
    /// When care arrives mid-reply, every expression her face holds (a tagged face, a tone cue, her state's own) eases
    /// to neutral over this (hole 13's re-checks: a tagged face took 0.97 s at the neutral blend, a tone cue 2.4 s).
    public static let careClear: TimeInterval = 0.12
    /// The person's last word to her first visible reaction: well inside the spec's 250 ms.
    public static let reactionDelay: TimeInterval = 0.12

    private var breath: BreathLayer
    private let sway: SwayLayer
    private let drift: IdleSineLayer
    private var weight: WeightShiftLayer
    private var fidget: FidgetLayer
    private var gaze: GazeLayer
    private var blinks: BlinkLayer
    private var idle: IdleSchedule
    private var think: ThinkLayer
    private var speech: SpeechLayer
    private var random: AliveRandom
    private var last: TimeInterval
    private var nods: [TimeInterval] = []
    private var reactions: [TimeInterval] = []
    private var voicePitch = 0.0
    private var voiceRoll = 0.0
    /// How lively her voice is now, 0...1, smoothed: her hands, head and brows do more when she is louder.
    private var energy = 0.5
    private var effort = 0.5
    /// The last frame was under Reduce Motion: her breath keeps its own time.
    private var calmNow = false
    /// Loudness only (take 6, TalkingHead's idea): a new loudness peak may kick her head up; it relaxes to a slight dip.
    private var kick = VoiceKick()
    private var emotion = [Double](repeating: 0, count: MotionExpression.allCases.count)
    /// The upper lids' floor as the eyes look down, smoothed at the eyes' pace (take 4).
    private var lid = MotionSmoother(acceleration: MotionSmoother.eyeAcceleration)
    /// Her reply's tone on her face (take 3), the last tone cue taken, and what showed last frame.
    private var emote = EmoteLayer()
    private var lastTone: MotionToneCue?
    /// The last frame was in a care turn: listening cues are not acted on (as AliveConditions.care: no cues).
    private var inCare = false
    /// When care last arrived, and the expression weights showing then: they ease to 0 over careClear.
    private var careAt: TimeInterval = 0
    private var careFrom = [Double](repeating: 0, count: MotionExpression.allCases.count)
    private var shown = [Double](repeating: 0, count: MotionExpression.allCases.count)
    /// A blink the tone held shut-free: it stays at 0 to the end of its cycle, so no half-closed lid pops back.
    private var blinkMuted = false
    /// When she stopped talking and what her mouth showed then: the tone's mouth part eases back in from it.
    private var wasTalking = false
    private var mouthFrom: [Double]?
    private var mouthSince: TimeInterval = 0
    private let rollNoise: MotionNoise
    /// Her model's legs, which her feet stand by (MotionLegs): the stage sets it once it has the model.
    public var body = MotionBody.standard

    public init(seed: UInt64, start: TimeInterval) {
        breath = BreathLayer(seed: seed, start: start)
        sway = SwayLayer(seed: seed)
        drift = IdleSineLayer(seed: seed)
        weight = WeightShiftLayer(seed: seed, start: start)
        fidget = FidgetLayer(seed: seed, start: start)
        gaze = GazeLayer(seed: seed, start: start)
        blinks = BlinkLayer(seed: seed, start: start)
        idle = IdleSchedule(seed: seed, start: start)
        think = ThinkLayer(seed: seed, start: start)
        speech = SpeechLayer(seed: seed)
        random = motionStream(seed, 9)
        rollNoise = MotionNoise(seed: seed ^ 0x5EED, frequency: 0.6)
        last = start
    }

    /// What the person's voice did, at `t` (now or a moment ago).
    public mutating func cue(_ cue: MotionCue, at t: TimeInterval) {
        // In a care turn she stays calm: no nod, no reaction (crisis audit 2026-12-20, hole 13).
        if inCare { return }
        switch cue {
        case .lowPitchStretch:
            // One nod per stretch, and not on top of the last one.
            let at = t + Self.nodDelay
            if let lastNod = nods.last, at - lastNod < 1.6 { return }
            nods.append(at)
            // Now and then a listener's long blink with the nod: "got it" (Hömke 2018).
            if random.unit() < 0.25 { blinks.request(at: at + 0.05, length: BlinkLayer.longBlink) }
        case .personFinished:
            let at = t + Self.reactionDelay
            reactions.append(at)
            gaze.glanceAway(at: at)
        }
    }

    /// Her next turn of speech, given as soon as it is known (before its audio starts).
    public mutating func speak(_ plan: SpeechPlan, now t: TimeInterval) {
        speech.set(plan, now: t)
        if !inCare, !calmNow { breath.speak(at: t, start: plan.start, pauses: speech.performance.pauses) }
    }

    /// Stops the current turn (she was interrupted): the mouth closes and the gesture eases out.
    public mutating func stopSpeaking() {
        speech.clear(at: last)
        breath.rest()
    }

    public mutating func frame(at t: TimeInterval, input: MotionInput) -> MotionFrame {
        if t - last > Self.catchUp { resync(at: t) }
        let dt = min(0.1, max(0, t - last))
        last = max(last, t)
        let calm = input.conditions.reduceMotion
        calmNow = calm
        let care = input.conditions.care
        if care, !inCare {
            // Care arrives (perhaps mid-reply): her face goes to neutral within careClear (below), the tone cue showing
            // is dropped, and no nod or reaction waits to play after it.
            careAt = t
            careFrom = shown
            emote = EmoteLayer()
            nods.removeAll()
            reactions.removeAll()
            breath.rest()
        }
        inCare = care
        // What follows her words fades out as care arrives, over the same time as her face, and stays out.
        let performing = !care ? 1 : 1 - easeInOutCubic(min(1, max(0, (t - careAt) / Self.careClear)))
        let talking = speech.speaking(at: t)
        let phase: MotionPhase = talking ? .talking : MotionPhase(input.state)

        // The base: an idle stance, crossfading; a rare variant over it when she's idle or thinking.
        think.advance(to: t, thinking: phase == .thinking && !calm && !care && idle.playingVariant(at: t) == nil)
        idle.advance(to: t, variantsAllowed: !calm && !care && (phase == .idle || phase == .thinking) && think.weight == 0)
        var pose = calm ? MotionClip.rest.pose(at: 0) : idle.basePose(at: t)
        var variantName: String?
        // A look-around's head turn is a look: the eyes go with it rather than holding their target.
        var lookTurn = (yaw: 0.0, pitch: 0.0)
        if !calm, let (clip, into) = idle.playingVariant(at: t) {
            let w = motionEnvelope(into, length: clip.length, attack: 0.7, release: 0.8)
            let before = Self.headTurn(pose)
            pose = motionOverlay(pose, clip: clip, at: into, weight: w)
            if clip.name == MotionClip.lookAround.name {
                let after = Self.headTurn(pose)
                lookTurn = (after.yaw - before.yaw, after.pitch - before.pitch)
            }
            variantName = clip.name
        }
        // Her hands as she thinks. Under Reduce Motion or in a care turn they go back down, if they were up.
        if !calm { pose = think.over(pose) }
        let thought = calm ? 0 : think.weight
        let held = idle.holding(at: t)
        var gestureName: String?
        var gesturing = 0.0
        if !calm, !care {
            for g in speech.gestureLayers(at: t) {
                pose = motionOverlay(pose, clip: g.clip, at: g.at, weight: g.weight)
                // Out of a clasp, the upper hand first comes off the other.
                let off = motionBump(min(1, g.weight / 0.5))
                HandHold.lift(&pose, .right, by: off * held.leftUnder)
                HandHold.lift(&pose, .left, by: off * held.rightUnder)
                gestureName = g.clip.name
                gesturing = max(gesturing, g.weight)
            }
        }
        // Her hands' strokes over that stance, small while a gesture from her words has the arms.
        let hands = calm || performing == 0 ? .zero : speech.performance.handsPose(at: t, over: pose, holding: held)

        // Breath always; the rest only when she may move.
        pose.add(BreathLayer.pose(breath.value(at: t)))
        let stands = weight.stance(at: t, allowed: !calm && !care)
        if !calm {
            pose.add(sway.pose(at: t), weight: care ? 0.5 : 1)
            pose.add(drift.pose(at: t), weight: care ? 0.5 : 1)
            // WeightShiftLayer keeps its own timing (MOTION_SPEC: every 20-60 s); a mirrored idle (take 5) mirrors only
            // the idle's own pose, or her weight would cross twice as often as the spec allows.
            pose.add(WeightShiftLayer.pose(stands.weight, pop: stands.pop))
            pose.add(fidget.pose(at: t, allowed: !care && phase != .talking,
                                 hands: (1 - min(1, held.leftUnder + held.rightUnder + held.leftOnHip + held.rightOnHip)) * (1 - thought)))
            // Her words' beats, her nods and her reaction are not for a care turn (crisis audit 2026-12-20, hole 13).
            if !care {
                pose.add(nodPose(at: t))
                pose.add(reactionPose(at: t))
            }
        }

        // Her head follows her own voice's pitch and loudness (Munhall 2004): the player's, else the line's own measure.
        var voice = talking ? input.voice : nil
        if talking, !care, voice?.pitch == nil, let line = speech.plan?.voice {
            voice = MotionVoice(loudness: line.loudness(at: t), pitch: line.pitch(at: t))
        }
        // How much of herself she puts into it, rising and falling with her voice over half a second or so; with no
        // voice to go by, in the middle.
        energy += ((voice?.loudness ?? 0.5) - energy) * (1 - exp(-dt / 0.45))
        // Her hands take it slower, or a stroke would peak off its syllable; a measured line's strokes are already
        // sized by its phrases' loudness.
        let push = speech.plan?.voice == nil ? voice?.loudness ?? 0.5 : 0.5
        effort += (push - effort) * (1 - exp(-dt / 2))
        if !calm, performing > 0 {
            let much = performing * (0.7 + 0.6 * energy)
            // The strokes are places her hands go to: all the way there at most.
            pose.add(hands, weight: performing * min(1, 0.72 + 0.56 * effort) * (1 - gesturing))
            pose.add(speech.performance.bodyPose(at: t), weight: much)
        }
        let k = 1 - exp(-dt / 0.12)
        voicePitch += ((voice.flatMap { v in v.pitch.map { -3.0 * $0 + 1.2 * v.loudness } } ?? 0) - voicePitch) * k
        let kicked = kick.step(loudness: voice?.pitch == nil ? voice?.loudness : nil, dt: dt, random: &random)
        voiceRoll += ((voice.map { 2.4 * rollNoise.value(t) * $0.loudness } ?? 0) - voiceRoll) * k
        if !calm {
            pose[.neck] = pose[.neck] + BoneAngles(pitch: 0.4 * voicePitch, roll: 0.4 * voiceRoll)
            pose[.head] = pose[.head] + BoneAngles(pitch: 0.6 * voicePitch, roll: 0.6 * voiceRoll)
            let deg = kicked * 180 / .pi
            pose[.neck] = pose[.neck] + BoneAngles(pitch: 0.4 * deg)
            pose[.head] = pose[.head] + BoneAngles(pitch: 0.6 * deg)
        }

        // Everything that moves her hips is in: her legs now reach from there to where her feet stand. Under Reduce Motion
        // her hips are at rest, and her legs with them.
        if !calm { pose = MotionLegs.planted(pose, on: body, left: stands.left, right: stands.right) }

        // Gaze last: the eyes counter-turn against everything else the head did, so the gaze lands where planned.
        let shifts = gaze.update(at: t, phase: calm ? .idle : phase, speechEnd: speech.plan?.end, calm: calm)
        for shift in shifts where shift.amplitude > BlinkLayer.gazeBlinkOver { blinks.request(at: shift.start) }
        // A blink at some of her pauses.
        for at in speech.blinksDue(at: t) where !care && !calm { blinks.pull(to: at) }
        let turn = Self.headTurn(pose)
        pose.add(gaze.pose(at: t, extraHeadYaw: turn.yaw - lookTurn.yaw, extraHeadPitch: turn.pitch - lookTurn.pitch,
                           follow: 1 - 0.3 * thought))
        let (gazeYaw, gazePitch) = gaze.world(at: t)

        // Expressions: her emotion easing in and out, then blink and mouth.
        var expressions = [Double](repeating: 0, count: MotionExpression.allCases.count)
        // A new tone cue starts its blend; in a care turn her face takes none (it stays neutral).
        if input.tone != lastTone {
            lastTone = input.tone
            if let cue = input.tone, !care {
                emote.set(cue.tone, intensity: cue.intensity, at: cue.at, shown: shown)
            }
        }
        let toned = emote.update(at: t)
        // Her state's emotion; a face her mind tagged in this turn holds while she speaks. In a care turn, neutral.
        var target = Self.emotion(for: input.state)
        if talking, let face = speech.plan?.face { target = Self.emotion(face) }
        if care { target = [Double](repeating: 0, count: MotionExpression.allCases.count) }
        var blending = false
        var brow = 0.0, cheek = 0.0
        for e in Self.emotions {
            let i = e.rawValue, diff = target[i] - emotion[i]
            // AIRI's blend times (ideas only): towards an emotion at its own pace, back to neutral at neutral's.
            let blend = diff > 0 ? Self.blendTime(e) : Self.blendTime(nil)
            // TalkingHead's smoothing: v + diff * (1 - exp(-dt / tau)), snapped once within 0.005.
            emotion[i] += diff * (1 - exp(-dt / (blend / 3)))
            if abs(target[i] - emotion[i]) < Self.snap { emotion[i] = target[i] } else { blending = true }
            expressions[i] = emotion[i]
        }
        // A tone showing owns the face; the state's emotion follows it so it takes over smoothly when it lets go.
        if let toned {
            for e in EmoteLayer.owned where !MotionExpression.mouth.contains(e) {
                expressions[e.rawValue] = toned[e.rawValue]
                emotion[e.rawValue] = toned[e.rawValue]
            }
        }
        // In care, every emotion falls from what showed when care arrived to 0 within careClear, whatever eased it.
        if care {
            let left = 1 - easeInOutCubic(min(1, max(0, (t - careAt) / Self.careClear)))
            // The tone's own faces too (angry is a tone's only), which no longer have a tone to hold them.
            for e in Self.emotions + [.angry] {
                let cap = careFrom[e.rawValue] * left
                emotion[e.rawValue] = min(emotion[e.rawValue], cap)
                expressions[e.rawValue] = emotion[e.rawValue]
            }
        }
        // Her brows go up with her accents and her cheeks lift a little in a lively phrase, under whatever face she
        // has: less the more it already shows, none over a tone or a sad one.
        if !calm, performing > 0, toned == nil, input.state != .sad, speech.plan?.face != .sad {
            let room = performing * (1 - (Self.emotions.map { emotion[$0.rawValue] }.max() ?? 0))
            brow = room * speech.performance.brow(at: t) * (0.7 + 0.6 * energy)
            cheek = room * speech.performance.cheek(at: t)
            for (e, add) in [(MotionExpression.surprised, VoicePerformance.browShare * brow),
                             (.happy, VoicePerformance.cheekShare * cheek)] {
                expressions[e.rawValue] = min(1, expressions[e.rawValue] + add)
            }
        }
        // Blinks wait while an expression blends (AIRI pauses them while one is held; a held emotion here can last
        // minutes, so only the blend, at most a second or two, holds them).
        // Blinks wait while a tone shows (AIRI); one already under way when it started stays open to its cycle's end.
        let rawBlink = blinks.value(at: t, phase: phase, paused: blending || emote.faceActive)
        if emote.faceActive, rawBlink > 0 { blinkMuted = true }
        if rawBlink == 0 { blinkMuted = false }
        expressions[MotionExpression.blink.rawValue] = blinkMuted || emote.faceActive ? 0 : rawBlink
        // Her upper lids follow her eyes down (MOTION_SPEC rule 3; TalkingHead lowers the lid by half the look-down).
        let floor = lid.step(toward: Self.lidFloor(eyePitch: pose[.leftEye].pitch), dt: dt)
        expressions[MotionExpression.blink.rawValue] = max(expressions[MotionExpression.blink.rawValue], floor)
        var mouth = speech.mouth(at: t)
        if talking {
            // While she speaks the mouth is her speech's alone.
            mouthFrom = nil
        } else {
            if wasTalking { mouthFrom = MotionExpression.mouth.map { shown[$0.rawValue] }; mouthSince = t }
            // Her emotion's mouth part: a tone's (happy aa, sad and surprised oh, angry ee), else her state's nudge
            // (happy opens it a little, surprised rounds it); after speech it eases in from where the mouth was.
            var part = Self.mouthNudge(emotion)
            if let toned { part = MotionExpression.mouth.map { min(MotionMouth.cap, toned[$0.rawValue]) } }
            if let from = mouthFrom {
                let p = (t - mouthSince) / emote.blendTime
                if p >= 1 { mouthFrom = nil } else {
                    let e = easeInOutCubic(p)
                    part = zip(from, part).map { $0 + ($1 - $0) * e }
                }
            }
            for k in mouth.indices { mouth[k] = min(MotionMouth.cap, max(mouth[k], part[k])) }
        }
        wasTalking = talking
        for (i, shape) in MotionExpression.mouth.enumerated() { expressions[shape.rawValue] = mouth[i] }
        if input.state == .sleeping { expressions[MotionExpression.blink.rawValue] = 1 }
        shown = expressions

        return MotionFrame(pose: pose, expressions: expressions,
                           trace: MotionTrace(phase: phase, baseClip: calm ? MotionClip.rest.name : idle.baseName,
                                              variant: calm ? nil : variantName, gesture: gestureName,
                                              gazeYaw: gazeYaw, gazePitch: gazePitch, lid: floor,
                                              voiceHead: kicked, brow: min(1, brow), cheek: cheek))
    }

    private mutating func resync(at t: TimeInterval) {
        breath.resync(at: t)
        weight.resync(at: t)
        fidget.resync(at: t)
        gaze.resync(at: t)
        blinks.resync(at: t)
        idle.resync(at: t)
        nods.removeAll()
        reactions.removeAll()
        if let plan = speech.plan, plan.end < t { speech.clear(at: t) }
        last = t
    }

    /// How far her head is turned from her feet's forward, summed down the chain from the hips (small angles).
    static func headTurn(_ pose: MotionPose) -> (yaw: Double, pitch: Double) {
        var yaw = 0.0, pitch = 0.0
        for bone in [MotionBone.hips, .spine, .chest, .upperChest, .neck, .head] {
            yaw += pose[bone].yaw
            pitch += pose[bone].pitch
        }
        return (yaw, pitch)
    }

    /// A nod: down over 0.22 s, back over 0.33 s.
    private func nodPose(at t: TimeInterval) -> MotionPose {
        var p = MotionPose()
        for n in nods where t >= n && t < n + 0.55 {
            let d = t - n
            let a = d < 0.22 ? motionEase(d / 0.22) : 1 - motionEase((d - 0.22) / 0.33)
            p[.neck] = BoneAngles(pitch: 2.4 * a)
            p[.head] = BoneAngles(pitch: 3.6 * a)
        }
        return p
    }

    /// She is about to answer: a breath in and the head lifting, eased in over 0.3 s, eased out over 1.2 s.
    private func reactionPose(at t: TimeInterval) -> MotionPose {
        var p = MotionPose()
        for r in reactions where t >= r && t < r + 1.8 {
            let d = t - r
            let a = d < 0.3 ? motionEase(d / 0.3) : (d < 0.6 ? 1 : 1 - motionEase((d - 0.6) / 1.2))
            p[.chest] = BoneAngles(pitch: -1.8 * a)
            p[.upperChest] = BoneAngles(pitch: -1.0 * a)
            p[.neck] = BoneAngles(pitch: -1.2 * a)
            p[.head] = BoneAngles(pitch: -1.8 * a)
            p[.leftShoulder] = BoneAngles(roll: 1.5 * a)
            p[.rightShoulder] = BoneAngles(roll: -1.5 * a)
        }
        return p
    }

    /// How far the lids close for the eyes' pitch (degrees, + down): half closed at the eyes' 24° limit, none looking
    /// level or up.
    public static func lidFloor(eyePitch: Double) -> Double {
        0.5 * min(1, max(0, eyePitch / GazeLayer.eyePitchLimit))
    }

    static let emotions: [MotionExpression] = [.happy, .sad, .surprised, .relaxed]
    /// No emotion weight goes above this (AIRI caps its strengths at 0.7-0.8).
    static let emotionCap = 0.8
    /// Within this of its target an emotion weight snaps to it.
    static let snap = 0.005

    /// How long a blend towards `emotion` takes, seconds; nil: back to neutral. AIRI's surprised 0.15, happy 0.4,
    /// neutral 0.6 (its angry 0.3: VRM's angry is not driven here); sad and relaxed ours, between them.
    static func blendTime(_ emotion: MotionExpression?) -> TimeInterval {
        switch emotion {
        case .surprised: 0.15
        case .happy: 0.4
        case .sad, .relaxed: 0.5
        default: 0.6
        }
    }

    /// The mouth weights (aa ih ou ee oh) her emotion asks for on its own: AIRI's happy 0.7 with aa 0.2, surprised 0.8
    /// with oh 0.4, scaled by how strong the emotion is now.
    static func mouthNudge(_ emotion: [Double]) -> [Double] {
        let happy = emotion[MotionExpression.happy.rawValue], surprised = emotion[MotionExpression.surprised.rawValue]
        return [0.2 / 0.7 * happy, 0, 0, 0, 0.4 / 0.8 * surprised].map { min(MotionMouth.cap, $0) }
    }

    /// One face at the strength her tagged faces show (GestureTags), under the cap.
    static func emotion(_ face: MotionExpression) -> [Double] {
        var w = [Double](repeating: 0, count: MotionExpression.allCases.count)
        if emotions.contains(face) { w[face.rawValue] = min(emotionCap, 0.7) }
        return w
    }

    /// Her emotion's expression weights by state (AliveDirector's states; step 4 refines them).
    static func emotion(for state: PetState) -> [Double] {
        var w = [Double](repeating: 0, count: MotionExpression.allCases.count)
        switch state {
        case .happy: w[MotionExpression.happy.rawValue] = 0.7
        case .sad: w[MotionExpression.sad.rawValue] = 0.6
        case .sleeping: w[MotionExpression.relaxed.rawValue] = 0.5
        case .waitingForYou: w[MotionExpression.surprised.rawValue] = 0.15
        case .listening, .listeningForWakeWord: w[MotionExpression.relaxed.rawValue] = 0.15
        case .idle, .thinking, .talking, .working: break
        }
        return w
    }
}

/// What she is this frame.
public struct MotionInput: Sendable, Equatable {
    public var state: PetState
    /// Her voice this instant, while she talks.
    public var voice: MotionVoice?
    public var conditions: MotionConditions
    /// The tone of what she is saying (take 3): set when a sentence starts; a new value starts a new blend.
    public var tone: MotionToneCue?

    public init(state: PetState, voice: MotionVoice? = nil, conditions: MotionConditions = MotionConditions(),
                tone: MotionToneCue? = nil) {
        self.state = state
        self.voice = voice
        self.conditions = conditions
        self.tone = tone
    }
}

/// Her head with her voice when only its loudness is known (take sheet live-3d take 6; TalkingHead's idea, MIT, no
/// code). A new loudness peak sets her rest a little down (0.05 rad) and, four times in ten, kicks her head up
/// (−0.05 − U(0, 1/15) rad); otherwise the peak decays (0.92 a frame at 30 fps) and the kick relaxes to the rest (0.9
/// a frame). Her head follows at most 0.15 rad/s. Sustained loudness makes no new peaks, so no jitter. Not talking:
/// everything goes back to 0.
struct VoiceKick: Sendable, Equatable {
    static let rest = 0.05
    static let kickChance = 0.4
    static let speed = 0.15
    /// TalkingHead's per-frame decays at 30 fps, per second.
    static let peakDecay = pow(0.92, 30.0)
    static let relax = pow(0.9, 30.0)

    private(set) var offset = 0.0
    private(set) var target = 0.0
    private var base = 0.0
    private var peak = 0.0

    /// `loudness`: nil when she is not talking or her pitch is known.
    mutating func step(loudness: Double?, dt: TimeInterval, random: inout AliveRandom) -> Double {
        if let loudness {
            if loudness > peak {
                base = Self.rest
                if random.unit() < Self.kickChance { target = -Self.rest - random.uniform(0...(1.0 / 15)) }
                peak = loudness
            } else {
                // Down to the level she is at, never below it: a held level is no new peak (TalkingHead's decay alone
                // would let a steady voice re-peak every few frames, a jitter).
                peak = max(loudness, peak * pow(Self.peakDecay, dt))
                target = base - (base - target) * pow(Self.relax, dt)
            }
        } else {
            base = 0
            peak = 0
            target = 0
        }
        let diff = target - offset, most = Self.speed * dt
        offset += max(-most, min(most, diff))
        return offset
    }
}
