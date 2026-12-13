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

    /// The lead (fc1f831e): both sheets hang off the app's root, so Open in Amika must still work with a sheet already
    /// up. The export sheet is up; a file opened in Amika (amika://memory-file, a made-up file through the same path
    /// iOS takes) puts the import sheet in its place, the file's passphrase field showing.
    func testOpenInAmikaWithTheExportSheetUpShowsTheFile() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-AmikaUITestMemoryLink"]
        launch(app)
        SettingsNav.open(.privacy, in: app)
        KeyboardTip.dismiss(app, wait: 1)
        let export = app.buttons["keepMemoryExport"]
        XCTAssertTrue(reveal(app, export), "Export her memory is missing from Settings > Privacy")
        let passphrase = app.secureTextFields["keepMemoryPassphrase"].firstMatch
        XCTAssertTrue(open(app, export, until: passphrase), "the export sheet did not open")
        // Through the system, the app left running (AppLinks): XCUIApplication.open starts a new process, which has
        // no export sheet to replace (Compile 49037406572). Until the round 54c run this test was not measured.
        let started = AppLinks.pid(app)
        AppLinks.open("amika://memory-file")
        let filePassphrase = app.secureTextFields["keepMemoryImportPassphrase"].firstMatch
        let shown = filePassphrase.waitForExistence(timeout: 15)
        shot(app, "keep-memory-open-in-amika-over-export")
        if !shown { describe(app, "open in amika over export") }
        XCTAssertTrue(shown, "the file opened in Amika did not show its passphrase field over the export sheet")
        AppLinks.sameProcess(app, started, "keep-memory-open-in-amika-over-export")
        XCTAssertTrue(waitGone(passphrase), "the export sheet gave way to the file")
    }

    /// One retry on "Failed to get launch progress" only, as AliveBlinkUITests (D-170): this suite runs first in the
    /// phone-memory probe and takes the cold simulator's launch (lead's Compile 47704716508, F-ci-119). XCTest records
    /// that as a failure, so it is expected here (non-strict, matched on that text only) and the app launched again,
    /// with the retry printed. Any other launch failure, or a second one, still fails the test.
    private func launch(_ app: XCUIApplication) {
        let options = XCTExpectedFailure.Options()
        options.isStrict = false
        // Both texts are the cold simulator's (Compile 47717517358 gave the second on the first test of the probe).
        options.issueMatcher = {
            $0.compactDescription.contains("Failed to get launch progress")
                || $0.compactDescription.contains("Timed out while launching application")
        }
        var timedOut = false
        XCTExpectFailure("cold simulator: launch progress timed out", options: options) {
            app.launch()
            timedOut = app.state != .runningForeground
        }
        if timedOut {
            print("AUDIT-RETRY [launch] the app was not running after the first launch; launching again")
            app.launch()
        }
    }

    private func auditBothSheets(arguments: [String], prefix: String) throws {
        let app = XCUIApplication()
        app.launchArguments += arguments
        launch(app)
        SettingsNav.open(.privacy, in: app)
        KeyboardTip.dismiss(app, wait: 1)

        let export = app.buttons["keepMemoryExport"]
        XCTAssertTrue(reveal(app, export), "Export her memory is missing from Settings > Privacy")
        // Compile 47657436579's shots: Settings still on screen after the tap at both sizes, the row in view. As in
        // DeleteAllUITests (run 47230154742), a tap on a list still coasting from the swipes that reached the row can
        // miss: the tap waits for the list to stop, and is made once more if the sheet is not up.
        let passphrase = app.secureTextFields["keepMemoryPassphrase"].firstMatch
        let opened = open(app, export, until: passphrase)
        shot(app, "keep-memory-export-\(prefix.lowercased())")
        if !opened { describe(app, "export sheet") }
        XCTAssertTrue(opened, "the export sheet did not open")
        let confirm = app.buttons["keepMemoryExportConfirm"].firstMatch
        // Export is the form's last row since d4c61bc1: below the fold at the largest size (Compile 47675538860's shot),
        // where the lazy form has not made it yet.
        var swipes = 0
        while !(confirm.exists && confirm.isHittable) && swipes < 6 {
            app.swipeUp()
            swipes += 1
        }
        if !confirm.waitForExistence(timeout: 5) { describe(app, "export sheet's Export") }
        XCTAssertTrue(confirm.exists, "no Export button on the export sheet")
        XCTAssertTrue(confirm.isEnabled, "Export is never greyed out: a tap says what is missing")
        try AuditRules.steadyAudit(app, prefix: prefix, screen: "export", tabBar: .zero, in: self)
        if !confirm.isHittable { app.swipeUp() }
        confirm.tap()  // no passphrase yet: it says so, and nothing is sealed
        // The line is under Export: below the fold at the largest size (Compile 47687436454).
        let missing = app.staticTexts["keepMemoryExportFailure"].firstMatch
        swipes = 0
        while !missing.waitForExistence(timeout: 2) && swipes < 6 {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(missing.exists, "Export with no passphrase says what is missing")
        let cancel = app.buttons["keepMemoryExportCancel"].firstMatch  // the form's last row, under Export
        swipes = 0
        while !(cancel.exists && cancel.isHittable) && swipes < 6 {
            app.swipeUp()
            swipes += 1
        }
        cancel.tap()
        XCTAssertTrue(waitGone(passphrase), "Cancel closes the export sheet")

        let bring = app.buttons["keepMemoryImport"]
        XCTAssertTrue(reveal(app, bring), "Bring her memory from a file is missing from Settings > Privacy")
        let choose = app.buttons["keepMemoryChoose"].firstMatch
        let imported = open(app, bring, until: choose)
        shot(app, "keep-memory-import-\(prefix.lowercased())")
        if !imported { describe(app, "import sheet") }
        XCTAssertTrue(imported, "the import sheet did not open")
        XCTAssertFalse(app.secureTextFields["keepMemoryImportPassphrase"].exists, "no passphrase field before a file")
        try AuditRules.steadyAudit(app, prefix: prefix, screen: "import", tabBar: .zero, in: self)
        app.buttons["keepMemoryDone"].firstMatch.tap()
        XCTAssertTrue(waitGone(choose), "Done closes the import sheet")
    }

    private func reveal(_ app: XCUIApplication, _ element: XCUIElement) -> Bool {
        _ = element.waitForExistence(timeout: 10)
        var tips = 0
        while tips < 3 && KeyboardTip.dismiss(app) { tips += 1 }
        // Short drags either way: at the largest size a swipe up can carry the row past the top bar, and a loop of
        // swipes up never brings it back (SettingsNav, nightly 49032989540).
        return Reach.element(element, in: app)
    }

    /// Taps `row` once the list has stopped moving, and once more if `shown` is not there in 8 s.
    private func open(_ app: XCUIApplication, _ row: XCUIElement, until shown: XCUIElement) -> Bool {
        AuditRules.settle(app)
        row.tap()
        if shown.waitForExistence(timeout: 8) { return true }
        // The lead's question: is the first tap lost (a test matter) once each sheet hangs off its own button (the app
        // fix)? A run with this line says the first tap was lost; a run without it, that the app fix alone sufficed.
        print("KEEP-MEMORY-SECOND-TAP \(name) row=\(row.identifier) sheet=\(shown.identifier): not up 8 s after the first tap")
        shot(app, "keep-memory-missed-tap-\(row.identifier)")
        AuditRules.settle(app)
        if row.exists && row.isHittable { row.tap() }
        return shown.waitForExistence(timeout: 10)
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// What is on screen, by kind: printed into the log (KEEP-MEMORY-SEEN), as the run's pictures may not say.
    private func describe(_ app: XCUIApplication, _ what: String) {
        for (kind, query) in [("button", app.buttons), ("secure", app.secureTextFields), ("text", app.staticTexts)] {
            for element in query.allElementsBoundByIndex.prefix(40) {
                print("KEEP-MEMORY-SEEN [\(what)] \(kind) id='\(element.identifier)' label='\(element.label)' frame=\(element.frame)")
            }
        }
    }

    private func waitGone(_ element: XCUIElement, timeout: TimeInterval = 10) -> Bool {
        let gone = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: element)
        return XCTWaiter.wait(for: [gone], timeout: timeout) == .completed
    }
}
