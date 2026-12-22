import Foundation
import Testing
@testable import AmikaCore

// Her whole body from a tall raster pack (art/MANIFEST.md "Full body", alive-body step 2): the manifest's full_body
// and skirt group, breathing above the waist, the skirt's sway, and where the iPhone draws her. Every manifest here
// is made up; no art is read (D-009).
@Suite("Alive full body")
struct AliveFullBodyTests {
    static let json = """
    {"schema": "amika-alive/1", "target": "phone-full", "method": "layers",
     "canvas": {"width": 1080, "height": 2600}, "base": "base.png", "pivot": {"x": 0.5, "y": 0.97},
     "full_body": {"head_top_y": 150, "waist_y": 1100, "feet_y": 2530},
     "groups": [
       {"name": "body", "file": "body.png", "x": 0, "y": 0, "width": 1080, "height": 2600, "follow": 0},
       {"name": "skirt", "file": "skirt.png", "x": 300, "y": 1100, "width": 480, "height": 500, "follow": 0,
        "sway_deg": 3, "sway_pivot": {"x": 540, "y": 1100}},
       {"name": "hair_band_1", "file": "hair_band_1.png", "x": 250, "y": 600, "width": 580, "height": 300, "follow": 0.5},
       {"name": "head", "file": "head.png", "x": 300, "y": 150, "width": 480, "height": 520, "follow": 1}],
     "head": {"pivot": {"x": 540, "y": 640}, "max_turn_deg": 1.8},
     "layers": {"eyes": {"default": "open", "states": {"open": {"file": null},
                                                      "closed": {"file": "e.png", "x": 420, "y": 380, "width": 240, "height": 60}}},
                "mouth": {"default": "closed", "states": {"closed": {"file": null},
                                                         "a": {"file": "m.png", "x": 500, "y": 520, "width": 80, "height": 40}}}}}
    """

    static func manifest(_ edit: (inout [String: Any]) -> Void = { _ in }) throws -> AliveManifest {
        var object = try #require(try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
        edit(&object)
        return try AliveManifest.decode(try JSONSerialization.data(withJSONObject: object))
    }

    @Test func aFullBodyPackDecodesAndDrawsGrouped() throws {
        let m = try Self.manifest()
        #expect(m.isFullBody)
        #expect(m.fullBody == AliveManifest.FullBody(headTopY: 150, waistY: 1100, feetY: 2530))
        #expect(m.groupProblem == nil)
        #expect(m.drawnGroups?.map(\.name) == ["body", "skirt", "hair_band_1", "head"])
        let skirt = try #require(m.groups?.first { $0.name == "skirt" })
        #expect(skirt.swayDeg == 3 && skirt.swayPivot == AliveManifest.Point(x: 540, y: 1100))
    }

