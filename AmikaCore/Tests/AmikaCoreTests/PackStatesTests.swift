import Foundation
import Testing
@testable import AmikaCore

// Steal sweep #18: the fixed list of states a pack fills. Made-up manifests only (D-009: no real art).
@Suite("Pack states: every pack is checked against one list")
struct PackStatesTests {
    private func manifest(eyes: [String], mouth: [String], clips: [String] = []) throws -> AliveManifest {
        func states(_ names: [String]) -> String { names.map { "\"\($0)\": {}" }.joined(separator: ",") }
        let clipJSON = clips.map {
            #"{"name":"\#($0)","frames":[],"canvas":{"width":10,"height":10},"neck_track":[]}"#
        }.joined(separator: ",")
        let json = #"{"schema":"amika-alive/1","canvas":{"width":10,"height":10},"base":"made-up.png","#
            + #""layers":{"eyes":{"states":{\#(states(eyes))}},"mouth":{"states":{\#(states(mouth))}}},"#
            + #""clips":[\#(clipJSON)]}"#
        return try JSONDecoder().decode(AliveManifest.self, from: Data(json.utf8))
    }

    @Test func theSmallestPackIsMissingAllButItsBlink() throws {
        let m = try manifest(eyes: ["closed"], mouth: ["a"])
        let missing = PackState.missing(in: [m])
        #expect(!missing.contains(.blink))
        #expect(missing.contains(.talk))   // one vowel is not the five
        #expect(missing.contains(.walk) && missing.contains(.body))
        #expect(PackState.missingLine(missing)?.hasSuffix("She draws those herself.") == true)
    }

    @Test func aFullPackMissesOnlyWhatItLacks() throws {
        let m = try manifest(eyes: ["closed", "happyClosed", "surprised"], mouth: ["a", "i", "u", "e", "o", "smile", "frown"],
                             clips: ["walk", "wave", "chin"])
        #expect(PackState.missing(in: [m]) == [.body])
        #expect(PackState.missingLine([.body]) == "This pack has no body. She draws that herself.")
        #expect(PackState.missingLine([]) == nil)
    }

    @Test func aStateCountsIfAnyKeptTargetFillsIt() throws {
        let face = try manifest(eyes: ["closed"], mouth: ["a", "smile"])
        let other = try manifest(eyes: ["closed"], mouth: ["a"], clips: ["walk"])
        let missing = PackState.missing(in: [face, other])
        #expect(!missing.contains(.smile) && !missing.contains(.walk))
        #expect(PackState.missing(in: []) == PackState.allCases)
    }

    @Test func theCardNamesEveryState() {
        for state in PackState.allCases { #expect(PackState.cardLine.contains(state.title)) }
        #expect(PackState.list([.walk, .wave, .smile], joiner: "or") == "walk, wave, or smile")
    }
}
