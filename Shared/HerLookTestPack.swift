// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
//
// UI tests only (Debug builds, and the Release probe on the simulator; never a device's Release build): a made-up art
// pack, drawn here from flat blocks, so the tests can show her surfaces with a pack imported (docs/briefs/one-look.md
// step 4). Never her picture (D-009): a green block with one flat colour per eye and mouth state, the colours of
// art/proofpack.py, which the UI tests read from screenshots (ArtProofCheck).
//
//   -AmikaUITestLookPack bust   the made-up bust is imported before the first screen
//   -AmikaUITestLookPack body   the same block head on a jointed body of blocks (AliveManifest.BodyRig), so her rig moves
//   -AmikaUITestLookPack painted  the block head on a body in ONE picture, with gestures in violet (what her own packs are)
//   -AmikaUITestLookPack none   nothing is imported, whatever an earlier test left
#if DEBUG || targetEnvironment(simulator)
import CoreGraphics
import Foundation
import ImageIO
import os
import AmikaCore

@MainActor
enum HerLookTestPack {
    static let argument = "-AmikaUITestLookPack"
    static let side = 300

    /// At launch, before anything reads the pack's folder.
    static func installIfAsked(_ arguments: [String] = ProcessInfo.processInfo.arguments) {
        guard let k = arguments.firstIndex(of: argument), k + 1 < arguments.count else { return }
        // A folder of its own: these tests never touch art a person imported on this device.
        ArtPackFiles.testRoot = ArtPackFiles.appRoot?.deletingLastPathComponent().appendingPathComponent("ArtPackUITest", isDirectory: true)
        ArtPackFiles.deleteAll()
        let target = AliveArt.targets.first ?? AliveManifest.phoneTarget
        switch arguments[k + 1] {
        case "bust": install(files(target: target), target: target)
        case "body": install(bodyFiles(target: target), target: target)
        case "painted": install(paintedFiles(), target: AliveManifest.phoneFullTarget)
        default: break
        }
    }

    static func install(_ files: [(String, Data)], target: String) {
        guard let store = ArtPackFiles.store else { return }
        let listed = files.map { ArtPackIndex.File(name: $0.0, sha256: AmikaSHA256.hex($0.1), bytes: $0.1.count) }
        let version = AmikaSHA256.hex(Data(listed.map(\.sha256).joined().utf8))
        do {
            for (file, data) in zip(listed, files.map(\.1)) {
                try store.stage(version: version, target: target, file: file, data: data)
            }
            try store.commit(version: version, targets: [target: ArtPackIndex.Target(method: "layers", files: listed)],
                             source: ArtPackImport.source)
        } catch {
            store.discardStaging()
            Logger(subsystem: Bundle.main.bundleIdentifier ?? "amikawatch", category: "her-look")
                .error("the made-up test pack was not installed: \(String(describing: error), privacy: .public)")
        }
    }

    private typealias Box = (x: Int, y: Int, w: Int, h: Int)
    private static let green = (0, 200, 0), shoulders = (0, 110, 60)
    /// Another made-up look (unit tests): the same head in violet, so a picture of the pack before is told apart.
    static let violet = (120, 0, 200)
    // The eyes lie inside AliveBlinkCheck.eyes; the head ends above AliveHeadCheck.shoulders.
    private static let head: Box = (36, 30, 228, 234), body: Box = (45, 252, 210, 48)
    private static let eyes: Box = (84, 150, 132, 36), mouth: Box = (102, 210, 96, 42)

    private static func moved(_ box: Box, by origin: Box) -> Box { (box.x + origin.x, box.y + origin.y, box.w, box.h) }

    private static func rect(_ box: Box) -> String {
        #""x": \#(box.x), "y": \#(box.y), "width": \#(box.w), "height": \#(box.h)"#
    }

    private static let left: Box = (6, 3, 42, 30), right: Box = (84, 3, 42, 30)

    /// Her face open-eyed and closed-mouthed, with its head, eye and mouth boxes on the canvas.
    private static func face(head: Box, eyes: Box, mouth: Box) -> [(Box, (Int, Int, Int))] {
        let open = (0, 0, 255), bar = (16, 16, 16)
        return [(head, green), (moved(left, by: eyes), open), (moved(right, by: eyes), open),
                (moved((12, 17, 72, 8), by: mouth), bar)]
    }

