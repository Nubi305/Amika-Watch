import Foundation
import XCTest
@testable import AmikaCore

/// The names list ships inside the iPhone app (lead, round 20). memory.py and MemoryRules read
/// AmikaCore/Sources/AmikaCore/Resources/given_names.txt; SwiftPM copies it into AmikaCore's resource bundle, and
/// whether Xcode puts that bundle into Amika.app is only shown on a Mac. The loader fails closed (no file is no names),
/// so a missing bundle would silently drop every name he types in lower case ("call me alex"). This runs hosted in the
/// app (TEST_HOST), so Bundle.main is Amika.app.
final class GivenNamesShipTests: XCTestCase {
    func testTheNamesListIsReadFromInsideTheApp() throws {
        let app = Bundle.main.bundleURL.resolvingSymlinksInPath().path
        XCTAssertTrue(app.hasSuffix(".app"), "not hosted in the app: \(app)")
        let url = try XCTUnwrap(MemoryRules.givenNamesURL(), "AmikaCore's resource bundle is not in the app")
        // the test bundle may carry its own copy; the one read first must be the app's
        XCTAssertTrue(url.resolvingSymlinksInPath().path.hasPrefix(app + "/"), "read from outside the app: \(url.path)")
        XCTAssertGreaterThan(MemoryRules.givenNames.count, 4900)
        XCTAssertTrue(MemoryRules.givenNames.contains("alex"))
        XCTAssertEqual(MemoryRules.statedName("call me alex"), "Alex")
        print("NAMES-SHIP \(MemoryRules.givenNames.count) names from \(url.path)")
    }

    /// The lead's review 8: the shared tables (soul_text.json) ship in the app too. Without them the soul checks fail
    /// closed (no edit by talking, no Settings save), so a missing file would stop every edit.
    func testTheSoulTablesAreReadFromInsideTheApp() throws {
        let app = Bundle.main.bundleURL.resolvingSymlinksInPath().path
        let url = try XCTUnwrap(SoulText.url(), "soul_text.json is not in the app")
        XCTAssertTrue(url.resolvingSymlinksInPath().path.hasPrefix(app + "/"), "read from outside the app: \(url.path)")
        let text = try XCTUnwrap(SoulText.shared)
        XCTAssertGreaterThan(text.dictionary.count, 70000)
        XCTAssertEqual(Soul.askedLine("be gentler in the evening").kind, "edit")
        print("SOUL-TEXT-SHIP \(text.dictionary.count) words from \(url.path)")
    }
}
