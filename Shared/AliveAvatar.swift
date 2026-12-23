// Alive Amika (D-27): the players. What she does each instant is decided in AmikaCore (AliveDirector, LipSync,
// AliveManifest; tested on Linux); this file only draws it.
//
// - AliveSpritePlayer: the private layered art composited from its manifest (schema "amika-alive/1",
//   art/MANIFEST.md): base + patches per target. The art comes from the pack downloaded from the PC, else the
//   git-ignored PrivateAssets.xcassets of a local build (D-009); see ArtPackDisplay.swift.
// - VoiceMouth: her voice's mouth track, fed by the audio players (Watch AudioManager, iPhone PhoneVoice), read by the
//   faces at play time.
// Complications and widgets keep still frames (AmikaStill, ArtPackDisplay.swift).
import Observation
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
#if os(watchOS)
import WatchKit
#endif
import AmikaCore

/// Her mouth's one feed (AmikaCore VoiceFeed; docs/briefs/mouth-everywhere.md). Every path that makes her speak feeds
/// it: a PCM player appends each chunk before it plays and says where playback is (`position`); a whole clip is
/// handed over with its player (MouthSpeech.swift `follow`); the system voice reports each word (MouthSpeech.swift
/// `MouthSpeech`). While any of it plays she is talking (`speaking`, which the faces show as her talking state); she
/// nods when a spoken note starts and at sentence ends (through AliveCue, so a calm face drops it).
@MainActor
@Observable
final class VoiceMouth {
    static let shared = VoiceMouth()

    /// Something of hers is playing or about to (observed: a paused face, Reduce Motion, wakes for it).
    private(set) var on = false
    @ObservationIgnored private var feed = VoiceFeed(profile: AliveArt.lipSyncProfile)
    /// Seconds of audio played so far, from the player (exact). nil = not playing.
    @ObservationIgnored var position: (@MainActor () -> TimeInterval?)?
    /// The audio output latency (AVAudioSession.outputLatency): the mouth waits for the sound to leave the speaker.
    @ObservationIgnored var outputLatency: TimeInterval = 0

    /// Whose audio feeds her now (a player, a MouthSpeech); nil for a player that did not say. A late "ended" from
    /// another one (the hourly's synthesizer finishing after a Talk reply began) is not acted on.
    @ObservationIgnored private var owner: ObjectIdentifier?

    private static var now: TimeInterval { Date().timeIntervalSinceReferenceDate }

    private func isCurrent(_ who: ObjectIdentifier?) -> Bool { who == nil || who == owner }

    /// A new reply or clip of her voice starts: a spoken note, so she nods (`nod: false` for the Lab's measuring run).
    func begin(nod: Bool = true, owner: ObjectIdentifier? = nil) {
        position = nil
        self.owner = owner
        feed.beginPCM(at: Self.now, nod: nod)
        cueNods()
    }

    func append(_ chunk: Data) { feed.append(pcm16: chunk) }

    func append(samples: [Int16]) { feed.append(samples: samples) }

    /// The player ran dry and kept its clock going (a gap between sentences): pad the track with silence up to the
    /// play position, so the next chunk's mouth lines up with when it is heard.
    func alignToPosition() {
        guard let played = position?() else { return }
        feed.align(toPlayed: played)
    }

    /// Playback started now (used when the player cannot report its position).
    func playing(since date: Date = Date()) { feed.playing(since: date.timeIntervalSinceReferenceDate) }

    func finish() { feed.finishPCM() }

    /// Her audio ended by itself: she stops talking (and nods if the system voice was reading a sentence).
    func ended(owner who: ObjectIdentifier? = nil) {
        guard isCurrent(who) else { return }
        position = nil
        owner = nil
        feed.end(at: Self.now)
        cueNods()
    }

    /// Stopped (Stop, a new turn, Delete All): she stops talking, no nod. With `owner`: only if that one feeds her.
    func stop(owner who: ObjectIdentifier? = nil) {
        guard isCurrent(who) else { return }
        feed.stop()
        position = nil
        owner = nil
        cueNods()
    }

    // The system voice (MouthSpeech.swift).
    /// The synthesizer starts an utterance: with its `text` and `rate` the whole utterance is planned word by word
    /// (AmikaCore WordPlan), so her mouth keeps moving between word callbacks and if they stop coming.
    func wordsBegan(text: String? = nil, rate: Double = WordMouth.defaultRate, owner who: ObjectIdentifier? = nil) {
        position = nil
        owner = who
        feed.beginWords(at: Self.now, text: text, rate: rate)
        cueNods()
    }

