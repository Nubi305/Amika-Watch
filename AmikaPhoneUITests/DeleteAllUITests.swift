// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// Settings > Delete All My Amika Data (spec 20.2, D-29, red team RT-13; review N4, re-review note 6).
/// `-AmikaUITestDeleteBusy` stands in for the Bridge: the first Delete All finds OpenAmika busy, a forced one wipes.
final class DeleteAllUITests: XCTestCase {
    static let confirmation = "This deletes everything Amika keeps, including backups. It cannot be undone."
    static let exportedFiles = "Files you exported with Export her memory are yours: delete them in Files."

    override func setUp() {
        continueAfterFailure = false
    }

    private func openDeleteAll() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-AmikaUITestDeleteBusy"]
        app.launch()
        SettingsNav.open(.privacy, in: app)
        KeyboardTip.dismiss(app, wait: 1)  // left over from an earlier test's keyboard (CI run 47246593839)
        let button = app.buttons["deleteAllButton"]
        var swipes = 0
        while !(button.exists && button.isHittable) && swipes < 10 {
            if KeyboardTip.dismiss(app) { continue }
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(button.exists && button.isHittable, "Delete All is missing from Settings")
        return app
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func ask(_ app: XCUIApplication, typing word: String) {
        // CI run 47230154742: in the first test of this class the alert was not there within 5 s of the tap. The
        // list may still have been coasting from the swipes that reached the button, so the tap is made once it has
        // stopped, the alert is waited for longer, and if it is still missing the screen is printed and the tap is
        // made once more (a tap that missed a moving button, not a missing alert, would show as the button still
        // there and no alert).
        let button = app.buttons["deleteAllButton"]
        Thread.sleep(forTimeInterval: 1)
        KeyboardTip.dismiss(app)
        button.tap()
        let alert = app.alerts["Delete All My Amika Data?"]
        if !alert.waitForExistence(timeout: 15) {
            let alerts = app.alerts.allElementsBoundByIndex.map { "'\($0.label)'" }
            let texts = app.staticTexts.allElementsBoundByIndex.prefix(30).map { "'\($0.label.prefix(40))'" }
            print("AUDIT-DELETEALL no alert 15 s after the tap: alerts=\(alerts) button exists=\(button.exists) hittable=\(button.isHittable) frame=\(button.frame) state=\(app.state.rawValue) texts=\(texts)")
            let missed = XCTAttachment(screenshot: app.screenshot())
            missed.name = "deleteall-no-alert"
            missed.lifetime = .keepAlways
            add(missed)
            KeyboardTip.dismiss(app)
            if button.exists && button.isHittable { button.tap() }
        }
        XCTAssertTrue(alert.waitForExistence(timeout: 10), "no 'Delete All My Amika Data?' alert after tapping Delete All")
        // Waited for, not just checked: on the first launch after install the alert's message came after its title
        // (CI run 47009983251; the second test, same alert, passed).
        // Anywhere in the app, longer: in CI run 47208824525 the first test of this class (first alert after launch)
        // did not find the message under the alert within 5 s, and the next test did. If it is still missing, the
        // alert's texts are printed so the log shows what it said.
        let message = app.staticTexts.matching(NSPredicate(format: "label == %@", Self.confirmation)).firstMatch
        let shown = message.waitForExistence(timeout: 15)
        if !shown {
            let texts = alert.staticTexts.allElementsBoundByIndex.map { "'\($0.label)'" }
            print("AUDIT-DELETEALL alert texts=\(texts) alerts=\(app.alerts.count)")
        }
        XCTAssertTrue(shown, "the confirmation must be D-29 word for word")
        // CI run 46930279185: on the first launch after install the alert's field was not under the alert within 2 s
        // (the second test found it). Look for it in the whole app, longer. Scheduled lead run 47537418155: the first
        // test of the class still found no field within 10 s (title and message were there), and passed on its retry.
        // So 20 s, and if it is still missing, the alert's elements are printed, the alert is closed and asked for
        // once more (as a missing alert is, above).
        func findField(within seconds: TimeInterval) -> XCUIElement {
            var field = app.alerts.firstMatch.textFields.firstMatch
            let deadline = Date().addingTimeInterval(seconds)
            while !field.exists && Date() < deadline {
                if app.textFields.firstMatch.exists { field = app.textFields.firstMatch; break }
                Thread.sleep(forTimeInterval: 0.25)
            }
            return field
        }
        var field = findField(within: 20)
        if !field.exists {
            let parts = alert.descendants(matching: .any).allElementsBoundByIndex.prefix(20)
                .map { "\($0.elementType.rawValue):'\($0.label.prefix(30))'" }
            print("AUDIT-DELETEALL no field 20 s after the alert: alert exists=\(alert.exists) parts=\(parts) keyboards=\(app.keyboards.count)")
            let missed = XCTAttachment(screenshot: app.screenshot())
            missed.name = "deleteall-no-field"
            missed.lifetime = .keepAlways
            add(missed)
            if alert.buttons["Cancel"].exists { alert.buttons["Cancel"].tap() }
            _ = button.waitForExistence(timeout: 5)
            Thread.sleep(forTimeInterval: 1)
            button.tap()
            XCTAssertTrue(alert.waitForExistence(timeout: 15), "no alert when Delete All was tapped again")
            field = findField(within: 20)
        }
        XCTAssertTrue(field.exists, "the alert must ask to type DELETE")
        // The alert's field takes the keyboard by itself; tap it only when no keyboard came. Tapping it anyway lost
        // the field: "No matches found ... Alert ... TextField" (CI run 47172303568, line field.tap()).
        if !app.keyboards.firstMatch.waitForExistence(timeout: 3) { field.tap() }
        // A fresh simulator's first keyboard can show a typing tip over it. Not tapped directly: XCTest's own
        // interruption handling dismissed the tip first and then failed the tap, "no longer valid after interruption
        // handling" (CI run 47040633621). Tapping the field again lets that handling dismiss it, on a target that stays.
        let tip = app.buttons["Continue"]
        if tip.waitForExistence(timeout: 1) { app.textFields.firstMatch.tap() }
        app.typeText(word)  // into whatever has the keyboard: the alert's field
        app.alerts.firstMatch.buttons["Delete"].tap()
    }

    func testTheWrongWordDeletesNothing() {
        let app = openDeleteAll()
        // The footer is ONE Text: DeleteAll.confirmation, a space, DeleteAll.exportedFiles (PhoneViews.swift,
        // DeleteAllSection, since Keep her memory). No element has the first sentence alone as its label, so an exact
        // match on it found nothing and no wait could (Compiles 49033008384 and 49043247179): the footer is matched by
        // how its label begins, and must also carry the exported-files sentence. It sits below the button in a lazy
        // list: a bounded wait, then up to 3 small drags (a fifth of the screen, so the button stays in view for the
        // tap that follows) with a wait after each.
        let footer = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", Self.confirmation)).firstMatch
        var drags = 0
        while !footer.waitForExistence(timeout: drags == 0 ? 5 : 2) && drags < 3 {
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
            start.press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)))
            drags += 1
        }
        XCTAssertTrue(footer.exists, "the footer shows the D-29 text")
        XCTAssertTrue(footer.label.contains(Self.exportedFiles), "the footer says exported files are the person's to delete")
        ask(app, typing: "delete please")
        XCTAssertTrue(app.staticTexts["Type DELETE to confirm"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["deleteAllForceButton"].exists)
    }

    func testABusyAmikaOffersDeleteAnywayWithAWarning() {
        let app = openDeleteAll()
        ask(app, typing: "DELETE")
        XCTAssertTrue(app.staticTexts["Amika is busy - try again in a few seconds, or delete anyway"].waitForExistence(timeout: 30))
        let force = app.buttons["deleteAllForceButton"]
        XCTAssertTrue(force.waitForExistence(timeout: 5), "a busy OpenAmika must offer Delete anyway")
        shot(app, "phone-delete-all-busy")

        // Cancel first: nothing happens.
        force.tap()
        let warning = app.alerts["Delete anyway?"]
        XCTAssertTrue(warning.waitForExistence(timeout: 5))
        XCTAssertTrue(warning.staticTexts["Amika is in the middle of something. Delete anyway stops it and wipes her memory now."].exists)
        warning.buttons["Cancel"].tap()
        XCTAssertTrue(force.waitForExistence(timeout: 5))

        // Then confirm: forced, everything deleted, no more button.
        force.tap()
        XCTAssertTrue(warning.waitForExistence(timeout: 5))
        warning.buttons["Delete anyway"].tap()
        XCTAssertTrue(app.staticTexts["All Amika data deleted"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["deleteAllForceButton"].exists)
        shot(app, "phone-delete-all-forced")
    }
}
