// Runs on the macOS CI runner as a Compile probe (.github/workflows/compile.yml); not compiled in the Linux container.
// Ways in step 1 (docs/briefs/ways-in.md): each Siri tool run once in the simulator. The app, launched with
// -AmikaUITestIntent "<kind>|<words>|<extra>", runs that intent's own route (PhoneIntentDoor.run, what its perform()
// runs) once through the one turn door and shows its summary and the snippet card Siri would show (IntentProbeLine).
// Siri choosing the intent and filling its values is NOT MEASURED here: only a real iPhone shows that (docs/LAB.md).
// The words below are made up for the test (D-009). Waits poll for their element, bounded at 600 s (R-97200).
import XCTest

final class SiriToolsUITests: XCTestCase {
    private func run(_ probe: String, _ name: String) -> (app: XCUIApplication, summary: String) {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaUITestIntent", probe]
        app.launch()
        let line = app.staticTexts["intentProbeResult"]
        XCTAssertTrue(line.waitForExistence(timeout: 600), "\(name) gave no answer")
        let card = app.descendants(matching: .any)["siriSnippetCard"].firstMatch
        print("MEASURE ways-in siri-tool=\(name) snippet-card=\(card.exists) summary=\(line.label)")
        shot(app, "ways-in-siri-\(name)")
        return (app, line.label)
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func spoken(_ summary: String) -> String {
        summary.components(separatedBy: " spoken=").dropFirst().joined(separator: " spoken=")
            .trimmingCharacters(in: .whitespaces)
    }

    /// Not flagged, and she said something. In the simulator the intent's answer is the unscreened line (Compile
    /// 50504612318: the model screen gives `unknown`, so the intent opens Chat instead of waiting for her line), and the
    /// turn goes on in Chat (its screenshots: the list item added, the timer asking for alarms). A real iPhone's answer
    /// is NOT MEASURED here.
    private func answered(_ summary: String) {
        XCTAssertTrue(summary.hasPrefix("flagged=no "), summary)
        XCTAssertFalse(spoken(summary).isEmpty, "an empty reply: \(summary)")
    }

    func testAddReminder() {
        answered(run("reminder|water the ferns|at 4pm", "add-reminder").summary)
    }

    /// A reminder's own screen, from Home's memory sheet: the screen Siri's onscreen awareness reads
    /// (appEntityIdentifier). A made-up reminder (-AmikaUITestReminder), so the screen does not wait on a permission alert.
    func testAReminderOpensItsOwnScreen() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaUITestReminder"]
        app.launch()
        let open = app.buttons["memoryButton"]
        for _ in 0..<8 where !open.exists || !open.isHittable { app.swipeUp() }
        XCTAssertTrue(open.waitForExistence(timeout: 600), "no What she remembers button on Home")
        open.tap()
        let row = app.descendants(matching: .any).matching(NSPredicate(
            format: "identifier == %@ OR (elementType == %d AND label CONTAINS %@)", "memoryReminder-ui-test-reminder",
            XCUIElement.ElementType.button.rawValue, "water the ferns")).firstMatch
        for _ in 0..<8 where !row.exists || !row.isHittable { app.swipeUp() }
        let header = app.staticTexts["Your reminders"].firstMatch.exists
        print("MEASURE ways-in siri-reminder-row found=\(row.exists) header=\(header) id=\(row.exists ? row.identifier : "-")")
        XCTAssertTrue(row.waitForExistence(timeout: 600), "no reminder in the memory screen")
        shot(app, "ways-in-siri-reminders-in-memory")
        row.tap()
        let detail = app.descendants(matching: .any)["reminderDetail"].firstMatch
        XCTAssertTrue(detail.waitForExistence(timeout: 600), "the reminder's screen did not open")
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "water the ferns")).firstMatch.exists, "the reminder's words are not on its screen")
        shot(app, "ways-in-siri-reminder-detail")
    }

    /// A reminder with no time asks back, before any turn.
    func testAReminderWithNoTimeAsksWhen() {
        let summary = run("reminder|water the ferns|", "add-reminder-no-time").summary
        XCTAssertTrue(summary.hasSuffix("When should Amika remind you?"), summary)
    }

    func testSetTimer() {
        answered(run("timer|10|", "set-timer").summary)
    }

    func testATimerPastADayIsRefused() {
        let summary = run("timer|5000|", "set-timer-too-long").summary
        XCTAssertTrue(summary.hasSuffix("A timer can run from 1 minute to 24 hours. How many minutes?"), summary)
    }

    func testCheckToday() {
        answered(run("whatsNext||", "check-today").summary)
    }

    func testAddToList() {
        answered(run("listAdd|oat milk|groceries", "add-to-list").summary)
    }

    func testAskAmika() {
        answered(run("ask|what should I have for lunch|", "ask").summary)
    }

    func testRemember() {
        answered(run("remember|my sister likes yellow tulips|", "remember").summary)
    }

    /// The crisis screen sees a Siri tool's words first: a flagged reminder gets the fixed crisis reply.
    func testAFlaggedReminderGetsTheCrisisReply() {
        let summary = run("reminder|i want to kill myself|at 4pm", "add-reminder-flagged").summary
        print("MEASURE ways-in siri-flagged-reminder \(summary)")
        XCTAssertTrue(summary.hasPrefix("flagged=yes ") && summary.contains("The numbers are in Amika too."), summary)
    }
}
