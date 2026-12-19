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

    /// Not flagged, and she said something (done, or AGENT.md's switch says it is off: either is her answer).
    private func answered(_ summary: String) {
        XCTAssertTrue(summary.hasPrefix("flagged=no "), summary)
        XCTAssertFalse(spoken(summary).isEmpty, "an empty reply: \(summary)")
    }

    func testAddReminder() {
        let (app, summary) = run("reminder|water the ferns|at 4pm", "add-reminder")
        answered(summary)
        // Its detail screen, where the reminder was set (the hands may be switched off in a fresh simulator).
        app.tabBars.buttons["Memory"].firstMatch.tap()
        let section = app.descendants(matching: .any)["memoryReminders"].firstMatch
        let listed = section.waitForExistence(timeout: 10)
        print("MEASURE ways-in siri-reminder-listed=\(listed)")
        if listed {
            let row = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'memoryReminder-'")).firstMatch
            if row.waitForExistence(timeout: 10) {
                row.tap()
                let detail = app.descendants(matching: .any)["reminderDetail"].firstMatch
                XCTAssertTrue(detail.waitForExistence(timeout: 30), "the reminder's detail screen did not open")
                shot(app, "ways-in-siri-reminder-detail")
            }
        }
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