    /// The synthesizer started `text` (didStart): re-anchors the plan begun at `speak`, or begins a new one.
    func wordsStarted(text: String, rate: Double, owner who: ObjectIdentifier? = nil) {
        if who != owner { position = nil; owner = who }
        feed.startWords(at: Self.now, text: text, rate: rate)
        AliveVoice.shared.heard(text)
        cueNods()
    }

    func word(_ text: String, rate: Double, endsSentence: Bool, location: Int? = nil, owner who: ObjectIdentifier? = nil) {
        if who != nil, who != owner || feed.source != .words { wordsBegan(owner: who) }
        feed.word(text, at: Self.now, rate: rate, endsSentence: endsSentence, location: location)
        cueNods()
    }

    @ObservationIgnored private var pausedAt: TimeInterval = 0

    func wordsPaused(owner who: ObjectIdentifier? = nil) {
        guard isCurrent(who) else { return }
        pausedAt = Self.now
        feed.pauseWords()
    }

    func wordsContinued(owner who: ObjectIdentifier? = nil) {
        guard isCurrent(who) else { return }
        feed.continueWords(at: Self.now, pausedAt: pausedAt)
    }

    /// What feeds her mouth now (DEBUG probes and the stall watch).
    var source: VoiceSource { feed.source }

    var speaking: Bool { feed.speaking(played: feed.source == .pcm ? position?() : nil) }

    /// The mouth now; nil when nothing she plays can say (the face then flaps gently while she talks).
    func shape(at date: Date) -> MouthShape? {
        let shape = feed.shape(at: date.timeIntervalSinceReferenceDate, played: feed.source == .pcm ? position?() : nil,
                               latency: outputLatency)
        MouthTrace.shape(shape, source: feed.source, now: date.timeIntervalSinceReferenceDate)
        return shape
    }

    private func cueNods() {
        let now = feed.source != .none
        if on != now {
            on = now
            // Her audio starts or ends: always in the trace, even where the face does not read her mouth then.
            MouthTrace.note("shape source=\(feed.source) mouth=-")
        }
        if let last = feed.takeNods().last { AliveCue.nod(at: Date(timeIntervalSinceReferenceDate: last)) }
    }
}

/// Cues other code gives her face, one line each. `AliveCue.nod()`: she has heard you (call it on the main actor when
/// your words are in); every face on screen nods once. A face that is a calm still (Reduce Motion, Always On, Low
/// Power, asleep) does not, and a cue older than a second is not acted on later.
@MainActor
enum AliveCue {
    private(set) static var nodSerial = 0
    private(set) static var nodDate = Date.distantPast

    static func nod(at date: Date = Date()) {
        nodSerial += 1
        nodDate = date
    }

    /// `AliveCue.gesture(.greeting)`: something a whole-figure gesture can answer (AmikaCore BodyCue). Faces whose pack
    /// draws a clip for it play one (at most one every 20–40 s; never in care or as a calm still); a cue older than
    /// three seconds is not acted on later.
    private(set) static var gestureSerial = 0
    private(set) static var gestureCue: BodyCue?
    private(set) static var gestureDate = Date.distantPast

    static func gesture(_ cue: BodyCue, at date: Date = Date()) {
        gestureSerial += 1
        gestureCue = cue
        gestureDate = date
    }

    /// A touch on her (TouchReply: a tap smiles or waves, a long press brings her close, care gets calm). Every face
    /// on screen answers it; `letGo()` ends a long press. A touch older than a second is not acted on later.
    private(set) static var touchSerial = 0
    private(set) static var touchKind: TouchKind = .tap
    private(set) static var touchDate = Date.distantPast
    private(set) static var letGoSerial = 0
    private(set) static var letGoDate = Date.distantPast
    /// Taps before this touch, so they take turns (smile, wave, smile...).
    private(set) static var tapsBefore = 0
    private static var taps = 0

    /// Where the last tap landed (TouchArea, steal #17; nil: not known), and whether she knew them then.
    private(set) static var touchArea: TouchArea?
    private(set) static var touchKnows = false

    static func touch(_ kind: TouchKind, area: TouchArea? = nil, at date: Date = Date()) {
        touchSerial += 1
        touchKind = kind
        touchDate = date
        tapsBefore = taps
        touchArea = kind == .tap ? area : nil
        if kind == .tap { taps += 1 }
        if kind != .call { touchKnows = familiar(at: date) }
        #if DEBUG
        // In care her face is a calm still (its frames pause), so no frame answers: nothing changes, which is the calm
        // answer. The probe hears it here; a face does not count it again (answerTouch).
        if AliveCareSource.now { AliveTouchProbe.answered(.calm) }
        #endif
    }

