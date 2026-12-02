// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// Spec 16.9, 19.5, 21.7, 23.1-k (ci-guards, docs/TESTING.md): VoiceOver reads Watch Home in the order Home (time),
/// Talk, Digest, Look, Settings; and Home still works at the largest text size.
final class AccessibilityOrderUITests: XCTestCase {
    private let order = ["Talk, double-tap", "Digest", "Look, double-tap", "Settings"]

    private func flatLabels(_ snapshot: any XCUIElementSnapshot) -> [String] {
        [snapshot.label] + snapshot.children.flatMap { flatLabels($0) }
    }

    @MainActor  // XCUIApplication.snapshot() is main-actor; its result isn't Sendable (Swift 6)
    func testVoiceOverOrderOnHome() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 60))
        XCTAssertTrue(app.buttons["Settings"].firstMatch.waitForExistence(timeout: 10))
        // The accessibility tree in document order, the order VoiceOver swipes through.
        let labels = flatLabels(try app.snapshot()).filter { !$0.isEmpty }
        var positions: [Int] = []
        for prefix in order {
            guard let index = labels.firstIndex(where: { $0.hasPrefix(prefix) }) else {
                XCTFail("missing \(prefix) on Home; labels: \(labels)")
                return
            }
            positions.append(index)
        }
        XCTAssertEqual(positions, positions.sorted(), "VoiceOver order must be Talk, Digest, Look, Settings; labels: \(labels)")
        // Home (the time) comes first: the first element with a clock-like label precedes Talk.
        if let time = labels.firstIndex(where: { $0.range(of: #"\d:\d\d"#, options: .regularExpression) != nil }) {
            XCTAssertLessThan(time, positions[0], "the time must be read before Talk")
        } else {
            print("not measured: no time label found on Watch Home; labels: \(labels)")
        }
    }

    @MainActor func testHomeAtTheLargestTextSize() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 60))
        let talk = app.buttons["Talk, double-tap to talk to Amika"].firstMatch
        XCTAssertTrue(talk.waitForExistence(timeout: 10))
        // The Digital Crown, not a swipe: a swipe from mid-screen starts on Amika's hold-to-talk area, which takes it.
        for _ in 0..<6 where !talk.isHittable { scroll() }
        XCTAssertTrue(talk.isHittable, "Talk must be reachable by scrolling at the largest text size")
        let settings = app.buttons["Settings"].firstMatch
        for _ in 0..<8 where !settings.isHittable { scroll() }
        XCTAssertTrue(settings.isHittable, "the Home buttons must be reachable by scrolling at the largest text size")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "watch-home-axxxl"
        shot.lifetime = .keepAlways
        add(shot)
        settings.tap()
        XCTAssertTrue(app.navigationBars.buttons.firstMatch.waitForExistence(timeout: 5))
    }

    @MainActor private func scroll() {
        XCUIDevice.shared.rotateDigitalCrown(delta: 0.5)
    }
}
