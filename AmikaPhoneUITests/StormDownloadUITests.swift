// Runs on the macOS runner (.github/workflows/stability.yml, job product-bar); not compiled in the Linux container.
import XCTest
import AmikaCore

/// The product bar's download journey (the lead's bar, D-27810; .github/scripts/storm_bar.py judges its lines): her real
/// mind, as pinned in PhoneModels/phone_models.json, downloaded by the Release app from its pinned https host, paused at
/// its first bytes of her mind (past her voice, fetched first) and resumed, to "Her mind is on this iPhone.". The job removes the small seeded mind first
/// (storm_seed_mind.py --remove), so the card asks as on a fresh install. The app fetches only over https from Hugging
/// Face (PhoneModelManifest.isFetchable, allowsRedirect), so no local server can stand in without a change to the app.
/// Cellular: the simulator has no cellular network, so the Wi-Fi-only rule is printed NOT-MEASURED here; it is
/// MindDownloadGate's, tested on Linux (ModelFetchTests). Every wait polls for its event, bounded at 600 s (R-97200).
/// Lines: `STORM-BAR download ...`.
final class StormDownloadUITests: XCTestCase {
    private var env: [String: String] { ProcessInfo.processInfo.environment }

    override func setUpWithError() throws {
        continueAfterFailure = true
        try StormRealPathUITests.onlyInStability(env)
    }

    @discardableResult
    private func poll(_ app: XCUIApplication, until done: () -> Bool) -> Bool {
        let started = Date()
        while Date().timeIntervalSince(started) < 600 {
            if app.state == .notRunning { return false }
            if app.state == .runningForeground, done() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        }
        return false
    }

    /// Past her voice's share of the line: her mind's own bytes are coming.
    static let mindBytesFrom = 5

    /// The percent in "Downloading her mind: 42% of 2.5 GB" (MindDownloadText.progress); nil for any other line.
    static func percent(_ line: String) -> Int? {
        guard line.hasPrefix("Downloading her mind: "), let end = line.firstIndex(of: "%") else { return nil }
        return Int(line[line.index(line.startIndex, offsetBy: "Downloading her mind: ".count)..<end])
    }

    func testHerMindDownloadsPausesAndResumes() {
        let app = XCUIApplication()  // the app as the person's iPhone runs it (STORM_APP_ARGS: the stage log only)
        app.launchArguments += StormRealPathUITests.appArguments(env)
        app.launchEnvironment.merge(StormRealPathUITests.appEnvironment(env)) { _, new in new }
        let started = Date()
        func ms() -> Int { Int(Date().timeIntervalSince(started) * 1000) }
        app.launch()
        let status = app.descendants(matching: .any).matching(identifier: "mindDownloadStatus").firstMatch
        /// The card's status line, "" while it is not on screen (reading an absent element's label fails the test).
        func line() -> String { status.exists ? status.label : "" }
        var pausedAt: Int?
        var resumedFrom: Int?
        var ready = false
        var cellularOff = false
        var lastLine = ""
        /// Prints the status line each time it changes (a percent, a pause, a failure), with when.
        func noteProgress() {
            let now = line()
            guard now != lastLine else { return }
            lastLine = now
            print("STORM-BAR download progress status=\"\(now)\" ms=\(ms())")
        }
        func end(_ reason: String?) {
            if let reason {
                print("STORM-BAR download stuck reason=\(reason) status=\"\(line())\" ms=\(ms())")
                let attachment = XCTAttachment(screenshot: app.screenshot())
                attachment.name = "storm-bar-download-stuck"
                attachment.lifetime = .keepAlways
                add(attachment)
            }
            print("STORM-NOT-MEASURED download cellular: the simulator has no cellular network (MindDownloadGate's "
                  + "Wi-Fi-only rule is tested on Linux, ModelFetchTests)")
            print("STORM-BAR download end ready=\(ready) paused-at=\(pausedAt ?? -1) resumed-from=\(resumedFrom ?? -1) "
                  + "cellular-default-off=\(cellularOff) alive=\(app.state != .notRunning) ms=\(ms())")
        }
        guard poll(app, until: { app.tabBars.buttons["Settings"].exists }) else { return end("no-settings-tab") }
        SettingsNav.open(.mind, in: app)
        let link = app.buttons["mindDownloadLink"].firstMatch
        Reach.element(link, in: app)
        guard link.exists else { return end("no-download-row") }
        print("STORM-BAR download row=\"\(link.label)\"")
        link.tap()
        let start = app.buttons["mindDownloadStart"].firstMatch
        guard poll(app, until: { start.exists || line() == MindDownloadText.ready }) else {
            return end("no-download-button")
        }
        guard start.exists else { return end("her-mind-already-on-this-iphone-before-the-download") }
        let cellular = app.switches["mindDownloadCellular"].firstMatch
        cellularOff = cellular.exists && (cellular.value as? String) == "0"
        Reach.element(start, in: app)
        start.tap()
        print("STORM-BAR download started ms=\(ms())")

        // Pause once her mind's own bytes come: her voice (about 95 MB, 3.5% of the line) is fetched first
        // (MindDownload.start), so a pause under 5% tests her voice's resume, not her mind's background transfer.
        // Every change of the line is printed, so a stall shows where it began.
        let pause = app.buttons["Pause"].firstMatch
        guard poll(app, until: {
            noteProgress()
            return (pause.exists && (Self.percent(line()) ?? 0) >= Self.mindBytesFrom) || line() == MindDownloadText.ready
                || app.buttons["Try again"].exists
        }) else { return end((Self.percent(line()) ?? 0) > 0 ? "no-mind-bytes-within-600-s" : "no-progress-within-600-s") }
        if line() == MindDownloadText.ready { ready = true; return end("ended-before-pause-could-be-tapped") }
        if app.buttons["Try again"].exists { return end("failed-before-pause") }
        pause.tap()
        let resume = app.buttons["Resume"].firstMatch
        guard poll(app, until: { resume.exists || line() == MindDownloadText.ready }) else {
            return end("pause-did-not-stop-the-download")
        }
        if !resume.exists { ready = true; return end("ended-before-pause-took-effect") }
        pausedAt = Self.percent(line())
        print("STORM-BAR download paused at=\(pausedAt ?? -1) ms=\(ms())")

        resume.tap()
        guard poll(app, until: {
            noteProgress()
            return (Self.percent(line()).map { $0 != pausedAt } ?? false) || line() == MindDownloadText.ready
                || app.buttons["Try again"].exists
        }) else { return end("no-progress-after-resume") }
        resumedFrom = Self.percent(line()) ?? (line() == MindDownloadText.ready ? 100 : nil)
        print("STORM-BAR download resumed from=\(resumedFrom ?? -1) ms=\(ms())")
        guard poll(app, until: { noteProgress(); return line() == MindDownloadText.ready || app.buttons["Try again"].exists }) else {
            return end("not-on-this-iphone-within-600-s-of-resume")
        }
        ready = line() == MindDownloadText.ready
        end(ready ? nil : "failed-after-resume")
        XCTAssertTrue(ready, "her mind did not finish downloading")
    }
}
