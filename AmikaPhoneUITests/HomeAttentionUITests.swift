// Runs on the macOS CI runner (Compile's probe); not compiled in the Linux container.
import XCTest

/// She calls for attention (docs/briefs/alive-phone.md, step 3; AttentionCall, TouchReply `.call`): with the app open,
/// a line of hers rings, and she comes to the front (walks home along her band), comes close and waves while Home's
/// bubble says it; in care she stays calm. `-AmikaUITestCall` rings a made-up line 8 s after Home shows (no
/// notification in a UI test; which notifications call her is AttentionCall's, tested in AmikaCore). The placeholder glow
/// only (D-009); the hour is fixed (R-024). Every wait polls for its event, bounded at 600 s (R-97200).
final class HomeAttentionUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
        // A long press may start hold-to-talk and ask for the microphone or speech: answer so the test goes on.
        addUIInterruptionMonitor(withDescription: "permission") { alert in
            for title in ["Allow", "OK"] where alert.buttons[title].exists {
                alert.buttons[title].tap()
                return true
            }
            return false
        }
    }

    private func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaWander", "-AmikaUITestCall", "-AmikaPetState", "idle",
                               "-AmikaHour", "14"] + extra
        app.launch()
        return app
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    /// Her figure's midX while she is idle at home (the wander probe reads "idle 0.00"), polled, bounded at 600 s: she
    /// may already be walking when Home appears.
    private func homeMidX(_ app: XCUIApplication, _ face: XCUIElement) -> CGFloat? {
        let wander = app.descendants(matching: .any)["homeWanderProbe"].firstMatch
        let started = Date()
        while Date().timeIntervalSince(started) < 600 {
            if wander.exists, wander.label.hasPrefix("idle 0.00") { return face.frame.midX }
            Thread.sleep(forTimeInterval: 0.25)
        }
        return nil
    }

    @discardableResult
    private func poll(_ probe: XCUIElement, _ ok: (String) -> Bool) -> String {
        let started = Date()
        var label = probe.exists ? probe.label : ""
        while !ok(label) && Date().timeIntervalSince(started) < 600 {
            Thread.sleep(forTimeInterval: 0.2)
            label = probe.exists ? probe.label : ""
        }
        return label
    }

    func testSheComesToTheFrontWavesAndSaysIt() throws {
        let app = launch()
        let face = element(app, "amikaFace")
        let touch = element(app, "homeTouchProbe")
        let wander = element(app, "homeWanderProbe")
        XCTAssertTrue(face.waitForExistence(timeout: 60), "no figure on Home")
        XCTAssertTrue(wander.waitForExistence(timeout: 60), "no wander probe")
        _ = try XCTUnwrap(homeMidX(app, face), "she was never idle at home")
        let called = poll(touch) { $0.hasPrefix("callOut") }
        XCTAssertTrue(called.hasPrefix("callOut"), "she did not call: \(called)")
        let bubble = element(app, "homeHerLine")
        let said = poll(bubble) { $0.contains("Your tea break is now") }
        XCTAssertTrue(said.contains("Your tea break is now"), "the bubble does not say it: \(said)")
        // At the front: home, x 0 (her figure's pixels move when the bubble appears, so the probe says where she is;
        // Compile 50766469509 read 201 against 156.8 while she stood at home).
        let back = poll(wander) { $0.hasPrefix("idle 0.00") }
        XCTAssertTrue(back.hasPrefix("idle 0.00"), "she did not come to the front: \(back)")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "home-attention-call"
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testInCareHerCallIsCalm() throws {
        let app = launch(["-AmikaUITestCare"])
        let touch = element(app, "homeTouchProbe")
        XCTAssertTrue(element(app, "amikaFace").waitForExistence(timeout: 60), "no figure on Home")
        let called = poll(touch) { $0 != "none 0" && !$0.isEmpty }
        XCTAssertTrue(called.hasPrefix("calm"), "her call in care: \(called)")
        XCTAssertTrue(element(app, "homeWanderProbe").label.hasPrefix("idle 0.00"), "she walks in care")
    }
}
