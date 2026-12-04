// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// The design pass (docs/DESIGN.md, spec 19.5): every iPhone screen in light and dark, the design showcase, and
/// Apple's accessibility audit in dark mode too (the light-mode audit is LookUITests). Screenshots go to the CI log.
final class DesignUITests: XCTestCase {
    private let tabs = ["Amika", "Chat", "Digest", "Camera", "Settings"]

    private func launch(scheme: String, showcase: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        // Lands in UserDefaults' argument domain for this launch only (Shared/AmikaDesign.swift AmikaThemeModifier).
        app.launchArguments = ["-AmikaScheme", scheme] + (showcase ? ["-AmikaDesignShowcase"] : [])
        app.launch()
        return app
    }

    private func screenshot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testEveryScreenInLightAndDark() {
        for scheme in ["light", "dark"] {
            let app = launch(scheme: scheme)
            for tab in tabs {
                let button = app.tabBars.buttons[tab]
                XCTAssertTrue(button.waitForExistence(timeout: 10), "missing tab \(tab)")
                button.tap()
                screenshot(app, "design-\(scheme)-\(tab.lowercased())")
            }
            app.terminate()
        }
    }

    func testShowcaseInLightAndDark() {
        for scheme in ["light", "dark"] {
            let app = launch(scheme: scheme, showcase: true)
            XCTAssertTrue(app.otherElements["designShowcase"].firstMatch.waitForExistence(timeout: 10)
                          || app.scrollViews["designShowcase"].firstMatch.exists, "showcase did not open")
            screenshot(app, "showcase-\(scheme)-1")
            app.swipeUp()
            screenshot(app, "showcase-\(scheme)-2")
            app.swipeUp()
            screenshot(app, "showcase-\(scheme)-3")
            app.terminate()
        }
    }

    /// Steal list #38: the three themes are offered in Settings.
    func testThemePickerOffersThreeThemes() {
        let app = launch(scheme: "light")
        app.tabBars.buttons["Settings"].tap()
        // Appearance sits below a dozen sections now (Day context, Her mind, Lite, Moments): 6 swipes stopped short
        // of it (CI run 47009983251). Any element type: a menu Picker in a Form is not always a button.
        let picker = app.descendants(matching: .any)["themePicker"].firstMatch
        for _ in 0..<24 where !(picker.exists && picker.isHittable) { app.swipeUp() }
        XCTAssertTrue(picker.waitForExistence(timeout: 5), "no Theme picker")
        picker.tap()
        for title in ["Amika Pink", "Dark", "Light"] {
            XCTAssertTrue(app.buttons[title].firstMatch.waitForExistence(timeout: 5), "missing theme \(title)")
        }
        screenshot(app, "design-light-theme-picker")
    }

    func testAccessibilityAuditInDarkMode() throws {
        let app = launch(scheme: "dark")
        for tab in tabs {
            app.tabBars.buttons[tab].tap()
            AuditRules.settle(app)
            let tabBar = AuditRules.tabBarFrame(app)
            add(AuditRules.evidence(app, "dark-\(tab.lowercased())"))
            // The same rules as the light audit (AuditRules.swift), so both modes judge alike.
            try app.performAccessibilityAudit { issue in
                AuditRules.handle(issue, prefix: "AUDIT-DARK", screen: tab, tabBar: tabBar)
            }
            if let shot = AuditRules.describeElementless(app, prefix: "AUDIT-DARK", screen: tab) { add(shot) }
            if let shot = AuditRules.straddleRecheck(app, prefix: "AUDIT-DARK", screen: tab, tabBar: tabBar) { add(shot) }  // the lead's measurement
        }
    }
}