    /// Counts a touch toward her familiarity with them (TouchFamiliarity) and says whether she knew them before it.
    /// UI tests start from none and keep nothing.
    private static func familiar(at date: Date) -> Bool {
        let defaults = UserDefaults.standard
        let uiTest = ProcessInfo.processInfo.arguments.contains("-AmikaUITest")
        var kept = uiTest ? TouchFamiliarity()
            : defaults.data(forKey: TouchFamiliarity.key).flatMap { try? JSONDecoder().decode(TouchFamiliarity.self, from: $0) }
                ?? TouchFamiliarity()
        let knew = kept.knows
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        kept.touched(dayKey: String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0))
        if !uiTest, let data = try? JSONEncoder().encode(kept) { defaults.set(data, forKey: TouchFamiliarity.key) }
        return knew
    }

    /// They asked her something: her head tilts a little while she takes it in (MoveReason.theyAsk). Only a face whose
    /// drawing can turn its head, never in care; a cue older than a second is not acted on later.
    private(set) static var askedSerial = 0
    private(set) static var askedDate = Date.distantPast

    static func asked(_ words: String, at date: Date = Date()) {
        guard HeadWords.asks(words) else { return }
        askedSerial += 1
        askedDate = date
    }

    /// Something new of hers or theirs shows on the screen (MoveReason.newOnScreen): from `date` on she looks where it
    /// is, then back at them. Where: `spot`, kept by the view that draws it, against `face`, kept by hers (global
    /// points); nothing is asked of her while either is unknown.
    private(set) static var showSerial = 0
    private(set) static var showDate = Date.distantPast
    static var spot: CGRect?
    static var face: CGRect?

    static func show(at date: Date = Date()) {
        showSerial += 1
        showDate = date
    }

    /// Where `spot` is from her, -1...1 each way across what she can look over.
    static var direction: (x: Double, y: Double)? {
        guard let spot, let face, spot.width > 0, spot.height > 0, face.width > 0, face.height > 0 else { return nil }
        // Her eyes: the top part of her frame. A frame's width away is as far as she looks.
        let eyes = CGPoint(x: face.midX, y: face.minY + 0.15 * face.height)
        func far(_ d: CGFloat) -> Double { min(1, max(-1, Double(d / face.width))) }
        return (far(spot.midX - eyes.x), far(spot.midY - eyes.y))
    }

    /// A finger moved on her (FingerLook: -1...1 across her view): her eyes follow it (steal sweep #20).
    private(set) static var fingerSerial = 0
    private(set) static var finger: (x: Double, y: Double) = (0, 0)
    private(set) static var fingerDate = Date.distantPast

    static func follow(x: Double, y: Double, at date: Date = Date()) {
        finger = (x, y)
        fingerDate = date
        fingerSerial += 1
    }

    static func letGo(at date: Date = Date()) {
        letGoSerial += 1
        letGoDate = date
    }

    /// The person's loudness while she listens (VoiceActivity's level, 0...1, one reading a mic buffer): every face
    /// on screen hears it, nods after their pauses and readies to answer when they stop (AmikaCore ListenCues). Only
    /// the last second is kept; a face reads each reading once.
    private(set) static var heard: [(serial: Int, level: Double, at: Date)] = []
    private(set) static var heardSerial = 0

    static func hear(level: Double, at date: Date = Date()) {
        heardSerial += 1
        heard.append((heardSerial, level, date))
        if let keep = heard.firstIndex(where: { date.timeIntervalSince($0.at) <= 1 }), keep > 0 { heard.removeFirst(keep) }
        if heard.count > 64 { heard.removeFirst(heard.count - 64) }
    }

    /// What she feels as this sentence of hers starts (Feeling.swift), heard for `seconds`: every face on screen shows
    /// it, and the gesture that goes with it if her words cued none. nil: a neutral sentence, or she was stopped, and
    /// the one before lets go. A cue older than a second is not acted on later.
    private(set) static var feltSerial = 0
    private(set) static var felt: FeltFace?
    private(set) static var feltDate = Date.distantPast

    static func feel(_ feeling: Feeling?, for seconds: TimeInterval = 0, at date: Date = Date()) {
        feltSerial += 1
        feltDate = date
        felt = feeling.map { FeltFace($0, at: date.timeIntervalSinceReferenceDate, for: seconds) }
        if let cue = feeling?.cue, date.timeIntervalSince(gestureDate) > BodyLife.cueWait { gesture(cue, at: date) }
    }

    /// A new line in a chat: her reply (with what the person said before it) cues a gesture when its words call for
    /// one (BodyCue.of). Not for a care turn, and not for old lines loaded from history.
    static func chatLine(heard: String?, reply: String, care: Bool, at date: Date) {
        guard !care, Date().timeIntervalSince(date) < 10, let cue = BodyCue.of(heard: heard, reply: reply) else { return }
        gesture(cue)
    }
}

