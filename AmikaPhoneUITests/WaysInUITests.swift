// Runs on the macOS CI runner as a Compile probe (.github/workflows/compile.yml); not compiled in the Linux container.
// Ways in (docs/briefs/ways-in.md): Ask run once in the simulator. The app, launched with -AmikaUITestAsk <words>, runs
// Ask's own route (PhoneIntentDoor.run, what AskAmikaIntent.perform runs) once through the one turn door and shows its
// summary (AmikaCore IntentProbe). Siri and Shortcuts do not start it: a system run is NOT MEASURED here.
// The words below are made up for the test.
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
}
