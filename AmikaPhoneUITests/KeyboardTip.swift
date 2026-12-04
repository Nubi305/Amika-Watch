// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// The keyboard's first-use tip ("Speed up your typing by sliding your finger ...", with a Continue button). It can
/// stay on screen after the keyboard has gone and cover the app: in CI run 47246593839 it sat over Settings' Delete
/// All button (hittable=false, no alert after the tap). Shared by every test that reaches a screen after a keyboard
/// has been up. Only the tip's own Continue is tapped (onboarding has a Continue of its own): the Continue button
/// with no identifier at or below the tip's text, and only while it is there and hittable, since XCTest's own
/// interruption handling can take the tip away under the tap (runs 46999081091, 47040633621).
enum KeyboardTip {
    static let text = "Speed up your typing"

    /// True when a tip was found and tapped away.
    @discardableResult
    static func dismiss(_ app: XCUIApplication, wait: TimeInterval = 0) -> Bool {
        let tipText = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", text)).firstMatch
        guard tipText.waitForExistence(timeout: wait) else { return false }
        let top = tipText.frame.minY
        let continues = app.buttons.matching(NSPredicate(format: "label == %@ AND identifier == %@", "Continue", ""))
        let tip = continues.allElementsBoundByIndex.first { $0.exists && $0.frame.minY >= top - 1 }
        print("AUDIT-KEYBOARD-TIP showing at y \(Int(top)); Continue \(tip.map { "at \($0.frame)" } ?? "not found")")
        guard let tip, tip.isHittable else { return false }
        tip.tap()
        let gone = tipText.waitForNonExistence(timeout: 3)
        print("AUDIT-KEYBOARD-TIP \(gone ? "dismissed" : "still showing after Continue")")
        return gone
    }
}
