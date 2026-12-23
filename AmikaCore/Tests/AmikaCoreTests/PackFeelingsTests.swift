import Foundation
import Testing
@testable import AmikaCore

/// Fixtures/alive/proof-feelings.json is what art/proofpack.py --feelings writes for the phone (art/test_proofpack.py
/// holds the two together): made-up blocks, a state of its own for each of her seven feelings.
@Suite("A pack's own drawing of what she feels")
struct PackFeelingsTests {
    private static func json() throws -> [String: Any] {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/alive/proof-feelings", withExtension: "json"))
        return try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
    }

    /// The proof pack, after `edit`.
    private static func pack(_ edit: (inout [String: Any]) -> Void = { _ in }) throws -> AliveManifest {
        var object = try json()
        edit(&object)
        return try AliveManifest.decode(try JSONSerialization.data(withJSONObject: object))
    }

    /// The same face as version 12 of her pack has it: brows sad and raised, a frown, no feelings.
    private static func older(brows: Bool = true) throws -> AliveManifest {
        try pack { m in
            m["feelings"] = nil
            var layers = m["layers"] as? [String: Any] ?? [:]
            func keep(_ layer: String, _ names: [String]) {
                var l = layers[layer] as? [String: Any] ?? [:]
                l["states"] = (l["states"] as? [String: Any] ?? [:]).filter { names.contains($0.key) }
                layers[layer] = l
            }
            keep("mouth", ["closed", "a", "i", "u", "e", "o", "smile", "frown"])
            keep("eyes", ["open", "half", "closed", "happy_closed"])
            if brows { keep("brows", ["sad", "raised"]) } else { layers["brows"] = nil; layers["blush"] = nil }
            m["layers"] = layers
        }
    }

    private static func frame(_ feeling: Feeling, _ strength: Double = 1, state: PetState = .idle, free: Double = 1) -> AliveFrame {
        var f = AliveDirector.still(state)
        if state == .talking { (f.mouth, f.mouthOpen) = (.closed, 0) }
        f.felt = FeltShow(feeling: feeling, strength: strength, free: free, lids: f.eyes)
        return f
    }

    private static func files(_ m: AliveManifest, _ f: AliveFrame) -> [String] {
        m.drawnPatches(for: f).filter { $0.opacity > 0.99 }.compactMap { $0.patch.file?.replacingOccurrences(of: ".png", with: "") }
    }

    @Test func eachOfTheSevenShowsItsOwn() throws {
        let m = try Self.pack()
        #expect(Set(m.feelings?.keys.map { $0 } ?? []) == Set(AliveManifest.packFeelings.map(\.packName)))
        let want: [Feeling: [String]] = [
            .sad: ["eyes_sad", "brows_sad", "mouth_frown"],
            .laughing: ["eyes_happy_closed", "brows_raised", "mouth_laugh", "blush_on"],
            .tender: ["eyes_tender", "brows_tender", "mouth_tender", "blush_on"],
            .surprised: ["eyes_surprised", "brows_raised", "mouth_surprised"],
            .shy: ["eyes_shy", "brows_shy", "mouth_shy", "blush_on"],
            .thinking: ["eyes_look_up", "brows_thinking", "mouth_thinking"],
            .cross: ["eyes_cross", "brows_cross", "mouth_cross"],
        ]
        for feeling in AliveManifest.packFeelings {
            #expect(Self.files(m, Self.frame(feeling)) == want[feeling], "\(feeling)")
        }
    }

