// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// Settings > Privacy > Keep her memory (docs/briefs/phone-memory.md): the export sheet and the import sheet pass
/// Apple's accessibility audit (AuditRules.steadyAudit) at the default text size and at the largest (phone-amika's
/// note in fable-core round 15). Neither sheet touches her memory until a button is pressed: nothing is exported or
/// imported here.
final class KeepMemoryUITests: XCTestCase {
    private static let largest = "UICTContentSizeCategoryAccessibilityXXXL"

    override func setUp() {
        continueAfterFailure = false
    }

    func testBothSheetsPassTheAuditAtTheDefaultSize() throws {
        try auditBothSheets(arguments: [], prefix: "AUDIT-KEEPMEMORY")
    }

    func testBothSheetsPassTheAuditAtTheLargestSize() throws {
        try auditBothSheets(arguments: ["-UIPreferredContentSizeCategoryName", Self.largest], prefix: "AUDIT-KEEPMEMORY-XXXL")
    }

    private func auditBothSheets(arguments: [String], prefix: String) throws {
        let app = XCUIApplication()
        app.launchArguments += arguments
        app.launch()
        SettingsNav.open(.privacy, in: app)
        KeyboardTip.dismiss(app, wait: 1)

        let export = app.buttons["keepMemoryExport"]
        XCTAssertTrue(reveal(app, export), "Export her memory is missing from Settings > Privacy")
        export.tap()
        let passphrase = app.secureTextFields["keepMemoryPassphrase"]
        XCTAssertTrue(passphrase.waitForExistence(timeout: 10), "the export sheet did not open")
        XCTAssertFalse(app.buttons["keepMemoryExportConfirm"].isEnabled, "Export is off before a passphrase")
        try AuditRules.steadyAudit(app, prefix: prefix, screen: "export", tabBar: .zero, in: self)
        app.navigationBars.buttons["Cancel"].firstMatch.tap()
        XCTAssertTrue(waitGone(passphrase), "Cancel closes the export sheet")

        let bring = app.buttons["keepMemoryImport"]
        XCTAssertTrue(reveal(app, bring), "Bring her memory from a file is missing from Settings > Privacy")
        bring.tap()
        let choose = app.buttons["keepMemoryChoose"]
        XCTAssertTrue(choose.waitForExistence(timeout: 10), "the import sheet did not open")
        XCTAssertFalse(app.secureTextFields["keepMemoryImportPassphrase"].exists, "no passphrase field before a file")
        try AuditRules.steadyAudit(app, prefix: prefix, screen: "import", tabBar: .zero, in: self)
        app.buttons["keepMemoryDone"].firstMatch.tap()
        XCTAssertTrue(waitGone(choose), "Done closes the import sheet")
    }

    private func reveal(_ app: XCUIApplication, _ element: XCUIElement) -> Bool {
        _ = element.waitForExistence(timeout: 10)
        var swipes = 0
        while !(element.exists && element.isHittable) && swipes < 10 {
            if KeyboardTip.dismiss(app) { continue }
            app.swipeUp()
            swipes += 1
        }
        return element.exists && element.isHittable
    }

    private func waitGone(_ element: XCUIElement, timeout: TimeInterval = 10) -> Bool {
        let gone = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: element)
        return XCTWaiter.wait(for: [gone], timeout: timeout) == .completed
    }
}
