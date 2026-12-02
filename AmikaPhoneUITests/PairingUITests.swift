// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// Pair by QR (docs/V15_DESIGN.md section 4), Face ID lock (#38) and the Demo Mode banner (spec 16.2).
final class PairingUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        // The camera permission alert, if the simulator shows one, must not block the test (either answer is fine).
        addUIInterruptionMonitor(withDescription: "Camera permission") { alert in
            for label in ["Allow", "OK", "Don’t Allow", "Don't Allow"] where alert.buttons[label].exists {
                alert.buttons[label].tap()
                return true
            }
            return false
        }
        app.launch()
        return app
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func dismissSystemAlertIfAny(_ app: XCUIApplication) {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for label in ["Allow", "OK", "Don’t Allow", "Don't Allow"] where springboard.alerts.buttons[label].waitForExistence(timeout: 1) {
            springboard.alerts.buttons[label].tap()
            return
        }
        app.tap()  // lets the interruption monitor run if an alert is up
    }

    func testSettingsPairBridgeOpensTheScanner() throws {
        let app = launch()
        app.tabBars.buttons["Settings"].tap()
        let pair = app.buttons["pairBridgeButton"]
        XCTAssertTrue(pair.waitForExistence(timeout: 5))
        pair.tap()
        dismissSystemAlertIfAny(app)
        XCTAssertTrue(app.navigationBars["Pair Bridge"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["pairingInstructions"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["pairingManualButton"].exists, "manual entry must stay as the fallback")
        // Bonjour flips from "Looking..." to found or help after BridgeDiscovery.patience (6 s). The audit reads pixels,
        // so let that change land first: an audit during the change reported contrast on a node with no frame.
        let settled = app.staticTexts["bonjourHelp"].waitForExistence(timeout: 15)
            || app.buttons["bonjourBridge"].exists
        XCTAssertTrue(settled, "the Bonjour section should settle within 15 s")
        sleep(1)  // the row change animates
        shot(app, "phone-pair-bridge")
        // Printed with "AUDIT" so the CI log filter keeps it: where the banner and the bars are.
        let banner = app.descendants(matching: .any)["demoModeBanner"]
        let bars = app.navigationBars.allElementsBoundByIndex.map { "\($0.identifier)=\($0.frame)" }
        for element in app.staticTexts.allElementsBoundByIndex + app.buttons.allElementsBoundByIndex + app.images.allElementsBoundByIndex {
            print("AUDIT TREE [Pair Bridge] type=\(element.elementType.rawValue) id='\(element.identifier)' label='\(element.label)' frame=\(element.frame)")
        }
        print("AUDIT FRAMES [Pair Bridge] banner=\(banner.exists ? banner.frame : .zero) navs=\(bars) tab=\(app.tabBars.firstMatch.frame)")
        // Audit this screen. The tab bar and the navigation bar are system chrome of the base app, audited by
        // LookUITests, so issues inside them are left to that test. Every issue is printed for the CI log.
        let chrome = [app.tabBars.firstMatch.frame, app.navigationBars.firstMatch.frame].filter { !$0.isEmpty }
        try app.performAccessibilityAudit { issue in
            let element = issue.element
            let frame = element?.frame ?? .zero
            let ignored = !frame.isEmpty && chrome.contains { $0.intersects(frame) }
            print("AUDIT [Pair Bridge] \(issue.compactDescription) | label='\(element?.label ?? "")' type=\(element?.elementType.rawValue ?? 0) frame=\(frame) ignored=\(ignored) | \(issue.detailedDescription)")
            return ignored
        }

        // Manual entry goes back to Settings, where the address and key fields are.
        app.buttons["pairingManualButton"].tap()
        XCTAssertTrue(app.buttons["pairBridgeButton"].waitForExistence(timeout: 5))
    }

    func testFaceIDLockToggleIsInSettings() {
        let app = launch()
        app.tabBars.buttons["Settings"].tap()
        let toggle = app.switches["faceIDLockToggle"]
        var swipes = 0
        while !toggle.exists && swipes < 8 {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(toggle.exists, "Face ID Lock toggle missing from Settings")
        XCTAssertEqual(toggle.value as? String, "0", "the lock is off until the user turns it on")
        shot(app, "phone-settings-face-id-lock")
    }

    func testDemoModeBannerWithoutABridge() {
        let app = launch()  // a fresh simulator has no key: Demo Mode, never a blank screen
        XCTAssertTrue(app.descendants(matching: .any)["demoModeBanner"].waitForExistence(timeout: 5))
        shot(app, "phone-demo-mode")
    }
}
