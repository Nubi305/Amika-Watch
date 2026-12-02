// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). Run: xcodebuild test -scheme AmikaPhone -destination 'platform=iOS Simulator,name=iPhone 17'
import XCTest

/// Spec 17.11: "Open Phone app, tap Look, verify LookView appears."
final class LookUITests: XCTestCase {
    func testCameraTabShowsLookNow() {
        let app = XCUIApplication()
        app.launch()
        app.tabBars.buttons["Camera"].tap()
        XCTAssertTrue(app.buttons["lookNowButton"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Amika hasn't looked yet - Tap Look Now"].exists)
    }

    func testAllFiveScreensExist() {
        let app = XCUIApplication()
        app.launch()
        for tab in ["Amika", "Chat", "Digest", "Camera", "Settings"] {
            XCTAssertTrue(app.tabBars.buttons[tab].exists, "missing tab \(tab)")
        }
    }
}
