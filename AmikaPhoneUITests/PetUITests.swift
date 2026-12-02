// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// Brief must 2 / spec 19.5: a screenshot of Amika on the iPhone Home stage in every pet state.
final class PhonePetUITests: XCTestCase {
    static let states: [(String, String)] = [
        ("idle", "Amika"), ("listening", "Amika is listening"), ("thinking", "Amika is thinking"),
        ("talking", "Amika is talking"), ("working", "Amika is working"), ("waitingForYou", "Amika is waiting for you"),
        ("happy", "Amika is happy"), ("sad", "Amika is sad"), ("sleeping", "Amika is sleeping"),
        ("listeningForWakeWord", "Amika is listening for her name"),
    ]

    func testEveryPetStateOnHome() {
        for (state, label) in Self.states {
            let app = XCUIApplication()
            app.launchArguments = ["-AmikaPetState", state]
            app.launch()
            var face = app.descendants(matching: .any)["amikaFace"].firstMatch
            if !face.waitForExistence(timeout: 15) {
                // Slow simulators (Ultra on CI) sometimes lose a fresh launch: relaunch once before failing.
                app.terminate()
                app.launch()
                face = app.descendants(matching: .any)["amikaFace"].firstMatch
            }
            XCTAssertTrue(face.waitForExistence(timeout: 20), "no face for \(state)")
            XCTAssertEqual(face.label, label, "wrong state drawn for \(state)")
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "phone-pet-\(state)"
            shot.lifetime = .keepAlways
            add(shot)
            app.terminate()
        }
    }
}
