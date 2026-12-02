// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). Run: xcodebuild test -scheme AmikaWatch -destination 'platform=watchOS Simulator,name=Apple Watch Series 10 (42mm)'
import XCTest

/// Spec 17.11: "Open Watch app, tap Talk, verify Listening state appears."
final class TalkUITests: XCTestCase {
    func testTappingTalkShowsListening() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"]  // skips the real mic and the iPhone link
        app.launch()
        app.buttons["Talk, double-tap to talk to Amika"].firstMatch.tap()
        let talk = app.buttons["talkButton"]
        XCTAssertTrue(talk.waitForExistence(timeout: 5))
        talk.tap()
        XCTAssertTrue(app.staticTexts["Listening..."].waitForExistence(timeout: 3))
    }
}
