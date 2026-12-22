// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// Resilience on the iPhone (docs/SPEC_STATUS.md 2.9). The simulator has no Airplane Mode, no public Wi-Fi, no full
/// disk and no crash to find, so each state is seeded by a launch argument (PhoneResilience.seedForUITest); what the
/// real monitor reports on a device is a device check (not measured here). Texts are AmikaCore's (Resilience.swift).
final class ResilienceUITests: XCTestCase {
    private func launch(_ arguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"] + arguments
        app.launch()
        return app
    }

    private func text(_ app: XCUIApplication, _ label: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
    }

    private func screenshot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "phone-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testHomeSaysAirplaneModeAndPublicWiFi() {
        let app = launch(["-AmikaUITestAirplane", "-AmikaUITestPublicWiFi"])
        let airplane = text(app, "Airplane Mode - Amika offline").waitForExistence(timeout: 60)  // R-97200
        if !airplane {  // evidence for the log (CI run 50728165119 failed here unseen): what the link banner said
            let banner = app.descendants(matching: .any)["linkBanner"].firstMatch
            print("RESILIENCE-AIRPLANE linkBanner exists=\(banner.exists) label=\(banner.exists ? banner.label : "-")")
        }
        XCTAssertTrue(airplane)
        XCTAssertTrue(text(app, "You are on public WiFi - Use Tailscale or VPN, not HTTP").exists)
        screenshot(app, "resilience-airplane-public-wifi")
    }

    func testStorageFullOffersDeleteAllAndLowPowerIsSaid() {
        let app = launch(["-AmikaUITestStorageFull", "-AmikaUITestLowPower"])
        XCTAssertTrue(text(app, "Storage full - Delete old chats").waitForExistence(timeout: 10))
        XCTAssertTrue(text(app, "Low Power - hourly digest only").exists)
        screenshot(app, "resilience-storage-low-power")
        let delete = app.buttons["Delete All"].firstMatch
        XCTAssertTrue(delete.exists, "spec 23.5: the storage banner has a [Delete All] button")
        delete.tap()
        XCTAssertTrue(app.tabBars.buttons["Settings"].isSelected)
        // The button opens Settings > Privacy & Data directly, on the Delete All row (lead's decision: one hop, not two).
        XCTAssertTrue(app.navigationBars.staticTexts[SettingsNav.Group.privacy.title].firstMatch.waitForExistence(timeout: 5)
                      || app.navigationBars[SettingsNav.Group.privacy.title].exists, "the banner did not open Privacy & Data")
        let deleteAll = app.buttons["deleteAllButton"].firstMatch
        for _ in 0..<8 where !(deleteAll.exists && deleteAll.isHittable) { app.swipeUp() }
        XCTAssertTrue(deleteAll.exists && deleteAll.isHittable, "Privacy & Data shows no Delete All row")
        screenshot(app, "resilience-storage-delete-all")
    }

    func testDebugShowsAFailedWatchConnectivityActivation() {
        let app = launch(["-AmikaUITestWatchLinkFailed"])
        SettingsNav.open(.about, in: app)
        let problem = app.staticTexts["watchLinkProblem"]
        for _ in 0..<10 where !problem.exists { app.swipeUp() }
        XCTAssertTrue(problem.exists, "a failed activation must be shown in Settings > Debug")
        XCTAssertEqual(problem.label, "WatchConnectivity failed - restart both apps")
        let row = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Failed (error 7001)")).firstMatch
        // The row sits under the problem line, in a lazy List: when the swipes stop with the problem at the screen's
        // bottom the row is not built yet (CI run 47061838427, after Settings grew a Presence section).
        for _ in 0..<3 where !row.exists { app.swipeUp() }
        XCTAssertTrue(row.exists, "the WatchConnectivity row must carry the error code")
        screenshot(app, "resilience-debug-watch-link")
    }

    func testCrashPromptSendsOrDismisses() {
        // crash-shield: the question is the report card now (CrashShieldUITests has the rest of it).
        let app = launch(["-AmikaUITestCrashed"])
        let summary = app.descendants(matching: .any)["crashCardSummary"].firstMatch
        XCTAssertTrue(summary.waitForExistence(timeout: 60))
        XCTAssertTrue(app.descendants(matching: .any)["crashCardSend"].firstMatch.exists)
        screenshot(app, "resilience-crash-prompt")
        app.buttons["crashCardNotNow"].tap()
        XCTAssertTrue(summary.waitForNonExistence(timeout: 60))
    }
}
