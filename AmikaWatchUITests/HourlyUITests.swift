// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// docs/HOURLY.md: the Watch's scheduled hourly notifications, as planned by AmikaCore HourlyRuntime, in
/// -AmikaUITest mode with a fixed clock (Dec 1, 3:45pm New York, 2 need reply). 4pm-10pm notify, quiet hours
/// 11pm-6am are silent (M3's HourlyNotificationPlan), 7am again. The notifications themselves at :00 are a device check (not measured here).
final class HourlyUITests: XCTestCase {
    func testScheduledHourlyList() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaHourlyList"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 60))
        let first = app.descendants(matching: .any)["hourlySlot-0"]
        XCTAssertTrue(first.waitForExistence(timeout: 15))
        XCTAssertTrue(first.label.contains("It's 4pm. You have 2 that need you: Sarah about dinner"), first.label)
        XCTAssertTrue(app.descendants(matching: .any)["hourlySlot-1"].label.contains("It's 5pm"))
        // 11pm (row 7): the view is a plain stack, so the row exists without scrolling (CI run 46831206889: the
        // lazy List kept it out of the hierarchy even after swipes).
        let quiet = app.descendants(matching: .any)["hourlySlot-7"]
        XCTAssertTrue(quiet.waitForExistence(timeout: 5))
        XCTAssertTrue(quiet.label.contains("Silent: quiet hours"), quiet.label)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "watch-hourly-schedule"
        shot.lifetime = .keepAlways
        add(shot)
    }
}
