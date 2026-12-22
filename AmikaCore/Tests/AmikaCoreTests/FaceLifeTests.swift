import Foundation
import Testing
@testable import AmikaCore

// face-life (docs/briefs/face-life.md steps 1 and 2): more of a face when a pack has it, and feelings that arrive,
// peak, settle and linger. Made-up manifests, made-up times (R-024); no art is read (D-009).

/// A made-up manifest with the eye, mouth and brow states asked for, each its own file.
enum FacePack {
    static let classicEyes = ["open", "half", "closed", "happy_closed", "surprised", "look_up"]
    static let newEyes = ["look_left", "look_right", "look_down", "soft", "wide", "tears"]
    static let classicMouths = ["closed", "a", "i", "u", "e", "o", "smile", "frown"]
    static let newMouths = ["laugh", "pout", "smirk", "small_smile"]

    static func json(eyes: [String], mouths: [String], brows: [String], blush: Bool = true,
                     extraLayers: String = "") -> String {
        func states(_ layer: String, _ names: [String], base: String?) -> String {
            names.map { name in
                name == base ? "\"\(name)\": {\"file\": null}"
                    : "\"\(name)\": {\"file\": \"\(layer)_\(name).png\", \"x\": 10, \"y\": 10, \"width\": 20, \"height\": 10}"
            }.joined(separator: ", ")
        }
        return """
        {"schema": "amika-alive/1", "target": "phone", "method": "layers", "canvas": {"width": 100, "height": 100},
         "base": "base.png", "layers": {
           "eyes": {"default": "open", "states": {\(states("eyes", eyes, base: "open"))}},
           "mouth": {"default": "closed", "states": {\(states("mouth", mouths, base: "closed"))}},
           "brows": {"default": null, "states": {\(states("brows", brows, base: nil))}},
           "blush": {"default": null, "states": {\(blush ? states("blush", ["on"], base: nil) : "")}}\(extraLayers)}}
        """
    }

    static func manifest(eyes: [String], mouths: [String], brows: [String], blush: Bool = true) throws -> AliveManifest {
        try AliveManifest.decode(Data(json(eyes: eyes, mouths: mouths, brows: brows, blush: blush).utf8))
    }

    /// Every state face-life asks for.
    static func full() throws -> AliveManifest {
        try manifest(eyes: classicEyes + newEyes, mouths: classicMouths + newMouths, brows: ["raised", "sad", "cross", "one_up"])
    }

    /// What a pack made before face-life can have.
    static func today() throws -> AliveManifest {
        try manifest(eyes: classicEyes, mouths: classicMouths, brows: ["raised", "sad"])
    }
}

/// Build 51's feeling overlay, as it stood on claude/v15-batch67 before face-life: what "today" showed, kept here so a
/// pack without the new pictures is held to it.
struct Build51Felt {
    /// How long it stays after the sentence.
    static let lingers: TimeInterval = 3.2
    static let rise: TimeInterval = 0.3
    static let fall: TimeInterval = 0.6
    /// Her lids pass half shut on the way to smiling shut and back, as a blink does.
    static let lid: TimeInterval = 0.07

    let feeling: Feeling
    let start: TimeInterval
    /// When the sentence ends.
    let saidBy: TimeInterval
    private(set) var end: TimeInterval

    init(_ feeling: Feeling, at start: TimeInterval, for seconds: TimeInterval) {
        self.feeling = feeling
        self.start = start
        saidBy = start + max(0, seconds)
        end = saidBy + Self.lingers
    }

    /// The next sentence is neutral, or she was stopped: it goes now.
    mutating func letGo(at t: TimeInterval) { end = min(end, max(t, start) + Self.fall) }

    /// A care episode shows no feeling: one that began before the flag ends at once.
    func kept(care: Bool) -> Bool { !care }

    func done(at t: TimeInterval) -> Bool { t >= end }

    /// How much of it shows at `t`, 0...1.
    func strength(at t: TimeInterval) -> Double {
        guard t >= start, t < end else { return 0 }
        let x = min(1, min((t - start) / Self.rise, (end - t) / Self.fall))
        return x * x * (3 - 2 * x)
    }

    /// What her eyes do for it at `t`; nil: they are the director's (open, a glance, a blink).
    func eyes(at t: TimeInterval) -> AliveEyes? {
        guard t >= start, t < end else { return nil }
        let u = t - start
        switch feeling {
        case .laughing: return smiling(u, first: 0.1, length: 1.8, every: 3.3)
        case .happy: return smiling(u, first: 0.25, length: 1.1, every: 4.4)
        case .smile: return smiling(t - saidBy + 0.15, first: 0, length: 0.9, every: nil)
        case .tender: return window(u, first: 0.2, length: 2.2, every: 5) == nil ? nil : .half
        case .shy: return window(u, first: 0.1, length: 1.7, every: 5) == nil ? nil : .half
        case .sad: return nil
        case .surprised: return u < 1.1 ? .surprised : nil
        case .cross: return nil
        default: return nil
        }
    }