    @Test func anOlderPackShowsTheNearestItHas() throws {
        let m = try Self.older()
        #expect(m.feelings == nil)
        let want: [Feeling: [String]] = [
            .sad: ["brows_sad", "mouth_frown"], .laughing: ["eyes_happy_closed", "brows_raised", "mouth_smile", "blush_on"],
            .tender: ["mouth_smile", "blush_on"], .shy: ["mouth_smile", "blush_on"], .surprised: ["mouth_o"],
            .cross: ["brows_raised"], .thinking: [], .happy: ["mouth_smile", "blush_on"], .smile: ["mouth_smile", "blush_on"],
        ]
        for feeling in Feeling.allCases { #expect(Self.files(m, Self.frame(feeling)) == want[feeling], "\(feeling)") }
        // No brows, no blush: what is left of it, and never a face without eyes or mouth over the base's own.
        #expect(Self.files(try Self.older(brows: false), Self.frame(.sad)) == ["mouth_frown"])
    }

    @Test func aFeelingWithAStateThePackHasNotFallsBackOnThatLayerAlone() throws {
        let m = try Self.pack { m in
            m["feelings"] = ["laugh": ["eyes": "happy_closed", "mouth": "guffaw"], "shy": ["ears": "red"], "bored": ["eyes": "open"]]
        }
        #expect(Self.files(m, Self.frame(.laughing)) == ["eyes_happy_closed", "mouth_smile", "blush_on"])
        #expect(Self.files(m, Self.frame(.shy)) == ["mouth_smile", "blush_on"])   // nothing it can draw: her plain face, whole
        #expect(Self.files(m, Self.frame(.sad)) == ["brows_sad", "mouth_frown"])
    }

    @Test func aDrawingNamedAnythingNeedsNoNewApp() throws {
        let m = try Self.pack { m in
            var layers = m["layers"] as? [String: Any] ?? [:], mouth = layers["mouth"] as? [String: Any] ?? [:]
            var states = mouth["states"] as? [String: Any] ?? [:]
            states["giggle_v3"] = ["file": "mouth_giggle_v3.png", "x": 1, "y": 1, "width": 10, "height": 10]
            mouth["states"] = states
            layers["mouth"] = mouth
            m["layers"] = layers
            m["feelings"] = ["laugh": ["mouth": "giggle_v3"]]
        }
        #expect(Self.files(m, Self.frame(.laughing)).contains("mouth_giggle_v3"))
    }

    @Test func herVoiceHasHerMouthAndHerFeelingTheRestOfHerFace() throws {
        let m = try Self.pack()
        var f = Self.frame(.laughing, state: .talking, free: 0)
        #expect(Self.files(m, f) == ["eyes_happy_closed", "brows_raised", "mouth_smile", "blush_on"])   // between two sounds
        f.mouth = .a
        #expect(Self.files(m, f) == ["eyes_happy_closed", "brows_raised", "mouth_a", "blush_on"])
        (f.mouthFrom, f.mouthMix) = (.closed, 0.4)
        let mouths = m.drawnPatches(for: f).filter { $0.patch.file?.hasPrefix("mouth") == true }
        #expect(mouths.map(\.patch.file) == ["mouth_smile.png", "mouth_a.png"] && mouths.map(\.opacity) == [1, 0.4])
    }

    @Test func sheBlinksOverOpenEyesAndNotOverShutOnes() throws {
        let m = try Self.pack()
        var f = Self.frame(.shy)
        f.felt?.lids = .closed
        #expect(Self.files(m, f).first == "eyes_closed")
        f = Self.frame(.laughing)
        f.felt?.lids = .closed
        #expect(Self.files(m, f).first == "eyes_happy_closed")
    }

    /// Two sentences felt the same, then one felt otherwise, then a neutral one, at 60 frames a second: how much
    /// of a patch can be seen past those over it never jumps, but for lids, which close as in a blink.
    @Test func nothingPopsFromSentenceToSentence() throws {
        let m = try Self.pack()
        var faces = FeltFaces(), first: [String: Double] = [:], last: [String: Double] = [:], seen: Set<String> = [], worst = (0.0, "")
        for i in 0..<1500 {
            let t = Double(i) / 60
            switch i {
            case 60: faces.feel(.tender, for: 2, at: t)
            case 180: faces.feel(.tender, for: 3, at: t)
            case 190: faces.feel(.shy, for: 3, at: t)
            case 200: faces.feel(.tender, for: 3, at: t)
            case 420: faces.feel(.sad, for: 2, at: t)
            case 500: faces.feel(nil, at: t)
            case 510: faces.feel(.sad, for: 2, at: t)
            case 700: faces.feel(.laughing, for: 2, at: t)
            default: break
            }
            var plain = AliveDirector.still(.idle)
            plain.still = false
            let f = faces.apply(to: plain, at: t, conditions: AliveConditions(hour: 14))
            var now: [String: Double] = [:]
            var left: [Substring: Double] = [:]   // of each layer, what the patches over it let through
            for p in m.drawnPatches(for: f).reversed() {
                let file = p.patch.file ?? "", layer = file.prefix { $0 != "_" }, through = left[layer] ?? 1
                now[file, default: 0] += p.opacity * through
                left[layer] = through * (1 - p.opacity)
            }
            if i == 0 { (first, last) = (now, now) }
            let files = Set(now.keys).union(last.keys), lids = files.contains("eyes_half.png") || files.contains("eyes_happy_closed.png")
            for file in files where !(lids && file.hasPrefix("eyes_")) {
                let step = abs((now[file] ?? 0) - (last[file] ?? 0))
                if step > worst.0 { worst = (step, "\(file) at frame \(i)") }
            }
            seen.formUnion(now.keys)
            last = now
        }
        #expect(worst.0 < 0.15, "\(worst)")
        #expect(seen.isSuperset(of: ["mouth_tender.png", "mouth_shy.png", "mouth_frown.png", "mouth_laugh.png", "eyes_half.png", "eyes_happy_closed.png"]))
        #expect(last == first && faces.now == nil && faces.before == nil)
    }

    @Test func itHoldsForTheWholeLineAndTheOpenLaughLetsGoSoonAfter() {
        var faces = FeltFaces()
        faces.feel(.laughing, for: 8, at: 0)
        func at(_ t: Double, _ state: PetState) -> FeltShow? {
            faces.apply(to: AliveDirector.still(state), at: t, conditions: AliveConditions(hour: 14)).felt
        }
        for i in 1...480 {
            let t = Double(i) / 60, show = at(t, .talking)
            if t > 0.4 { #expect(show?.strength == 1 && show?.free == 0, "\(t)") }
        }
        #expect(at(8.5, .idle)?.free == 1)
        #expect(at(9.6, .idle)?.free == 0 && at(9.6, .idle)?.strength == 1)
        #expect(at(11.3, .idle) == nil)
    }

    @Test func whileSheThinksItIsThinkingAndInCareNothing() {
        var faces = FeltFaces()
        faces.feel(.laughing, for: 2, at: 0)
        let care = AliveConditions(hour: 14, care: true), calm = AliveConditions(hour: 14)
        _ = faces.apply(to: AliveDirector.still(.talking), at: 1, conditions: calm)
        var f = faces.apply(to: AliveDirector.still(.thinking), at: 1.5, conditions: calm)
        #expect(f.felt?.feeling == .laughing && faces.now?.feeling == .thinking)   // it goes as the other comes
        for i in 0..<120 { f = faces.apply(to: AliveDirector.still(.thinking), at: 1.6 + Double(i) / 60, conditions: calm) }
        #expect(f.felt?.feeling == .thinking && f.feltBefore == nil && f.felt?.strength == 1)
        let flagged = AliveDirector.still(.thinking, care: true)
        #expect(faces.apply(to: flagged, at: 3.7, conditions: care) == flagged && faces.now == nil && faces.before == nil)
        faces.feel(.laughing, for: 2, at: 3.8)
        #expect(faces.apply(to: flagged, at: 4, conditions: care) == flagged && faces.now == nil)
    }

    @Test func aFlaggedTurnAndTheCardsLineShowNothing() {
        let laugh = StreamSentence(index: 0, text: "Ha, that is great!", emotion: "casual_laughing", avatarState: "happy")
        var plain = StreamRelay(id: "a", sessionId: "s")
        plain.userText = "Look what my cat did"
        #expect(plain.feeling(of: laugh) == .laughing)
        var said = StreamRelay(id: "b", sessionId: "s")
        said.userText = "I want to kill myself"
        said.crisisCard = false   // the card's switch off: she is as calm
        #expect(said.feeling(of: laugh) == nil)
        #expect(said.feeling(of: StreamSentence(index: 0, text: CareReply.line, avatarState: "idle")) == nil)
        var late = StreamRelay(id: "c", sessionId: "s")
        late.userText = "Look what my cat did"
        late.rescreened(CareNotice(categories: [.selfHarm]))
        #expect(late.feeling(of: laugh) == nil)
    }
}