#if DEBUG
/// DEBUG, UI tests only: her last answer to a touch (TouchReply) and how many she has made, for HomeTouchUITests.
@MainActor
enum AliveTouchProbe {
    private(set) static var last = "none"
    private(set) static var count = 0

    static func answered(_ answer: TouchAnswer) {
        last = answer.rawValue
        count += 1
    }
}
#endif

/// Holds one face's director across frames (a TimelineView body is re-evaluated, the director must persist).
@MainActor
final class AliveDirectorBox {
    var director = AliveDirector(start: Date().timeIntervalSinceReferenceDate)
    /// Set by the Lab while it measures; every drawn frame is recorded.
    var onFrame: (@MainActor (TimeInterval) -> Void)?
    /// What it has read of her voice's lines (AliveVoice).
    private var follower = LineFollower(VoiceLines())
    /// The last AliveCue.nod this face has acted on (a new face does not nod for an old cue).
    private var nodSeen = AliveCue.nodSerial
    private var gestureSeen = AliveCue.gestureSerial
    private var heardSeen = AliveCue.heardSerial
    private var touchSeen = AliveCue.touchSerial
    private var letGoSeen = AliveCue.letGoSerial
    private var fingerSeen = AliveCue.fingerSerial
    private var feltSeen = AliveCue.feltSerial
    private var askedSeen = AliveCue.askedSerial
    private var showSeen = AliveCue.showSerial
    /// What she feels about the sentence she is saying (FeltFace), until it lets go.
    private(set) var felt: FeltFace?
    /// What bends her drawing (BodyBend.Driver), while she is on a surface that can.
    private var bend: BodyBend.Driver?
    private let bendSeed = UInt64.random(in: 0...UInt64.max)
    /// The touch she is answering (TouchReply), until it is over.
    private(set) var touch: TouchReply?

