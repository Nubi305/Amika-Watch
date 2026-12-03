// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
// v1.5 streaming (docs/V15_DESIGN.md 1a): her reply arrives in parts. The app seeds one streamed, text-only reply
// (-AmikaSeedStream: no iPhone, no mic) and this checks the Talk screen shows the words so far, then the whole reply,
// in an area at least three lines high that keeps her newest words in sight. CI runs it on the 40 mm and the Ultra.
// One launch only: relaunching the watchOS simulator app was flaky on CI (see TalkUITests).
import XCTest

final class StreamingUITests: XCTestCase {
    func testAStreamedReplyShowsAsItArrives() throws {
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

        // The first part comes about 7 s after the tap, the next three 5 s apart.
        let text = app.descendants(matching: .any)["streamingText"].firstMatch
        XCTAssertTrue(text.waitForExistence(timeout: 20), "her words must show before the reply is whole")
        let partial = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label BEGINSWITH %@ AND NOT (label CONTAINS %@)", "Hi!", "in parts"), object: text)
        XCTAssertEqual(XCTWaiter().wait(for: [partial], timeout: 4), .completed, "the first words alone, while she answers")
        attach(app, "watch-stream-partial")
        let partialLabel = text.label
        // The top of her words' area: where the first line sits before anything scrolls (under the clock and Back).
        let top = max(text.frame.minY, app.windows.firstMatch.frame.minY)
        checkRoom(app, text, top: top, "partial", wordsFill: false)

        // The end comes about 15 s after the first part. The wait is wall time on a slow simulator (this test once
        // took 108 s, run 47005188688), so it allows 60 s, and it watches the one `text` element.
        let whole = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label ENDSWITH %@", "That is the end."), object: text)
        let seen = XCTWaiter().wait(for: [whole], timeout: 60) == .completed
        let shown = seen ? "" : (text.exists ? text.label : "<streamingText gone>")
        attach(app, "watch-stream-whole")
        XCTAssertTrue(seen, "the whole reply once its end came; shown instead: '\(shown)'")
        guard seen else { return }
        XCTAssertTrue(text.label.hasPrefix("Hi! Your reply arrives in parts. This one is long"), "her words, in order: '\(text.label)'")
        XCTAssertGreaterThan(text.label.count, partialLabel.count, "the label grows to the whole reply")
        checkRoom(app, text, top: top, "whole", wordsFill: true)

        // The reply is longer than the room (8 or more lines on the 40 mm): the scroll must keep its end in sight, above
        // her face's row. `streamEnd` is a 1 pt UI-test marker right under the last line.
        let end = app.descendants(matching: .any)["streamEnd"].firstMatch
        XCTAssertTrue(end.waitForExistence(timeout: 5), "missing the end-of-words marker")
        // While her words are up the state line is an accessibility-only marker at the top of her face's row.
        let state = app.descendants(matching: .any)["talkStateLabel"].firstMatch
        let window = app.windows.firstMatch.frame
        print("WATCH-STREAM [end] window=\(window) end=\(end.frame) text=\(text.frame) stateLabel=\(state.frame)")
        XCTAssertTrue(end.frame.minY >= window.minY && end.frame.maxY <= state.frame.minY,
                      "the end of her words \(end.frame) is not in sight above \(state.frame)")
        XCTAssertGreaterThan(text.frame.height, end.frame.minY - window.minY,
                             "the text is taller than the room above its end: it scrolled (or the reply is too short)")

        // After her reply, with the cursor still: Apple's audit on this screen.
        try app.performAccessibilityAudit { issue in
            let element = issue.element
            print("AUDIT-WATCH [stream] \(issue.compactDescription) | label='\(element?.label ?? "")' id='\(element?.identifier ?? "")' frame=\(element?.frame ?? .zero) | \(issue.detailedDescription)")
            return false
        }
    }

    /// Her words have their room (the lead's call, watch-ui-green): the area from `top` down to her face's row (where
    /// the accessibility-only state line sits) is at least three lines of the 15 pt font high (a 15 pt line is about
    /// 18 pt; 17 is the floor). With `wordsFill` (a reply longer than the room) her words must show in three lines of it:
    /// run 47092278555 had the room, but Send to Phone at the scroll's bottom left her words 10 pt on the 40 mm.
    /// The text element is only as tall as its words (one line at first), so the area is measured, not the element.
    private func checkRoom(_ app: XCUIApplication, _ text: XCUIElement, top: CGFloat, _ when: String, wordsFill: Bool,
                           file: StaticString = #filePath, line: UInt = #line) {
        let window = app.windows.firstMatch.frame
        let state = app.descendants(matching: .any)["talkStateLabel"].firstMatch
        let bottom = state.exists ? state.frame.minY : window.maxY
        let area = CGRect(x: window.minX, y: top, width: window.width, height: max(0, bottom - top))
        let words = text.frame.intersection(area)
        let shown = words.isNull ? 0 : words.height
        print("WATCH-STREAM [\(when)] window=\(window) area=\(area) text=\(text.frame) wordsInArea=\(shown) label=\(text.label.count) chars")
        XCTAssertFalse(words.isNull, "\(when): her words are not in their area \(text.frame)", file: file, line: line)
        XCTAssertGreaterThanOrEqual(area.height, 3 * 17, "\(when): her words' area is less than three lines high", file: file, line: line)
        if wordsFill {
            XCTAssertGreaterThanOrEqual(shown, 3 * 17, "\(when): less than three lines of her words show", file: file, line: line)
        }
        XCTAssertTrue(window.minX <= text.frame.minX && text.frame.maxX <= window.maxX, "\(when): her words are wider than the screen",
                      file: file, line: line)
    }

    private func attach(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
