// Runs on the macOS CI runner (ci.yml); not compiled in the Linux container.
import XCTest

/// A second look on the Watch (docs/briefs/buddies.md): with a buddy chosen (-AmikaUITestBuddy, as the iPhone's choice
/// arrives with its settings), the Watch home shows that buddy in every pet state, her name still hers, with a
/// screenshot of each. Every wait polls, bounded at 600 s (R-97200).
final class BuddyWatchUITests: XCTestCase {
    private var deviceName: String {
        let name = ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"] ?? "watch"
        return name.replacingOccurrences(of: " ", with: "_").replacingOccurrences(of: "(", with: "").replacingOccurrences(of: ")", with: "")
    }

    func testTheChosenBuddyShowsInEveryPetState() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaPetCycle", "-AmikaUITestBuddy", "seal", "-AmikaHour", "14"]
        app.launch()
        let face = app.descendants(matching: .any)["amikaFace"].firstMatch
        let next = app.buttons["petNext"].firstMatch
        XCTAssertTrue(face.waitForExistence(timeout: 600), "no face")
        for (index, (state, label)) in PetUITests.states.enumerated() {
            let want = "\(label), looking like Mochi the seal"
            let started = Date()
            while face.label != want && Date().timeIntervalSince(started) < 600 { RunLoop.current.run(until: Date().addingTimeInterval(0.2)) }
            XCTAssertEqual(face.label, want, "state \(state) did not reach the seal")
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "watch-buddy-seal-\(state)-\(deviceName)"
            shot.lifetime = .keepAlways
            add(shot)
            if index < PetUITests.states.count - 1 {
                XCTAssertTrue(next.waitForExistence(timeout: 600), "no Next button")
                next.tap()
            }
        }
    }
}
