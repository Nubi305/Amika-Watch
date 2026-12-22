// Runs on the macOS runner (.github/workflows/stability.yml, job release-screens); not compiled in the Linux container.
import XCTest

/// release-gate (docs/briefs/release-gate.md, step 2): the Watch app's Home and Talk, from the Release app with no test
/// switch, one picture each (StormScreensUITests is the iPhone's). The job takes the Watch face itself with simctl.
/// Every wait polls for its event, bounded at 600 s (R-97200).
final class StormWatchScreensUITests: XCTestCase {
    private var pass: String { ProcessInfo.processInfo.environment["STORM_SCREENS"] ?? "" }

    override func setUpWithError() throws {
        continueAfterFailure = true
        guard !pass.isEmpty else { throw XCTSkip("only the release-screens job runs this (STORM_SCREENS)") }
    }

    private func poll(until done: () -> Bool) -> Bool {
        let started = Date()
        while Date().timeIntervalSince(started) < 600 {
            if done() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        }
        return false
    }

    private func missed(_ surface: String, _ reason: String) {
        print("SCREENS-NOT-MEASURED surface=\(surface) device=watch pass=\(pass) reason=\(reason)")
        XCTFail("\(surface): \(reason)")
    }

    private func keep(_ app: XCUIApplication, _ surface: String) {
        RunLoop.current.run(until: Date().addingTimeInterval(3))  // pacing: a transition ends before the picture
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "screen-\(surface)"
        attachment.lifetime = .keepAlways
        add(attachment)
        print("SCREENS-TAKEN surface=\(surface)")
    }

    func testHomeAndTalk() {
        let app = XCUIApplication()
        app.launch()
        let face = app.descendants(matching: .any)["amikaFace"].firstMatch
        let fromHome = app.buttons["Talk, double-tap to talk to Amika"].firstMatch
        let talk = app.buttons["talkButton"].firstMatch
        guard poll(until: { face.exists || fromHome.exists || talk.exists }) else {
            missed("watch-home", "home-did-not-open")
            return missed("watch-talk", "home-did-not-open")
        }
        keep(app, "watch-home")
        if !talk.exists {
            guard poll(until: { fromHome.exists && fromHome.isHittable }) else { return missed("watch-talk", "no-talk-on-home") }
            fromHome.tap()
        }
        guard poll(until: { talk.exists }) else { return missed("watch-talk", "talk-did-not-open") }
        keep(app, "watch-talk")
    }
}
