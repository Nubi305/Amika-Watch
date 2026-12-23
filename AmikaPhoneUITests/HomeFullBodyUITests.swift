// Runs on the macOS CI runner (Compile's probe); not compiled in the Linux container.
import XCTest

/// The lead's round of 2026-12-19: on iPhone Home with a phone-full pack, her whole figure (head to shoes) lies
/// between the greeting and the message bar, and neither the speech bubble nor the bar covers it. The pack is made
/// up (`-AmikaUITestFullBodyPack`: a grey stand-in figure drawn by the app, D-009). The iPhone SE size is checked on
/// the same simulator with Home laid out in a 375 x 667 window (`-AmikaUITestHomeSize`). The hour is fixed (R-024).
final class HomeFullBodyUITests: XCTestCase {
    /// The made-up pack's canvas: 300 x 750.
    static let packAspect = 0.4

    override func setUp() {
        continueAfterFailure = false
    }

    private func launch(size: String?) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaPetState", "idle", "-amika.fullBody.enabled", "YES",
                               "-AmikaHour", "14", "-AmikaUITestFullBodyPack"]
            + (size.map { ["-AmikaUITestHomeSize", $0] } ?? [])
        app.launch()
        SystemAlert.answer()
        return app
    }

    private func check(size: String?, name: String) throws {
        let app = launch(size: size)
        let figure = app.descendants(matching: .any)["amikaFace"].firstMatch
        XCTAssertTrue(figure.waitForExistence(timeout: 60), "no figure on Home")
        // The pack is kept a moment after Home appears: poll until her figure has the pack's shape, bounded at 600 s.
        let started = Date()
        while abs(Self.aspect(figure.frame) - Self.packAspect) > 0.02 && Date().timeIntervalSince(started) < 600 {
            Thread.sleep(forTimeInterval: 0.5)
        }
        let bubble = app.descendants(matching: .any)["homeHerLine"].firstMatch
        let bar = app.descendants(matching: .any)["homeMessageBar"].firstMatch
        XCTAssertTrue(bubble.waitForExistence(timeout: 30), "no speech bubble")
        XCTAssertTrue(bar.waitForExistence(timeout: 30), "no message bar")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "fullres-home-full-body-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
        let window = app.windows.firstMatch.frame
        let f = figure.frame, b = bubble.frame, m = bar.frame
        print("HOME-FULL-BODY \(name) window \(Self.text(window)) figure \(Self.text(f)) bubble \(Self.text(b)) bar \(Self.text(m))")
        XCTAssertEqual(Self.aspect(f), Self.packAspect, accuracy: 0.02, "the pack's whole figure, head to shoes")
        XCTAssertFalse(f.intersects(b), "the bubble covers her: \(Self.text(f)) and \(Self.text(b))")
        XCTAssertFalse(f.intersects(m), "the message bar covers her: \(Self.text(f)) and \(Self.text(m))")
        XCTAssertLessThanOrEqual(f.maxY, m.minY, "her shoes are above the bar")
        XCTAssertGreaterThan(f.height, 200, "she is not shrunk to nothing")
        if let size {
            let parts = size.split(separator: "x").compactMap { Double($0) }
            XCTAssertLessThanOrEqual(f.maxX, parts[0] + 0.5, "within the \(name) width")
            XCTAssertLessThanOrEqual(m.maxY, parts[1] + 0.5, "the bar within the \(name) height")
        }
    }

    func testHerWholeFigureIsClearOfTheBubbleAndTheBarOnThisIPhone() throws {
        try check(size: nil, name: "simulator")
    }

    func testHerWholeFigureIsClearOfTheBubbleAndTheBarAtTheIPhoneSESize() throws {
        try check(size: "375x667", name: "se")
    }

    static func aspect(_ r: CGRect) -> Double { r.height > 0 ? Double(r.width / r.height) : 0 }

    static func text(_ r: CGRect) -> String {
        String(format: "x %.0f y %.0f w %.0f h %.0f", r.minX, r.minY, r.width, r.height)
    }
}
