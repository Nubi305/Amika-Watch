// Runs on the macOS CI runner, hosted in the iPhone app (project.yml AmikaPhoneTests); not compiled on Linux.
import SwiftUI
import UIKit
import XCTest
import AmikaCore
@testable import Amika

/// docs/briefs/one-look.md step 4: every surface twice, with a made-up art pack and with nothing imported. The pack is
/// Shared/HerLookTestPack.swift's green block head, never her picture (D-009). With it each surface shows the pack;
/// without it each shows only the glow, whose every pixel is a shade of one colour, so it can hold no face.
///
/// The surfaces that live in other processes (widgets, the Live Activity, the complication, the Watch) are drawn here by
/// the view they use, for their HerSurface: a simulator build is unsigned, so it has no App Group and a widget there
/// could not see the pack. The frames are printed in the Compile log (one sheet per look, "fullres-onelook-surfaces-<look>").
@MainActor
final class OneLookSurfacesTests: XCTestCase {
    private var folder: URL!
    /// The app's own crash shield, put back after a test that stands in for Safe Mode.
    private var shield: ArtPackShield?

    /// A folder of these tests' own: they never write over or delete a pack that is on this device or simulator.
    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("OneLookSurfaces-\(UUID().uuidString)", isDirectory: true)
        ArtPackFiles.testRoot = folder
        shield = AliveArtLibrary.shield
        AliveArtLibrary.shared.reload()
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
        ArtPackFiles.testRoot = nil
        AliveArtLibrary.shield = shield
        AliveArtLibrary.shared.reload()
    }

    private func importPack(_ kind: String) {
        ArtPackFiles.deleteAll()
        let target = AliveArt.targets.first ?? AliveManifest.phoneTarget
        if kind == "bust" { HerLookTestPack.install(HerLookTestPack.files(target: target), target: target) }
        if kind == "body" { HerLookTestPack.install(HerLookTestPack.bodyFiles(target: target), target: target) }
        AliveArtLibrary.shared.reload()
    }

    private func picture(_ view: some View) throws -> CGImage {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        return try XCTUnwrap(renderer.cgImage, "the surface was not drawn")
    }

    /// Every surface's picture of her. A notification with no pack carries no picture at all.
    private func surfaces() throws -> [(HerSurface, String, CGImage?)] {
        let renderer = FloatRenderer(seed: 1, start: Date(timeIntervalSinceReferenceDate: 0))
        let float = renderer.image(at: Date(timeIntervalSinceReferenceDate: 0), state: .idle, conditions: FloatConditions(hour: 14))
        let notification = PhoneHerPicture.copyForNotification()
        defer { if let notification { try? FileManager.default.removeItem(at: notification) } }
        return [
            (.home, "home", try picture(HerLookStage(surface: .home, state: .idle, size: 300))),
            (.welcome, "welcome", try picture(HerLookStage(surface: .welcome, state: .happy, size: 200))),
            (.floatWindow, "float", try XCTUnwrap(float)),
            (.notification, "notification", notification.flatMap { UIImage(contentsOfFile: $0.path)?.cgImage }),
            (.widget, "widget-medium", try picture(AmikaStill(state: .idle, size: 110, surface: .widget))),
            (.widget, "widget-lock-screen", try picture(AmikaStill(state: .idle, size: 44, surface: .widget))),
            (.liveActivity, "live-activity-lock-screen", try picture(AmikaStill(state: .talking, size: 56, surface: .liveActivity))),
            (.liveActivity, "live-activity-island", try picture(AmikaStill(state: .talking, size: 24, surface: .liveActivity))),
            (.watch, "watch-view", try picture(AmikaAvatar(state: .idle, size: 120, surface: .watch))),
            (.complication, "complication-view", try picture(AmikaStill(state: .idle, size: 46, surface: .complication))),
            (.mac, "mac-view", try picture(AmikaAvatar(state: .idle, size: 200, surface: .mac))),
        ]
    }

    /// Every surface's picture on one named sheet: the Compile log keeps 30 pictures, fewer than the surfaces three times.
    private func show(_ tiles: [(name: String, image: CGImage)], look: String) {
        let side = 280.0, label = 28.0, columns = 4
        let rows = (tiles.count + columns - 1) / columns
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let size = CGSize(width: side * Double(columns), height: (side + label) * Double(rows))
        let sheet = UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            // Smoothing an enlarged small picture left blue specks on the glow (Compile 50973147304): whole pixels instead.
            context.cgContext.interpolationQuality = .none
            for (k, tile) in tiles.enumerated() {
                let corner = CGPoint(x: Double(k % columns) * side, y: Double(k / columns) * (side + label))
                (tile.name as NSString).draw(at: CGPoint(x: corner.x + 6, y: corner.y + 4),
                                             withAttributes: [.font: UIFont.systemFont(ofSize: 17), .foregroundColor: UIColor.black])
                let w = Double(tile.image.width), h = Double(tile.image.height), k = (side - 8) / max(w, h)
                UIImage(cgImage: tile.image).draw(in: CGRect(x: corner.x + (side - w * k) / 2, y: corner.y + label + (side - h * k) / 2,
                                                             width: w * k, height: h * k))
            }
        }
        let shot = XCTAttachment(image: sheet)
        shot.name = "fullres-onelook-surfaces-\(look)"
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testWithAPackEverySurfaceShowsThePack() throws {
        for kind in ["bust", "body"] {
            importPack(kind)
            let drawn = try surfaces()
            show(drawn.compactMap { d in d.2.map { (d.1, $0) } }, look: kind)
            for (surface, name, image) in drawn {
                XCTAssertEqual(HerLookSource.now(on: surface).look, .artPack, "\(name) \(kind)")
                let image = try XCTUnwrap(image, "\(name) \(kind): no picture")
                let green = try Pixels(image).share { $0.1 > 150 && $0.0 < 60 && $0.2 < 60 }
                print("MEASURE ONE-LOOK \(name) \(kind) \(image.width)x\(image.height) pack's head \(String(format: "%.3f", green))")
                XCTAssertGreaterThan(green, surface == .floatWindow ? 0.01 : 0.03, "\(name) does not show the \(kind) pack")
            }
        }
    }

    func testWithNothingImportedNoSurfaceShowsACharacter() throws {
        importPack("none")
        let drawn = try surfaces()
        show(drawn.compactMap { d in d.2.map { (d.1, $0) } }, look: "none")
        for (surface, name, image) in drawn {
            XCTAssertEqual(HerLookSource.now(on: surface).look, .placeholder, name)
            guard let image else {
                XCTAssertEqual(surface, .notification, "\(name): no picture")
                continue
            }
            guard surface != .floatWindow else { continue }  // the window has its own backdrop: looked at, not measured
            let pixels = try Pixels(image)
            XCTAssertGreaterThan(pixels.share { $0.3 > 100 }, 0.05, "\(name): the glow is not there")
            // The glow is one colour at every strength, brightest in the middle, the same left and right.
            XCTAssertLessThan(pixels.offColour(255, 111, 174), 0.002, "\(name): something but her colour is drawn")
            XCTAssertLessThan(pixels.mirrorDifference(), 0.01, "\(name): the glow has a shape")
        }
    }

    private func share(_ colour: (Int, Int, Int), _ view: some View) throws -> Double {
        try Pixels(picture(view)).share {
            $0.3 > 200 && abs($0.0 - colour.0) < 40 && abs($0.1 - colour.1) < 40 && abs($0.2 - colour.2) < 40
        }
    }

    private static let green = (0, 200, 0)

    /// A widget's, Live Activity's or complication's process lives on while the app replaces her pack, and nobody
    /// there reloads anything (review-68, MUST 3): the next drawing shows the new pack, at each size, and no pack
    /// shows the glow. The Watch's app shows it once its receiver reloaded the library.
    func testAfterAPackIsReplacedNoProcessDrawsTheOldOne() throws {
        let target = try XCTUnwrap(AliveArt.targets.first)
        let stills: [(HerSurface, CGFloat)] = [(.widget, 110), (.widget, 44), (.liveActivity, 56), (.liveActivity, 24), (.complication, 46)]
        importPack("bust")
        for (surface, size) in stills {
            XCTAssertGreaterThan(try share(Self.green, AmikaStill(state: .idle, size: size, surface: surface)), 0.03, "\(surface) \(size)")
        }
        XCTAssertGreaterThan(try share(Self.green, AmikaAvatar(state: .idle, size: 120, surface: .watch)), 0.03)

        HerLookTestPack.install(HerLookTestPack.files(target: target, colour: HerLookTestPack.violet), target: target)  // and no reload
        for (surface, size) in stills {
            let still = AmikaStill(state: .idle, size: size, surface: surface)
            let old = try share(Self.green, still), new = try share(HerLookTestPack.violet, still)
            print("MEASURE ONE-LOOK replaced \(surface) \(Int(size)) old \(String(format: "%.3f", old)) new \(String(format: "%.3f", new))")
            XCTAssertLessThan(old, 0.001, "\(surface) \(size) still draws the pack before")
            XCTAssertGreaterThan(new, 0.03, "\(surface) \(size) does not draw the new pack")
        }
        AliveArtLibrary.shared.reload()  // what the Watch's receiver and the iPhone's import do
        let watch = AmikaAvatar(state: .idle, size: 120, surface: .watch)
        XCTAssertLessThan(try share(Self.green, watch), 0.001)
        XCTAssertGreaterThan(try share(HerLookTestPack.violet, watch), 0.03)

        ArtPackFiles.deleteAll()  // removed, and no reload
        for (surface, size) in stills {
            XCTAssertLessThan(try share(HerLookTestPack.violet, AmikaStill(state: .idle, size: size, surface: surface)), 0.001, "\(surface) \(size)")
        }
    }

    /// Her window over other apps holds a still frame until something changes: another pack is a change.
    func testHerFloatingWindowRedrawsForAnotherPack() throws {
        importPack("bust")
        let renderer = FloatRenderer(seed: 1, start: Date(timeIntervalSinceReferenceDate: 0))
        let now = Date(timeIntervalSinceReferenceDate: 0)
        XCTAssertNotNil(renderer.image(at: now, state: .idle, conditions: FloatConditions(hour: 14)))
        importPack("none")
        XCTAssertNotNil(renderer.image(at: now, state: .idle, conditions: FloatConditions(hour: 14)), "she keeps the look that is gone")
    }

    /// An app update with the pack kept, or another pack, asks the widgets to draw again once; nothing new does not.
    func testANewBuildOrPackIsNoticedOnceAtLaunch() throws {
        let name = "OneLookSurfaces", defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        importPack("bust")
        XCTAssertTrue(HerLookStamp.changedSinceLastLaunch(defaults))
        HerLookStamp.keep(defaults)
        XCTAssertFalse(HerLookStamp.changedSinceLastLaunch(defaults))
        importPack("none")
        XCTAssertTrue(HerLookStamp.changedSinceLastLaunch(defaults))
    }

    /// Publishing her state asks for the pack's stamp each time: from memory, never the disk, and always the pack that is
    /// kept now.
    func testPublishingReadsNoPackRecordAndEachChangeIsKnownAtOnce() throws {
        let model = try XCTUnwrap(PhoneIntentDoor.model)
        for kind in ["bust", "body"] {
            importPack(kind)
            XCTAssertNotNil(ArtPackFiles.kept.version, kind)
            XCTAssertEqual(ArtPackFiles.kept.version, ArtPackFiles.store?.installed()?.version, kind)
        }
        let before = ArtPackFiles.kept.reads
        for _ in 0..<100 { model.publishPet() }
        XCTAssertEqual(ArtPackFiles.kept.reads, before, "a publish read pack.json")
        ArtPackFiles.deleteAll()
        XCTAssertTrue(ArtPackFiles.kept.isKnown)
        XCTAssertNil(ArtPackFiles.kept.version)
        ArtPackFiles.testRoot = folder  // set again: another folder may hold another pack
        XCTAssertFalse(ArtPackFiles.kept.isKnown)
    }

    /// Safe Mode (review-68, MUST 2): one small still of her pack, inside the guard's marker, the same at every state;
    /// with the pack's own guard tripped, the glow, which says why and never "not imported".
    func testInSafeModeOneStillPictureOfHerShows() throws {
        var marks: [String] = []
        func safeMode(still: Bool) -> ArtPackShield {
            ArtPackShield(allows: { false }, begin: { marks.append("begin") }, end: { marks.append("end") }, still: { still })
        }
        importPack("body")
        AliveArtLibrary.shield = safeMode(still: true)
        AliveArtLibrary.shared.reload()
        XCTAssertEqual(marks, ["begin", "end"], "read outside the guard's marker")
        XCTAssertTrue(HerLookSource.stillOnly)
        XCTAssertEqual(HerLookSource.now(on: .home).look, .artPack)
        let resting = try XCTUnwrap(HerLookSource.now(on: .home).square?.resting?.cgImage)
        print("MEASURE ONE-LOOK safe mode still \(resting.width)x\(resting.height)")
        XCTAssertLessThanOrEqual(max(resting.width, resting.height), 1024)
        XCTAssertGreaterThan(try share(Self.green, AliveBodyView(state: .happy, height: 240)), 0.03)
        XCTAssertGreaterThan(try share(Self.green, HerLookStage(surface: .home, state: .talking, size: 300)), 0.03)
        // A pack with only her bust, in head and body pieces: its base alone, at Home's size.
        importPack("bust")
        XCTAssertTrue(HerLookSource.stillOnly)
        XCTAssertGreaterThan(try share(Self.green, HerLookStage(surface: .home, state: .idle, size: 300)), 0.25)
        importPack("body")
        marks = ["begin", "end"]
        // The window over other apps: one frame, then no new one, however long it runs.
        let float = FloatRenderer(seed: 1, start: Date(timeIntervalSinceReferenceDate: 0))
        XCTAssertNotNil(float.image(at: Date(timeIntervalSinceReferenceDate: 0), state: .idle, conditions: FloatConditions(hour: 14)))
        for second in [1.0, 7, 60, 300] {
            XCTAssertNil(float.image(at: Date(timeIntervalSinceReferenceDate: second), state: .idle, conditions: FloatConditions(hour: 14)), "she moved at \(second) s")
        }

        AliveArtLibrary.shield = safeMode(still: false)
        AliveArtLibrary.shared.reload()
        XCTAssertEqual(marks, ["begin", "end"], "a pack its own guard set aside was read")
        XCTAssertEqual(HerLookSource.now(on: .home).look, .placeholder)
        XCTAssertEqual(HerLookSource.placeholderWords, HerLookText.resting)
    }

    /// A kept pack whose base picture is cut short or gone says it is damaged and offers the import (SHOULD 4).
    func testADamagedPackSaysSoAndOffersTheImport() throws {
        importPack("bust")
        let target = try XCTUnwrap(AliveArt.targets.first)
        let base = try XCTUnwrap(ArtPackFiles.store?.fileURL(target: target, name: "base.png"))
        let whole = try Data(contentsOf: base)
        for damaged in [Data(whole.prefix(whole.count / 2)), Data(count: whole.count), nil] {
            try? FileManager.default.removeItem(at: base)
            if let damaged { try damaged.write(to: base) }
            AliveArtLibrary.shared.reload()
            XCTAssertTrue(AliveArtLibrary.shared.damaged)
            XCTAssertEqual(HerLookSource.now(on: .home).look, .placeholder)
            XCTAssertEqual(HerLookSource.placeholderWords, HerLookText.damaged)
            XCTAssertEqual(HerLookSource.settingsLine, "Damaged, import it again")
            XCTAssertTrue(BringHerLookIn.offered)
        }
        try whole.write(to: base)
        AliveArtLibrary.shared.recheck()  // the app came to the front and the file can be read
        XCTAssertFalse(AliveArtLibrary.shared.damaged)
        XCTAssertEqual(HerLookSource.now(on: .home).look, .artPack)
    }

    /// In a care episode a still on the Lock Screen is never the happy picture (SHOULD 6).
    func testInCareAStillIsCalm() throws {
        importPack("bust")
        let closedHappily = (255, 128, 0), open = (0, 0, 255)
        let happy = AmikaStill(state: .happy, size: 110, surface: .widget)
        let care = AmikaStill(state: .happy, size: 110, surface: .widget, care: true)
        print("MEASURE ONE-LOOK care: happy eyes \(try share(closedHappily, happy)) without, \(try share(closedHappily, care)) in care")
        XCTAssertLessThan(try share(closedHappily, care), 0.001)
        XCTAssertGreaterThan(try share(open, care), 0.004)
    }

    /// A widget's process has about 30 MB. A pack's base as large as a phone-full one, shown in the largest place a
    /// widget has for her, must be decoded at that size: whole it is 1024 x 2048 x 4 = 8 MB.
    func testAStillDecodesALargePackAtTheSizeShown() throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let base = UIGraphicsImageRenderer(size: CGSize(width: 1024, height: 2048), format: format).pngData { context in
            for row in 0..<128 {
                UIColor(hue: CGFloat(row) / 128, saturation: 1, brightness: 1, alpha: 1).setFill()
                context.fill(CGRect(x: 0, y: row * 16, width: 1024, height: 16))
            }
        }
        let target = try XCTUnwrap(AliveArt.targets.first)
        let manifest = #"""
        {"schema": "amika-alive/1", "target": "\#(target)", "canvas": {"width": 1024, "height": 2048}, "base": "base.png",
         "full_body": {"head_top_y": 40, "waist_y": 900, "feet_y": 2000},
         "layers": {"eyes": {"default": "open", "states": {"open": {"file": null}, "closed": {"file": null}}},
                    "mouth": {"default": "closed", "states": {"closed": {"file": null}, "a": {"file": null}}}}}
        """#
        ArtPackFiles.deleteAll()
        HerLookTestPack.install([("manifest.json", Data(manifest.utf8)), ("base.png", base)], target: target)
        let art = try XCTUnwrap(HerLookSource.now(on: .widget).square, "the large made-up pack was not taken")
        let share = try XCTUnwrap(art.decoded(for: 110 * 3).share, "decoded whole")
        let before = try XCTUnwrap(PhonePocket.footprintMB()).now
        let image = try picture(AmikaStill(state: .idle, size: 110, surface: .widget))
        let after = try XCTUnwrap(PhonePocket.footprintMB()).now
        print("MEASURE ONE-LOOK memory: a still from a 1024x2048 pack, share \(String(format: "%.2f", share)), decoded "
            + "\(String(format: "%.1f", 1024 * 2048 * 4 * share * share / 1_048_576)) MB, this process \(String(format: "%.1f", after - before)) MB more "
            + "(in the app on the simulator, not in the widget's own process)")
        XCTAssertGreaterThan(image.width, 0)
        XCTAssertLessThan(1024 * 2048 * 4 * share * share, 2_500_000, "more than 2.5 MB decoded for one still")
    }
}

/// An image's pixels as RGBA, not premultiplied.
private struct Pixels {
    let width: Int, height: Int
    private let bytes: [UInt8]

    init(_ image: CGImage) throws {
        let (w, h) = (image.width, image.height)
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let drawn = data.withUnsafeMutableBytes { raw -> Bool in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let context = CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                          space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        try XCTSkipUnless(drawn, "no bitmap context")
        (width, height, bytes) = (w, h, data)
    }

    private func at(_ i: Int) -> (Int, Int, Int, Int) {
        let a = Int(bytes[i * 4 + 3])
        guard a > 0 else { return (0, 0, 0, 0) }
        return (Int(bytes[i * 4]) * 255 / a, Int(bytes[i * 4 + 1]) * 255 / a, Int(bytes[i * 4 + 2]) * 255 / a, a)
    }

    func share(_ matches: ((Int, Int, Int, Int)) -> Bool) -> Double {
        var n = 0
        for i in 0..<(width * height) where matches(at(i)) { n += 1 }
        return Double(n) / Double(max(width * height, 1))
    }

    /// The share of the drawn pixels (alpha over 40, where rounding is small) that are not this colour.
    func offColour(_ r: Int, _ g: Int, _ b: Int) -> Double {
        share { $0.3 > 40 && (abs($0.0 - r) > 14 || abs($0.1 - g) > 14 || abs($0.2 - b) > 14) }
    }

    /// The mean difference in strength between the picture and its mirror image, 0 to 1.
    func mirrorDifference() -> Double {
        var sum = 0
        for y in 0..<height {
            for x in 0..<(width / 2) {
                sum += abs(Int(bytes[(y * width + x) * 4 + 3]) - Int(bytes[(y * width + width - 1 - x) * 4 + 3]))
            }
        }
        return Double(sum) / Double(max(width / 2 * height, 1)) / 255
    }
}
