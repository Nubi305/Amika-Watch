// Runs on the macOS CI runner (Compile probes and ci.yml); not compiled in the Linux container.
import XCTest

/// AuditRules.evidence reads the frames it prints beside each audit's evidence shot from one snapshot (the lead's go,
/// after Compile 49632014130: 4.4 to 23.7 s per audit pass on frame queries, one per element). This holds the two
/// forms equal on real screens in one run: the same labels, the same frames, the same first-of-a-label choice.
final class AuditRulesEvidenceUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testEvidenceFramesFromOneSnapshotEqualTheQueries() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaResetOnboarding"]
        app.launch()
        defer { app.terminate() }
        // First run's first screen: texts and buttons.
        XCTAssertTrue(app.staticTexts["onboardingTitle"].firstMatch.waitForExistence(timeout: 600), "first run's title")
        compare(app, "first run")
    }

    /// Both forms on a screen at rest: the snapshot read before and after the queries must agree with itself, or
    /// the screen moved between them and the reads are taken again (bounded, polling for rest).
    private func compare(_ app: XCUIApplication, _ screen: String) {
        let deadline = Date().addingTimeInterval(600)
        while Date() < deadline {
            let before = AuditRules.evidenceFramesFromSnapshot(app)
            let queried = AuditRules.evidenceFramesFromQueries(app)
            let after = AuditRules.evidenceFramesFromSnapshot(app)
            guard let snapped = before, after == before else {
                print("AUDIT-EVIDENCE-FORMS [\(screen)] the screen moved between the reads (or no snapshot): read again")
                continue
            }
            print("AUDIT-EVIDENCE-FORMS [\(screen)] snapshot \(snapped.count) labels, queries \(queried.count) labels")
            for label in Set(snapped.keys).union(queried.keys).sorted() where snapped[label] != queried[label] {
                print("AUDIT-EVIDENCE-FORMS [\(screen)] differs: '\(label)' snapshot \(snapped[label].map { "\($0)" } ?? "none"), queries \(queried[label].map { "\($0)" } ?? "none")")
            }
            XCTAssertFalse(snapped.isEmpty, "\(screen): the snapshot reads labels")
            XCTAssertEqual(snapped, queried, "\(screen): evidence's frames from one snapshot equal the queries'")
            return
        }
        XCTFail("\(screen): no two snapshots agreed within 600 s")
    }
}
