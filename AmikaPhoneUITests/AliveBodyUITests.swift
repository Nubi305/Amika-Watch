// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// docs/briefs/alive-body.md step 1: with Settings' "Show her full body" on, Home shows all of her (AliveBodyView),
/// alive (a made-up jointed body, `-AmikaUITestLookPack body`), read by VoiceOver as before ("amikaFace"). The frame time of her body is measured here on the simulator and
/// printed as BODY-FRAME-TIME (device numbers: not measured). The hour is fixed (`-AmikaHour 14`, R-024).
final class AliveBodyUITests: XCTestCase {
    /// `probe`: the DEBUG frame-time label under her (left out of the audit, which would measure it as a screen text).
    private func launch(probe: Bool, bait: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaPetState", "idle", "-amika.fullBody.enabled", "YES", "-AmikaHour", "14",
                               "-AmikaUITestLookPack", "body"]
            + (probe ? ["-AmikaBodyFrameProbe"] : []) + (bait ? ["-AmikaBodyAuditBait"] : [])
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

    /// The audit above bites: with unreadable words and a 10-point button on her, the same audit reports each by name
    /// and our rules let it fail the test. (The first bait, the frame probe's label made faint, was rebuilt every half
    /// second: Compile 50973147304's audit reported only an element that was gone, with no name and no frame.)
    func testTheAuditFailsOnUnreadableWordsAndATooSmallButtonOnHer() throws {
        let app = launch(probe: false, bait: true)
        XCTAssertTrue(app.descendants(matching: .any)["bodyAuditBait"].firstMatch.waitForExistence(timeout: 600), "no bait")
        AuditRules.settle(app)
        let tabBar = AuditRules.tabBarFrame(app)
        let failed = Judged()
        try app.performAccessibilityAudit { issue in
            if !AuditRules.handle(issue, prefix: "AUDIT-BAIT", screen: "Home", tabBar: tabBar) {
                failed.items.append((issue.element?.identifier ?? "", issue.compactDescription))
            }
            return true
        }
        for bait in ["bodyAuditBaitText", "bodyAuditBait"] {
            let said = failed.items.filter { $0.id == bait }.map(\.what)
            print("AUDIT-BAIT-JUDGED \(bait): \(said.isEmpty ? "nothing" : said.joined(separator: ", "))")
            XCTAssertFalse(said.isEmpty, "the audit let \(bait) pass: \(failed.items)")
        }
    }

    /// What the audit reported: its handler is `sending` (Swift 6), so it can't write a local variable.
    private final class Judged: @unchecked Sendable {  // only touched on the test's thread
        var items: [(id: String, what: String)] = []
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
