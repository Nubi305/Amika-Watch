// Runs on the macOS CI runner (Compile's probe); not compiled in the Linux container.
import XCTest

/// awake-2 step 6 (D-27853; AmikaCore ReminderSaid): a reminder comes due with the app open and she says it in Chat
/// as a line of hers, with its own words. `-AmikaUITestReminderDue` makes a made-up reminder come due 3 s after Home
/// shows (no notification in a UI test). The wait polls for the line, bounded at 600 s (R-97200).
final class ReminderSaidUITests: XCTestCase {
    func testAReminderThatComesDueIsSaidInChatWithItsWords() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaUITestReminderDue", "-AmikaHour", "14"]
        app.launch()
        app.tabBars.buttons["Chat"].tap()
        let line = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "This is a test.")).firstMatch
        let started = Date()
        while !line.exists && Date().timeIntervalSince(started) < 600 { Thread.sleep(forTimeInterval: 0.25) }
        XCTAssertTrue(line.exists, "her line for the reminder is not in Chat")
        XCTAssertTrue(line.label.contains("It's "), "the line does not say the time: \(line.label)")
        XCTAssertFalse(line.label.contains("Amika has a reminder for you"), "the placeholder, not the reminder's words")
    }
}
