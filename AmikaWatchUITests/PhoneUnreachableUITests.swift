// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// Spec 16.10, 22.5, 19.5 (ci-guards, docs/TESTING.md): with no iPhone (a lone Watch simulator, launched WITHOUT
/// -AmikaUITest so the real WatchConnectivity reachability is used), Look says what is wrong instead of hanging.
/// No internet and a hung Bridge are iPhone-side states with no launch seam yet: not covered here (docs/TESTING.md).
final class PhoneUnreachableUITests: XCTestCase {
    func testLookWithoutTheIPhoneSaysSo() throws {
        let app = XCUIApplication()
        app.launchArguments = []  // no -AmikaUITest: the real WatchConnectivity reachability (no iPhone here)
        addUIInterruptionMonitor(withDescription: "permission") { alert in
            for label in ["Allow", "OK", "Don't Allow"] where alert.buttons[label].exists {
                alert.buttons[label].tap()
                return true
            }
            return false
        }
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 60))
        let look = app.buttons["Look, double-tap to let Amika see"].firstMatch
        guard look.waitForExistence(timeout: 20), look.isHittable else {
            throw XCTSkip("Not measured: Home didn't come up without -AmikaUITest: the Watch first run (spec 16.2) shows "
                          + "instead, and no launch argument skips only it (SPEC_STATUS 2.18).")
        }
        look.tap()
        let now = app.buttons["Look Now"].firstMatch
        XCTAssertTrue(now.waitForExistence(timeout: 10))
        now.tap()
        let label = app.staticTexts["lookStateLabel"].firstMatch
        let message = expectation(for: NSPredicate(format: "label CONTAINS[c] 'phone'"), evaluatedWith: label)
        wait(for: [message], timeout: 10)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "watch-look-no-iphone"
        shot.lifetime = .keepAlways
        add(shot)
    }
}
