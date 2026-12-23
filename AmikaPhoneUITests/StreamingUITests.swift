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
        XCTAssertTrue(labelled(app, "Amika is thinking").waitForExistence(timeout: 6), "no status bar while she is busy")
        XCTAssertTrue(element(app, "chatStop").exists, "no Stop while she is busy")
        // A second message while she is busy waits in the queue.
        input.tap()
        input.typeText("And another")
        XCTAssertTrue(send.waitForExistence(timeout: 5))
        send.tap()
        XCTAssertTrue(labelled(app, "1 message waiting").waitForExistence(timeout: 5), "a message typed while she is busy must queue")
        XCTAssertTrue(element(app, "queueSendNow").exists && element(app, "queueCancel").exists,
                      "a queued message needs Send Now and Cancel")
        screenshot(app, "phone-chat-streaming-queued")
        XCTAssertTrue(element(app, "streamingDraft").waitForExistence(timeout: 20), "her words must show while they arrive")
        XCTAssertTrue(labelled(app, "You have nothing waiting.").waitForExistence(timeout: 20), "her whole reply must land in Chat")
        // The queued message is sent next (it leaves the queue), and the bar goes away when everything is answered.
        XCTAssertTrue(element(app, "queueSendNow").waitForNonExistence(timeout: 15), "the queued message was never sent")
        XCTAssertTrue(element(app, "chatStop").waitForNonExistence(timeout: 40), "the status bar stayed after the last answer")
        screenshot(app, "phone-chat-streaming-done")
    }

    /// crash-hunt: Stop while her hands are still at it (their calendar takes 20 s here) ends the turn on screen at
    /// once, its late answer never comes (nor iOS's permission prompt), and the next message is answered.
    func testStopEndsATurnWhileHerHandsAreWorking() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaUITestSlowHands", "-AmikaUITestResetCaches"]
        app.launch()
        app.tabBars.buttons["Chat"].tap()
        func hers() -> Int { app.descendants(matching: .any).matching(identifier: "chatHerLine").count }
        func send(_ text: String) {
            let input = element(app, "chatInput")
            XCTAssertTrue(input.waitForExistence(timeout: 60), "Chat has no input field")
            input.tap()
            input.typeText(text)
            let send = element(app, "chatSend")
            XCTAssertTrue(send.waitForExistence(timeout: 30), "no Send button once text is typed")
            send.tap()
        }
        let before = hers()
        send("What's on my calendar today?")
        let stop = element(app, "chatStop")
        XCTAssertTrue(stop.waitForExistence(timeout: 15), "no Stop while her hands work")
        XCTAssertEqual(hers(), before, "she answered before Stop could be pressed: this test proves nothing")
        stop.tap()
        XCTAssertTrue(stop.waitForNonExistence(timeout: 5), "Stop did not end the turn while her hands work")
        screenshot(app, "phone-chat-stopped-hands")
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let end = Date().addingTimeInterval(30)  // past the 20 s: a negative has no event to wait for
        while Date() < end {
            XCTAssertEqual(hers(), before, "a stopped turn's late answer came into Chat")
            XCTAssertFalse(springboard.alerts.firstMatch.exists, "iOS asked for the calendar after Stop")
            Thread.sleep(forTimeInterval: 1)
        }
        send("What reminders do I have?")
        let answered = Date().addingTimeInterval(600)
        while hers() == before, Date() < answered { Thread.sleep(forTimeInterval: 0.5) }
        XCTAssertEqual(hers(), before + 1, "the message after a Stop was not answered")
    }
}
