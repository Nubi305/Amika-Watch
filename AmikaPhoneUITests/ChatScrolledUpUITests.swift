// Runs on the macOS CI runner (Compile's probe); not compiled in the Linux container.
import XCTest

/// The lead's decision on Chat's scroll: scrolled up, it stays exactly where they are while her words come, with a way
/// back to the newest line; their own Send comes back by itself. The seeded stream of -AmikaUITest answers (no Bridge),
/// slowly enough to scroll before her words. Made-up words (D-009); waits poll, bounded at 600 s (R-97200).
final class ChatScrolledUpUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    @discardableResult
    private func wait(until done: () -> Bool) -> Bool {
        let end = Date().addingTimeInterval(600)
        while Date() < end {
            if done() { return true }
            Thread.sleep(forTimeInterval: 0.3)
        }
        return done()
    }

    private func send(_ app: XCUIApplication, _ text: String) {
        let input = element(app, "chatInput")
        XCTAssertTrue(wait { input.exists && input.isHittable }, "Chat's field")
        input.tap()
        KeyboardTip.dismiss(app)
        input.typeText(text)
        let send = element(app, "chatSend")
        XCTAssertTrue(wait { send.exists && send.isHittable }, "Send")
        send.tap()
    }

    private func answered(_ app: XCUIApplication) {
        let stop = element(app, "chatStop")
        XCTAssertTrue(wait { stop.exists }, "her turn began")
        XCTAssertTrue(wait { !stop.exists }, "her turn ended")
        AuditRules.waitStill(app)
    }

    private func line(_ app: XCUIApplication, _ words: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "You: \(words)")).firstMatch
    }

    private func isOnScreen(_ app: XCUIApplication, _ element: XCUIElement) -> Bool {
        guard element.exists, let frame = Reach.frame(of: element) else { return false }
        let band = Reach.band(app)
        return frame.minY >= band.top - 1 && frame.maxY <= band.bottom + 1
    }

    func testScrolledUpItStaysPutAndTheWayBackAndSendReturn() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaUITestResetCaches"]
        app.launch()
        app.tabBars.buttons["Chat"].tap()
        let back = element(app, "chatNewest")
        let long = String(repeating: "A long made-up line to fill the screen. ", count: 24).trimmingCharacters(in: .whitespaces)
        send(app, long)
        answered(app)
        XCTAssertFalse(back.exists, "no way back while at the newest line")

        // A second turn; they scroll up before her words come.
        send(app, "And one more")
        XCTAssertTrue(wait { element(app, "chatStop").exists }, "her second turn began")
        let mark = line(app, long)
        let unmoved = Reach.frame(of: mark)
        app.scrollViews.firstMatch.swipeDown(velocity: .slow)
        AuditRules.waitStill(app)
        print("AUDIT-SCROLLED-UP the swipe: their line y \(unmoved.map { "\(Int($0.minY))" } ?? "none") to \(Reach.frame(of: mark).map { "\(Int($0.minY))" } ?? "none"), way back \(back.exists), her turn running \(element(app, "chatStop").exists)")
        XCTAssertTrue(wait { back.exists && back.isHittable }, "the way back once scrolled up")
        guard let before = Reach.frame(of: mark) else { XCTFail("their long line has no frame"); return }
        XCTAssertTrue(element(app, "chatStop").exists, "still before the end of her reply")
        answered(app)
        guard let after = Reach.frame(of: mark) else { XCTFail("their long line left the screen"); return }
        print("AUDIT-SCROLLED-UP their line y \(Int(before.minY)) before her reply, \(Int(after.minY)) after")
        XCTAssertEqual(after.minY, before.minY, accuracy: 1, "her reply moved the conversation they had scrolled up")
        XCTAssertTrue(back.exists, "still scrolled up")

        // The way back.
        back.tap()
        XCTAssertTrue(wait { !back.exists }, "at the newest line again")
        AuditRules.waitStill(app)
        XCTAssertTrue(isOnScreen(app, line(app, "And one more")), "the newest lines are on screen after the way back")

        // Scrolled up again: their own Send comes back by itself.
        app.scrollViews.firstMatch.swipeDown(velocity: .slow)
        XCTAssertTrue(wait { back.exists }, "scrolled up again")
        send(app, "The last one")
        XCTAssertTrue(wait { !back.exists }, "Send goes to the newest line")
        AuditRules.waitStill(app)
        XCTAssertTrue(isOnScreen(app, line(app, "The last one")), "their sent line is on screen")
    }
}
