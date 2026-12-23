// Runs on the macOS CI runner, hosted in the iPhone app (project.yml AmikaPhoneTests); not compiled on Linux.
import SwiftUI
import UIKit
import XCTest
import AmikaCore
@testable import Amika

/// 2026-12-22: with her whole-body art in build 51 she stood like a picture. Here the app's own player draws a pack made
/// like theirs (HerLookTestPack.paintedFiles: a body in one picture, its gestures in violet) and the pixels say whether
/// a gesture and a feeling reach the screen. Made-up blocks only, never her picture (D-009).
@MainActor
final class AliveNowPicturesTests: XCTestCase {
    private var folder: URL!

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("AliveNow-\(UUID().uuidString)", isDirectory: true)
        ArtPackFiles.testRoot = folder
        HerLookTestPack.install(HerLookTestPack.paintedFiles(), target: AliveManifest.phoneFullTarget)
        AliveArtLibrary.shared.reload()
        AliveCue.feel(nil)
    }

    override func tearDown() async throws {
        AliveCue.feel(nil)
        try? FileManager.default.removeItem(at: folder)
        ArtPackFiles.testRoot = nil
        AliveArtLibrary.shared.reload()
    }

    private func whole() throws -> AliveArtSet {
        try XCTUnwrap(HerLookSource.now(on: .home).wholeBody, "the made-up whole body was not taken in")
    }

    /// The share of the picture within 40 of this colour.
    private func share(_ colour: (Int, Int, Int), _ frame: AliveFrame, _ name: String, square: Bool = false) throws -> Double {
        let renderer = ImageRenderer(content: AliveLayers(art: try whole(), frame: frame, size: 300, square: square))
        renderer.scale = 1
        let image = try XCTUnwrap(renderer.cgImage, "not drawn")
        let shot = XCTAttachment(image: UIImage(cgImage: image))
        shot.name = "alive-now-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
        let (w, h) = (image.width, image.height)
        var data = [UInt8](repeating: 0, count: w * h * 4)
        try data.withUnsafeMutableBytes { raw in
            let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
            let context = try XCTUnwrap(CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                                  space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        }
        var n = 0
        for i in stride(from: 0, to: data.count, by: 4) where data[i + 3] > 200 && abs(Int(data[i]) - colour.0) < 40
            && abs(Int(data[i + 1]) - colour.1) < 40 && abs(Int(data[i + 2]) - colour.2) < 40 { n += 1 }
        let found = Double(n) / Double(max(1, w * h))
        print("MEASURE ALIVE-NOW \(name) \(w)x\(h) \(colour) \(String(format: "%.4f", found))")
        return found
    }

    private static let green = (0, 200, 0), smiling = (255, 128, 0), open = (0, 0, 255)

    /// The player's own director, from the cue to the frame it draws, as AliveSpritePlayer asks for it.
    private func run(_ box: AliveDirectorBox, from start: Date, seconds: Double, state: PetState = .idle, care: Bool = false,
                     until done: (AliveFrame) -> Bool = { _ in false }) throws -> AliveFrame {
        let art = try whole()
        var frame = AliveDirector.still(state)
        for i in 0...Int(seconds * 20) {
            frame = box.frame(at: start.addingTimeInterval(Double(i) / 20), state: state, conditions: AliveConditions(hour: 14, care: care),
                              turnLimit: art.manifest.headTurnLimit, clips: art.manifest.playerClips(square: false))
            if done(frame) { break }
        }
        return frame
    }

    func testAGreetingWavesOnHerWholeBodyWithHerHeadOnIt() throws {
        let start = Date()
        let box = AliveDirectorBox()
        _ = try run(box, from: start, seconds: 0.2)
        AliveCue.gesture(.greeting, at: start.addingTimeInterval(0.25))
        let waving = try run(box, from: start.addingTimeInterval(0.3), seconds: 6) { ($0.body.clip?.elapsed ?? 0) > 1 }
        XCTAssertEqual(waving.body.clip?.name, .wave)
        XCTAssertLessThan(try share(HerLookTestPack.violet, AliveDirector.still(.idle), "standing"), 0.001)
        XCTAssertGreaterThan(try share(HerLookTestPack.violet, waving, "waving"), 0.05, "her wave never reached the picture")
        XCTAssertGreaterThan(try share(Self.green, waving, "waving-head"), 0.03, "her head is not on the wave")
        // Her head and shoulders in a small square play none.
        XCTAssertLessThan(try share(HerLookTestPack.violet, waving, "waving-square", square: true), 0.001)
    }

    /// With "Let her float" on, the float window's player also draws on Home, unseen: it must not empty the one clip
    /// cache under the gesture Home is playing, nor play its own.
    func testTheFloatWindowDrawnOnHomeLeavesHomesGestureAlone() throws {
        let start = Date()
        let box = AliveDirectorBox()
        _ = try run(box, from: start, seconds: 0.2)
        AliveCue.gesture(.greeting, at: start.addingTimeInterval(0.25))
        let waving = try run(box, from: start.addingTimeInterval(0.3), seconds: 6) { ($0.body.clip?.elapsed ?? 0) > 1 }
        XCTAssertGreaterThan(try share(HerLookTestPack.violet, waving, "home-waves"), 0.05)
        XCTAssertTrue(AliveClipCache.holdsFrames)
        let float = FloatRenderer(seed: 1, start: start)
        for i in 0..<5 {
            _ = float.image(at: start.addingTimeInterval(Double(i) / 5), state: .idle, conditions: FloatConditions(hour: 14), floating: false)
        }
        XCTAssertTrue(AliveClipCache.holdsFrames, "the unseen window emptied Home's clip")
        // Shut: her window up and no gesture playing, the frames of an ended one are let go.
        _ = float.image(at: start.addingTimeInterval(2), state: .idle, conditions: FloatConditions(hour: 14))
        XCTAssertFalse(AliveClipCache.holdsFrames)
    }

    func testWhatSheFeelsShowsAndNotInCare() throws {
        let start = Date()
        AliveCue.feel(nil, at: start)
        for care in [false, true] {
            let box = AliveDirectorBox()
            _ = try run(box, from: start, seconds: 0.2, care: care)
            AliveCue.feel(.happy, for: 3, at: start.addingTimeInterval(0.25))
            let felt = try run(box, from: start.addingTimeInterval(0.3), seconds: 1, care: care)
            let shown = try share(Self.smiling, felt, care ? "happy-in-care" : "happy")
            if care { XCTAssertLessThan(shown, 0.001, "a smile in care") } else { XCTAssertGreaterThan(shown, 0.005, "she said it happy and her face did not change") }
        }
    }

    /// A pack that draws her seven feelings: each shows its own on her, one the pack leaves out the nearest it has, and
    /// in care none.
    func testEachDrawnFeelingShowsItsOwn() throws {
        func install(_ files: [(String, Data)]) {
            HerLookTestPack.install(files, target: AliveManifest.phoneFullTarget)
            AliveArtLibrary.shared.reload()
        }
        func shown(_ feeling: Feeling, care: Bool = false) throws -> AliveFrame {
            let start = Date(), box = AliveDirectorBox()
            AliveCue.feel(nil, at: start)
            // Thinking is her state's, no sentence's.
            if feeling == .thinking { return try run(box, from: start, seconds: 1, state: .thinking, care: care) }
            _ = try run(box, from: start, seconds: 0.2, care: care)
            AliveCue.feel(feeling, for: 2, at: start.addingTimeInterval(0.25))
            return try run(box, from: start.addingTimeInterval(0.3), seconds: 1, care: care)
        }
        install(HerLookTestPack.paintedFiles(feelings: true))
        for feeling in AliveManifest.packFeelings {
            let frame = try shown(feeling)
            for (name, colour) in HerLookTestPack.feltColours {
                let found = try share(colour, frame, "\(feeling.packName)-\(name)")
                if name == feeling.packName {
                    XCTAssertGreaterThan(found, 0.005, "she feels \(name) and it is not on her")
                } else {
                    XCTAssertLessThan(found, 0.003, "\(name) on her as she feels \(feeling.packName)")
                }
            }
            if let own = HerLookTestPack.feltColours.first(where: { $0.name == feeling.packName }) {
                XCTAssertLessThan(try share(own.colour, try shown(feeling, care: true), "\(own.name)-in-care"), 0.003)
            }
        }
        install(HerLookTestPack.paintedFiles())   // a pack without them
        XCTAssertGreaterThan(try share(Self.smiling, try shown(.laughing), "laugh-older-pack"), 0.005)
        XCTAssertGreaterThan(try share(Self.open, try shown(.sad), "sad-older-pack"), 0.005, "a blank face")
    }

    func testTheWholeFigureLeansAboutHerFeet() throws {
        var leaning = AliveDirector.still(.idle)
        // Not a calm still: figureLean is 0 for one (AliveNowTests, "a calm still never leans"), and this test left the
        // mark on, so Compile 51200615882 read a lean of 0.0.
        leaning.still = false
        leaning.swayDegrees = 4
        XCTAssertGreaterThan(abs(try whole().manifest.figureLean(leaning)), 0.9)
        XCTAssertGreaterThan(try share(Self.green, leaning, "leaning"), 0.05)
    }

    // MARK: bent (HerBend, BodyBend.metal)

    /// What is drawn for `frame`, as bytes (RGBA, 300 wide), kept with the test.
    private func pixels(_ frame: AliveFrame, _ name: String) throws -> (width: Int, height: Int, data: [UInt8]) {
        let renderer = ImageRenderer(content: AliveLayers(art: try whole(), frame: frame, size: 300))
        renderer.scale = 1
        let image = try XCTUnwrap(renderer.cgImage, "not drawn")
        let shot = XCTAttachment(image: UIImage(cgImage: image))
        shot.name = "bend-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
        let (w, h) = (image.width, image.height)
        var data = [UInt8](repeating: 0, count: w * h * 4)
        try data.withUnsafeMutableBytes { raw in
            let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
            let context = try XCTUnwrap(CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                                  space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        }
        return (w, h, data)
    }

    /// The middle of every pixel of this colour.
    private func middle(_ colour: (Int, Int, Int), _ p: (width: Int, height: Int, data: [UInt8])) throws -> CGPoint {
        var (x, y, n) = (0.0, 0.0, 0.0)
        for i in 0..<(p.width * p.height) where p.data[i * 4 + 3] > 200 && abs(Int(p.data[i * 4]) - colour.0) < 40
            && abs(Int(p.data[i * 4 + 1]) - colour.1) < 40 && abs(Int(p.data[i * 4 + 2]) - colour.2) < 40 {
            x += Double(i % p.width); y += Double(i / p.width); n += 1
        }
        XCTAssertGreaterThan(n, 20, "colour \(colour) is not in the picture")
        return CGPoint(x: x / max(n, 1), y: y / max(n, 1))
    }

    private func bent(_ edit: (inout BodyBend.Pose) -> Void) -> AliveFrame {
        var frame = AliveDirector.still(.idle), pose = BodyBend.Pose()
        edit(&pose)
        frame.still = false
        frame.bend = pose
        return frame
    }

    /// The poses side by side in the log, as the other CI pictures (screens_from_log.py reads them): at rest, turned
    /// left and right, nodded, tilted, her weight moved, all at once. The painted test figure, never her art.
    private func printSheet(_ frames: [AliveFrame], _ art: AliveArtSet) {
        let renderer = ImageRenderer(content: HStack(spacing: 0) {
            ForEach(Array(frames.enumerated()), id: \.offset) { _, frame in AliveLayers(art: art, frame: frame, size: 300) }
        }.background(Color.white))
        renderer.scale = 0.5
        guard let jpeg = renderer.uiImage?.jpegData(compressionQuality: 0.6) else { return XCTFail("no sheet") }
        print("SCREENSHOT-BEGIN bend-sheet.png")
        print(jpeg.base64EncodedString(options: [.lineLength76Characters, .endLineWithLineFeed]))
        print("SCREENSHOT-END")
    }

    /// The shader is in the app and her finished figure goes through it: her eyes move with a turn as far as the field
    /// says, her feet not at all, a pose of zeros is the picture itself, and on a gesture her head turns too.
    func testHerHeadTurnsOnHerDrawing() throws {
        XCTAssertTrue(HerBend.isOn, "the app has no \(HerBend.shader): she would be drawn as before")
        let art = try whole()
        let measures = try XCTUnwrap(HerBend.measures(art), "she cannot be bent")
        let rest = try pixels(AliveDirector.still(.idle), "still")
        let zero = try pixels(bent { _ in }, "zero")
        XCTAssertEqual(rest.data.count, zero.data.count)
        let apart = zip(rest.data, zero.data).filter { abs(Int($0) - Int($1)) > 8 }.count
        print("MEASURE BEND identity_bytes_apart \(apart) of \(rest.data.count)")
        XCTAssertLessThan(Double(apart), 0.002 * Double(rest.data.count), "a bend of nothing changes the picture")
        let eyes = try middle(Self.open, rest)
        for turn in [-12.0, 12] {
            let shown = try pixels(bent { $0.turn = turn }, "turn\(Int(turn))")
            let now = try middle(Self.open, shown)
            var pose = BodyBend.Pose()
            pose.turn = turn
            let want = BodyBend.Field(measures: measures, pose: pose).drawn(VPoint(Double(eyes.x), Double(eyes.y)))
            print("MEASURE BEND turn \(turn) eyes \(eyes) -> \(now), the field's middle \(want)")
            XCTAssertEqual(Double(now.x), want.x, accuracy: 4)
            XCTAssertGreaterThan(abs(now.x - eyes.x), 5)
            // Below her shoulders not a pixel of a head turn.
            let from = Int(measures.shoulderY + 3) * rest.width * 4
            let low = zip(zero.data[from...], shown.data[from...]).filter { abs(Int($0) - Int($1)) > 8 }.count
            XCTAssertLessThan(low, 40, "her body moved with her head's turn")
        }
        var sheet: [AliveFrame] = [AliveDirector.still(.idle), bent { $0.turn = -12 }, bent { $0.turn = 12 }]
        for (name, frame) in [("nod", bent { $0.nod = 9 }), ("roll", bent { $0.roll = -5 }), ("hips", bent { $0.hipShift = 20; $0.lean = -8 }),
                              ("all", bent { $0.turn = 12; $0.nod = -9; $0.roll = 5; $0.hipShift = -20; $0.breath = 1; $0.hair = 10 })] {
            _ = try pixels(frame, name)
            sheet.append(frame)
        }
        printSheet(sheet, art)
        // Over a gesture: her live head on it turns as well.
        var waving = bent { $0.turn = 12 }
        waving.body.clip = ClipNow(name: .wave, elapsed: 1)
        XCTAssertGreaterThan(try middle(Self.open, pixels(waving, "turn-in-a-wave")).x, eyes.x + 5)
        XCTAssertGreaterThan(try share(HerLookTestPack.violet, waving, "bend-wave"), 0.05)
    }

    /// The player's own frames carry the bend, she looks round by herself, and in care her head stays with them.
    func testThePlayerBendsHer() throws {
        let art = try whole()
        let measures = try XCTUnwrap(HerBend.measures(art))
        let box = AliveDirectorBox(), start = Date()
        var most = 0.0, bends = 0
        for i in 0..<(60 * 20) {
            let frame = box.frame(at: start.addingTimeInterval(Double(i) / 60), state: .idle, conditions: AliveConditions(hour: 14),
                                  turnLimit: art.manifest.headTurnLimit, bends: measures)
            if let bend = frame.bend { bends += 1; most = max(most, abs(bend.turn)) }
        }
        XCTAssertEqual(bends, 60 * 20)
        XCTAssertGreaterThan(most, 5, "twenty idle seconds and she never looked round")
        // Shut: in care she faces them, and only breathes.
        var care = 0.0
        for i in 0..<120 {
            let frame = box.frame(at: start.addingTimeInterval(21 + Double(i) / 60), state: .idle, conditions: AliveConditions(care: true),
                                  bends: measures)
            if i > 60 { care = max(care, abs(frame.bend?.turn ?? 0)) }
        }
        XCTAssertEqual(care, 0)
    }

    /// One bent frame drawn and read back, on this Mac's simulator (a phone: not measured).
    func testWhatABentFrameCosts() throws {
        let art = try whole()
        func time(_ frame: AliveFrame) -> Double {
            var least = Double.infinity
            for _ in 0..<20 {
                let from = DispatchTime.now().uptimeNanoseconds
                let renderer = ImageRenderer(content: AliveLayers(art: art, frame: frame, size: 300))
                renderer.scale = 2
                XCTAssertNotNil(renderer.cgImage)
                least = min(least, Double(DispatchTime.now().uptimeNanoseconds - from) / 1e6)
            }
            return least
        }
        let plain = time(AliveDirector.still(.idle)), bent = time(bent { $0.turn = 9; $0.hipShift = 12 })
        print("MEASURE BEND frame_ms plain \(String(format: "%.2f", plain)) bent \(String(format: "%.2f", bent)) (picture made and read back, simulator; device: not measured)")
        XCTAssertLessThan(bent - plain, 16, "the bend alone costs a whole frame at 60 a second")
    }
}
