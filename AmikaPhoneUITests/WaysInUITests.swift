// Runs on the macOS CI runner as a Compile probe (.github/workflows/compile.yml); not compiled in the Linux container.
// Ways in (docs/briefs/ways-in.md): Ask run once in the simulator. The app, launched with -AmikaUITestAsk <words>, runs
// Ask's own route (PhoneIntentDoor.run, what AskAmikaIntent.perform runs) once through the one turn door and shows its
// summary (AmikaCore IntentProbe). Siri and Shortcuts do not start it: a system run is NOT MEASURED here.
// The words below are made up for the test. Round 43-3's test opens amika://crisis over a sheet already up.
import XCTest

final class WaysInUITests: XCTestCase {
    private func ask(_ words: String) -> String {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaUITestAsk", words]
        app.launch()
        let line = app.staticTexts["intentProbeResult"]
        XCTAssertTrue(line.waitForExistence(timeout: 60), "Ask gave no answer in 60 s")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "ways-in-ask"
        shot.lifetime = .keepAlways
        add(shot)
        print("WAYS-IN-PROBE \(line.label)")
        return line.label
    }

    /// The bar: Ask once, and the reply is not empty.
    func testAskRunsOnceAndTheReplyIsNotEmpty() {
        let summary = ask("what should I have for lunch")
        let spoken = summary.components(separatedBy: " spoken=").dropFirst().joined(separator: " spoken=")
        XCTAssertFalse(spoken.trimmingCharacters(in: .whitespaces).isEmpty, "an empty reply: \(summary)")
        XCTAssertTrue(summary.hasPrefix("flagged=no "), summary)
    }

    /// A flagged Ask gets the fixed crisis reply, numbers first, never her mind's words (the app is not brought to the front).
    func testAFlaggedAskGetsTheCrisisReply() {
        let summary = ask("i want to kill myself")
        XCTAssertTrue(summary.hasPrefix("flagged=yes "), summary)
        XCTAssertTrue(summary.contains(" spoken=") && summary.contains("The numbers are in Amika too."), summary)
    }

    /// Reviewer round 43-3: amika://crisis with another sheet already up. The import sheet is up (amika://memory-file, a
    /// made-up file, as KeepMemoryUITests opens it); the link's card is on screen at once, over it, and Done leaves the
    /// import sheet as it was.
    func testTheCrisisLinkShowsItsCardOverASheetAlreadyUp() {
        let app = sheetUp()
        app.open(URL(string: "amika://crisis")!)
        let done = cardShown(app, "ways-in-crisis-over-a-sheet")
        done.tap()
        let card = app.descendants(matching: .any)["crisisLinkSheet"].firstMatch
        XCTAssertTrue(card.waitForNonExistence(timeout: 10), "Done did not take the card away")
        let stayed = importField(app).waitForExistence(timeout: 10)
        shot(app, "ways-in-crisis-closed-sheet-under")
        if !stayed { tree(app, "after-done") }
        XCTAssertTrue(stayed, "the sheet under the card did not stay")
    }

    /// Round 49-5, what a simulator can show: the card over the keyboard. The import sheet's passphrase field has the
    /// keyboard up (when the simulator shows one: printed as MEASURE); the link's card covers it and its Done can be
    /// tapped. Over a system alert, and with VoiceOver speaking, are not measured (docs/KNOWN_ISSUES.md).
    func testTheCrisisCardShowsOverTheKeyboard() {
        let app = sheetUp()
        let field = importField(app)
        field.tap()
        let keyboardUp = app.keyboards.firstMatch.waitForExistence(timeout: 5)
        app.open(URL(string: "amika://crisis")!)
        let done = cardShown(app, "ways-in-crisis-over-the-keyboard")
        let keyHit = app.keyboards.firstMatch.exists && app.keyboards.firstMatch.isHittable
        print("MEASURE ways-in crisis-over-keyboard keyboard-before=\(keyboardUp) keyboard-hittable-under-card=\(keyHit) done-hittable=\(done.isHittable)")
        XCTAssertFalse(keyHit, "the keyboard is still over the card")
        done.tap()
        let card = app.descendants(matching: .any)["crisisLinkSheet"].firstMatch
        XCTAssertTrue(card.waitForNonExistence(timeout: 10), "Done did not take the card away")
        XCTAssertTrue(field.waitForExistence(timeout: 10), "the sheet under the card did not stay")
    }