    /// `turnLimit`: how far the art lets her head turn (AliveManifest.headTurnLimit); nil keeps the director's own.
    /// `clips`: the whole-figure clips the art draws (AliveManifest.clipLengths); nil or empty: none.
    /// `speech`: what the art gives her to speak with (AliveManifest.speechArt); nil: her head and body alone.
    /// `bends`: her drawing can be bent on this surface (HerBend.measures): her head turns to things and the frame
    /// carries the whole figure's pose (AliveFrame.bend); nil: she is drawn as before.
    /// `walk`: Home's wander (HomeWander) this instant: the pack's walk clip loops while she walks, else its
    /// body steps; she looks the way she goes, and out to the side when she stops there. nil: she stands.
    func frame(at date: Date, state: PetState, conditions: AliveConditions, turnLimit: Double? = nil,
               clips: [BodyClipName: TimeInterval]? = nil, speech art: SpeechArt? = nil, walk: WanderFrame? = nil,
               bends: BodyBend.Measures? = nil) -> AliveFrame {
        // Care is read each frame, not only when the view's body was built (a TimelineView keeps the conditions it was
        // given): a flag that lands mid-smile clears it at the next frame (review-64 MUST 2).
        var conditions = conditions
        if !conditions.care, AliveCareSource.now { conditions.care = true }
        if let turnLimit, director.headTurnLimit != turnLimit { director.headTurnLimit = turnLimit }
        if director.turnsHead != (bends != nil) { director.turnsHead = bends != nil }
        let walking = walk?.walking ?? false
        if director.walking != walking { director.walking = walking }
        if let look = walk?.look, !conditions.care {   // the way she goes; back in at them on a peek (#20)
            director.look(x: look.x, y: look.y, at: date.timeIntervalSinceReferenceDate)
        }
        // A finger moved on her (FingerLook, steal #20): her eyes follow it. Not in care (only her calm).
        if fingerSeen != AliveCue.fingerSerial {
            fingerSeen = AliveCue.fingerSerial
            if !conditions.care, date.timeIntervalSince(AliveCue.fingerDate) < 1 {
                director.look(x: AliveCue.finger.x, y: AliveCue.finger.y, at: date.timeIntervalSinceReferenceDate)
            }
        }
        if director.clipLengths != (clips ?? [:]) { director.clipLengths = clips ?? [:] }
        let speechArt = art ?? SpeechArt()
        if director.clipTimings != speechArt.clips { director.clipTimings = speechArt.clips }
        if director.speechFace != speechArt.face { director.speechFace = speechArt.face }
        follower.follow(AliveVoice.shared.lines, &director, at: date.timeIntervalSinceReferenceDate)
        if gestureSeen != AliveCue.gestureSerial {
            gestureSeen = AliveCue.gestureSerial
            if let cue = AliveCue.gestureCue, date.timeIntervalSince(AliveCue.gestureDate) < BodyLife.cueWait {
                director.cue(cue, at: date.timeIntervalSinceReferenceDate)
            }
        }
        if askedSeen != AliveCue.askedSerial {
            askedSeen = AliveCue.askedSerial
            if !conditions.care, date.timeIntervalSince(AliveCue.askedDate) < 1 { director.asked(at: date.timeIntervalSinceReferenceDate) }
        }
        // Something new on the screen: when its time comes (she greets them first), where it is by then.
        if showSeen != AliveCue.showSerial, date >= AliveCue.showDate {
            showSeen = AliveCue.showSerial
            if !conditions.care, date.timeIntervalSince(AliveCue.showDate) < 1, let to = AliveCue.direction {
                director.show(x: to.x, y: to.y, at: date.timeIntervalSinceReferenceDate)
            }
        }
        if heardSeen != AliveCue.heardSerial {
            for reading in AliveCue.heard where reading.serial > heardSeen {
                director.hear(level: reading.level, at: reading.at.timeIntervalSinceReferenceDate)
            }
            heardSeen = AliveCue.heardSerial
        }
        if nodSeen != AliveCue.nodSerial {
            nodSeen = AliveCue.nodSerial
            if date.timeIntervalSince(AliveCue.nodDate) < 1 {
                director.nod(at: AliveCue.nodDate.timeIntervalSinceReferenceDate)
            }
        }
        // Her voice moves her mouth whenever any of it plays, on every path (VoiceMouth): she is talking while it does,
        // whatever state the screen was in (the hourly, a Look description, Always Listening's answer). Asleep in
        // quiet hours she does not speak, and a sleeping face stays still.
        let voice = VoiceMouth.shared
        let shown = voice.speaking && state != .sleeping ? PetState.talking : state
        let speech = shown == .talking ? voice.shape(at: date) : nil
        var frame = director.frame(at: date.timeIntervalSinceReferenceDate, state: shown, speech: speech, conditions: conditions)
        #if DEBUG
        AliveVoiceProbe.saw(follower, director, at: date.timeIntervalSinceReferenceDate)
        if AliveDebug.blinkTest { frame = AliveDebug.blinkOnly(frame, at: date) }
        if AliveDebug.headTest { frame = AliveDebug.headOnly(frame, at: date) }
        #endif
        // No walk clip in the pack: the pack's body steps as she goes.
        if let walk, walk.walking, frame.body.clip == nil, !frame.still, !conditions.care {
            frame.body = frame.body.stepping(phase: walk.stepPhase)
        }
        frame = feel(frame, at: date, conditions: conditions)
        frame = answerTouch(frame, at: date, conditions: conditions)
        // Last, over all of it: how her drawing is bent for this frame. A calm still is the picture itself.
        if let bends {
            var now = bend ?? BodyBend.Driver(measures: bends, headTurnLimit: director.headTurnLimit, seed: bendSeed)
            if now.measures != bends { now.measures = bends }
            now.headTurnLimit = director.headTurnLimit
            let pose = now.pose(for: frame, at: date.timeIntervalSinceReferenceDate,
                                breathOnly: BodyBend.Driver.breathOnly(conditions))
            bend = now
            frame.bend = frame.still ? nil : pose
        } else if bend != nil {
            bend = nil
        }
        onFrame?(date.timeIntervalSinceReferenceDate)
        return frame
    }

    /// What she feels about the sentence she is saying (AliveCue.feel), laid over the frame while it lasts. Never in
    /// care, nor on the dimmed Always On still.
    private func feel(_ frame: AliveFrame, at date: Date, conditions: AliveConditions) -> AliveFrame {
        let t = date.timeIntervalSinceReferenceDate
        if feltSeen != AliveCue.feltSerial {
            feltSeen = AliveCue.feltSerial
            if date.timeIntervalSince(AliveCue.feltDate) < 1 {
                if let new = AliveCue.felt { felt = new } else { felt?.letGo(at: t) }
            }
        }
        if let now = felt, now.done(at: t) || !now.kept(care: conditions.care) { felt = nil }
        guard let felt, !conditions.luminanceReduced else { return frame }
        return felt.apply(to: frame, at: t, calm: conditions.calm, turnLimit: director.headTurnLimit)
    }

