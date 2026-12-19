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

    /// The link banner is for a person with a Mac (PhoneOnlyWording.linkBanner, the gap check's item 7): with none she
    /// runs on the iPhone and Airplane Mode takes nothing from her. So the test pairs a stand-in Mac (the app's own
    /// `amika.bridgeURL` default and the UI-test key; nothing listens there, and -AmikaUITest keeps the seeded state
    /// from health checks), then checks a phone-only launch shows no link banner. ci-green, run 50477846239: with no
    /// Mac the banner never came, in every run since the phone-first wording; the 10 s wait is now 600 s (R-97200).
    func testHomeSaysAirplaneModeAndPublicWiFi() {
        let app = launch(["-AmikaUITestAirplane", "-AmikaUITestPublicWiFi",
                          "-amika.bridgeURL", "http://127.0.0.1:8765", "-AmikaUITestBridgeKey", "resilience-made-up-key-0123456789abcdef"])
        // With her mind ready she answers on the iPhone and says so; without it, she is offline (PhoneOnlyWording).
        let airplane = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@", "Airplane Mode - ")).firstMatch
        XCTAssertTrue(airplane.waitForExistence(timeout: 600), "no Airplane Mode banner with a Mac paired")
        XCTAssertTrue(text(app, "You are on public WiFi - Use Tailscale or VPN, not HTTP").exists)
        screenshot(app, "resilience-airplane-public-wifi")
        app.terminate()

        let phoneOnly = launch(["-AmikaUITestAirplane", "-AmikaUITestPublicWiFi"])
        let wifi = text(phoneOnly, "You are on public WiFi - Use Tailscale or VPN, not HTTP")
        XCTAssertTrue(wifi.waitForExistence(timeout: 600), "no public Wi-Fi banner")
        XCTAssertFalse(phoneOnly.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@", "Airplane Mode - ")).firstMatch.exists,
                       "with no Mac, Airplane Mode takes nothing from her: no link banner")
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
        let app = launch(["-AmikaUITestCrashed"])
        let alert = app.alerts["Amika crashed last time - Send report?"]
        XCTAssertTrue(alert.waitForExistence(timeout: 10))
        XCTAssertTrue(alert.buttons["Send"].exists)
        screenshot(app, "resilience-crash-prompt")
        alert.buttons["Dismiss"].tap()
        XCTAssertTrue(alert.waitForNonExistence(timeout: 5))
    }
}