    /// Round 49-5, what a simulator can show of VoiceOver: Apple's accessibility audit on the card shown by the link
    /// (labels, contrast, sizes, hit areas). VoiceOver itself speaking is not measured.
    func testTheCrisisCardPassesTheAccessibilityAudit() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"]
        app.launch()
        app.open(URL(string: "amika://crisis")!)
        _ = cardShown(app, "ways-in-crisis-audit")
        try AuditRules.steadyAudit(app, prefix: "AUDIT-WAYSIN", screen: "crisis-card", tabBar: .zero, in: self)
    }

    /// Round 51-1 (a): the link while a sheet is still coming in. amika://memory-file and amika://crisis right after it,
    /// with no wait between; the card is on screen at the end. MEASURE says whether the sheet was already up when the
    /// second link went (if it was, the moment was not produced).
    func testTheCrisisLinkWhileASheetComesIn() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaUITestMemoryLink"]
        app.launch()
        app.open(URL(string: "amika://memory-file")!)
        let sheetAlreadyUp = importField(app).exists
        app.open(URL(string: "amika://crisis")!)
        print("MEASURE ways-in crisis-while-sheet-comes-in sheet-already-up=\(sheetAlreadyUp)")
        _ = cardShown(app, "ways-in-crisis-while-a-sheet-comes-in")
        settled(app, "ways-in-crisis-while-a-sheet-comes-in-end")
    }

    /// Round 51-1 (b): the link while a sheet is on its way out. The import sheet's Done, then amika://crisis at once;
    /// the card is on screen at the end. MEASURE says whether the sheet was still there when the link went.
    func testTheCrisisLinkWhileASheetGoes() {
        let app = sheetUp()
        app.buttons["keepMemoryDone"].firstMatch.tap()
        let sheetStillThere = importField(app).exists
        app.open(URL(string: "amika://crisis")!)
        print("MEASURE ways-in crisis-while-sheet-goes sheet-still-there=\(sheetStillThere)")
        _ = cardShown(app, "ways-in-crisis-while-a-sheet-goes")
        settled(app, "ways-in-crisis-while-a-sheet-goes-end")
    }

    /// Round 51-1 (c): the card is up over a sheet and the app closes that sheet by itself (a second file opened in
    /// Amika replaces the import sheet, so the first goes). The card stays, or comes back, with Done never tapped.
    /// MEASURE says whether the card was seen gone in between (a presented card was, and never came back: Compile
    /// 49023911059).
    func testTheCardStaysWhenTheAppClosesTheSheetUnderIt() {
        let app = sheetUp()
        app.open(URL(string: "amika://crisis")!)
        let card = app.descendants(matching: .any)["crisisLinkSheet"].firstMatch
        _ = cardShown(app, "ways-in-crisis-before-the-sheet-goes")
        app.open(URL(string: "amika://memory-file")!)
        let left = card.waitForNonExistence(timeout: 3)
        print("MEASURE ways-in crisis-sheet-under-closed card-seen-gone=\(left)")
        _ = cardShown(app, "ways-in-crisis-after-the-sheet-went")
        settled(app, "ways-in-crisis-after-the-sheet-went-end")
    }

    // MARK: - Helpers

    /// Two seconds on, the card is still on screen with Done in reach (nothing undid it after it came).
    private func settled(_ app: XCUIApplication, _ name: String) {
        sleep(2)
        let card = app.descendants(matching: .any)["crisisLinkSheet"].firstMatch
        let done = app.buttons["crisisLinkDone"].firstMatch
        let still = card.exists && done.exists && done.isHittable
        shot(app, name)
        if !still { tree(app, name) }
        XCTAssertTrue(still, "the card did not stay on screen")
    }

    /// The app with the import sheet up (amika://memory-file, a made-up file).
    private func sheetUp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaUITestMemoryLink"]
        app.launch()
        app.open(URL(string: "amika://memory-file")!)
        let up = importField(app).waitForExistence(timeout: 15)
        if !up { tree(app, "no-import-sheet") }
        XCTAssertTrue(up, "the import sheet did not open")
        return app
    }

    private func importField(_ app: XCUIApplication) -> XCUIElement {
        app.secureTextFields["keepMemoryImportPassphrase"].firstMatch
    }

    /// The card is on screen with its Done in reach; returns Done.
    private func cardShown(_ app: XCUIApplication, _ name: String) -> XCUIElement {
        let card = app.descendants(matching: .any)["crisisLinkSheet"].firstMatch
        let shown = card.waitForExistence(timeout: 10)
        shot(app, name)
        if !shown { tree(app, name) }
        XCTAssertTrue(shown, "the crisis card did not show")
        let done = app.buttons["crisisLinkDone"].firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 5) && done.isHittable, "the card's Done is not on screen")
        return done
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// The screen's elements in the job log, a line each (only MEASURE lines reach it), on a miss.
    private func tree(_ app: XCUIApplication, _ name: String) {
        for line in app.debugDescription.components(separatedBy: "\n").prefix(80) {
            print("MEASURE ways-in-tree \(name) \(line)")
        }
    }
}