    /// How far into a `length`-long moment `u` is; nil between them. None starts that could not end in time.
    private func window(_ u: TimeInterval, first: TimeInterval, length: TimeInterval, every: TimeInterval?) -> TimeInterval? {
        guard u >= first else { return nil }
        let turn = every.map { ((u - first) / $0).rounded(.down) * $0 } ?? 0
        let into = u - first - turn
        guard into < length, start + (u - into) + length <= max(end, start + first + length) else { return nil }
        return into
    }

    private func smiling(_ u: TimeInterval, first: TimeInterval, length: TimeInterval, every: TimeInterval?) -> AliveEyes? {
        guard let into = window(u, first: first, length: length, every: every) else { return nil }
        return into < Self.lid || into > length - Self.lid ? .half : .happyClosed
    }

    /// The frame with the feeling on it. `calm` (Reduce Motion, Low Power): her face only, nothing moves for it.
    /// `turnLimit`: how far the art lets her head turn, degrees. Her voice keeps her mouth while she speaks.
    func apply(to frame: AliveFrame, at t: TimeInterval, calm: Bool = false,
                      turnLimit: Double = HeadMotion.rollLimit) -> AliveFrame {
        let e = strength(at: t)
        guard e > 0, frame.state != .sleeping else { return frame }
        var out = frame
        let blinking = frame.eyes == .closed || frame.eyes == .half
        if e >= 0.3, let eyes = eyes(at: t) {
            if eyes == .happyClosed || !blinking { out.eyes = eyes }
        }
        if e >= 0.3, frame.state != .talking {
            switch feeling {
            case .smile, .happy, .laughing, .tender, .shy: (out.mouth, out.mouthOpen) = (.smile, 0.15 * e)
            case .sad: (out.mouth, out.mouthOpen) = (.frown, 0)
            case .surprised: (out.mouth, out.mouthOpen) = t - start < 1.1 ? (.o, 0.35) : (.smile, 0)
            case .cross: (out.mouth, out.mouthOpen) = (.closed, 0)
            default: break
            }
            out.mouthFrom = nil
            out.mouthMix = 1
            out.jaw = AliveDirector.jaw(out.mouth, open: out.mouthOpen)
        }
        if feeling == .sad, frame.state == .talking {
            out.mouth = FeltFace.saidSadly(frame.mouth)
            out.mouthFrom = frame.mouthFrom.map(FeltFace.saidSadly)
            out.jaw = AliveDirector.jaw(out.mouth, open: out.mouthOpen)
        }
        if e >= 0.3 {
            switch feeling {
            case .shy, .tender, .laughing: out.blush = true
            case .sad: (out.blush, out.brows) = (false, .worried)
            case .cross: (out.blush, out.brows) = (false, .focused)
            case .smile, .happy, .surprised: break
            default: break
            }
        }
        guard !calm, !frame.still else { return out }
        // Her head goes with it: tilted as she is tender, down as she is sad, aside as she is shy, up in surprise.
        let u = t - start
        var roll = 0.0, x = 0.0, y = 0.0
        switch feeling {
        case .smile: roll = 0.6
        case .happy: roll = 1.2
        case .laughing: roll = 0.9
        case .tender: (roll, y) = (1.6, 0.4)
        case .shy:
            (roll, x, y) = (-1.4, 0.7, 0.6)
            out.gazeX = frame.gazeX + (TouchReply.shyGlance - frame.gazeX) * e
        case .sad:
            (roll, y) = (-0.9, 1.3)
            out.gazeY = frame.gazeY + (0.3 - frame.gazeY) * e
        case .surprised: y = -1.3 * exp(-u / 0.7)
        case .cross: (roll, y) = (-0.5, 0.3)
        default: break
        }
        out.headRoll = Self.clamp(frame.headRoll + roll * e, min(turnLimit, HeadMotion.rollLimit))
        out.headX = Self.clamp(frame.headX + x * e, HeadMotion.xLimit)
        out.headY = Self.clamp(frame.headY + y * e, HeadMotion.yLimit)
        // A laugh shakes her a little, and dies down.
        if feeling == .laughing { out.bobY -= abs(sin(2 * .pi * 2.1 * u)) * 1.6 * exp(-u / 1.1) * e }
        return out
    }

    private static func clamp(_ x: Double, _ limit: Double) -> Double { min(limit, max(-limit, x)) }
}

