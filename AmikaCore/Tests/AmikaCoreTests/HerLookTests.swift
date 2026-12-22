import Foundation
import Testing
@testable import AmikaCore

@Suite("Her look: one choice for every surface") struct HerLookTests {
    @Test("her 3D model first where it can be drawn live, then her art pack, then the placeholder")
    func order() {
        for surface in HerSurface.allCases {
            let both = HerLook.pick(.init(model3D: true, artPack: true), on: surface)
            #expect(both == (surface.drawsLive3D ? .model3D : .artPack), "\(surface)")
            #expect(HerLook.pick(.init(model3D: false, artPack: true), on: surface) == .artPack, "\(surface)")
            #expect(HerLook.pick(.init(model3D: false, artPack: false), on: surface) == .placeholder, "\(surface)")
            let only3D = HerLook.pick(.init(model3D: true, artPack: false), on: surface)
            #expect(only3D == (surface.drawsLive3D ? .model3D : .placeholder), "\(surface)")
        }
        #expect(HerSurface.allCases.filter(\.drawsLive3D) == [.home, .welcome])
    }

    @Test("the line says which look, with a short pack version")
    func lines() {
        #expect(HerLook.model3D.line() == "3D model")
        #expect(HerLook.artPack.line(packVersion: "1a2b3c4d5e6f") == "Art pack 1a2b3c4d")
        #expect(HerLook.artPack.line() == "Art pack")
        #expect(HerLook.placeholder.line(packVersion: "1a2b") == "Not imported")
    }

    private func manifest(_ extra: String, width: Int, height: Int) throws -> AliveManifest {
        try AliveManifest.decode(Data(#"""
        {"schema": "amika-alive/1", "canvas": {"width": \#(width), "height": \#(height)}, "base": "base.png", \#(extra)
         "layers": {"eyes": {"states": {"closed": {"file": null}}}, "mouth": {"states": {"a": {"file": null}}}}}
        """#.utf8))
    }

    @Test("a bust shows whole; a whole body shows her head and shoulders in a small place")
    func headSquare() throws {
        #expect(try manifest("", width: 1024, height: 1024).headSquare == nil)
        let square = try manifest(#""full_body": {"head_top_y": 20, "waist_y": 330, "feet_y": 735},"#, width: 300, height: 750)
            .headSquare
        #expect(square == VRect(x: 0, y: 2, width: 300, height: 300))
        // A wide canvas: centred, inside it, her hair's top in view.
        let wide = try #require(try manifest(#""full_body": {"head_top_y": 40, "waist_y": 300, "feet_y": 735},"#,
                                             width: 900, height: 750).headSquare)
        #expect(abs(wide.width - 286) < 1e-9 && abs(wide.x - 307) < 1e-9)
        #expect(wide.y < 40 && wide.y >= 0)
    }

    @Test("Safe Mode's still is the base picture alone, small however large the pack is")
    func restingStill() throws {
        let body = try manifest(#""full_body": {"head_top_y": 40, "waist_y": 900, "feet_y": 2000},"#, width: 1024, height: 2048)
        let still = body.baseOnly
        #expect(still.base == body.base && still.canvas == body.canvas && still.headSquare == body.headSquare)
        #expect(still.layers.isEmpty && still.groups == nil && still.body == nil && still.clips == nil && still.sequences == nil)
        for (width, height) in [(300, 300), (1024, 1024), (1024, 2048), (4096, 4096), (8192, 1000)] {
            let share = try manifest("", width: width, height: height).stillShare()
            #expect(share > 0 && share <= 1 && Double(max(width, height)) * share <= 1024.5, "\(width)x\(height)")
        }
        #expect(try manifest("", width: 300, height: 300).stillShare() == 1)
    }

    @Test("the glow says why she is not here: not imported, resting or damaged, never one for another")
    func words() {
        #expect(HerLookText.resting == "Her art is resting while Amika recovers")
        for words in [HerLookText.resting, HerLookText.damaged, HerLookText.still(sharesAppGroup: true, damaged: true)] {
            #expect(!words.contains("not imported"))
        }
        #expect(HerLookText.still(sharesAppGroup: true) == "Her art pack is not imported yet")
        // Without the App Group it knows of no pack, damaged or not.
        #expect(HerLookText.still(sharesAppGroup: false, damaged: true) == HerLookText.still(sharesAppGroup: false))
    }

    @Test("in care every still is the calm one: no smile, no blush, whatever the state")
    func careStill() {
        let calm = AliveDirector.still(.idle, care: true)
        #expect(calm.mouth == .closed && calm.mouthOpen == 0 && !calm.blush && calm.eyes == AliveDirector.still(.idle).eyes)
        for state in PetState.allCases {
            #expect(AliveDirector.still(state, care: true) == calm, "\(state)")
            #expect(state.inCare != .happy, "\(state)")
        }
    }
}
