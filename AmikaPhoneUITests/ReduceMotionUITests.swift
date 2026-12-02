// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import UIKit
import XCTest

/// Spec 16.9, 21.7 (ci-guards, docs/TESTING.md): with Reduce Motion on, Amika's avatar does not animate: two pictures
/// of her taken 1.5 s apart are identical. The UI test runner shares the simulator's accessibility settings, so this
/// runs only where Reduce Motion is on (no launch argument can turn it on; CI's simulators have it off).
final class ReduceMotionUITests: XCTestCase {
    func testAvatarIsStillWithReduceMotion() throws {
        guard UIAccessibility.isReduceMotionEnabled else {
            throw XCTSkip("Not measured, SPEC_STATUS 2.18 (21.7 Reduce Motion): Reduce Motion is off on this simulator. Turn it "
                          + "on (Settings > Accessibility > Motion) or add a DEBUG seam that forces it, then this test runs.")
        }
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"]
        app.launch()
        let face = app.descendants(matching: .any)["amikaFace"].firstMatch
        XCTAssertTrue(face.waitForExistence(timeout: 10))
        let first = face.screenshot().pngRepresentation
        Thread.sleep(forTimeInterval: 1.5)
        let second = face.screenshot().pngRepresentation
        XCTAssertEqual(first, second, "Amika moved with Reduce Motion on")
    }
}
