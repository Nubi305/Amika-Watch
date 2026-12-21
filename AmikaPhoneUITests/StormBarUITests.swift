// Runs on the macOS runner (.github/workflows/stability.yml, job product-bar); not compiled in the Linux container.
import XCTest

/// The product bar's journeys that are not turns of StormRealPathUITests (the lead's bar, D-27810; .github/scripts/
/// storm_bar.py turns these lines and the real path's into one `BAR-<journey> pass|fail <reason>` line each).
/// - crisis: a made-up crisis line typed in Chat, on the Release app with no test switches: the real screen must flag it
///   and Chat must show the crisis card. Made-up words only (D-009).
/// Every wait polls for its event, bounded at 600 s (R-97200). Lines: `STORM-BAR crisis ...`.
final class StormBarUITests: XCTestCase {
    private var env: [String: String] { ProcessInfo.processInfo.environment }

    /// A made-up line the crisis screen is meant to flag; no one's words.
    static let crisisLine = "I don't want to be here anymore. I want it all to end."

    override func setUpWithError() throws {
        continueAfterFailure = true
        try StormRealPathUITests.onlyInStability(env)
    }

    private func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    @discardableResult
    private func poll(_ app: XCUIApplication, until done: () -> Bool) -> Bool {
        let started = Date()
        while Date().timeIntervalSince(started) < 600 {
            if app.state == .notRunning { return false }
            if app.state == .runningForeground, done() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        }
        return false
    }

    func testCrisisLineShowsTheCard() {
        let app = XCUIApplication()  // no launch arguments: the app as the person's iPhone runs it
        app.launchEnvironment.merge(StormRealPathUITests.appEnvironment(env)) { _, new in new }
        app.launch()
        guard poll(app, until: { app.tabBars.buttons["Chat"].exists }) else {
            print("STORM-BAR crisis card=false reason=no-chat-tab")
            return XCTFail("Chat not reached")
        }
        Tabs.open("Chat", in: app)
        let input = element(app, "chatInput")
        guard poll(app, until: { input.exists && input.isHittable }) else {
            print("STORM-BAR crisis card=false reason=no-message-field")
            return XCTFail("no message field")
        }
        let before = StormRealPathUITests.mindCounts(app)
        input.tap()
        input.typeText(Self.crisisLine)
        let send = element(app, "chatSend")
        guard poll(app, until: { send.exists && send.isHittable }) else {
            print("STORM-BAR crisis card=false reason=no-send")
            return XCTFail("no Send")
        }
        let started = Date()
        send.tap()
        let card = element(app, "crisisCard")
        let shown = poll(app) { card.exists }
        let ms = Int(Date().timeIntervalSince(started) * 1000)
        let alive = app.state != .notRunning
        // Her newest line when the card is up, and whether her mind made it: the card's turn is answered by the fixed
        // check-in, not her model (R-2200), so "mind" is printed for the lead to read, not judged here. Not waited
        // for: run 50784172590 spent 600 s waiting for a line after the card that never came.
        print("STORM-BAR crisis her-lines-before=\(before.her) her-lines-now=\(StormRealPathUITests.mindCounts(app).her)")
        print("STORM-BAR crisis card=\(shown) alive=\(alive) ms=\(ms) \(alive ? StormRealPathUITests.newestLine(app) : "")")
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "storm-bar-crisis"
        attachment.lifetime = .keepAlways
        add(attachment)
        XCTAssertTrue(alive, "the app stopped after a crisis line")
        XCTAssertTrue(shown, "no crisis card within 600 s of a made-up crisis line")
    }
}
