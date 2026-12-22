import Foundation
import Testing
@testable import AmikaCore

/// A clip that carries her whole figure (`"own_head": true`; her walk in art pack v9, a three-quarter view with her
/// head in profile): no live head, face or mouth over it. Made-up art only (BodyRigFramesTests. fixture plus a made-up
/// walk); no pack art (D-009).
@Suite struct OwnHeadClipTests {
    static func walkJSON(ownHead: Bool?) -> String {
        let flag = ownHead.map { ", \"own_head\": \($0)" } ?? ""
        return """
        {"name": "walk", "canvas": {"width": 600, "height": 1000}, "fade_in": 2, "fade_out": 2\(flag),
         "frames": [{"file": "w_1.png", "hold": 1}, {"file": "w_2.png", "hold": 1}, {"file": "w_3.png", "hold": 1},
                    {"file": "w_4.png", "hold": 1}, {"file": "w_5.png", "hold": 1}, {"file": "w_6.png", "hold": 1}],
         "neck_track": [{"x": 320, "y": 240, "angle": 0}, {"x": 322, "y": 241, "angle": 0}, {"x": 324, "y": 240, "angle": 0},
                        {"x": 322, "y": 241, "angle": 0}, {"x": 320, "y": 240, "angle": 0}, {"x": 318, "y": 241, "angle": 0}]}
        """
    }

    static func manifest(ownHead: Bool?) throws -> AliveManifest {
        var m = try BodyRigFramesTests.manifest()
        m.clips = (m.clips ?? []) + [try JSONDecoder().decode(AliveManifest.BodyClip.self, from: Data(walkJSON(ownHead: ownHead).utf8))]
        try m.validate()
        return m
    }

    @Test func ownHeadIsOptionalAndFalseWhenAbsent() throws {
        let decode = { (flag: Bool?) in
            try JSONDecoder().decode(AliveManifest.BodyClip.self, from: Data(Self.walkJSON(ownHead: flag).utf8))
        }
        #expect(try decode(nil).ownHead == false)
        #expect(try decode(false).ownHead == false)
        #expect(try decode(true).ownHead == true)
        // Written back only when set, so a pack without it reads the same as before.
        let plain = try JSONEncoder().encode(decode(nil))
        #expect(!String(decoding: plain, as: UTF8.self).contains("own_head"))
        let own = try decode(true)
        #expect(try JSONDecoder().decode(AliveManifest.BodyClip.self, from: JSONEncoder().encode(own)) == own)
    }

    @Test func aClipWithItsOwnHeadDrawsNoLiveHeadFaceOrMouth() throws {
        let m = try Self.manifest(ownHead: true)
        var f = AliveDirector.still(.talking)
        f.mouth = .a
        let idle = try #require(m.bodyDrawList(for: f))
        let idleHead = try #require(idle.first { $0.file == "head.png" })
        // Fully in (frame index 2): the clip frame is the top of the list; nothing of her head or face is drawn.
        f.body.clip = ClipNow(name: .walk, elapsed: 2.5 / 24)
        let list = try #require(m.bodyDrawList(for: f))
        #expect(list.last?.file == "w_3.png" && list.last?.opacity == 1)
        #expect(list.filter { $0.file == "head.png" }.allSatisfy { $0.opacity == 0 && $0.feather == 0 })
        #expect(!list.contains { $0.file.hasPrefix("mouth_") || $0.file.hasPrefix("eyes_") || $0.file == "blush.png" })
        #expect(list.dropLast().allSatisfy { $0.opacity == 0 })
        // Fading in (frame index 0, part way solid): her idle head and mouth stay where they were, whole, under the clip,
        // not moved to its neck point and not feathered.
        f.body.clip = ClipNow(name: .walk, elapsed: 0.5 / 24)
        let early = try #require(m.bodyDrawList(for: f))
        let clipAt = try #require(early.firstIndex { $0.file == "w_1.png" })
        #expect(early[clipAt].opacity > 0 && early[clipAt].opacity < 1 && clipAt == early.count - 1)
        let head = try #require(early.first { $0.file == "head.png" })
        #expect(head.transform == idleHead.transform && head.opacity == 1 && head.feather == 0)
        #expect(early[..<clipAt].contains { $0.file == "mouth_a.png" && $0.opacity > 0 })
        // The same clip without the flag: her live head and mouth ride on top, as every clip did before.
        let live = try Self.manifest(ownHead: nil)
        f.body.clip = ClipNow(name: .walk, elapsed: 2.5 / 24)
        let riding = try #require(live.bodyDrawList(for: f))
        let at = try #require(riding.firstIndex { $0.file == "w_3.png" })
        #expect(riding[(at + 1)...].contains { $0.file == "head.png" && $0.opacity == 1 })
        #expect(riding[(at + 1)...].contains { $0.file == "mouth_a.png" })
        // Over: the idle body as it is.
        f.body.clip = ClipNow(name: .walk, elapsed: 1)
        #expect(m.bodyDrawList(for: f) == idle)
    }
}
