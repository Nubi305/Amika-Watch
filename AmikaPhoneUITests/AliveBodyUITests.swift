// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// docs/briefs/alive-body.md step 1: with Settings' "Show her full body" on, Home shows all of her (AliveBodyView),
/// alive (a made-up jointed body, `-AmikaUITestLookPack body`), read by VoiceOver as before ("amikaFace"). The frame time of her body is measured here on the simulator and
/// printed as BODY-FRAME-TIME (device numbers: not measured). The hour is fixed (`-AmikaHour 14`, R-024).
final class AliveBodyUITests: XCTestCase {
    /// `probe`: the DEBUG frame-time label under her (left out of the audit, which would measure it as a screen text).
    private func launch(probe: Bool, faint: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaPetState", "idle", "-amika.fullBody.enabled", "YES", "-AmikaHour", "14",
                               "-AmikaUITestLookPack", "body"]
            + (probe ? ["-AmikaBodyFrameProbe"] : []) + (faint ? ["-AmikaBodyFrameProbeFaint"] : [])
        app.launch()
        SystemAlert.answer()
        return app
    }

    func testHerFullBodyFrameTime() throws {
        let app = launch(probe: true)
        let face = app.descendants(matching: .any)["amikaFace"].firstMatch
        XCTAssertTrue(face.waitForExistence(timeout: 60), "no body")
        let probe = app.staticTexts["bodyFrameProbe"].firstMatch
        XCTAssertTrue(probe.waitForExistence(timeout: 60), "no frame probe")
        // Poll until 300 frames are in (5 s at 60 fps), bounded at 600 s (lint_test_waits).
        let started = Date()
        var summary = probe.label
        while Self.frames(summary) < 300 && Date().timeIntervalSince(started) < 600 {
            Thread.sleep(forTimeInterval: 0.5)
            summary = probe.label
        }
        print("BODY-FRAME-TIME simulator \(summary) (device: not measured)")
        XCTAssertGreaterThanOrEqual(Self.frames(summary), 300, summary)
        // A 60 fps frame is 16.7 ms; the simulator is slower than a phone, so the bar here is a frame at 30 fps.
        let p95 = Self.number(after: "p95", in: summary) ?? .infinity
        XCTAssertLessThan(p95, 33.3, summary)
    }

    func testAccessibilityAuditWithHerFullBody() throws {
        try audit(launch(probe: false))
    }

    /// The audit above bites: with one text on her as light as what is behind it, the same audit fails.
    func testTheAuditFailsWhenATextOnHerCannotBeRead() throws {
        let app = launch(probe: true, faint: true)
        XCTAssertTrue(app.staticTexts["bodyFrameProbe"].firstMatch.waitForExistence(timeout: 60), "no faint text")
        let options = XCTExpectedFailure.Options()
        options.isStrict = true
        options.issueMatcher = { $0.compactDescription.localizedCaseInsensitiveContains("contrast") || $0.compactDescription.contains("4.5:1") }
        try XCTExpectFailure("a text nobody can read must fail the audit", options: options) {
            try audit(app)
        }
    }

    private func audit(_ app: XCUIApplication) throws {
        XCTAssertTrue(app.descendants(matching: .any)["amikaFace"].firstMatch.waitForExistence(timeout: 60), "no body")
        AuditRules.settle(app)
        let tabBar = AuditRules.tabBarFrame(app)
        add(AuditRules.evidence(app, "body-home"))
        try app.performAccessibilityAudit { issue in
            AuditRules.handle(issue, prefix: "AUDIT-BODY", screen: "Home", tabBar: tabBar)
        }
        if let shot = AuditRules.describeElementless(app, prefix: "AUDIT-BODY", screen: "Home") { add(shot) }
    }

    static func frames(_ summary: String) -> Int {
        Int(summary.split(separator: " ").dropFirst().first ?? "") ?? 0
    }

    static func number(after key: String, in summary: String) -> Double? {
        let parts = summary.split(separator: " ")
        guard let k = parts.firstIndex(of: Substring(key)), k + 1 < parts.count else { return nil }
        return Double(parts[k + 1])
    }
}
