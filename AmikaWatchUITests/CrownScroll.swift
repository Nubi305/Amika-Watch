// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// Scrolling a Watch screen with the Digital Crown, in small steps (watch-ui-green).
///
/// Why the Crown and not swipes: Home's first screen is now her clock and face, and a drag that starts there lands on
/// her hold area (lead run 47019368397: 16 short drags never made "Tap to Talk" hittable). And a swipe flings: on the
/// Ultra, Settings' swipes went past "Amika at :00" to the bottom of the list (Version, Lab), and a watchOS List builds
/// rows lazily, so the row was no longer in the tree to be found. The Crown touches nothing on screen, and small steps
/// with a check after each cannot jump over a row; when the bottom is passed it turns back up.
enum CrownScroll {
    /// Turns the Crown down in small steps until `element` exists and is hittable, then back up if it was not found.
    /// `up`: the element is known to be above what shows, so the turns go up first (each step re-reads the app's tree,
    /// and on a slow CI simulator twenty steps the wrong way cost minutes: NeedsYouWatchUITests, ci-green).
    @discardableResult
    static func reach(_ element: XCUIElement, step: CGFloat = 0.2, steps: Int = 20, up: Bool = false) -> Bool {
        func ready() -> Bool { element.exists && element.isHittable }
        if ready() { return true }
        let first: CGFloat = up ? -step : step
        for _ in 0..<steps {
            XCUIDevice.shared.rotateDigitalCrown(delta: first)
            if ready() { return true }
        }
        for _ in 0..<(steps * 2) {
            XCUIDevice.shared.rotateDigitalCrown(delta: -first)
            if ready() { return true }
        }
        return ready()
    }
}
