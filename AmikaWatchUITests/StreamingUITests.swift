// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
// v1.5 streaming (docs/V15_DESIGN.md 1a): her reply arrives in parts. The app seeds one streamed, text-only reply
// (-AmikaSeedStream: no iPhone, no mic) and this checks the Talk screen shows the words so far, then the whole reply.
// One launch only: relaunching the watchOS simulator app was flaky on CI (see TalkUITests).
import XCTest

final class StreamingUITests: XCTestCase {
    func testAStreamedReplyShowsAsItArrives() {
        let app = XCUIApplication()
        // -AmikaStallWatch: the app's main-thread watchdog (MainStallWatch). Runs 47045202376 attempts 1 and 2 failed at the
        // whole-reply wait with "process main thread busy for 30.0s"; its WATCH-STALL lines say what was running.
        app.launchArguments = ["-AmikaUITest", "-AmikaSeedStream", "-AmikaStallWatch"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 60))
        let open = app.buttons["Talk, double-tap to talk to Amika"].firstMatch
        XCTAssertTrue(open.waitForExistence(timeout: 10))
        open.tap()
        let talk = app.buttons["talkButton"]
        XCTAssertTrue(talk.waitForExistence(timeout: 10))
        talk.tap()

        // The first part comes about 7 s after the tap, the next two 5 s apart.
        let text = app.descendants(matching: .any)["streamingText"].firstMatch
        XCTAssertTrue(text.waitForExistence(timeout: 20), "her words must show before the reply is whole")
        let partial = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label BEGINSWITH %@ AND NOT (label CONTAINS %@)", "Hi!", "in parts"), object: text)
        XCTAssertEqual(XCTWaiter().wait(for: [partial], timeout: 4), .completed, "the first words alone, while she answers")
        attach(app, "watch-stream-partial")

        // The end comes about 10 s after the first part. The wait is wall time on a simulator where this test once
        // took 108 s (run 47005188688), so it allows 60 s. It watches the one `text` element: runs 47045202376 (twice)
        // and 47061241966 froze the app's main thread while a whole-tree `descendants(matching: .any)` query was
        // waiting (WATCH-STALL from the -AmikaStallWatch watchdog); whether that query was the cause is not measured.
        let whole = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label CONTAINS %@", "Hi! Your reply arrives in parts."), object: text)
        let seen = XCTWaiter().wait(for: [whole], timeout: 60) == .completed
        let shown = seen ? "" : (text.exists ? text.label : "<streamingText gone>")
        attach(app, "watch-stream-whole")
        XCTAssertTrue(seen, "the whole reply once its end came; shown instead: '\(shown)'")
    }

    private func attach(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
