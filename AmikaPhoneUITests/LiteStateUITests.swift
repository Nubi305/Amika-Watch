// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// The lead's check after Compile 49060850008: with the Lite line up at accessibilityXXXL, DT could not reach Chat or
/// Digest and Settings did not show its root list. A person at the largest text size who has not downloaded her mind
/// meets exactly that screen. Starts in the Lite state (`-AmikaStartState lite`, set before the first scene) and
/// walks every tab by its tab-bar button and Settings' root, as a person would: no swipes, no coordinates. Each tab
/// must open (its button selected), and the Lite line must be on Home only at this size (LiteBannerSlot). On a miss
/// it prints what was where (LITE-WALK lines) and keeps a screenshot.
final class LiteStateUITests: XCTestCase {
    private static let tabs = ["Amika", "Chat", "Digest", "Camera", "Settings"]

    func testEveryTabAndSettingsAreReachableInTheLiteStateAtTheLargestSize() {
        resetToPlainAfterwards()
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaStartState", "lite",
                               "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        addUIInterruptionMonitor(withDescription: "Camera permission") { alert in
            for label in ["Allow", "OK", "Don’t Allow", "Don't Allow"] where alert.buttons[label].exists {
                alert.buttons[label].tap()
                return true
            }
            return false
        }
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 600), "the tab bar after launch")  // ends on the event
        let line = app.staticTexts["liteBannerLine"].firstMatch
        for name in Self.tabs {
            let button = app.tabBars.buttons[name].firstMatch
            guard button.exists && button.isHittable else {
                report(app, "the \(name) tab's button cannot be tapped")
                XCTFail("\(name): its tab-bar button cannot be tapped at accessibilityXXXL in the Lite state")
                continue
            }
            button.tap()
            AuditRules.waitStill(app)
            // The interruption monitor answers a camera prompt at the next interaction: tap the selected tab again
            // (a tab-bar tap, not a point the line or a control could be under).
            if name == "Camera" { button.tap(); AuditRules.waitStill(app) }
            let opened = button.isSelected
            if !opened { report(app, "\(name) did not open") }
            XCTAssertTrue(opened, "\(name): the tab did not open at accessibilityXXXL in the Lite state")
            let shown = Reach.frame(of: line) != nil
            print("LITE-WALK [\(name)] opened=\(opened) liteLine=\(shown ? "shown" : "absent")")
            LiteLineReport.log(app, screen: "Lite walk \(name) XXXL")
            XCTAssertEqual(shown, name == "Amika", "\(name): the Lite line is on Home only at the accessibility sizes")
        }
        // Settings' root, from its tab: the first group row there, as a person sees it.
        let first = app.buttons[SettingsNav.Group.bridge.identifier].firstMatch
        let rooted = first.waitForExistence(timeout: 600)  // ends on the event (F-ci-113)
        if !rooted { report(app, "Settings' root list not shown") }
        XCTAssertTrue(rooted, "Settings shows its root list at accessibilityXXXL in the Lite state")
        if rooted {
            print("LITE-WALK [Settings root] first row \(Reach.frame(of: first) ?? .zero) hittable=\(first.isHittable)")
        }
    }

    /// What was on screen: the tab bar and each tab button, the Lite line and the navigation bar, and a screenshot.
    private func report(_ app: XCUIApplication, _ what: String) {
        let window = app.windows.firstMatch.exists ? app.windows.firstMatch.frame : app.frame
        print("LITE-WALK \(what); window \(window)")
        print("LITE-WALK tabBar " + (Reach.frame(of: app.tabBars.firstMatch).map { "frame=\($0)" } ?? "absent"))
        for name in Self.tabs {
            let button = app.tabBars.buttons[name].firstMatch
            if let f = Reach.frame(of: button) {
                print("LITE-WALK tab \(name) frame=\(f) hittable=\(button.exists && button.isHittable) selected=\(button.isSelected)")
            } else {
                print("LITE-WALK tab \(name) not in the hierarchy")
            }
        }
        for (name, element) in [("navigationBar", app.navigationBars.firstMatch),
                                ("liteBannerLine", app.staticTexts["liteBannerLine"].firstMatch),
                                ("liteBannerDownload", app.buttons["liteBannerDownload"].firstMatch)] {
            print("LITE-WALK \(name) " + (Reach.frame(of: element).map { "frame=\($0)" } ?? "absent"))
        }
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "lite-walk-\(what.replacingOccurrences(of: " ", with: "-"))"
        shot.lifetime = .keepAlways
        add(shot)
    }
}

extension XCTestCase {
    /// A test that starts in the Lite state leaves it saved in the simulator, and the next test that names no state
    /// meets the Lite line: Crisis, run next, lost the room for its card's last line (Compile 49071874209). After
    /// such a test the app is launched once more in the plain state and closed.
    func resetToPlainAfterwards() {
        addTeardownBlock {
            let app = XCUIApplication()
            app.launchArguments = ["-AmikaStartState", "plain"]
            app.launch()
            _ = app.tabBars.firstMatch.waitForExistence(timeout: 600)
            app.terminate()
        }
    }
}
