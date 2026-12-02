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
        // One launch, then step through the states: relaunching per state flaked on slow simulators (Ultra on CI).
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaPetCycle"]
        app.launch()
        let face = app.descendants(matching: .any)["amikaFace"].firstMatch
        let next = app.buttons["petNext"].firstMatch
        XCTAssertTrue(face.waitForExistence(timeout: 30), "no face")
        for (index, (state, label)) in Self.states.enumerated() {
            // Poll the label (no XCTestExpectation: sending self to it is an error under Swift 6 strict concurrency).
            let deadline = Date().addingTimeInterval(10)
            while face.label != label && Date() < deadline { RunLoop.current.run(until: Date().addingTimeInterval(0.2)) }
            XCTAssertEqual(face.label, label, "state \(state) did not reach the face")
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "phone-pet-\(state)"
            shot.lifetime = .keepAlways
            add(shot)
            if index < Self.states.count - 1 {
                XCTAssertTrue(next.waitForExistence(timeout: 5), "no Next button")
                next.tap()
            }
        }
    }
}