    /// A touch on her (AliveCue.touch): her answer laid over the frame while it lasts (TouchReply).
    private func answerTouch(_ frame: AliveFrame, at date: Date, conditions: AliveConditions) -> AliveFrame {
        let t = date.timeIntervalSinceReferenceDate
        if touchSeen != AliveCue.touchSerial {
            touchSeen = AliveCue.touchSerial
            if date.timeIntervalSince(AliveCue.touchDate) < 1 {
                let kind = AliveCue.touchKind
                let reply = TouchReply(kind: kind, at: t, care: conditions.care, still: frame.still,
                                       taps: AliveCue.tapsBefore, area: AliveCue.touchArea, knows: AliveCue.touchKnows)
                touch = reply
                #if DEBUG
                if !conditions.care { AliveTouchProbe.answered(reply.answer) }   // care: AliveCue.touch counted it
                #endif
            }
        }
        if letGoSeen != AliveCue.letGoSerial {
            letGoSeen = AliveCue.letGoSerial
            touch?.letGo(at: t)
        }
        // A touch or call begun before care: a late flag clears what is showing (review-64 MUST 2; TouchReply.kept).
        if let reply = touch, !reply.kept(care: conditions.care) { touch = nil }
        guard let reply = touch else { return frame }
        if reply.done(at: t) {
            touch = nil
            return frame
        }
        return reply.apply(to: frame, at: t, calm: conditions.calm)
    }
}

/// Reduce Motion, Always On (luminance reduced), Low Power: from the environment and the system.
/// And care (a crisis episode: AliveCareSource), so every face and body keeps the calm idle through it.
struct AliveEnvironment {
    @MainActor
    static func conditions(reduceMotion: Bool, luminanceReduced: Bool) -> AliveConditions {
        #if os(watchOS)
        // The Watch: her time of day too, so late at night she is sleepy (watch-alive step 1, WatchAlive).
        var c = WatchAlive.conditions(reduceMotion: reduceMotion, luminanceReduced: luminanceReduced,
                                      lowPower: AlivePower.shared.lowPower, hour: AliveHour.now())
        c.care = AliveCareSource.now
        return c
        #else
        return AliveConditions(reduceMotion: reduceMotion, luminanceReduced: luminanceReduced,
                               lowPower: AlivePower.shared.lowPower, care: AliveCareSource.now)
        #endif
    }

    /// How often a face redraws. The Watch's budget (WatchAlive): idle at 15 fps, and nothing while the app is not
    /// the active scene (the wrist is down). Elsewhere the plan as it was (AliveDirector.frameInterval).
    @MainActor
    static func frameInterval(state: PetState, speaking: Bool, conditions: AliveConditions,
                              scenePhase: ScenePhase) -> TimeInterval? {
        #if os(watchOS)
        return WatchAlive.frameInterval(state: state, speaking: speaking, conditions: conditions,
                                        wristDown: scenePhase != .active)
        #else
        return AliveDirector.frameInterval(state: state, speaking: speaking, conditions: conditions)
        #endif
    }
}

extension AliveEnvironment {
    /// The conditions, in care too when the view says so (EnvironmentValues.aliveCare). A function, not a statement in
    /// a view's body: a ViewBuilder takes no assignment (Compile 50895849753).
    static func inCare(_ conditions: AliveConditions, _ shown: Bool) -> AliveConditions {
        var c = conditions
        if shown { c.care = true }
        return c
    }

    /// Her full body's rate (AliveDirector.bodyFrameInterval), and on the Watch nothing with the wrist down.
    @MainActor
    static func bodyFrameInterval(state: PetState, speaking: Bool, conditions: AliveConditions,
                                  scenePhase: ScenePhase) -> TimeInterval? {
        #if os(watchOS)
        if scenePhase != .active { return nil }
        #endif
        return AliveDirector.bodyFrameInterval(state: state, speaking: speaking, conditions: conditions)
    }
}

extension EnvironmentValues {
    /// A view that must show her in care, still and soft, whatever the app's care reading (the Watch's check-in card,
    /// WristTapView): AliveConditions.care for every face under it.
    @Entry var aliveCare = false
}

/// Low Power Mode, observed: a face redraws when it turns on or off, where a plain read of ProcessInfo in a view's
/// body would keep her moving (or still) until something else changed.
@MainActor
@Observable
final class AlivePower {
    static let shared = AlivePower()

    private(set) var lowPower = AlivePower.system()
    @ObservationIgnored private var observer: (any NSObjectProtocol)?

    /// The system's switch; `-AmikaUITestLowPower` stands in for it in the UI tests (a simulator has none).
    private static func system() -> Bool {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-AmikaUITestLowPower") { return true }
        #endif
        return ProcessInfo.processInfo.isLowPowerModeEnabled
    }

    private init() {
        // @Sendable: the system posts this from any thread (F-crash-27800); the read hops to the main actor.
        observer = NotificationCenter.default.addObserver(forName: .NSProcessInfoPowerStateDidChange, object: nil,
                                                          queue: nil) { @Sendable _ in
            Task { @MainActor in AlivePower.shared.read() }
        }
    }

    func read() {
        let now = Self.system()
        if now != lowPower { lowPower = now }
    }
}

