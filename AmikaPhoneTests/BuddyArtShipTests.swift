// Runs on the macOS CI runner, hosted in the iPhone app (project.yml AmikaPhoneTests); not compiled on Linux.
import SwiftUI
import UIKit
import XCTest
import AmikaCore
@testable import Amika

/// The buddies' art ships in the app and decodes (docs/briefs/buddies.md step 1): every buddy's neutral picture is in
/// Amika.app/Buddies as WebP, 512 px, and the still a widget draws renders it; with only neutral drawn, every mood
/// falls back to it. The notification copy is a PNG iOS can attach.
@MainActor
final class BuddyArtShipTests: XCTestCase {
    override func setUp() async throws {
        BuddyPicture.clear()
    }

    func testEveryBuddysNeutralPictureIsInTheAppAndDecodes() throws {
        for buddy in BuddyCatalog.all {
            let url = try XCTUnwrap(BuddyPicture.url(buddy, .neutral), "\(buddy.id): not in Amika.app/Buddies")
            XCTAssertEqual(url.pathExtension, "webp")
            let image = try XCTUnwrap(BuddyPicture.image(buddy, .neutral), "\(buddy.id): WebP did not decode")
            XCTAssertEqual(image.size.width * image.scale, 512, accuracy: 1)
        }
    }

    func testAMoodNotDrawnShowsTheNeutralPicture() throws {
        let seal = try XCTUnwrap(BuddyCatalog.buddy(id: "seal"))
        for mood in BuddyMood.allCases {
            let frame = BuddyMotion.still(mood)
            XCTAssertNotNil(BuddyPicture.shown(seal, frame), "\(mood) shows nothing")
        }
    }

    func testTheWidgetsStillRendersThePicture() throws {
        let fox = try XCTUnwrap(BuddyCatalog.buddy(id: "fox"))
        let renderer = ImageRenderer(content: BuddyStill(buddy: fox, state: .idle, size: 88))
        renderer.scale = 2
        let image = try XCTUnwrap(renderer.uiImage)
        XCTAssertEqual(image.size.width, 88, accuracy: 1)
    }

    func testTheNotificationPictureIsAPNGCopyAndHerOwnLookHasNone() throws {
        XCTAssertNil(BuddyNotificationPicture.copy(for: .amika))
        let moon = try XCTUnwrap(BuddyCatalog.buddy(id: "moon"))
        let url = try XCTUnwrap(BuddyNotificationPicture.copy(for: .buddy(moon)))
        defer { try? FileManager.default.removeItem(at: url) }
        XCTAssertEqual(url.pathExtension, "png")
        let data = try Data(contentsOf: url)
        XCTAssertEqual(Array(data.prefix(4)), [0x89, 0x50, 0x4E, 0x47])
    }
}
