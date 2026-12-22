// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
// docs/briefs/phone-hands.md: with no Bridge (-AmikaUITest has none), "remind me at 6 to call the plumber" is booked
// on the iPhone as a notification and she confirms it. Her "Okay" comes only once iOS lists the notification as
// pending (PhoneHands.notify), so the line is the proof; then she lists it and cancels it, which leaves nothing behind.
// The sentence is made up.
import XCTest

final class PhoneHandsUITests: XCTestCase {
    private func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func labelled(_ app: XCUIApplication, _ text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    private func send(_ app: XCUIApplication, _ text: String) {
        let input = element(app, "chatInput")
        XCTAssertTrue(input.waitForExistence(timeout: 10), "Chat has no input field")
        input.tap()
        input.typeText(text)
        let send = element(app, "chatSend")
        XCTAssertTrue(send.waitForExistence(timeout: 5), "no Send button once text is typed")
        send.tap()
    }

    /// Waits for her line, answering the notifications prompt as a user would (Allow) when iOS shows it.
    private func waitFor(_ app: XCUIApplication, _ text: String, timeout: TimeInterval) -> Bool {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let line = labelled(app, text)
        let end = Date().addingTimeInterval(timeout)
        while Date() < end {
            if line.exists { return true }
            for label in ["Allow", "Allow While Using App"] where springboard.alerts.buttons[label].exists {
                springboard.alerts.buttons[label].tap()
            }
            Thread.sleep(forTimeInterval: 0.3)
        }
        return line.exists
    }

    private func screenshot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testAReminderIsBookedWithNoBridgeAndSheConfirmsIt() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"]
        app.launch()
        app.tabBars.buttons["Chat"].tap()

        send(app, "remind me at 6 to call the plumber")
        let booked = waitFor(app, "to call the plumber.", timeout: 20)
        screenshot(app, "phone-hands-reminder")
        XCTAssertFalse(labelled(app, "notifications are off for Amika").exists,
                       "notifications were refused on this simulator before this test: nothing could be booked")
        XCTAssertTrue(booked, "no confirmation: the reminder was not booked as a pending notification")
        XCTAssertTrue(labelled(app, "I'll remind you").exists, "her line must confirm the reminder")

        // She knows what she booked, and cancelling it leaves no notification behind.
        send(app, "What reminders do I have?")
        XCTAssertTrue(waitFor(app, "You have one reminder", timeout: 10), "she must list the reminder she booked")
        send(app, "Cancel my reminders")
        XCTAssertTrue(waitFor(app, "I cancelled your reminder", timeout: 10), "she must cancel it")
        screenshot(app, "phone-hands-cancelled")
    }

    /// remind-me item 1: the reminder she booked arrives as hers, in her words. Booked a minute ahead, then the app goes
    /// to the background and the test polls the Home Screen for the delivered banner (R-97200: polled, bounded at
    /// 600 s). Her line names what they asked for; the screenshot is the proof of a delivered notification. Made up.
    func testHerReminderIsDeliveredInHerWords() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"]
        app.launch()
        app.tabBars.buttons["Chat"].tap()

        send(app, "remind me in 1 minute to water the made-up fern")
        XCTAssertTrue(waitFor(app, "to water the made-up fern.", timeout: 20), "the reminder was not booked")
        XCUIDevice.shared.press(.home)
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let banner = springboard.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "water the made-up fern")).firstMatch
        let end = Date().addingTimeInterval(600)
        while Date() < end && !banner.exists { Thread.sleep(forTimeInterval: 0.5) }
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "remind-me-delivered"
        shot.lifetime = .keepAlways
        add(shot)
        XCTAssertTrue(banner.exists, "her reminder's notification was not delivered")
        // Her line opens with the time in one of her ways ("It's 8:56.", "Hey, it's 1:51."; HerReminder.Style)
        XCTAssertTrue(banner.label.lowercased().contains("it's "), "the notification must be her line: \(banner.label)")
        XCTAssertFalse(banner.label.contains("Reminder: "), "the old plain wording must not come back")
    }

    /// Round 30: the Undo button beside her line takes the booking back, within 10 s, once; then it is gone.
    func testUndoOnHerLineTakesTheBookingBack() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"]
        app.launch()
        app.tabBars.buttons["Chat"].tap()

        send(app, "remind me at 7 to water the ferns")
        XCTAssertTrue(waitFor(app, "to water the ferns.", timeout: 20), "the reminder was not booked")
        screenshot(app, "phone-hands-undo-line")  // her line as it showed, before the Undo is looked for
        let undo = element(app, "handsUndo")
        XCTAssertTrue(undo.waitForExistence(timeout: 5), "no Undo button beside her line")
        screenshot(app, "phone-hands-undo-button")
        undo.tap()
        XCTAssertTrue(waitFor(app, "Okay, undone: I cancelled the reminder I just set.", timeout: 10), "Undo must take the booking back")
        XCTAssertFalse(element(app, "handsUndo").exists, "an undo cannot be undone: the button goes")
        // Her answer to THIS list request, then whether the ferns are in it. Not "You have one reminder" alone: what she
        // booked is a file that outlives a launch (PhonePrivateFiles), so on a shard's simulator another test's
        // reminder can still be listed (ci-green: run 50477846239 failed here once and passed on its retry). The
        // answers already on screen are counted first, so an older one cannot stand in for hers, and no answer fails.
        let answers = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@ OR label BEGINSWITH %@", "You have", "You don't have"))
        let before = answers.count
        send(app, "What reminders do I have?")
        let end = Date().addingTimeInterval(600)  // R-97200: polled, bounded at 600 s
        while Date() < end && answers.count <= before { Thread.sleep(forTimeInterval: 0.5) }
        XCTAssertGreaterThan(answers.count, before, "she must answer the list request after the undo")
        guard answers.count > before else { return }
        let answer = answers.element(boundBy: answers.count - 1)
        print("MEASURE HANDS-UNDO list after the undo: '\(answer.label)'")
        XCTAssertFalse(answer.label.contains("water the ferns"), "nothing may stay booked after the undo: \(answer.label)")
        screenshot(app, "phone-hands-undone")
    }
}
