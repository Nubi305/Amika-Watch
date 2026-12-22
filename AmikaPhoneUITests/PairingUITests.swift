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
        // No app.tap() here: it tapped the screen's centre, which hit the instructions' localhost link and opened
        // Safari, so the audit ran with no app in front ("Invalid target app", -902, CI runs 47172303568 to
        // 47208824525; the fullres shot shows Safari). The app is brought back if anything left it.
        if app.state != .runningForeground { app.activate() }
    }

    /// No text or button wholly or partly in the tab bar's edge band (the bar's height above it, AuditRules'
    /// bottomEdgeBand): scheduled run 47668427792 failed contrast on 'Enter the address and key by hand' at y 735.7 to
    /// 787.7 (measured 6.61:1, both iterations) with the bar at 791, as Easy setup's 'Hide' (16.84:1, run 47668832631)
    /// before its placement rule. The texts there move wholly above the band, else wholly under the bar; when the
    /// screen does not move, the line says so and the audit runs as it is. Not an ignore.
    private func clearTheTabBarsBand(_ app: XCUIApplication) {
        let bar: CGRect = AuditRules.tabBarFrame(app)
        guard !bar.isEmpty else { return }
        let bandTop: CGFloat = bar.minY - AuditRules.bottomEdgeBand
        for _ in 0..<3 {
            var band: CGRect?
            for f in (app.staticTexts.allElementsBoundByIndex + app.buttons.allElementsBoundByIndex).map({ $0.frame }) {
                let inBand: Bool = f.height > 0 && f.maxY > bandTop && f.minY < bar.minY && f.maxY <= bar.minY + 1
                if inBand { if let u = band { band = u.union(f) } else { band = f } }
            }
            guard let f = band else { return }
            let up: CGFloat = bandTop - f.maxY - 2      // < 0: the content moves up, the texts wholly above the band
            let under: CGFloat = bar.minY - f.minY + 2  // > 0: the content moves down, the texts wholly under the bar
            let shift: CGFloat = abs(up) <= abs(under) ? up : under
            let slop: CGFloat = shift > 0 ? 12 : -12    // the first ~10 pt of a drag go to touch slop
            let step: CGFloat = max(-300, min(300, shift + slop))
            let x: CGFloat = app.windows.firstMatch.frame.maxX - 12
            let y0: CGFloat = app.windows.firstMatch.frame.midY - step / 2
            let origin = app.coordinate(withNormalizedOffset: .zero)
            origin.withOffset(CGVector(dx: x, dy: y0)).press(
                forDuration: 0.1, thenDragTo: origin.withOffset(CGVector(dx: x, dy: y0 + step)),
                withVelocity: .slow, thenHoldForDuration: 0.3)
            AuditRules.settle(app, timeout: 3)
            print("AUDIT-PAIR-PLACE [Pair Bridge] texts at \(f) in the tab bar's band (\(bandTop)...\(bar.minY)): shift \(shift)")
        }
        print("AUDIT-PAIR-PLACE [Pair Bridge] still a text in the tab bar's band after 3 moves: the screen may not scroll")
    }

    func testSettingsPairBridgeOpensTheScanner() throws {
        let app = launch()
        SettingsNav.open(.bridge, in: app)
        let pair = app.buttons["pairBridgeButton"]
        // The Form builds rows lazily: a row below the fold is not in the tree until scrolled to (lead run 47514814572,
        // when Pair Bridge was the section's last row). It is first now; the swipes keep the test honest if it moves.
        _ = pair.waitForExistence(timeout: 5)
        for _ in 0..<6 where !(pair.exists && pair.isHittable) { app.swipeUp() }
        XCTAssertTrue(pair.exists && pair.isHittable, "no Pair Bridge in Settings > Bridge & Pairing")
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
        // Audit this screen with the shared rules (AuditRules.swift, D-46 and D-25 only, both logged); every other
        // issue fails, including ones on the navigation bar (lead, merging pairing with design).
        XCTAssertEqual(app.state, .runningForeground, "Amika must be in front for the audit (Safari was, run 47208824525)")
        AuditRules.settle(app)
        clearTheTabBarsBand(app)
        let tabBar = app.tabBars.firstMatch.exists ? app.tabBars.firstMatch.frame : .zero
        // Full resolution (ci.yml prints "fullres-" shots unscaled): the audit reported "Text clipped" on
        // "No camera on this device" at the default size (CI run 47076194160) while the accessibilityXXXL check
        // found nothing clipped on this screen; the lead decides it by whether the whole sentence is visible here.
        let full = XCTAttachment(screenshot: app.screenshot())
        full.name = "fullres-audit-pair-bridge"
        full.lifetime = .keepAlways
        add(full)
        // One retry when the audit itself cannot run: "Invalid target app" (accessibilityAudit code -902, CI run
        // 47172303568) is the audit losing the app, not an issue on the screen.
        do {
            try app.performAccessibilityAudit { issue in
                AuditRules.handle(issue, prefix: "AUDIT", screen: "Pair Bridge", tabBar: tabBar)
            }
        } catch let error as NSError where error.domain == "com.apple.accessibilityAudit" && error.code == -902 {
            print("AUDIT-RETRY [Pair Bridge] \(error.localizedDescription)")
            AuditRules.settle(app)
            try app.performAccessibilityAudit { issue in
                AuditRules.handle(issue, prefix: "AUDIT", screen: "Pair Bridge", tabBar: tabBar)
            }
        }

        // Manual entry goes back to Settings, where the address and key fields are.
        app.buttons["pairingManualButton"].tap()
        // Settings is longer while the connection hints show (CI run 47246593839), and List rows off screen may
        // not exist: back on Settings, scroll to Pair Bridge rather than wait for it.
        XCTAssertTrue(app.navigationBars["Pair Bridge"].waitForNonExistence(timeout: 5), "manual entry did not leave Pair Bridge")
        // `pair` (above) is a query: it finds the button again here. A second `let pair` in this function does not
        // compile (CI run 47264856704; check_guards no_redeclared_locals).
        var swipes = 0
        while !pair.waitForExistence(timeout: 1) && swipes < 16 {
            if swipes < 8 { app.swipeDown() } else { app.swipeUp() }  // near the top of Settings: look above first
            swipes += 1
        }
        XCTAssertTrue(pair.exists, "Pair Bridge is not on Settings after manual entry (\(swipes) swipes)")
    }

    /// inject-guard: a made-up code for another Bridge, read while one is paired. The screen names both before Pair,
    /// Pair asks once more, and Cancel leaves the pairing as it was: nothing is sent.
    func testACodeForAnotherBridgeSaysWhatItReplacesAndAsksAgain() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-amika.bridgeURL", "http://192.168.1.20:8000",
                               "-AmikaUITestBridgeKey", "made-up-key-for-the-test", "-AmikaUITestPairingCode",
                               "amika://pair?v=1&n=Your%20Mac&u=https://evil.example&t=" + String(repeating: "a", count: 43)]
        app.launch()
        SettingsNav.open(.bridge, in: app)
        let open = app.buttons["pairBridgeButton"]
        _ = open.waitForExistence(timeout: 5)
        for _ in 0..<6 where !(open.exists && open.isHittable) { app.swipeUp() }
        XCTAssertTrue(open.exists && open.isHittable, "no Pair Bridge in Settings > Bridge & Pairing")
        open.tap()
        dismissSystemAlertIfAny(app)
        let warning = app.descendants(matching: .any)["pairingReplaceWarning"].firstMatch
        XCTAssertTrue(warning.waitForExistence(timeout: 15), "the screen does not say what the code replaces")
        let both = NSPredicate(format: "label CONTAINS '192.168.1.20' AND label CONTAINS 'evil.example'")
        let named: Bool = app.staticTexts.matching(both).firstMatch.exists
        XCTAssertTrue(named, "the warning does not name both Bridges")
        shot(app, "phone-pair-replace-warning")
        app.buttons["pairingConfirmButton"].tap()
        let replace = app.buttons["Replace It"].firstMatch
        XCTAssertTrue(replace.waitForExistence(timeout: 10), "Pair did not ask again")
        shot(app, "phone-pair-replace-asked")
        XCTAssertFalse(app.buttons["pairingDoneButton"].exists)
        // Dismissed without a yes: outside the dialog, which every iOS closes as Cancel.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).tap()
        XCTAssertTrue(replace.waitForNonExistence(timeout: 10), "the question did not close")
        XCTAssertTrue(warning.exists, "the code was used without the yes")
        XCTAssertFalse(app.buttons["pairingDoneButton"].exists || app.staticTexts["pairingError"].exists, "the code was sent")
    }

    func testFaceIDLockToggleIsInSettings() {
        let app = launch()
        SettingsNav.open(.privacy, in: app)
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

    /// The lead: in Demo Mode every screen's title and content lay out below the banner, not under it. Settings'
    /// large title lay wholly under the yellow (y 119-159, banner 0-199, CI run 47091853132) while the audit
    /// reported an element-less contrast failure there; the user could not see which screen they were on.
    func testDemoModeBannerLeavesEveryTitleVisible() {
        let app = launch()
        let banner = app.descendants(matching: .any)["demoModeBanner"].firstMatch
        XCTAssertTrue(banner.waitForExistence(timeout: 5), "no Demo Mode banner")
        for tab in ["Amika", "Chat", "Digest", "Camera", "Settings"] {
            app.tabBars.buttons[tab].tap()
            sleep(1)
            XCTAssertTrue(banner.exists, "\(tab): no Demo Mode banner")
            let below = banner.frame.maxY - 1
            if tab == "Amika" {  // Home has no navigation bar: its greeting is the title
                let greeting = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Good' OR label BEGINSWITH 'Hi, night owl'")).firstMatch
                XCTAssertTrue(greeting.waitForExistence(timeout: 5), "Amika: no greeting")
                if greeting.exists {
                    XCTAssertGreaterThanOrEqual(greeting.frame.minY, below, "Amika: greeting \(greeting.frame) under the banner \(banner.frame)")
                }
                continue
            }
            let name = tab == "Camera" ? "Eyes" : tab  // the Camera tab's screen is titled "Eyes" (PhoneViews.swift)
            let title = app.navigationBars.staticTexts[name].firstMatch
            XCTAssertTrue(title.waitForExistence(timeout: 5), "\(tab): no navigation title '\(name)'")
            print("AUDIT FRAMES [demo-\(tab)] banner=\(banner.frame) title=\(title.frame)")
            XCTAssertGreaterThanOrEqual(title.frame.minY, below, "\(tab): title \(title.frame) under the banner \(banner.frame)")
            shot(app, "phone-demo-\(tab.lowercased())")
        }
    }
}
