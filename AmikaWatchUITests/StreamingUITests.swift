// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
// v1.5 streaming (docs/V15_DESIGN.md 1a): her reply arrives in parts. The app seeds one streamed, text-only reply
// (-AmikaSeedStream: no iPhone, no mic) and this checks the Talk screen shows the words so far, then the whole reply.
// One launch only: relaunching the watchOS simulator app was flaky on CI (see TalkUITests).
import XCTest

final class StreamingUITests: XCTestCase {
    func testAStreamedReplyShowsAsItArrives() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaSeedStream"]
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

        let whole = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label CONTAINS %@", "Hi! Your reply arrives in parts."), object: text)
        XCTAssertEqual(XCTWaiter().wait(for: [whole], timeout: 20), .completed, "the whole reply once its end came")
        attach(app, "watch-stream-whole")
    }

    private func attach(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
