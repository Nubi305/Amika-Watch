// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// everywhere step 4 (docs/briefs/everywhere.md): her Watch-face complications (circular, corner, rectangular), the
/// wrist-raise greeting and the Always On display on and off, drawn in the app's surface showcase (nothing imported: the glow,
/// made-up data; XCUITest can't reach a Watch face), in light and dark and at the largest text size. Screenshots go to
/// the CI log.
final class WatchEverywhereUITests: XCTestCase {
    private func launch(scheme: String, largest: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaScheme", scheme, "-AmikaSurfaceShowcase"]
            + (largest ? ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"] : [])
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 90))
        return app
    }

    private func screenshot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "watch-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testHerWatchFaceGreetingAndAlwaysOnInLightDarkAndTheLargestText() {
        for (scheme, largest) in [("light", false), ("dark", false), ("dark", true)] {
            let app = launch(scheme: scheme, largest: largest)
            XCTAssertTrue(app.descendants(matching: .any)["surfaceShowcase"].firstMatch.waitForExistence(timeout: 30),
                          "the surface showcase did not open")
            for family in ["circular", "corner", "rectangular"] {
                XCTAssertTrue(app.descendants(matching: .any)["surface-\(family)"].firstMatch.exists, "no \(family) complication")
            }
            XCTAssertTrue(app.descendants(matching: .any)["showcaseGreeting"].firstMatch.exists, "no greeting")
            XCTAssertEqual(app.descendants(matching: .any).matching(identifier: "watchAlwaysOn").count, 2)
            let tag = "everywhere-\(scheme)\(largest ? "-xxxl" : "")"
            for page in 1...(largest ? 24 : 14) {
                screenshot(app, "\(tag)-\(page)")
                app.swipeUp()
            }
            app.terminate()
        }
    }
}