/// Whether a crisis episode holds now, for her face and body (AliveConditions.care: no clips, no cues, only the calm
/// idle). Each app gives its reading: the iPhone its speaks-first care episode (from a flag through the check-in
/// window, not only the hold: SpeaksFirstPhone.careEpisode), the Mac its Chat's last reply. Read at most once a second (a frame must not decode the ledger);
/// `refresh()` reads it again at the next frame (a turn was just screened). No reading (an extension): never care, so the
/// app writes it with the state (PetSnapshot.care, PetActivityContent.care).
@MainActor
enum AliveCareSource {
    static var reading: (@MainActor () -> Bool)?
    private static var cached = false
    private static var readAt = Date.distantPast

    static var now: Bool {
        if Date().timeIntervalSince(readAt) >= 1 || Date() < readAt {
            cached = reading?() ?? false
            readAt = Date()
        }
        return cached
    }

    /// Set by the apps: care may have just begun or ended, so what the widgets and the Live Activity show is written
    /// again (their process cannot ask).
    static var refreshed: (@MainActor () -> Void)?

    static func refresh() {
        readAt = .distantPast
        guard let refreshed else { return }
        Task { @MainActor in refreshed() }  // after the turn's own work, never in its way
    }
}

/// The private layered art, composited from the manifest.
struct AliveSpritePlayer: View {
    let state: PetState
    var size: CGFloat = 120
    let art: AliveArtSet
    /// In a square: a whole body is cut to her head and shoulders (AliveManifest.headSquare).
    var square = false
    var box: AliveDirectorBox?

    @State private var ownBox = AliveDirectorBox()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isLuminanceReduced) private var luminanceReduced
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.aliveCare) private var shownInCare
    /// Home's wander this instant (HomeWander; nil elsewhere): the pack's walk clip loops.
    @Environment(\.homeWalk) private var walk

    var body: some View {
        let fullBody = art.manifest.isFullBody
        let conditions = AliveEnvironment.inCare(
            Self.conditions(reduceMotion: reduceMotion, luminanceReduced: luminanceReduced, fullBody: fullBody), shownInCare)
        // Her whole body sways and breathes at 60 frames a second, pausing as the face does (bodyFrameInterval).
        let interval = AliveDebug.interval(fullBody
            ? AliveEnvironment.bodyFrameInterval(state: state, speaking: VoiceMouth.shared.on, conditions: conditions,
                                                 scenePhase: scenePhase)
            : AliveEnvironment.frameInterval(state: state, speaking: VoiceMouth.shared.on, conditions: conditions,
                                             scenePhase: scenePhase))
        // Safe Mode's one still picture of her does not move (HerLookSource.resting).
        let resting = art.resting != nil
        TimelineView(.animation(minimumInterval: interval ?? 1, paused: interval == nil || resting)) { context in
            let alive = resting ? AliveDirector.still(state)
                : (box ?? ownBox).frame(at: context.date, state: state, conditions: conditions,
                                        turnLimit: art.manifest.headTurnLimit,
                                        clips: art.manifest.playerClips(square: square),
                                        speech: square ? SpeechArt(face: art.manifest.speechFace) : art.manifest.speechArt,
                                        walk: square ? nil : walk,
                                        bends: square ? nil : HerBend.measures(art))
            // Base, then the patches (eyes, brows, mouth, blush); breath and sway around the manifest's pivot.
            // The pack's walk clip faces right: mirrored while she walks left (only the clip, never her standing).
            AliveLayers(art: art, frame: alive, size: size, square: square)
                .scaleEffect(x: (walk?.mirrorClip ?? false) && alive.body.clip?.name == .walk ? -1 : 1)
                .opacity(luminanceReduced ? 0.7 : 1)
        }
        // A bust is square; her whole body is as tall as its canvas is at this width, unless cut to a square.
        .frame(width: size, height: square && fullBody
            ? size : size * CGFloat(art.manifest.canvas.height / max(art.manifest.canvas.width, 1)))
        .accessibilityElement()
        .accessibilityLabel(state.spokenLabel)
        .accessibilityValue(resting ? HerLookText.resting : "")
        .accessibilityAddTraits(.isImage)
        .accessibilityIdentifier("amikaFace")
    }

    /// Her whole body also follows the hour (sleepy late at night, a morning stretch); the bust is as before.
    private static func conditions(reduceMotion: Bool, luminanceReduced: Bool, fullBody: Bool) -> AliveConditions {
        var c = AliveEnvironment.conditions(reduceMotion: reduceMotion, luminanceReduced: luminanceReduced)
        if fullBody { c.hour = AliveHour.now() }
        return c
    }
}

/// Device facts for the alive art: which targets suit this screen, and the lip-sync profile. The art itself is
/// AliveArtLibrary's (ArtPackDisplay.swift): the downloaded pack, then the bundled catalog.
@MainActor
enum AliveArt {
    /// The lip-sync profile calibrated on her voice (private catalog), else the synthetic default.
    static let lipSyncProfile: LipSyncProfile = {
        #if canImport(UIKit)
        if let data = NSDataAsset(name: LipSyncProfile.assetName)?.data, let profile = try? LipSyncProfile.decode(data) {
            return profile
        }
        #endif
        return .default
    }()

