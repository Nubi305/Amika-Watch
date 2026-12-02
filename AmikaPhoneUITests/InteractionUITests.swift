// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// v1.5: the Watch's Talk mode is chosen on the iPhone (the source of truth for settings, spec 4.2).
final class PhoneInteractionUITests: XCTestCase {
    func testTalkModePickerIsInSettings() {
        let app = XCUIApplication()
        app.launch()
        app.tabBars.buttons["Settings"].tap()
        let picker = app.descendants(matching: .any)["talkModePicker"].firstMatch
        for _ in 0..<6 where !picker.exists { app.swipeUp() }
        XCTAssertTrue(picker.waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Hold to Talk"].exists, "Hold to Talk is the default")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "phone-settings-talk-mode"
        shot.lifetime = .keepAlways
        add(shot)
    }
}
