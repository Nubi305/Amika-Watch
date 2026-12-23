// Runs on the macOS runner (.github/workflows/stability.yml, job release-screens); not compiled in the Linux container.
import XCTest

/// release-gate (docs/briefs/release-gate.md, step 2): the Watch app's Home and Talk, from the Release app with no test
/// switch, one picture each (StormScreensUITests is the iPhone's). The job takes the Watch face itself with simctl.
/// Every wait polls for its event; all of them share 300 s (within R-97200's 600). watchOS's own alert (notifications, on
/// a first launch) is answered on the way: run 50974316515 waited 600 s behind it and took its picture for her Home.
final class StormWatchScreensUITests: XCTestCase {
    private var deadline = Date.distantFuture
    private var carousel: XCUIApplication { XCUIApplication(bundleIdentifier: "com.apple.Carousel") }
    private var pass: String { ProcessInfo.processInfo.environment["STORM_SCREENS"] ?? "" }

    override func setUpWithError() throws {
        continueAfterFailure = true
        guard !pass.isEmpty else { throw XCTSkip("only the release-screens job runs this (STORM_SCREENS)") }
        deadline = Date().addingTimeInterval(300)
    }

    private func poll(until done: () -> Bool) -> Bool {
        while Date() < deadline {
            answerAlert()
            if done() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        }
        return false
    }

    /// As StormWatchBarUITests answers it.
    private func answerAlert() {
        let alert = carousel.alerts.firstMatch
        guard alert.exists else { return }
        let allow = ["Allow", "OK"].map { alert.buttons[$0] }.first { $0.exists }
        if let allow { allow.tap() } else { alert.buttons.allElementsBoundByIndex.last?.tap() }
        print("SCREENS-WATCH alert answered")
    }

    private func missed(_ surface: String, _ reason: String) {
        print("SCREENS-NOT-MEASURED surface=\(surface) device=watch pass=\(pass) reason=\(reason)")
        XCTFail("\(surface): \(reason)")
    }

    /// The picture, once `anchor` can be tapped: nothing of the system's is over it.
    private func keep(_ app: XCUIApplication, _ surface: String, clear anchor: () -> Bool) {
        RunLoop.current.run(until: Date().addingTimeInterval(3))  // pacing: a transition ends before the picture
        guard poll(until: { !carousel.alerts.firstMatch.exists && anchor() }) else { return missed(surface, "covered-by-an-alert") }
        let shot = app.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = "screen-\(surface)"
        attachment.lifetime = .keepAlways
        add(attachment)
        // For the job to print at once (storm_screens.py follow); failing that it is printed from the attachment.
        if let folder = ProcessInfo.processInfo.environment["STORM_SHOTS"], !folder.isEmpty {
            try? shot.pngRepresentation.write(to: URL(fileURLWithPath: folder).appendingPathComponent("screen-\(surface).png"), options: .atomic)
        }
        print("SCREENS-TAKEN surface=\(surface)")
    }

    func testHomeAndTalk() {
        let app = XCUIApplication()
        app.launch()
        // For the face, which the job takes next (storm_shots.sh), whether or not Talk was reached.
        defer { if !carousel.alerts.firstMatch.exists { print("SCREENS-WATCH pass=\(pass) no-alert-left") } }
        let face = app.descendants(matching: .any)["amikaFace"].firstMatch
        let fromHome = app.buttons["Talk, double-tap to talk to Amika"].firstMatch
        let talk = app.buttons["talkButton"].firstMatch
        guard poll(until: { face.exists || fromHome.exists || talk.exists }) else {
            missed("watch-home", "home-did-not-open")
            return missed("watch-talk", "home-did-not-open")
        }
        keep(app, "watch-home") { fromHome.exists ? fromHome.isHittable : (talk.exists ? talk.isHittable : face.isHittable) }
        if !talk.exists {
            guard poll(until: { fromHome.exists && fromHome.isHittable }) else { return missed("watch-talk", "no-talk-on-home") }
            fromHome.tap()
        }
        guard poll(until: { talk.exists }) else { return missed("watch-talk", "talk-did-not-open") }
        keep(app, "watch-talk") { talk.isHittable }
    }
}
