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

    func testTheWholeFigureLeansAboutHerFeet() throws {
        var leaning = AliveDirector.still(.idle)
        // Not a calm still: figureLean is 0 for one (AliveNowTests, "a calm still never leans"), and this test left the
        // mark on, so Compile 51200615882 read a lean of 0.0.
        leaning.still = false
        leaning.swayDegrees = 4
        XCTAssertGreaterThan(abs(try whole().manifest.figureLean(leaning)), 0.9)
        XCTAssertGreaterThan(try share(Self.green, leaning, "leaning"), 0.05)
    }
}
