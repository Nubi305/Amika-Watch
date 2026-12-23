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

    /// The topics a question is read for (topics.txt) ship too: without them she finds what they said only by its words.
    func testTheTopicsAreReadFromInsideTheApp() throws {
        let app = Bundle.main.bundleURL.resolvingSymlinksInPath().path
        let url = try XCTUnwrap(MemoryRules.resourceURL("topics"), "topics.txt is not in the app")
        XCTAssertTrue(url.resolvingSymlinksInPath().path.hasPrefix(app + "/"), "read from outside the app: \(url.path)")
        XCTAssertGreaterThan(MemoryRules.topics.count, 45)
        XCTAssertTrue(MemoryRules.topicsAsked("What do I do for a living?").contains("#job"))
        print("TOPICS-SHIP \(MemoryRules.topics.count) topics from \(url.path)")
    }

    /// The words that sort what they tell her (kind_words.txt) ship too: without them she knows only what a rule reads.
    func testTheKindWordsAreReadFromInsideTheApp() throws {
        let app = Bundle.main.bundleURL.resolvingSymlinksInPath().path
        let url = try XCTUnwrap(MemoryRules.resourceURL("kind_words"), "kind_words.txt is not in the app")
        XCTAssertTrue(url.resolvingSymlinksInPath().path.hasPrefix(app + "/"), "read from outside the app: \(url.path)")
        XCTAssertGreaterThan(MemoryKnows.sorter.at.count, 7000)
        print("KIND-WORDS-SHIP \(MemoryKnows.sorter.at.count) words from \(url.path)")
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