@Suite("More of a face, when a pack has it")
struct FaceStatesTests {
    @Test func aFullSetDrawsEachNewStateByItsOwnName() throws {
        let m = try FacePack.full()
        #expect(m.faceSet == .full)
        for (eyes, name) in [(AliveEyes.lookLeft, "look_left"), (.lookRight, "look_right"), (.lookDown, "look_down"),
                             (.soft, "soft"), (.wide, "wide"), (.tears, "tears")] {
            #expect(m.eyes(eyes)?.file == "eyes_\(name).png")
        }
        for (mouth, name) in [(AliveMouth.laugh, "laugh"), (.pout, "pout"), (.smirk, "smirk"), (.smallSmile, "small_smile")] {
            #expect(m.mouth(mouth)?.file == "mouth_\(name).png")
        }
        for (brows, name) in [(AliveBrows.raised, "raised"), (.sad, "sad"), (.cross, "cross"), (.oneUp, "one_up")] {
            #expect(m.brows(brows)?.file == "brows_\(name).png")
        }
        // The first schema's names draw what they drew.
        #expect(m.brows(.worried)?.file == "brows_sad.png" && m.brows(.focused)?.file == "brows_raised.png" && m.brows(.none) == nil)
        #expect(m.blush(true)?.file == "blush_on.png")
    }

    /// The packs out on 2026-12-22: no brows or blush layer's pictures, and `frown` with no picture (her resting small
    /// smile shows). Sad must not read smug over that smile: her eyes stay open, never half shut but in a blink.
    @Test func overThePacksOutTodaySadKeepsHerEyesOpen() throws {
        let drawn = "\"frown\": {\"file\": \"mouth_frown.png\", \"x\": 10, \"y\": 10, \"width\": 20, \"height\": 10}"
        let json = FacePack.json(eyes: FacePack.classicEyes, mouths: FacePack.classicMouths, brows: [], blush: false)
        #expect(json.contains(drawn))
        let m = try AliveManifest.decode(Data(json.replacingOccurrences(of: drawn, with: "\"frown\": {\"file\": null}").utf8))
        let face = m.faceSet
        #expect(!face.mouths.contains(.frown) && face.brows.isEmpty && !face.blush)
        #expect(m.mouth(.frown) == nil && m.brows(.sad) == nil && m.eyes(.tears) == nil)
        for feeling in [Feeling.sad, .tearful] {
            for state in [PetState.idle, .talking] {
                var d = AliveDirector(seed: 4, start: 0)
                let felt = FeltFace(feeling, at: 5, for: 3)
                for i in 0...Int(20 * 60) {
                    let t = Double(i) / 60
                    let plain = d.frame(at: t, state: state, conditions: AliveConditions(hour: 14))
                    let shown = felt.apply(to: plain, at: t, face: face)
                    #expect(shown.eyes == plain.eyes, "\(feeling) \(state) at \(t): \(shown.eyes)")
                    #expect(!shown.mouth.smiles || shown.mouth == plain.mouth, "\(feeling) \(state) at \(t): \(shown.mouth)")
                }
            }
        }
    }

