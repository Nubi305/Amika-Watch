// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// Settings' groups (AmikaPhone/Views/SettingsGroupViews.swift). The light and dark audits of every tab
/// (LookUITests, DesignUITests) see only Settings' root list now; the sections they used to see in the one long
/// Form are audited here, group by group, with the same shared rules (AuditRules.swift) and nothing more ignored.
final class SettingsGroupsUITests: XCTestCase {
    private let groups: [SettingsNav.Group] = [.bridge, .hourly, .voice, .mind, .privacy, .appearance, .about]

    override func setUp() {
        // Every group is audited and its evidence printed: stopping at the first failure ended the test inside the
        // audit, before describeElementless (probe run 47522393927: no AUDIT-EVIDENCE-SHIFT-ALL for Settings-bridge).
        continueAfterFailure = true
    }

    private func launch(scheme: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaScheme", scheme]
        app.launch()
        return app
    }

    func testEveryGroupOpensFromTheRoot() {
        let app = launch(scheme: "light")
        for group in groups {
            SettingsNav.open(group, in: app)
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "phone-settings-\(group.rawValue)"
            shot.lifetime = .keepAlways
            add(shot)
        }
    }

    func testAccessibilityAuditOnEveryGroupInLight() throws {
        try audit(scheme: "light", prefix: "AUDIT")
    }

    func testAccessibilityAuditOnEveryGroupInDark() throws {
        try audit(scheme: "dark", prefix: "AUDIT-DARK")
    }

    private func audit(scheme: String, prefix: String) throws {
        let app = launch(scheme: scheme)
        for group in groups {
            SettingsNav.open(group, in: app)
            let screen = "Settings-\(group.rawValue)"
            AuditRules.settle(app)
            let tabBar = AuditRules.tabBarFrame(app)
            add(AuditRules.evidence(app, "\(scheme)-settings-\(group.rawValue)"))
            let bar = app.navigationBars.firstMatch
            let barBefore = bar.frame
            let audited = Result { try app.performAccessibilityAudit { issue in
                AuditRules.handle(issue, prefix: prefix, screen: screen, tabBar: tabBar)
            } }
            // An inline title on every group: the audit's own scrolling collapsed the large one, and the whole page
            // moved 52 pt mid-audit (Her Mind dark, lead run 47537418155). The bar keeps its frame through the audit.
            print("\(prefix) [\(screen)] navigation bar before=\(barBefore) after=\(bar.frame)")
            XCTAssertEqual(bar.frame.height, barBefore.height, accuracy: 1,
                           "\(screen): the title bar changed height during the audit")
            if let shot = AuditRules.describeElementless(app, prefix: prefix, screen: screen) { add(shot) }
            try audited.get()
        }
    }
}