    /// The face's other states (`skin`: the head's colour around them): their pictures, and the manifest's "layers" with their places.
    private static func states(eyes: Box, mouth: Box, skin: (Int, Int, Int) = green) -> (files: [(String, Data)], layers: String) {
        func eyePatch(_ colour: (Int, Int, Int)) -> Data {
            png(eyes.w, eyes.h, [((0, 0, eyes.w, eyes.h), skin), (left, colour), (right, colour)])
        }
        func mouthPatch(_ shape: Box, _ colour: (Int, Int, Int)) -> Data {
            png(mouth.w, mouth.h, [((0, 0, mouth.w, mouth.h), skin), (shape, colour)])
        }
        func state(_ name: String, _ box: Box) -> String { #"{"file": "\#(name).png", \#(rect(box))}"# }
        let layers = #"""
        {"eyes": {"default": "open", "states": {"open": {"file": null}, "half": \#(state("eyes_half", eyes)),
          "closed": \#(state("eyes_closed", eyes)), "happy_closed": \#(state("eyes_happy_closed", eyes))}},
         "mouth": {"default": "closed", "states": {"closed": {"file": null}, "a": \#(state("mouth_a", mouth)),
          "o": \#(state("mouth_o", mouth)), "smile": \#(state("mouth_smile", mouth))}}}
        """#
        return ([("eyes_half.png", eyePatch((0, 255, 255))), ("eyes_closed.png", eyePatch((255, 255, 0))),
                 ("eyes_happy_closed.png", eyePatch((255, 128, 0))),
                 ("mouth_a.png", mouthPatch((10, 2, 76, 38), (255, 0, 255))),
                 ("mouth_o.png", mouthPatch((24, 2, 48, 38), (255, 0, 128))),
                 ("mouth_smile.png", mouthPatch((5, 23, 86, 17), (0, 128, 128)))], layers)
    }

    /// The bust: shoulders that stay and a head that turns on them.
    static func files(target: String, colour: (Int, Int, Int)? = nil) -> [(String, Data)] {
        var face = face(head: head, eyes: eyes, mouth: mouth)
        if let colour { face[0].1 = colour }
        let states = states(eyes: eyes, mouth: mouth, skin: colour ?? green)
        let onHead: [(Box, (Int, Int, Int))] = face.map { (moved($0.0, by: (-head.x, -head.y, 0, 0)), $0.1) }
        let whole = #""x": 0, "y": 0, "width": \#(side), "height": \#(side)"#
        let manifest = #"""
        {"schema": "amika-alive/1", "target": "\#(target)", "canvas": {"width": \#(side), "height": \#(side)},
         "base": "base.png", "pivot": {"x": 0.5, "y": 0.92}, "head": {"pivot": {"x": 150, "y": 258}},
         "groups": [{"name": "body", "file": "body.png", \#(whole), "follow": 0},
                    {"name": "head", "file": "head.png", \#(rect(head)), "follow": 1}],
         "layers": \#(states.layers)}
        """#
        return [("manifest.json", Data(manifest.utf8)),
                ("base.png", png(side, side, [(body, shoulders)] + face)),
                ("body.png", png(side, side, [(body, shoulders)])),
                ("head.png", png(head.w, head.h, onHead))] + states.files
    }

    /// The jointed body: her rest joints (BodyJoints.rest) at twice their size, one block per bone.
    static func bodyFiles(target: String) -> [(String, Data)] {
        let rest = BodyJoints.rest, k = 2.0, width = 480, height = 948
        func at(_ joint: String) -> (x: Double, y: Double) {
            let p = rest.point(joint) ?? rest.neck
            return (p.x * k, p.y * k)
        }
        /// The block from one joint to another, `pad` pixels wider all round, kept on the canvas.
        func block(_ joints: [String], pad: Double) -> Box {
            let points = joints.map(at)
            let x0 = max(0, (points.map(\.x).min() ?? 0) - pad), y0 = max(0, (points.map(\.y).min() ?? 0) - pad)
            let x1 = min(Double(width), (points.map(\.x).max() ?? 0) + pad), y1 = min(Double(height), (points.map(\.y).max() ?? 0) + pad)
            return (Int(x0), Int(y0), max(1, Int(x1 - x0)), max(1, Int(y1 - y0)))
        }
        let neck = at("neck")
        let head: Box = (Int(neck.x) - 78, max(0, Int(neck.y) - 160), 156, 160)
        let eyes: Box = (head.x + 12, head.y + 60, self.eyes.w, self.eyes.h), mouth: Box = (head.x + 30, head.y + 108, self.mouth.w, self.mouth.h)
        let limbs: [(String, Box)] = ["left", "right"].flatMap { side in
            [("thigh_\(side)", block(["hip_\(side)", "knee_\(side)"], pad: 16)),
             ("shin_\(side)", block(["knee_\(side)", "ankle_\(side)"], pad: 14)),
             ("upper_arm_\(side)", block(["shoulder_\(side)", "elbow_\(side)"], pad: 12)),
             ("forearm_\(side)", block(["elbow_\(side)", "wrist_\(side)"], pad: 12))]
        }
        let blocks = limbs + [("torso", block(["shoulder_left", "shoulder_right", "hip_left", "hip_right"], pad: 10))]
        let face = face(head: head, eyes: eyes, mouth: mouth), states = states(eyes: eyes, mouth: mouth)
        func part(_ name: String, _ box: Box) -> String {
            #"{"name": "\#(name)", "file": "part_\#(name).png", "bone": "\#(name)", \#(rect(box))}"#
        }
        let joints = AliveManifest.BodyRig.requiredJoints
            .map { #""\#($0)": {"x": \#(at($0).x), "y": \#(at($0).y)}"# }.joined(separator: ", ")
        let manifest = #"""
        {"schema": "amika-alive/1", "target": "\#(target)", "canvas": {"width": \#(width), "height": \#(height)},
         "base": "base.png",
         "full_body": {"head_top_y": \#(max(1, head.y)), "waist_y": \#(at("waist").y), "feet_y": \#(height - 8)},
         "body": {"joints": {\#(joints)},
                  "parts": [\#((blocks + [("head", head)]).map { part($0.0, $0.1) }.joined(separator: ",\n"))]},
         "layers": \#(states.layers)}
        """#
        let onHead: [(Box, (Int, Int, Int))] = face.map { (moved($0.0, by: (-head.x, -head.y, 0, 0)), $0.1) }
        return [("manifest.json", Data(manifest.utf8)),
                ("base.png", png(width, height, blocks.map { ($0.1, shoulders) } + face)),
                ("part_head.png", png(head.w, head.h, onHead))]
            + blocks.map { ("part_\($0.0).png", png($0.1.w, $0.1.h, [((0, 0, $0.1.w, $0.1.h), shoulders)])) }
            + states.files
    }

    /// Her whole body in one picture (`groups`), as a person's pack is: no part of the body can move, so what shows her
    /// alive is her head, her skirt, and her gestures: whole pictures of her with both arms up, in violet, which no
    /// other picture of this pack has. The gesture's neck is where her own head stands.
    /// `feelings`: with a mouth of its own for each of her seven feelings, one flat colour each (`feltColours`).
    static func paintedFiles(feelings: Bool = false) -> [(String, Data)] {
        let target = AliveManifest.phoneFullTarget, width = 300, height = 750
        let whole = #""x": 0, "y": 0, "width": \#(width), "height": \#(height)"#
        let head: Box = (72, 24, 156, 160), torso: Box = (100, 184, 100, 180), skirt: Box = (84, 340, 132, 150)
        let legs: [Box] = [(110, 480, 34, 250), (156, 480, 34, 250)]
        let resting: [Box] = [(72, 190, 26, 190), (202, 190, 26, 190)], raised: [Box] = [(20, 60, 48, 200), (232, 60, 48, 200)]
        let eyes: Box = (head.x + 12, head.y + 60, self.eyes.w, self.eyes.h), mouth: Box = (head.x + 30, head.y + 108, self.mouth.w, self.mouth.h)
        let face = face(head: head, eyes: eyes, mouth: mouth), plainStates = states(eyes: eyes, mouth: mouth)
        let states = feelings ? felt(plainStates, mouth: mouth) : plainStates
        let onHead: [(Box, (Int, Int, Int))] = face.map { (moved($0.0, by: (-head.x, -head.y, 0, 0)), $0.1) }
        let standing: [(Box, (Int, Int, Int))] = ([torso] + legs + resting).map { ($0, shoulders) }
        let joints = [("neck", 150, 184), ("waist", 150, 330), ("shoulder_left", 210, 196), ("elbow_left", 214, 290), ("wrist_left", 214, 370),
                      ("shoulder_right", 90, 196), ("elbow_right", 86, 290), ("wrist_right", 86, 370), ("hip_left", 172, 360),
                      ("knee_left", 172, 540), ("ankle_left", 172, 715), ("hip_right", 128, 360), ("knee_right", 128, 540), ("ankle_right", 128, 715)]
            .map { #""\#($0.0)": {"x": \#($0.1), "y": \#($0.2)}"# }.joined(separator: ", ")
        // Four seconds each, so a test that looks once a second sees it. A frame holds 6 ticks at most (BodyClip.problem:
        // with 48 the manifest was refused and no test of this pack ever saw her, Compile 51180570696), so each of the
        // two pictures is named eight times: 16 frames of 6 ticks at 24 a second.
        let frames = (0..<16).map { #"{"file": "gesture_\#($0 < 8 ? 1 : 2).png", "hold": 6}"# }.joined(separator: ", ")
        let necks = (0..<16).map { #"{"x": 150, "y": 184, "angle": \#($0 < 8 ? 0 : 2)}"# }.joined(separator: ", ")
        let clips = ["wave", "chest", "hair", "chin", "shrug", "hips", "clasped"].map {
            #"{"name": "\#($0)", "canvas": {"width": \#(width), "height": \#(height)}, "fade_in": 4, "fade_out": 4, "frames": [\#(frames)], "neck_track": [\#(necks)]}"#
        }.joined(separator: ",\n")
        let manifest = #"""
        {"schema": "amika-alive/1", "target": "\#(target)", "canvas": {"width": \#(width), "height": \#(height)},
         "base": "base.png", "pivot": {"x": 0.5, "y": 0.97},
         "full_body": {"head_top_y": \#(head.y), "waist_y": 340, "feet_y": 730},
         "groups": [{"name": "body", "file": "body.png", \#(whole), "follow": 0},
                    {"name": "skirt", "file": "skirt.png", \#(rect(skirt)), "follow": 0, "sway_deg": 3, "sway_pivot": {"x": 150, "y": 340}},
                    {"name": "head", "file": "head.png", \#(rect(head)), "follow": 1}],
         "head": {"pivot": {"x": 150, "y": 184}, "max_turn_deg": 1.8},
         "body": {"joints": {\#(joints)}, "parts": [{"name": "head", "file": "head.png", "bone": "head", \#(rect(head))}]},
         "clips": [\#(clips)],
         \#(feelings ? feltSets : "")
         "layers": \#(states.layers)}
        """#
        func gesture(_ lift: Int) -> Data {
            png(width, height, ([torso, skirt] + legs).map { ($0, shoulders) } + raised.map { (($0.x, $0.y - lift, $0.w, $0.h), violet) })
        }
        return [("manifest.json", Data(manifest.utf8)),
                ("base.png", png(width, height, standing + [(skirt, shoulders)] + face)),
                ("body.png", png(width, height, standing)),
                ("skirt.png", png(skirt.w, skirt.h, [((0, 0, skirt.w, skirt.h), shoulders)])),
                ("head.png", png(head.w, head.h, onHead)),
                ("gesture_1.png", gesture(0)), ("gesture_2.png", gesture(20))] + states.files
    }

    /// art/proofpack.py FEELING_COLOURS.
    static let feltColours: [(name: String, colour: (Int, Int, Int))] = [
        ("sad", (0, 0, 128)), ("laugh", (255, 128, 128)), ("tender", (255, 200, 0)), ("surprised", (255, 255, 255)),
        ("shy", (200, 120, 255)), ("thinking", (120, 120, 120)), ("cross", (120, 0, 0)),
    ]
    private static let feltSets = #""feelings": {"# + feltColours.map { #""\#($0.name)": {"mouth": "\#($0.name)"}"# }.joined(separator: ", ") + "},"

    /// The states with a mouth for each feeling put in after the closed one.
    private static func felt(_ plain: (files: [(String, Data)], layers: String), mouth: Box) -> (files: [(String, Data)], layers: String) {
        let closed = #""closed": {"file": null}, "#
        let added = feltColours.map { #""\#($0.name)": {"file": "mouth_\#($0.name).png", \#(rect(mouth))}, "# }.joined()
        let files = feltColours.map { felt in
            ("mouth_\(felt.name).png", png(mouth.w, mouth.h, [((0, 0, mouth.w, mouth.h), green), ((10, 2, 76, 38), felt.colour)]))
        }
        return (plain.files + files, plain.layers.replacingOccurrences(of: closed, with: closed + added))
    }

    /// Flat boxes (x and y from the top left) on a clear picture, as a PNG. CoreGraphics and ImageIO: every platform has them.
    private static func png(_ width: Int, _ height: Int, _ boxes: [(Box, (Int, Int, Int))]) -> Data {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return Data() }
        for (box, colour) in boxes {
            context.setFillColor(red: CGFloat(colour.0) / 255, green: CGFloat(colour.1) / 255, blue: CGFloat(colour.2) / 255, alpha: 1)
            context.fill(CGRect(x: box.x, y: height - box.y - box.h, width: box.w, height: box.h))
        }
        let out = NSMutableData()
        guard let image = context.makeImage(),
              let to = CGImageDestinationCreateWithData(out as CFMutableData, "public.png" as CFString, 1, nil) else { return Data() }
        CGImageDestinationAddImage(to, image, nil)
        return CGImageDestinationFinalize(to) ? out as Data : Data()
    }
}
#endif