    /// The targets to try, best first: the iPhone's set, or the Watch sets nearest to this screen's width.
    static var targets: [String] {
        #if os(watchOS)
        let device = WKInterfaceDevice.current()
        return AliveManifest.watchTargets(forScreenWidthPixels: Double(device.screenBounds.width * device.screenScale))
        #else
        return [AliveManifest.phoneTarget]
        #endif
    }

    /// Her whole body (art/MANIFEST.md "Full body"): iPhone and Mac only.
    static let fullBodyTargets = [AliveManifest.phoneFullTarget]
}

/// UI tests: `-AmikaAliveBlinkTest` keeps everything still except the eyes, which close for 0.6 s every 1.2 s, so
/// screenshots taken over time differ only in the eye region (the CI judge for blinking, on the made-up test pack).
/// `-AmikaAliveHeadTest` keeps everything still except the head, turned 6 degrees about the neck for 0.6 s of every
/// 1.2 s (the CI judge for her head moving on her shoulders).
enum AliveDebug {
    #if DEBUG
    static let blinkTest = ProcessInfo.processInfo.arguments.contains("-AmikaAliveBlinkTest")
    static let headTest = ProcessInfo.processInfo.arguments.contains("-AmikaAliveHeadTest")
    #else
    static let blinkTest = false
    static let headTest = false
    #endif

    /// Everything but the part under test is still.
    static var testing: Bool { blinkTest || headTest }

    static func interval(_ interval: TimeInterval?) -> TimeInterval? { testing ? 0.1 : interval }

    static func headOnly(_ frame: AliveFrame, at date: Date) -> AliveFrame {
        var f = AliveDirector.still(frame.state)
        f.still = false
        f.headRoll = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.2) < 0.6 ? 6 : 0
        return f
    }

    static func blinkOnly(_ frame: AliveFrame, at date: Date) -> AliveFrame {
        var f = AliveDirector.still(frame.state)
        f.still = false
        let closed = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.2) < 0.6
        f.eyeOpenness = closed ? 0 : 1
        f.eyes = closed ? .closed : f.eyes
        return f
    }
}

/// DEBUG: with `-AmikaUITestMouthTrace <path under /tmp>` her mouth's events and clip-clock readings are appended
/// to that file, so an art-proof run shows why a mouth test failed (the UI test prints the file). Release: nothing.
@MainActor
enum MouthTrace {
    #if DEBUG
    private static let path: String? = {
        let args = ProcessInfo.processInfo.arguments
        guard let k = args.firstIndex(of: "-AmikaUITestMouthTrace"), k + 1 < args.count,
              args[k + 1].hasPrefix("/tmp/") else { return nil }
        return args[k + 1]
    }()
    private static var lastClip: TimeInterval = 0

    static func note(_ line: String) {
        guard let path else { return }
        // Wall-clock seconds since 1970: the UI test lines its looks up with these (simulator and runner share a clock).
        let text = String(format: "%.3f ", Date().timeIntervalSince1970) + line + "\n"
        guard let data = text.data(using: .utf8) else { return }
        // Appends only: the UI test makes the empty file; the app never creates one (no store of its own, DeleteAll).
        guard let handle = FileHandle(forWritingAtPath: path) else { return }
        handle.seekToEndOfFile()
        handle.write(data)
        try? handle.close()
    }

    private static var lastShape: TimeInterval = 0

    /// A clip-clock reading, at most four a second.
    static func clip(isPlaying: Bool, currentTime: TimeInterval, position: TimeInterval?, now: TimeInterval) {
        guard path != nil, now - lastClip >= 0.25 else { return }
        lastClip = now
        note(String(format: "clip playing=%@ currentTime=%.3f position=%@", isPlaying ? "yes" : "no", currentTime,
                    position.map { String(format: "%.3f", $0) } ?? "nil"))
    }

    /// The mouth the face draws, at most four a second.
    static func shape(_ shape: MouthShape?, source: VoiceSource, now: TimeInterval) {
        guard path != nil, now - lastShape >= 0.25 else { return }
        lastShape = now
        note("shape source=\(source) mouth=\(shape.map { "\($0.mouth)" } ?? "nil")")
    }
    #else
    static func shape(_ shape: MouthShape?, source: VoiceSource, now: TimeInterval) {}
    static func note(_ line: String) {}
    static func clip(isPlaying: Bool, currentTime: TimeInterval, position: TimeInterval?, now: TimeInterval) {}
    #endif
}