    @Test func todaysPacksFallBackToWhatTheyHave() throws {
        let m = try FacePack.today()
        #expect(m.faceSet == .classic)
        // Looking aside or down, and a smile of the eyes: her open eyes (the base). Delight: surprised. Tears: open, never half shut.
        for eyes in [AliveEyes.lookLeft, .lookRight, .lookDown, .soft] { #expect(m.eyes(eyes) == nil, "\(eyes)") }
        #expect(m.eyes(.wide)?.file == "eyes_surprised.png" && m.eyes(.tears) == nil)
        for mouth in [AliveMouth.laugh, .smirk, .smallSmile] { #expect(m.mouth(mouth)?.file == "mouth_smile.png", "\(mouth)") }
        #expect(m.mouth(.pout) == nil)                       // her closed mouth (the base)
        #expect(m.brows(.raised)?.file == "brows_raised.png" && m.brows(.sad)?.file == "brows_sad.png")
        #expect(m.brows(.cross) == nil && m.brows(.oneUp) == nil)
        // The least a pack may have: nothing new is drawn, nothing is refused.
        let bare = try FacePack.manifest(eyes: ["open", "closed"], mouths: ["closed", "a"], brows: [], blush: false)
        #expect(bare.faceSet == .bare)
        for eyes in AliveEyes.allCases where eyes.isOpen { #expect(bare.eyes(eyes) == nil, "\(eyes)") }
        for mouth in [AliveMouth.laugh, .smirk, .smallSmile, .pout, .smile, .frown] { #expect(bare.mouth(mouth) == nil, "\(mouth)") }
        for brows in AliveBrows.allCases { #expect(bare.brows(brows) == nil) }
        #expect(bare.blush(true) == nil)
    }

    /// What a build that does not know a name does with it: this build with names it does not know either. The
    /// manifest decodes and validates, the importer takes the pack and keeps the files, and nothing draws them.
    @Test func statesAndLayersABuildDoesNotKnowAreTakenAndNeverDrawn() throws {
        let extra = #", "sparkle": {"default": null, "states": {"on": {"file": "sparkle_on.png", "x": 1, "y": 1, "width": 5, "height": 5}}}"#
        let json = FacePack.json(eyes: FacePack.classicEyes + ["look_sideways_2031"], mouths: FacePack.classicMouths + ["grin_2031"],
                                 brows: ["raised", "sad", "wavy_2031"], extraLayers: extra)
        let m = try AliveManifest.decode(Data(json.utf8))
        #expect(m.faceSet == .classic)
        #expect(m.layers["sparkle"] != nil && m.layers["eyes"]?.states["look_sideways_2031"] != nil)
        var d = AliveDirector(seed: 5, start: 0)
        var life = FaceLife(seed: 5, face: m.faceSet)
        life.feel(.laughing, for: 2, at: 1)
        var drawn: Set<String> = []
        for i in 0..<600 {
            let t = Double(i) / 30
            let frame = life.apply(to: d.frame(at: t, state: .idle), at: t)
            drawn.formUnion(m.drawnPatches(for: frame).compactMap(\.patch.file))
        }
        #expect(!drawn.isEmpty && !drawn.contains { $0.contains("2031") || $0.contains("sparkle") })
        // The importer: every file the manifest names must be in the zip, whatever the state is called.
        var zip = TestZip()
        zip.add("layers/", Data())
        zip.add("layers/phone/manifest.json", Data(json.utf8))
        let files = ArtPackImport.drawnFiles(m).files
        #expect(files.contains("eyes_look_sideways_2031.png") && files.contains("sparkle_on.png"))
        for file in files.sorted() { zip.add("layers/phone/\(file)", ArtPackImportTests.png(file)) }
        let store = ArtPackStore(root: FileManager.default.temporaryDirectory.appendingPathComponent("face-\(UUID().uuidString)", isDirectory: true))
        let kept = try ArtPackImport.run(zip: zip.data(), into: store)
        #expect(kept.targets["phone"]?.files.contains { $0.name == "sparkle_on.png" } == true)
        #expect(store.manifest(target: "phone")?.faceSet == .classic)
        store.deleteAll()
    }

    @Test func herGazePicksHerEyesWithADeadZoneAndNeverFlickers() {
        var eyes = GazeEyes()
        // Inside the dead zone: her open eyes. Left and right are hers on screen: x > 0 is the viewer's right.
        #expect(eyes.eyes(x: 0.1, y: -0.1, at: 0) == .open)
        #expect(eyes.eyes(x: 0.3, y: 0.05, at: 1) == .lookRight)
        #expect(eyes.eyes(x: 0.15, y: 0.05, at: 2) == .lookRight)       // held until back inside `leave`
        #expect(eyes.eyes(x: 0.05, y: 0, at: 3) == .open)
        #expect(eyes.eyes(x: -0.4, y: 0.1, at: 4) == .lookLeft)
        #expect(eyes.eyes(x: 0, y: 0.4, at: 5) == .lookDown)
        #expect(eyes.eyes(x: 0.1, y: -0.6, at: 6) == .lookUp)
        // A gaze that shakes across an edge: no picture shows for less than `hold`.
        var r = AliveRandom(seed: 3)
        var one = GazeEyes(), last = AliveEyes.open, changedAt = -1.0, changes = 0
        for i in 0..<(60 * 120) {
            let t = Double(i) / 60
            let now = one.eyes(x: GazeEyes.enter + r.uniform(-0.2...0.2), y: r.uniform(-0.3...0.3), at: t)
            if now != last {
                #expect(t - changedAt >= GazeEyes.hold - 1e-9, "a picture shown for \(t - changedAt) s")
                (last, changedAt, changes) = (now, t, changes + 1)
            }
        }
        #expect(changes > 10)
    }

    @Test func theDirectorShowsWhereSheLooksAndNeverInCareOrAsAStill() {
        for seed: UInt64 in 1...5 {
            var d = AliveDirector(seed: seed, start: 0)
            var seen: Set<AliveEyes> = [], last = AliveEyes.open, changedAt = -1.0
            for i in 0..<(30 * 180) {
                let t = Double(i) / 30
                let f = d.frame(at: t, state: .idle, conditions: AliveConditions(hour: 14))
                seen.insert(f.eyes)
                if f.eyes == .lookRight { #expect(f.gazeX >= GazeEyes.leave - 1e-9) }
                if f.eyes == .lookLeft { #expect(f.gazeX <= -GazeEyes.leave + 1e-9) }
                let looks = f.eyes == .lookLeft || f.eyes == .lookRight || f.eyes == .lookDown
                if f.eyes != last, looks || last == .lookLeft || last == .lookRight || last == .lookDown {
                    // A glance may be cut by a blink at any time; between two glance pictures there is the hold.
                    if looks, last != .half, last != .closed, last != .open { #expect(t - changedAt >= GazeEyes.hold - 1e-9) }
                    changedAt = t
                }
                last = f.eyes
            }
            #expect(seen.contains(.lookLeft) && seen.contains(.lookRight) && seen.contains(.open), "seed \(seed)")
        }
        var d = AliveDirector(seed: 2, start: 0)
        let glances: Set<AliveEyes> = [.lookLeft, .lookRight, .lookDown]
        for conditions in [AliveConditions(hour: 14, care: true), AliveConditions(reduceMotion: true), AliveConditions(lowPower: true)] {
            for state in [PetState.idle, .listening] {
                #expect(!(0..<1800).contains { glances.contains(d.frame(at: 500 + Double($0) / 30, state: state, conditions: conditions).eyes) })
            }
        }
    }
}

@Suite("Feelings that breathe")
struct FeelingsBreatheTests {
    /// The director's frames for a state, one every 1/60 s from 0, so two overlays are laid on the same frames.
    private func frames(_ state: PetState, seconds: Double, conditions: AliveConditions = AliveConditions(hour: 14), seed: UInt64 = 9) -> [AliveFrame] {
        var d = AliveDirector(seed: seed, start: 0)
        return (0...Int(seconds * 60)).map { d.frame(at: Double($0) / 60, state: state, conditions: conditions) }
    }

    /// "Nothing worse than today": with the first schema's states, and with fewer, each feeling while she says the
    /// sentence is build 51's face, picture for picture, and for the feelings build 51 had, to the same head; the
    /// four new feelings show the pictures their tags showed then.
    @Test func withTodaysPacksEveryFeelingAtItsPeakIsBuild51s() {
        for state in [PetState.idle, .talking, .thinking] {
            let plain = frames(state, seconds: 14)
            for seconds in [1.0, 2, 3.7, 7] {
                for feeling in Feeling.allCases {
                    let new = FeltFace(feeling, at: 5, for: seconds)
                    let old = Build51Felt(feeling.classic, at: 5, for: seconds)
                    for face in [FaceSet.classic, .bare] {
                        for i in Int((5 + 0.6) * 60)...Int((5 + seconds) * 60) {
                            let t = Double(i) / 60
                            let a = new.apply(to: plain[i], at: t, turnLimit: 1.8, face: face)
                            let b = old.apply(to: plain[i], at: t, turnLimit: 1.8)
                            guard a != b else { continue }
                            #expect(a.eyes == b.eyes && a.mouth == b.mouth && a.brows == b.brows && a.blush == b.blush,
                                    "\(feeling) \(state) at \(t - 5) of \(seconds): \(a.eyes) \(b.eyes) \(a.mouth) \(b.mouth) \(a.brows) \(b.brows)")
                            #expect(abs(a.mouthOpen - b.mouthOpen) < 1e-9 && abs(a.jaw - b.jaw) < 1e-9)
                            // Her head and eyes' direction: build 51's for the eight feelings it had; the four
                            // new ones move their own way, whatever the pack.
                            guard feeling.classic == feeling else { continue }
                            #expect(abs(a.headRoll - b.headRoll) < 1e-9 && abs(a.headX - b.headX) < 1e-9 && abs(a.headY - b.headY) < 1e-9)
                            #expect(abs(a.bobY - b.bobY) < 1e-9 && abs(a.gazeX - b.gazeX) < 1e-9 && abs(a.gazeY - b.gazeY) < 1e-9)
                            if a.eyes != b.eyes || a.mouth != b.mouth { return }   // one report is enough
                        }
                    }
                }
            }
        }
    }

    /// A pack that lacks the new pictures is never asked for one by a feeling; a full set uses every one of them.
    @Test func aFeelingAsksAPackOnlyForWhatItDrawsAndAFullSetUsesEveryPicture() {
        func seen(_ face: FaceSet) -> FaceSet {
            var out = FaceSet(eyes: [], mouths: [], brows: [], blush: false)
            for feeling in Feeling.allCases {
                let plain = frames(.thinking, seconds: 20)
                var life = FaceLife(seed: 1, face: face)
                life.feel(feeling, for: 3, at: 2)
                for (i, frame) in plain.enumerated() {
                    let f = life.apply(to: frame, at: Double(i) / 60)
                    out.eyes.insert(f.eyes)
                    out.mouths.insert(f.mouth)
                    out.brows.insert(f.brows)
                    out.blush = out.blush || f.blush
                }
            }
            return out
        }
        let today = seen(.classic)
        #expect(today.eyes.isSubset(of: FaceSet.classic.eyes) && today.mouths.isSubset(of: FaceSet.classic.mouths))
        #expect(today.brows.isSubset(of: [.none, .worried, .focused, .sad]))   // `sad`: a trace, the picture `worried` draws
        let bare = seen(.bare)
        #expect(bare.eyes.isSubset(of: FaceSet.classic.eyes) && bare.mouths.isSubset(of: FaceSet.classic.mouths))
        let full = seen(.full)
        #expect(full.eyes.isSuperset(of: [.soft, .wide, .tears, .lookLeft, .lookRight, .lookDown]), "\(full.eyes)")
        #expect(full.mouths.isSuperset(of: [.laugh, .pout, .smirk, .smallSmile]), "\(full.mouths)")
        #expect(full.brows.isSuperset(of: [.raised, .sad, .cross, .oneUp]) && full.blush, "\(full.brows)")
    }

    @Test func itArrivesEyesFirstThenBrowsThenMouthThenHerHead() {
        for tempo in [0.85, 1, 1.25] {
            // One frame, not blinking, the eight seconds through: a blink would hold her eyes' picture back.
            var one = AliveDirector.still(.thinking)
            one.still = false
            let plain = [AliveFrame](repeating: one, count: 8 * 60)
            let felt = FeltFace(.teasing, at: 5, for: 2, tempo: tempo)
            var eyes: Double?, brows: Double?, mouth: Double?, head: Double?
            let fullRoll = 1.4
            for i in (5 * 60)..<(7 * 60) {
                let t = Double(i) / 600 * 10
                let f = felt.apply(to: plain[i], at: t, face: .full)
                if eyes == nil, f.eyes == .soft { eyes = t }
                if brows == nil, f.brows == .oneUp { brows = t }
                if mouth == nil, f.mouth == .smirk { mouth = t }
                if head == nil, f.headRoll - plain[i].headRoll >= 0.28 * fullRoll { head = t }
            }
            let at = [eyes, brows, mouth, head].compactMap { $0 }
            #expect(at.count == 4)
            for (a, b) in zip(at, at.dropFirst()) {
                let gap = b - a, frame = 1.0 / 60   // measured on 1/60 s frames: a frame's width either way
                #expect(gap >= 0.04 - frame && gap <= 0.12 + frame, "tempo \(tempo): \(at.map { $0 - 5 })")
                #expect(b > a)
            }
            // By the offsets themselves, exactly.
            let o = FeltFace.offsets
            for gap in [o.brows - o.eyes, o.mouth - o.brows, o.body - o.mouth] {
                #expect(gap / tempo >= 0.04 && gap / tempo <= 0.12)
            }
        }
    }

    @Test func itPeaksSettlesToATraceThatStaysAndNeverSwitchesOff() {
        let plain = frames(.thinking, seconds: 30)      // a state whose own mouth is closed and whose eyes look up
        let felt = FeltFace(.happy, at: 5, for: 2)
        func at(_ t: Double) -> AliveFrame { felt.apply(to: plain[Int((t * 60).rounded())], at: t, face: .full) }
        #expect(felt.strength(at: 4.99) == 0 && felt.strength(at: 6) == 1 && felt.strength(at: 7.8) == 1)
        #expect(at(7.5).mouth == .smile)
        // Settled: a small smile and a softer lid; then the small smile alone; her head keeps a little of its tilt.
        let settled = 5 + 2 + FeltFace.holds + FeltFace.settle
        #expect(abs(felt.strength(at: settled + 0.01) - FeltFace.traceLevel) < 0.01)
        #expect(at(settled + 1).mouth == .smallSmile && at(settled + 1).eyes == .soft)
        #expect(at(settled + 4).mouth == .smallSmile && at(settled + 4).eyes != .soft)
        let tilt = at(settled + 4).headRoll - plain[Int((settled + 4) * 60)].headRoll
        #expect(tilt > 0.3 && tilt < 0.7)
        #expect(!felt.done(at: settled + FeltFace.traceLasts - 0.1) && felt.done(at: settled + FeltFace.traceLasts))
        #expect(FeltFace.lingers >= 10)
        // From the moment her mouth comes in until the trace goes, her mouth is never the blank one under it, and
        // nothing jumps: her head moves a little each frame.
        var lastRoll: Double?
        for i in Int(5.3 * 60)..<Int((settled + FeltFace.traceLasts - 1) * 60) {
            let t = Double(i) / 60, f = at(t)
            #expect(f.mouth.smiles, "blank at \(t)")
            let roll = f.headRoll - plain[i].headRoll
            if let lastRoll { #expect(abs(roll - lastRoll) < 0.11, "a jump at \(t)") }
            lastRoll = roll
        }
        // The mouth pictures fade into each other.
        let arriving = at(felt.shownFrom(FeltFace.offsets.mouth) + 0.05)
        #expect(arriving.mouthFrom == .closed && arriving.mouthMix > 0 && arriving.mouthMix < 1)
        let settling = at(settled + 0.05)
        #expect(settling.mouth == .smallSmile && settling.mouthFrom == .smile && settling.mouthMix < 1)
    }

    @Test func aNeutralSentenceSettlesHerToTheTraceAndTheNextFeelingStartsFromIt() {
        var felt = FeltFace(.happy, at: 10, for: 6)
        felt.letGo(at: 11)
        #expect(felt.strength(at: 11) == 1 && abs(felt.strength(at: 11 + FeltFace.settle + 0.01) - FeltFace.traceLevel) < 0.01)
        #expect(!felt.done(at: 15) && felt.done(at: 11 + FeltFace.settle + FeltFace.traceLasts))
        // From a trace into the next feeling: there is no frame between them without a smile.
        let plain = frames(.thinking, seconds: 30)
        var life = FaceLife(seed: 4, face: .full)
        life.feel(.happy, for: 2, at: 5)
        var mouths: [AliveMouth] = []
        for i in Int(5.4 * 60)..<Int(20 * 60) {
            let t = Double(i) / 60
            if i == 12 * 60 { #expect(life.feel(.tender, for: 2, at: t) == .tender) }
            let f = life.apply(to: plain[i], at: t)
            mouths.append(f.mouth)
            if i == 12 * 60 + 6 { #expect(life.before?.feeling == .happy && f.mouth == .smallSmile) }   // still the trace
        }
        #expect(mouths.allSatisfy { $0.smiles })
        #expect(life.before == nil && life.now?.feeling == .tender)
    }

    @Test func sorryWordsNeverSmileWhateverCameBefore() {
        for line in ["I'm so sorry you had to go through that!", "That sounds hard.", "Oh no, a rough day?"] {
            #expect(Feeling.of(tone: "casual_very_happy", text: line) == .sad)
        }
        for face in [FaceSet.full, .classic] {
            for state in [PetState.idle, .thinking] {
                let plain = frames(state, seconds: 150)
                var life = FaceLife(seed: 6, face: face)
                var mood = Mood()
                mood.note(.laughing, at: 2)
                life.feel(.laughing, for: 2, at: 2, mood: mood)
                for i in 0..<plain.count {
                    let t = Double(i) / 60
                    if i == 4 * 60 {   // mid-laugh, a sentence that is sorry for them
                        mood.note(.sad, at: t)
                        life.feel(Feeling.of(tone: "casual_happy", text: "I'm so sorry."), for: 2, at: t, mood: mood)
                    }
                    let f = life.apply(to: plain[i], at: t, mood: mood)
                    guard i >= 4 * 60, t < 4 + Mood.noSmileAfterHurt - 1 else { continue }
                    #expect(!f.mouth.smiles && f.eyes != .happyClosed && f.eyes != .soft, "\(face == .full ? "full" : "today") \(state) at \(t)")
                    if !f.mouth.smiles, f.eyes != .happyClosed { continue }
                    return
                }
            }
        }
    }

    @Test func inCareThereIsNoneAndNothingOfItComesBack() {
        let plain = frames(.idle, seconds: 30)
        var life = FaceLife(seed: 2, face: .full)
        var mood = Mood()
        mood.note(.happy, at: 1)
        life.feel(.happy, for: 3, at: 1, mood: mood)
        #expect(life.apply(to: plain[120], at: 2, mood: mood) != plain[120])
        let care = AliveConditions(hour: 14, care: true)
        #expect(life.apply(to: plain[150], at: 2.5, conditions: care, mood: mood) == plain[150])
        #expect(life.now == nil && life.before == nil)
        mood.clear()
        #expect(mood.valence(at: 3) == 0)
        // The episode is over: nothing of the feeling from before it is left, and no smile of her own in care.
        for i in 180..<plain.count {
            #expect(life.apply(to: plain[i], at: Double(i) / 60, conditions: care, mood: mood) == plain[i])
        }
        #expect(!FeltFace(.happy, at: 0, for: 2).kept(care: true))
    }

    @Test func noMoreThanOneBigExpressionEveryFewSeconds() {
        var life = FaceLife(seed: 1, face: .full)
        #expect(life.feel(.laughing, for: 2, at: 10) == .laughing)
        #expect(life.feel(.delighted, for: 2, at: 12) == .happy)             // too soon: its milder kind
        #expect(life.feel(.surprised, for: 2, at: 13) == .happy)             // too soon, and no milder kind: she stays
        #expect(life.feel(.tearful, for: 2, at: 13.5) == .sad)
        #expect(life.feel(.surprised, for: 2, at: 14.1) == .surprised)
        // Over a long run of them, whatever her mind tags.
        var r = AliveRandom(seed: 8)
        var t = 20.0, bigAt: [Double] = []
        for _ in 0..<400 {
            let feeling = Feeling.allCases[Int(r.next() % UInt64(Feeling.allCases.count))]
            if let shown = life.feel(feeling, for: 1.5, at: t), shown.isBig, life.now?.start == t { bigAt.append(t) }
            t += r.uniform(0.6...3)
        }
        #expect(bigAt.count > 20)
        for (a, b) in zip(bigAt, bigAt.dropFirst()) { #expect(b - a >= FaceLife.bigGap) }
    }

    @Test func herMoodFadesOverTenMinutesAndPicksHerMouthAtRestAndHowQuickSheIs() {
        var mood = Mood()
        #expect(mood.valence(at: 0) == 0 && mood.tempo(at: 0) == 1)
        for i in 0..<3 { mood.note(.happy, at: Double(i) * 20) }
        #expect(mood.valence(at: 41) >= Mood.glad && mood.tempo(at: 41) > 1.05)
        #expect(mood.valence(at: 300) < mood.valence(at: 41) && mood.valence(at: 300) > 0)
        #expect(abs(mood.valence(at: 560)) < 0.1 && mood.valence(at: 641) == 0)
        var low = Mood()
        low.note(.sad, at: 0)
        #expect(low.valence(at: 1) <= Mood.low && low.tempo(at: 1) < 0.95 && low.tempo(at: 1) >= 0.85)
        #expect(low.restingMouth(at: 1) == .closed && low.restingMouth(at: 500) == .smallSmile && low.smilesEvery(at: 60) == nil)
        // On her face: at rest her mouth is closed when she is low and her small smile otherwise; a pack without one
        // keeps her smile, as before.
        let idle = AliveDirector.still(.idle)
        #expect(idle.mouth == .smile)
        var full = FaceLife(seed: 1, face: .full), today = FaceLife(seed: 1, face: .classic)
        #expect(full.apply(to: idle, at: 1, mood: Mood()).mouth == .smallSmile && today.apply(to: idle, at: 1, mood: Mood()) == idle)
        #expect(full.apply(to: idle, at: 1, mood: low).mouth == .closed && today.apply(to: idle, at: 1, mood: low).mouth == .closed)
        // Not the mouth of a state that says something else.
        for state in [PetState.happy, .sad, .talking, .thinking, .listening, .sleeping] {
            let still = AliveDirector.still(state)
            #expect(full.apply(to: still, at: 1, mood: low).mouth == still.mouth, "\(state)")
        }
        #expect(FeltFace(.happy, at: 0, for: 1, tempo: mood.tempo(at: 41)).shownFrom(FeltFace.offsets.mouth)
                < FeltFace(.happy, at: 0, for: 1, tempo: low.tempo(at: 1)).shownFrom(FeltFace.offsets.mouth))
    }

    @Test func sheSmilesByHerselfMoreWhenSheIsGladAndNeverWhenLowOrInATurnOrAStill() {
        func smiles(_ mood: Mood, state: PetState = .idle, conditions: AliveConditions = AliveConditions(hour: 14),
                    seed: UInt64) -> [Double] {
            var d = AliveDirector(seed: seed, start: 0)
            var life = FaceLife(seed: seed, face: .full)
            var starts: [Double] = [], last: Double?
            for i in 0..<(20 * 600) {
                let t = 100 + Double(i) / 20
                _ = life.apply(to: d.frame(at: t, state: state, conditions: conditions), at: t, conditions: conditions, mood: mood)
                if let s = life.now?.start, s != last { starts.append(s); last = s }
            }
            return starts
        }
        var glad = Mood(), low = Mood(), hurt = Mood()
        for i in 0..<12 { glad.note(.happy, at: 100 + Double(i) * 50) }     // glad the ten minutes through
        low.note(.sad, at: 99)
        for i in 0..<6 { hurt.note(.laughing, at: 90 + Double(i)) }
        hurt.note(.sad, at: 99)                                              // glad on the whole, but just now a sad word
        for seed: UInt64 in 1...4 {
            let g = smiles(glad, seed: seed), n = smiles(Mood(), seed: seed)
            #expect((14...40).contains(g.count) && (6...16).contains(n.count) && g.count > n.count, "seed \(seed): \(g.count), \(n.count)")
            for (a, b) in zip(g, g.dropFirst()) { #expect(b - a >= 14) }
            #expect(smiles(low, seed: seed).allSatisfy { $0 > 99 + Mood.noSmileAfterHurt })
            #expect(hurt.valence(at: 100) > Mood.low)
            #expect(smiles(hurt, seed: seed).allSatisfy { $0 > 99 + Mood.noSmileAfterHurt })
            #expect(smiles(glad, state: .listening, seed: seed).isEmpty && smiles(glad, state: .thinking, seed: seed).isEmpty)
            #expect(smiles(glad, conditions: AliveConditions(reduceMotion: true), seed: seed).isEmpty)
            #expect(smiles(glad, conditions: AliveConditions(hour: 14, care: true), seed: seed).isEmpty)
        }
    }

    @Test func herMindsTagsReachTheFullerFeelings() {
        for (tag, feeling) in [("casual_very_happy", Feeling.delighted), ("casual_playful", .teasing), ("intimate_tearful", .tearful),
                               ("intimate_very_sad", .tearful), ("casual_jealous", .sulky), ("casual_laughing", .laughing)] {
            #expect(Feeling.of(tone: tag, text: "It is on the table.") == feeling, "\(tag)")
        }
        // Their gestures are the ones their tags had.
        #expect(Feeling.teasing.cue == .playful && Feeling.delighted.cue == .playful && Feeling.tearful.cue == nil && Feeling.sulky.cue == nil)
        #expect(Feeling.allCases.allSatisfy { $0.classic.classic == $0.classic && !([.teasing, .delighted, .tearful, .sulky] as [Feeling]).contains($0.classic) })
    }
}
