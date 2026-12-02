import Foundation
import Testing
@testable import AmikaCore

// The grouped art format (art/MANIFEST.md "Groups", docs/briefs/motion.md): her head moves on her shoulders.
// Fixtures/alive/grouped_manifests.json is what art/alive.py wrote for every target from the synthetic test cartoon
// (four groups); no real art is in the repository (D-009).
enum GroupedFixture {
    static func all() throws -> [String: AliveManifest] {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/alive/grouped_manifests", withExtension: "json"))
        let raw = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        var out: [String: AliveManifest] = [:]
        for (target, value) in raw {
            out[target] = try AliveManifest.decode(JSONSerialization.data(withJSONObject: value))
        }
        return out
    }

    static func json(_ target: String = "watch-40") throws -> [String: Any] {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/alive/grouped_manifests", withExtension: "json"))
        let raw = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        return try #require(raw[target] as? [String: Any])
    }

    static func decode(_ json: [String: Any]) throws -> AliveManifest {
        try AliveManifest.decode(JSONSerialization.data(withJSONObject: json))
    }
}

@Suite("AliveManifest groups")
struct AliveGroupsTests {
    @Test func theToolsManifestsDecodeForEveryTarget() throws {
        let all = try GroupedFixture.all()
        #expect(Set(all.keys) == Set(AliveManifest.watchTargets.map(\.target) + [AliveManifest.phoneTarget]))
        for (target, manifest) in all {
            #expect(manifest.groupProblem == nil, "\(target)")
            #expect(manifest.drawnGroups?.map(\.name) == ["body", "back_hair", "head", "front_hair"], "\(target)")
            #expect(manifest.drawnGroups?.map(\.follow) == [0, 0.7, 1, 1.15])
            let head = try #require(manifest.head)
            #expect(head.pivot.y > manifest.canvas.height * 0.5 && head.pivot.y < manifest.canvas.height)
            #expect((head.jaw?.drop ?? 0) > 0)
        }
    }

    @Test func aManifestWithoutGroupsIsDrawnFlatAsBefore() throws {
        var json = try GroupedFixture.json()
        json["groups"] = nil
        json["head"] = nil
        let flat = try GroupedFixture.decode(json)
        #expect(flat.drawnGroups == nil && flat.groupProblem == nil)
        // The old sample of AliveTests (no groups) still decodes and gives the same patches.
        let old = try AliveManifest.decode(Data(AliveManifestTests.sample.utf8))
        #expect(old.drawnGroups == nil)
        #expect(old.drawnPatches(for: AliveDirector.still(.sleeping)).map(\.patch) == old.patches(for: AliveDirector.still(.sleeping)))
    }

    @Test func wrongGroupsFallBackToTheFlatPictureNotToTheDrawnFace() throws {
        func problem(_ change: (inout [String: Any]) -> Void) throws -> String? {
            var json = try GroupedFixture.json()
            change(&json)
            let manifest = try GroupedFixture.decode(json)   // still decodes: base and patches are drawn
            #expect(manifest.drawnGroups == nil)
            return manifest.groupProblem
        }
        func groups(_ json: [String: Any]) -> [[String: Any]] { json["groups"] as! [[String: Any]] }
        #expect(try problem { $0["head"] = nil } == "groups without head")
        #expect(try problem { $0["groups"] = Array(groups($0).reversed()) } != nil)
        #expect(try problem { $0["groups"] = Array(groups($0).dropFirst()) } == "body is not the canvas")
        #expect(try problem { $0["groups"] = groups($0).filter { $0["name"] as? String != "head" } } == "no head group")
        #expect(try problem { var g = groups($0); g[2]["y"] = -80; $0["groups"] = g } == "group head off the canvas")
        #expect(try problem { var g = groups($0); g[3]["follow"] = 3; $0["groups"] = g } == "group front_hair")
        #expect(try problem { var g = groups($0); g[1]["name"] = "tail"; $0["groups"] = g } != nil)
        #expect(try problem { $0["head"] = ["pivot": ["x": -5, "y": 100]] } == "head.pivot")
        var json = try GroupedFixture.json()
        json["groups"] = nil
        #expect(try GroupedFixture.decode(json).groupProblem == "head without groups")
    }

