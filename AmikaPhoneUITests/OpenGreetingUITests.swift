// Runs on the macOS CI runner (Compile's probe); not compiled in the Linux container.
import XCTest

/// She greets them on open (docs/briefs/alive-phone.md, step 2; D-27810): Home's bubble holds her greeting, not the
/// empty Chat's prompt, soon after the app opens. No mind in a UI test: her rule-built line for the moment
/// (OpenGreeting.fallback, tested with every moment in AmikaCore). `-AmikaGreet` lets her greet under `-AmikaUITest`;
/// no real hour is read for the check (R-024).
final class OpenGreetingUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testSheGreetsThemWhenTheAppOpens() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaGreet", "-AmikaPetState", "idle", "-AmikaHour", "14"]
        app.launch()
        let bubble = app.descendants(matching: .any)["homeHerLine"].firstMatch
        XCTAssertTrue(bubble.waitForExistence(timeout: 60), "no bubble on Home")
        // Poll until her greeting replaces the empty Chat's prompt, bounded at 600 s.
        let empty = "Say Hi to Amika to start"
        let started = Date()
        while bubble.label.contains(empty) && Date().timeIntervalSince(started) < 600 {
            Thread.sleep(forTimeInterval: 0.5)
        }
        let greetings = ["You're back", "Good morning", "Hi!", "Good evening", "Hey, you're up late"]
        print("OPEN-GREETING '\(bubble.label)' after \(String(format: "%.1f", Date().timeIntervalSince(started))) s")
        XCTAssertFalse(bubble.label.contains(empty), "she did not greet them")
        XCTAssertTrue(greetings.contains { bubble.label.contains($0) }, "not a greeting: \(bubble.label)")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "open-greeting"
        shot.lifetime = .keepAlways
        add(shot)
        // Back from the background within minutes: no second greeting (OpenGreeting.minGap), her line stays one.
        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssertTrue(bubble.waitForExistence(timeout: 60))
        let lines = app.descendants(matching: .any).matching(identifier: "homeHerLine")
        XCTAssertEqual(lines.count, 1, "a second greeting within minutes")
    }
}
