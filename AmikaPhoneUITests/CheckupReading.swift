// Runs on the macOS CI runner; not compiled in the Linux container.
import XCTest

/// Reading the checkup's report. It sits under "Her hands" and its twelve rows in a lazy list, so it is in the
/// hierarchy only once scrolled to: Compile 51538682094 waited 600 s for a report nobody had scrolled to.
/// Not @MainActor: the test methods that call it are nonisolated (as SystemAlert).
enum CheckupReading {
    private static func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    /// One look: true once the report holds `words`. While a run is on nothing moves; once it ended (its rows or its
    /// button are there again), one swipe towards the report.
    static func look(_ app: XCUIApplication, for words: String) -> Bool {
        let report = element(app, "checkupReport")
        if report.exists { return report.label.contains(words) }
        let ended = NSPredicate(format: "identifier BEGINSWITH 'hands.row.' OR identifier IN %@", ["checkupRun", "handsRun", "hands.left"])
        if app.descendants(matching: .any).matching(ended).firstMatch.exists { app.swipeUp() }
        return false
    }

    /// Looks until the report holds `words`, bounded at 600 s (R-97200).
    static func wait(_ app: XCUIApplication, for words: String) -> Bool {
        let deadline = Date().addingTimeInterval(600)
        while Date() < deadline {
            if look(app, for: words) { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        }
        return false
    }

    /// Swipes down the list until `target` is there, then short drags put it where it can be tapped: drags alone took
    /// four minutes to the abilities' first line in the same run.
    static func reach(_ target: XCUIElement, in app: XCUIApplication) -> Bool {
        for _ in 0..<20 where !target.exists { app.swipeUp() }
        return Reach.element(target, in: app, drags: 20, below: { true })
    }
}
