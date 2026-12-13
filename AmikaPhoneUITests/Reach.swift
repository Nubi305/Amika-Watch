// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// Brings an element into the band between the bars with short, slow, held drags, either way.
///
/// Not `app.swipeUp()` in a loop: a swipe flings, and at the largest text size one swipe can carry a row from below
/// the fold to above the top bar, where a lazy list drops it; a loop that only swipes up never sees it again (nightly
/// 49032989540, job 150821253557: "No matches found" for settingsGroup.mind and settingsGroup.voice after six swipes
/// up). Here a target that exists above the band is dragged back down, one below it or under the tab bar up; one that
/// does not exist yet goes the way `below` says, or, with no hint, down the list first and up once the list stops
/// moving. Each drag ends when the screen is still (AuditRules.waitStill, bounded at 600 s; no fixed sleeps, F-ci-123).
enum Reach {
    /// The visible band: below the navigation bar, above the tab bar.
    static func band(_ app: XCUIApplication) -> (top: CGFloat, bottom: CGFloat) {
        let window = app.windows.firstMatch.exists ? app.windows.firstMatch.frame : app.frame
        let nav = app.navigationBars.firstMatch
        let top = nav.exists ? max(window.minY, nav.frame.maxY) : window.minY + 60
        let bar = AuditRules.tabBarFrame(app)
        let bottom = bar.isEmpty ? window.maxY - 40 : bar.minY
        return (top, max(top + 1, bottom))
    }

    /// The element's frame from one snapshot, or nil when it is not in the hierarchy (a lazy row can go between an
    /// `exists` and a `frame` read; DynamicTypeUITests.scrollIntoReach).
    static func frame(of element: XCUIElement) -> CGRect? {
        let frame: CGRect? = MainActor.assumeIsolated { (try? element.snapshot())?.frame }
        guard let frame, !frame.isEmpty else { return nil }
        return frame
    }

    /// Whether the element's middle is inside the band and it can be tapped.
    static func inBand(_ element: XCUIElement, _ app: XCUIApplication) -> Bool {
        guard let f = frame(of: element) else { return false }
        let b = band(app)
        return f.midY > b.top && f.midY < b.bottom && element.exists && element.isHittable
    }

    /// One short drag, about a fifth of the window, in the left margin (x 8), slow and held so the list does not coast.
    /// `up`: the content moves up, so what is further down comes into view.
    static func drag(_ app: XCUIApplication, up: Bool) {
        let window = app.windows.firstMatch.exists ? app.windows.firstMatch.frame : app.frame
        let b = band(app)
        let span = max(40, min(window.height / 5, b.bottom - b.top - 60))
        let y = up ? b.bottom - 20 : b.top + 20
        let start = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 8, dy: y))
        start.press(forDuration: 0.2, thenDragTo: start.withOffset(CGVector(dx: 0, dy: up ? -(span + 12) : span + 12)),
                    withVelocity: .slow, thenHoldForDuration: 0.5)
    }

    /// Drags until `target` is in the band and hittable, at most `drags` times. True once it is.
    /// - Parameter below: for a target not in the hierarchy, whether it is further down (true), further up (false) or
    ///   not known (nil), asked before each drag.
    @discardableResult
    static func element(_ target: XCUIElement, in app: XCUIApplication, drags: Int = 12,
                        below: (() -> Bool?)? = nil) -> Bool {
        var up = true
        for _ in 0..<drags {
            if inBand(target, app) { return true }
            var guessing = false
            if let f = frame(of: target) {
                up = f.midY > band(app).top  // in or below the band (under the tab bar too): up; above it: down
            } else if let hint = below?() {
                up = hint
            } else {
                guessing = true
            }
            let before = AuditRules.frames(app)
            drag(app, up: up)
            AuditRules.waitStill(app)
            // An end of the list: nothing moved. Look the other way.
            if guessing, !AuditRules.movement(from: before, to: AuditRules.frames(app)).moved { up.toggle() }
        }
        return inBand(target, app)
    }
}
