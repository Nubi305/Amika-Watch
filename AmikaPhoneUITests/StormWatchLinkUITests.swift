// Runs on the macOS runner (.github/workflows/stability.yml, job product-bar); not compiled in the Linux container.
import XCTest

/// The product bar's Watch journey, the iPhone's side (the lead's question: is WatchConnectivity activated, the Watch
/// paired, the Watch app installed, the Watch reachable?): Settings > About & Debug shows WCSession as the iPhone sees
/// it (WatchLinkRows, WatchLinkStatus.rows: "WatchConnectivity", "Watch paired", "Watch app installed", "Watch
/// reachable", and WatchLinkStatus.problem). Runs right after StormWatchBarUITests, with the Watch app opened again by
/// the job. Waits poll for their event, bounded at 600 s (R-97200). Lines: `STORM-WATCHLINK iphone ...`.
final class StormWatchLinkUITests: XCTestCase {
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

    /// The rows' titles, in the order WatchLinkStatus.rows gives them.
    static let titles = ["WatchConnectivity", "Watch paired", "Watch app installed", "Watch reachable"]

    func testWatchLinkAsTheIPhoneSeesIt() {
        let app = XCUIApplication()  // the app as the person's iPhone runs it (STORM_APP_ARGS: the stage log only)
        app.launchArguments += StormRealPathUITests.appArguments(env)
        app.launchEnvironment.merge(StormRealPathUITests.appEnvironment(env)) { _, new in new }
        app.launch()
        let any = app.descendants(matching: .any)
        guard poll(app, until: { app.tabBars.buttons["Settings"].exists }) else {
            print("STORM-WATCHLINK iphone end read=false reason=no-settings-tab")
            return XCTFail("Settings not reached")
        }
        SettingsNav.open(.about, in: app)
        let first = any.matching(NSPredicate(format: "label BEGINSWITH %@", Self.titles[0])).firstMatch
        Reach.element(first, in: app)
        // Activation is asynchronous: wait until it has an answer (anything but "Not started").
        let answered = poll(app, until: { first.exists && !first.label.contains("Not started") })
        var values: [String] = []
        for title in Self.titles {
            let row = any.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
            Reach.element(row, in: app)
            let label = row.exists ? row.label : ""
            // "Watch paired, Yes" -> "Yes" (the row combines its title and value).
            let value = label.hasPrefix(title) ? String(label.dropFirst(title.count)).trimmingCharacters(in: CharacterSet(charactersIn: ", ")) : "none"
            values.append(value.isEmpty ? "none" : value)
        }
        let problem = any.matching(identifier: "watchLinkProblem").firstMatch
        let problemText = problem.exists ? problem.label : ""
        print("STORM-WATCHLINK iphone wcsession=\"\(values[0])\" paired=\"\(values[1])\" app-installed=\"\(values[2])\" "
              + "reachable=\"\(values[3])\" problem=\"\(problemText)\" answered=\(answered)")
        print("STORM-WATCHLINK iphone end read=true")
    }
}
