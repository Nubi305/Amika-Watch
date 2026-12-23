// Runs on the macOS CI runner; not compiled in the Linux container.
import XCTest

/// everywhere (docs/briefs/everywhere.md): her Lock Screen and StandBy widgets and her Live Activity, drawn at their
/// real sizes in the app's surface showcase (nothing imported: the glow, made-up data; XCUITest can't reach the Lock Screen), in
/// light and dark and at the largest text size. Screenshots go to the CI log.
final class EverywhereUITests: XCTestCase {
    private func launch(scheme: String, largest: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaScheme", scheme, "-AmikaSurfaceShowcase", "-AmikaUITest"]
            + (largest ? ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"] : [])
        app.launch()
        return app
    }

    private func screenshot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testEverySurfaceInLightDarkAndTheLargestText() {
        for (scheme, largest) in [("light", false), ("dark", false), ("light", true), ("dark", true)] {
            let app = launch(scheme: scheme, largest: largest)
            let showcase = app.descendants(matching: .any)["surfaceShowcase"].firstMatch
            XCTAssertTrue(showcase.waitForExistence(timeout: 20), "the surface showcase did not open")
            for family in ["circular", "rectangular", "inline", "standBy"] {
                XCTAssertTrue(app.descendants(matching: .any)["surface-\(family)"].firstMatch.exists, "no \(family) surface")
            }
            // everywhere step 3: her Live Activity's Lock Screen banner and the Dynamic Island's places.
            for place in ["lockScreen", "expanded", "compactLeading", "compactTrailing", "minimal"] {
                XCTAssertTrue(app.descendants(matching: .any)["activity-\(place)"].firstMatch.exists, "no Live Activity \(place)")
            }
            let tag = "\(scheme)\(largest ? "-xxxl" : "")"
            for page in 1...(largest ? 16 : 10) {
                screenshot(app, "everywhere-\(tag)-\(page)")
                app.swipeUp()
            }
            app.terminate()
        }
    }

    /// Previews off: no made-up title of theirs anywhere on the showcase's first samples; with previews on it shows.
    func testTheirWordsShowOnlyWithPreviewsOn() {
        let app = launch(scheme: "light", largest: false)
        XCTAssertTrue(app.descendants(matching: .any)["surfaceShowcase"].firstMatch.waitForExistence(timeout: 20))
        let titled = app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "made-up Sam"))
        // One sample has previews on (its rectangular and StandBy tiles); every other sample keeps the words off.
        XCTAssertLessThanOrEqual(titled.count, 2, "their words showed with previews off")
    }
}
