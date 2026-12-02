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

    /// Our text really scales with Dynamic Type (spec 16.9): the Camera empty line is taller at the largest
    /// accessibility size than at the default size.
    func testTextGrowsAtLargestAccessibilitySize() {
        func height(_ extra: [String]) -> CGFloat {
            let app = XCUIApplication()
            app.launchArguments = extra
            app.launch()
            app.tabBars.buttons["Camera"].tap()
            let text = app.staticTexts["Amika hasn't looked yet - Tap Look Now"]
            XCTAssertTrue(text.waitForExistence(timeout: 10))
            let h = text.frame.height
            app.terminate()
            return h
        }
        let normal = height([])
        let large = height(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        print("AUDIT-DT-SCALE default=\(normal) accessibilityXXXL=\(large)")
        XCTAssertGreaterThan(large, normal * 1.5)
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
        let picker = app.buttons["themePicker"].firstMatch
        for _ in 0..<6 where !picker.exists { app.swipeUp() }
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
            try app.performAccessibilityAudit { issue in
                let element = issue.element
                print("AUDIT-DARK [\(tab)] \(issue.compactDescription) | label='\(element?.label ?? "")' id='\(element?.identifier ?? "")' frame=\(element?.frame ?? .zero) | \(issue.detailedDescription)")
                return false
            }
        }
    }
}
