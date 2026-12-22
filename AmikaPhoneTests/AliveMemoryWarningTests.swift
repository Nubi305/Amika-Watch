// Runs on the macOS CI runner, hosted in the iPhone app (project.yml AmikaPhoneTests); not compiled on Linux.
import UIKit
import XCTest
import AmikaCore
@testable import Amika

/// The lead's review of step 5c: her decoded pack images (AliveImageCache) and the playing clip's frames
/// (AliveClipCache) both go on a memory warning, not only on a reload. Made-up images only: a plain square drawn here.
@MainActor
final class AliveMemoryWarningTests: XCTestCase {
    private var folder: URL!

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("alive-memory-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let square = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8)).image { context in
            UIColor.systemTeal.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        }
        for name in ["a.png", "f0.png", "f1.png"] {
            try XCTUnwrap(square.pngData()).write(to: folder.appendingPathComponent(name))
        }
        AliveImageCache.clear()
        AliveClipCache.clear()
    }

    override func tearDown() async throws {
        AliveImageCache.clear()
        AliveClipCache.clear()
        try? FileManager.default.removeItem(at: folder)
    }

    func testAMemoryWarningEmptiesBothCaches() throws {
        XCTAssertNotNil(AliveImageCache.image(at: folder.appendingPathComponent("a.png"), version: nil))
        let frames = [AliveManifest.BodyClip.Frame(file: "f0.png", hold: 1, front: "a.png"),
                      AliveManifest.BodyClip.Frame(file: "f1.png", hold: 1)]
        let images = try XCTUnwrap(AliveClipCache.frame(clip: "wave", index: 0, frames: frames, folder: folder))
        XCTAssertNotNil(images.front, "a frame's front is decoded and kept with it")
        XCTAssertEqual(AliveImageCache.count, 1)
        XCTAssertTrue(AliveClipCache.holdsFrames)

        NotificationCenter.default.post(name: UIApplication.didReceiveMemoryWarningNotification, object: nil)
        // The observer runs on the main queue: poll for it, bounded at 600 s (lint_test_waits).
        let started = Date()
        while (AliveImageCache.count > 0 || AliveClipCache.holdsFrames) && Date().timeIntervalSince(started) < 600 {
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
        XCTAssertEqual(AliveImageCache.count, 0)
        XCTAssertFalse(AliveClipCache.holdsFrames)

        // The next draw decodes what it needs again.
        XCTAssertNotNil(AliveImageCache.image(at: folder.appendingPathComponent("a.png"), version: nil))
        XCTAssertEqual(AliveImageCache.count, 1)
    }
}
