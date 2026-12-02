// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// Our Story (docs/STORY.md): the Journal shows a seeded entry (`-AmikaUITest`, no Bridge), with screenshots in
/// light and dark, and passes Apple's accessibility audit.
final class JournalUITests: XCTestCase {
    private func launch(scheme: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaScheme", scheme]
        app.launch()
        return app
    }

    private func screenshot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "phone-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func openJournal(_ app: XCUIApplication) {
        let open = app.buttons["journalButton"]
        for _ in 0..<6 where !open.exists || !open.isHittable { app.swipeUp() }
        XCTAssertTrue(open.waitForExistence(timeout: 10), "no Our Story button on Home")
        open.tap()
    }

    func testJournalShowsTheSeededEntry() {
        for scheme in ["light", "dark"] {
            let app = launch(scheme: scheme)
            openJournal(app)
            let entry = app.descendants(matching: .any)["journal-entry-2026-12-01"].firstMatch
            XCTAssertTrue(entry.waitForExistence(timeout: 10), "seeded entry not shown")
            XCTAssertTrue(entry.label.hasPrefix("Tuesday, December 1. You talked"), "entry label: \(entry.label)")
            XCTAssertTrue(entry.label.contains("You talked with Amika 2 times"), "entry label: \(entry.label)")
            screenshot(app, "journal-\(scheme)")
            app.terminate()
        }
    }

    func testJournalAccessibilityAudit() throws {
        let app = launch(scheme: "light")
        openJournal(app)
        XCTAssertTrue(app.descendants(matching: .any)["journal-entry-2026-12-01"].firstMatch.waitForExistence(timeout: 10))
        try app.performAccessibilityAudit { issue in
            let element = issue.element
            print("AUDIT [Journal] \(issue.compactDescription) | label='\(element?.label ?? "")' id='\(element?.identifier ?? "")' frame=\(element?.frame ?? .zero) | \(issue.detailedDescription)")
            return false
        }
    }

    /// Review N3: how long pages are kept, from the journal itself. Seeded at 1 year; picking 3 months marks it.
    func testRetentionPickerAndItsAudit() throws {
        let app = launch(scheme: "light")
        openJournal(app)
        let row = app.descendants(matching: .any)["journalRetention"].firstMatch
        for _ in 0..<4 where !row.exists || !row.isHittable { app.swipeUp() }
        XCTAssertTrue(row.waitForExistence(timeout: 10), "no Keep pages row")
        XCTAssertTrue(row.label.contains("1 year"), "row label: \(row.label)")
        row.tap()
        let year = app.buttons["journalKeep-365"], months = app.buttons["journalKeep-90"]
        XCTAssertTrue(year.waitForExistence(timeout: 10))
        XCTAssertTrue(year.isSelected && !months.isSelected)
        months.tap()
        XCTAssertTrue(months.isSelected && !year.isSelected)
        screenshot(app, "journal-retention-light")
        try app.performAccessibilityAudit { issue in
            let element = issue.element
            print("AUDIT [JournalRetention] \(issue.compactDescription) | label='\(element?.label ?? "")' id='\(element?.identifier ?? "")' frame=\(element?.frame ?? .zero) | \(issue.detailedDescription)")
            return false
        }
    }
}
