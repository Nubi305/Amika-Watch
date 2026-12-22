// Runs on the macOS CI runner (Compile's probe); not compiled in the Linux container.
import XCTest

/// She answers touch (docs/briefs/alive-phone.md, step 4; TouchReply): a tap, she smiles, then waves on the next; a
/// long press while she is out brings her close and walks her home; a tap in care is calm. The placeholder glow only (the
/// person has no pack, D-009: never her private art). The hour is fixed (R-024). `-AmikaWander` lets her wander and
/// shows the probes (DEBUG): "homeTouchProbe" reads "<answer> <count>".
final class HomeTouchUITests: XCTestCase {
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
        app.launchArguments = ["-AmikaUITest", "-AmikaWander", "-AmikaPetState", "idle", "-AmikaHour", "14"] + extra
        app.launch()
        return app
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    /// Her figure's midX while she is idle at home (the wander probe reads "idle 0.00"), polled, bounded at 600 s: she
    /// may already be walking when Home appears. The probe and the frame are two reads, and she may set off between them
    /// (Compile 51024203473 read 186.5 for a home of 201): the frame counts only if she was at home before and after.
    private func homeMidX(_ app: XCUIApplication, _ face: XCUIElement) -> CGFloat? {
        let wander = app.descendants(matching: .any)["homeWanderProbe"].firstMatch
        let started = Date()
        while Date().timeIntervalSince(started) < 600 {
            if wander.exists, wander.label.hasPrefix("idle 0.00") {
                let x = face.frame.midX
                if wander.label.hasPrefix("idle 0.00"), face.frame.midX == x, wander.label.hasPrefix("idle 0.00") { return x }
            }
            Thread.sleep(forTimeInterval: 0.25)
        }
        return nil
    }

    /// Polls `probe` until its label satisfies `ok`, bounded at 600 s; returns the last label.
    @discardableResult
    private func poll(_ probe: XCUIElement, _ ok: (String) -> Bool) -> String {
        let started = Date()
        var label = probe.label
        while !ok(label) && Date().timeIntervalSince(started) < 600 {
            Thread.sleep(forTimeInterval: 0.2)
            label = probe.label
        }
        return label
    }

    private func answer(_ label: String) -> String { label.split(separator: " ").first.map(String.init) ?? "" }
    private func count(_ label: String) -> Int { label.split(separator: " ").dropFirst().first.flatMap { Int($0) } ?? 0 }

    func testATapSmilesAndTheNextWaves() throws {
        let app = launch()
        let face = element(app, "amikaFace")
        let touch = element(app, "homeTouchProbe")
        XCTAssertTrue(face.waitForExistence(timeout: 60), "no figure on Home")
        XCTAssertTrue(touch.waitForExistence(timeout: 60), "no touch probe")
        XCTAssertEqual(answer(touch.label), "none")
        face.tap()
        let first = poll(touch) { count($0) >= 1 }
        XCTAssertEqual(answer(first), "smile", "the first tap: \(first)")
        let before = count(first)
        // The next tap replaces the first answer at once (taps take turns: smile, wave).
        face.tap()
        let second = poll(touch) { count($0) > before }
        XCTAssertEqual(answer(second), "wave", "the second tap: \(second)")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "home-touch-wave"
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testALongPressBringsHerCloseAndHome() throws {
        let app = launch()
        let face = element(app, "amikaFace")
        let touch = element(app, "homeTouchProbe")
        let wander = element(app, "homeWanderProbe")
        XCTAssertTrue(face.waitForExistence(timeout: 60), "no figure on Home")
        XCTAssertTrue(wander.waitForExistence(timeout: 60), "no wander probe")
        let home = try XCTUnwrap(homeMidX(app, face), "she was never idle at home")
        // Out: poll until she is on her way out, bounded at 600 s.
        let out = poll(wander) { $0.hasPrefix("out ") || $0.hasPrefix("pause ") }
        XCTAssertTrue(out.hasPrefix("out ") || out.hasPrefix("pause "), "she never walked out: \(out)")
        face.press(forDuration: 1.2)
        let close = poll(touch) { count($0) >= 1 }
        XCTAssertEqual(answer(close), "comeClose", "a long press: \(close)")
        // Home: poll until she is idle at home, bounded at 600 s; she came, not jumped (a walk back first).
        let back = poll(wander) { $0.hasPrefix("idle ") }
        XCTAssertTrue(back.hasPrefix("idle "), "she did not come home: \(back)")
        XCTAssertEqual(try XCTUnwrap(homeMidX(app, face), "she did not stay home"), home, accuracy: 1, "she is not home")
    }

    func testATapInCareIsCalm() throws {
        let app = launch(["-AmikaUITestCare"])
        let face = element(app, "amikaFace")
        let touch = element(app, "homeTouchProbe")
        let wander = element(app, "homeWanderProbe")
        XCTAssertTrue(face.waitForExistence(timeout: 60), "no figure on Home")
        XCTAssertTrue(touch.waitForExistence(timeout: 60), "no touch probe")
        face.tap()
        let tapped = poll(touch) { count($0) >= 1 }
        XCTAssertEqual(answer(tapped), "calm", "a tap in care: \(tapped)")
        face.press(forDuration: 1.2)
        let held = poll(touch) { count($0) > count(tapped) }
        XCTAssertEqual(answer(held), "calm", "a long press in care: \(held)")
        // Care holds her home: no walk at all.
        XCTAssertTrue(wander.label.hasPrefix("idle 0.00"), "she walks in care: \(wander.label)")
    }

    /// Steal #17: a tap on the top of her (her head), before she knows them (UI tests start from no familiarity),
    /// makes her shy, not the plain smile.
    func testAPatOnHerHeadIsShyBeforeSheKnowsThem() throws {
        let app = launch()
        let face = element(app, "amikaFace")
        let touch = element(app, "homeTouchProbe")
        XCTAssertTrue(face.waitForExistence(timeout: 60), "no figure on Home")
        XCTAssertTrue(touch.waitForExistence(timeout: 60), "no touch probe")
        face.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.03)).tap()
        let patted = poll(touch) { count($0) >= 1 }
        XCTAssertEqual(answer(patted), "shy", "a pat on her head: \(patted)")
    }
}
