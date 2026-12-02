// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
// v1.5 streaming on the iPhone: with -AmikaUITest a typed message is answered by a seeded stream (no Bridge), slow
// enough to see the status bar, the queue and her words arriving (PhoneModel.uiTestStream).
import XCTest

final class StreamingUITests: XCTestCase {
    private func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func labelled(_ app: XCUIApplication, _ text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    private func screenshot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testTypedMessageStreamsWithStatusBarAndQueue() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"]
        app.launch()
        app.tabBars.buttons["Chat"].tap()
        let input = element(app, "chatInput")
        XCTAssertTrue(input.waitForExistence(timeout: 10), "Chat has no input field")
        XCTAssertTrue(element(app, "chatTalk").exists, "Chat has no Talk button while the field is empty")
        input.tap()
        input.typeText("Hello Amika")
        let send = element(app, "chatSend")
        XCTAssertTrue(send.waitForExistence(timeout: 5), "no Send button once text is typed")
        send.tap()
        XCTAssertTrue(labelled(app, "Amika is thinking").waitForExistence(timeout: 5), "no status bar while she is busy")
        XCTAssertTrue(element(app, "chatStop").exists, "no Stop while she is busy")
        // A second message while she is busy waits in the queue.
        input.tap()
        input.typeText("And another")
        XCTAssertTrue(send.waitForExistence(timeout: 5))
        send.tap()
        XCTAssertTrue(labelled(app, "1 message waiting").waitForExistence(timeout: 5), "a message typed while she is busy must queue")
        XCTAssertTrue(app.buttons["Send Now"].firstMatch.exists && app.buttons["Cancel"].firstMatch.exists,
                      "a queued message needs Send Now and Cancel")
        screenshot(app, "phone-chat-streaming-queued")
        XCTAssertTrue(element(app, "streamingDraft").waitForExistence(timeout: 10), "her words must show while they arrive")
        XCTAssertTrue(labelled(app, "You have nothing waiting.").waitForExistence(timeout: 15), "her whole reply must land in Chat")
        // The queued message is sent next, and the bar goes away when everything is answered.
        XCTAssertTrue(labelled(app, "And another").waitForExistence(timeout: 10), "the queued message was never sent")
        let gone = NSPredicate(format: "exists == false")
        expectation(for: gone, evaluatedWith: element(app, "chatStop"))
        waitForExpectations(timeout: 30)
        screenshot(app, "phone-chat-streaming-done")
    }
}
