// Runs on the macOS CI runner; not compiled in the Linux container.
import XCTest

/// The field report on build 51 (docs/briefs/float.md): what her window shows, kept as pictures in the log for the
/// lead and the reviewer: each look (no look imported; the made-up full-body pack, a grey stand-in, D-009) and each
/// thing the line says. The frames are the window's own renderer's, shown large in the app (`-AmikaFloatProof <case>`)
/// because CI's simulator offers no Picture in Picture. All facts are made up in the app; the hour is fixed (R-024).
final class FloatFramesUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    private var answered = false

    /// The notification ask comes up over the first launch and stays over the next ones: it covered her in every
    /// picture of run 50956552280. Waited for on the first launch only, then answered.
    private func answerAlert() {
        let alert = springboard.alerts.firstMatch
        guard answered ? alert.exists : alert.waitForExistence(timeout: 20) else {
            answered = true
            return
        }
        answered = true
        for label in ["Don’t Allow", "Don't Allow", "Allow"] where alert.buttons[label].exists {
            alert.buttons[label].tap()
            break
        }
        XCTAssertTrue(alert.waitForNonExistence(timeout: 60), "the system alert stayed up")
    }

    private func check(_ name: String, says: String, pack: Bool = false) {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaPetState", "idle", "-AmikaHour", "14", "-AmikaFloatProof", name,
                               "-amika.fullBody.enabled", pack ? "YES" : "NO"] + (pack ? ["-AmikaUITestFullBodyPack"] : [])
        app.launch()
        let frame = app.images["floatProof"].firstMatch
        XCTAssertTrue(frame.waitForExistence(timeout: 120), "no frame of her window")
        answerAlert()
        let line = app.staticTexts["floatProofLine"].firstMatch
        let look = pack ? "painted body" : "not imported"
        // The pack is kept a moment after Home appears: polled, bounded at 600 s (R-97200).
        let started = Date()
        while !(line.label.contains("look \(look) ") && line.label.contains(says)) && Date().timeIntervalSince(started) < 600 {
            Thread.sleep(forTimeInterval: 0.5)
        }
        XCTAssertTrue(line.label.contains("look \(look) "), "wrong look: \(line.label)")
        XCTAssertTrue(line.label.contains(says), "wrong line: \(line.label)")
        XCTAssertEqual(frame.frame.width / frame.frame.height, 0.75, accuracy: 0.01)
        XCTAssertFalse(springboard.alerts.firstMatch.exists, "a system alert covers her")
        let shot = XCTAttachment(screenshot: frame.screenshot())
        shot.name = "float-frame-\(pack ? "body" : "none")-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
        app.terminate()
    }

    func testEachThingTheLineSays() {
        check("here", says: "I'm right here.")
        check("thinking", says: "Thinking about your message…", pack: true)
        check("replying", says: "Replying to Alex…", pack: true)
        check("messages", says: "2 new messages: Alex, Sam", pack: true)
        check("hidden", says: "2 new messages", pack: true)
        check("next", says: "leave in", pack: true)
        check("due", says: "Reminder: water the plants", pack: true)
        check("reply", says: "The blue one suits you.", pack: true)
        check("soon", says: "Dentist at", pack: true)
        check("battery", says: "Battery at 15%", pack: true)
        check("habit", says: "Today: drink water", pack: true)
        check("care", says: "no line", pack: true)
    }

    func testWithNoLookImportedItSaysWhatIsGoingOnToo() {
        check("listening", says: "Listening…")
    }
}