    @Test func herHeadMustHaveRoomAboveIt() throws {
        #expect(throws: AliveManifest.Problem.missing("full_body")) {
            try Self.manifest { m in m["full_body"] = ["head_top_y": 0, "waist_y": 1100, "feet_y": 2530] }
        }
        #expect(throws: AliveManifest.Problem.missing("full_body")) {
            try Self.manifest { m in m["full_body"] = ["head_top_y": 150, "waist_y": 2600, "feet_y": 2530] }
        }
    }

    @Test func aSkirtSwayingTooFarIsDrawnFlat() throws {
        let m = try Self.manifest { m in
            var groups = m["groups"] as! [[String: Any]]
            groups[1]["sway_deg"] = 20
            m["groups"] = groups
        }
        #expect(m.groupProblem == "group skirt sway_deg")
        #expect(m.drawnGroups == nil)
    }

    @Test func theSkirtSwaysWithHerWeightShiftsAndRestsStill() throws {
        let m = try Self.manifest()
        let skirt = try #require(m.groups?.first { $0.name == "skirt" })
        var frame = AliveDirector.still(.idle)
        #expect(m.placement(for: skirt, frame: frame).roll == 0)
        frame.body.skirtSwing = AliveManifest.fullSkirtSwing / 2
        let place = m.placement(for: skirt, frame: frame)
        #expect(abs(place.roll - 1.5) < 1e-9 && place.about == AliveManifest.Point(x: 540, y: 1100))
        #expect(place.dx == 0 && place.dy == 0)          // the waistband stays put; the hem swings
        frame.body.skirtSwing = -40
        #expect(abs(m.placement(for: skirt, frame: frame).roll + 3) < 1e-9)   // never past sway_deg
        // From the life layer: idle for a while, her weight shifts swing the skirt, within sway_deg.
        var director = AliveDirector(seed: 5, start: 0)
        let rolls = (0..<600).map { i -> Double in
            m.placement(for: skirt, frame: director.frame(at: Double(i) / 20, state: .idle,
                                                          conditions: AliveConditions(hour: 14))).roll
        }
        #expect(rolls.contains { abs($0) > 0.05 })
        #expect(rolls.allSatisfy { abs($0) <= 3 + 1e-9 })
    }

    @Test func reduceMotionKeepsTheSkirtStill() throws {
        let m = try Self.manifest()
        let skirt = try #require(m.groups?.first { $0.name == "skirt" })
        var director = AliveDirector(seed: 5, start: 0)
        for i in 0..<400 {
            let f = director.frame(at: Double(i) / 20, state: .idle, conditions: AliveConditions(reduceMotion: true, hour: 14))
            #expect(m.placement(for: skirt, frame: f).roll == 0)
        }
    }

    @Test func breathStretchesHerAboveTheWaistAndLiftsHerHead() throws {
        let m = try Self.manifest()
        var frame = AliveDirector.still(.idle)
        frame.scale = 1.03
        let stretch = m.torsoStretch(frame)
        #expect(abs(stretch - 1.0075) < 1e-9)
        let rise = m.neckRise(scale: frame.scale)
        #expect(rise.dx == 0 && abs(rise.dy - (640 - 1100) * 0.0075) < 1e-9)   // up by the stretch above the waist
        let head = try #require(m.groups?.first { $0.name == "head" })
        #expect(m.placement(for: head, frame: frame).dy < 0)
        // Every other group is placed as before: the skirt hangs below the waist and does not breathe.
        let skirt = try #require(m.groups?.first { $0.name == "skirt" })
        #expect(m.placement(for: skirt, frame: frame).dy == 0)
    }

    @Test func aBustPackIsPlacedAsBefore() throws {
        let m = try Self.manifest { m in
            m["full_body"] = nil
            m["target"] = "phone"
            var groups = (m["groups"] as! [[String: Any]]).filter { $0["name"] as? String != "skirt" }
            groups[0]["height"] = 2600
            m["groups"] = groups
        }
        #expect(!m.isFullBody)
        var frame = AliveDirector.still(.happy)
        frame.scale = 1.02
        frame.headRoll = 1
        #expect(m.torsoStretch(frame) == 1)
        for group in m.groups ?? [] {
            #expect(m.placement(for: group, frame: frame) == m.placement(follow: group.follow, frame: frame))
        }
    }

    /// Every iPhone screen (points, portrait): the window, then her square from PhoneHomeLayout.
    static let phones: [(Double, Double)] = [(375, 667), (375, 812), (390, 844), (393, 852), (402, 874), (414, 896),
                                             (428, 926), (430, 932), (440, 956), (320, 568)]

    @Test(arguments: [false, true])
    func herWholeBodyIsOnScreenAtEveryIPhoneSize(largeText: Bool) throws {
        let m = try Self.manifest()
        let fb = try #require(m.fullBody)
        for canvas in [(1080.0, 2600.0), (1080.0, 1500.0), (1080.0, 1200.0)] {
            for (w, h) in Self.phones {
                let stage = PhoneHomeLayout.stage(windowWidth: w, windowHeight: h, accessibilityText: largeText)
                let f = PhoneHomeLayout.fullBodyFrame(canvasWidth: canvas.0, canvasHeight: canvas.1, face: stage.face,
                                                      windowWidth: w)
                // Inside her square and inside the screen's width (the square may be wider than the window).
                #expect(f.y >= 0 && f.height <= stage.face + 1e-9)
                let left = (w - stage.face) / 2 + f.x
                #expect(left >= AmikaSpacing.phonePadding - 1e-6 && left + f.width <= w - AmikaSpacing.phonePadding + 1e-6)
                #expect(abs(f.width / f.height - canvas.0 / canvas.1) < 1e-9)   // never squashed
                // Her head (the top of her hair) is drawn below the square's top: never clipped.
                #expect(f.y + fb.headTopY / canvas.1 * f.height > 0)
            }
        }
    }
}