    @Test func aPlacementTurnsAboutTheNeckThenShifts() {
        let p = AliveManifest.Placement(roll: 90, about: .init(x: 100, y: 200), dx: 3, dy: -2)
        let q = p.apply(.init(x: 100, y: 100))   // straight above the neck; clockwise on screen (y down) goes right
        #expect(abs(q.x - 203) < 1e-9 && abs(q.y - 198) < 1e-9)
        let neck = p.apply(.init(x: 100, y: 200))
        #expect(abs(neck.x - 103) < 1e-9 && abs(neck.y - 198) < 1e-9)
    }

    @Test func piecesTakeTheirShareOfTheHeadsMovementAndTheBodyNone() throws {
        let manifest = try #require(try GroupedFixture.all()["watch-45"])
        var frame = AliveDirector.still(.idle)
        frame.headRoll = 4
        frame.headX = 1.5
        frame.headY = -0.5
        let side = manifest.canvas.width
        let body = manifest.placement(follow: 0, frame: frame)
        #expect(body.roll == 0 && body.dx == 0 && body.dy == 0)
        let head = manifest.headPlacement(frame)
        #expect(head.roll == 4 && abs(head.dx - 1.5 * side / 100) < 1e-9 && abs(head.dy + 0.5 * side / 100) < 1e-9)
        #expect(head.about == manifest.head?.pivot)
        let front = manifest.placement(follow: 1.15, frame: frame)
        let back = manifest.placement(follow: 0.7, frame: frame)
        #expect(front.roll > head.roll && back.roll < head.roll && back.roll > 0)
        // The body breathes about `pivot`; the neck's rise is added to everything on it.
        frame.scale = 1.03
        let rise = manifest.neckRise(scale: 1.03)
        #expect(rise.dy < 0 && rise.dy > -0.03 * manifest.canvas.height)
        #expect(abs(manifest.headPlacement(frame).dy - (head.dy + rise.dy)) < 1e-9)
        #expect(abs(manifest.placement(follow: 0.7, frame: frame).dy - (back.dy + rise.dy)) < 1e-9)
        #expect(manifest.placement(follow: 0, frame: frame).dy == 0)
    }

    @Test func theJawFollowsTheFrame() throws {
        let manifest = try #require(try GroupedFixture.all()["phone"])
        var frame = AliveDirector.still(.talking)
        frame.jaw = 0
        #expect(manifest.jawDrop(frame) == 0)
        frame.jaw = 1
        #expect(manifest.jawDrop(frame) == manifest.head?.jaw?.drop)
        frame.jaw = 7
        #expect(manifest.jawDrop(frame) == manifest.head?.jaw?.drop)
    }

    @Test func mouthShapesCrossFadeInTheDrawList() throws {
        let manifest = try AliveManifest.decode(Data(AliveManifestTests.sample.utf8))
        var frame = AliveDirector.still(.idle)
        frame.mouth = .o
        frame.mouthFrom = .a
        frame.mouthMix = 0.25
        var drawn = manifest.drawnPatches(for: frame).filter { $0.patch.file?.hasPrefix("mouth") == true }
        #expect(drawn.map(\.patch.file) == ["mouth_a.png", "mouth_o.png"] && drawn.map(\.opacity) == [1, 0.25])
        // Closing: the open shape thins over the base's closed mouth.
        frame.mouth = .closed
        drawn = manifest.drawnPatches(for: frame).filter { $0.patch.file?.hasPrefix("mouth") == true }
        #expect(drawn.map(\.patch.file) == ["mouth_a.png"] && drawn.map(\.opacity) == [0.75])
        // Opening from closed: the new shape fades in.
        frame.mouth = .a
        frame.mouthFrom = .closed
        drawn = manifest.drawnPatches(for: frame).filter { $0.patch.file?.hasPrefix("mouth") == true }
        #expect(drawn.map(\.opacity) == [0.25])
        // Settled, or two names for one picture (u falls back to o): one patch, whole.
        frame.mouth = .u
        frame.mouthFrom = .o
        drawn = manifest.drawnPatches(for: frame).filter { $0.patch.file?.hasPrefix("mouth") == true }
        #expect(drawn.map(\.patch.file) == ["mouth_o.png"])
        frame.mouthFrom = nil
        frame.mouthMix = 1
        #expect(manifest.drawnPatches(for: frame).map(\.patch) == manifest.patches(for: frame))
    }
}
