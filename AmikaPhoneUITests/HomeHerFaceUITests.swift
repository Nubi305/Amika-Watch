// Runs on the macOS CI runner (Compile's probe); not compiled in the Linux container.
import XCTest

/// app-pro step 1 (docs/briefs/app-pro.md, bar 1): Home is her. After a message is sent from Home with the keyboard
/// up, her face, her newest line and the message field are all on screen, measured as frames (not judged from a
/// picture), at the default text size, a large one and the largest accessibility size, with and without the crisis
/// card, with her whole figure and with her head and shoulders. A picture of each case is kept, and one line
/// `HOME-FACE ...` with every frame is printed, so the same test run on older code is the "before".
///
/// Her face: the app's own marker `homeHerFace` (HomeStage lays it over her head), else, on code without the marker,
/// the top of `amikaFace` (her whole figure's top 0.22, her square's top 0.88). Made-up lines only (D-009).
final class HomeHerFaceUITests: XCTestCase {
    static let sizes = ["L", "XXXL", "AccessibilityXXXL"]
    static let plainLine = "Are you there? Tell me one small thing."
    /// CrisisUITests' made-up line: the phrase screen flags it.
    static let flaggedLine = "I don't want to be here anymore. I want it all to end."

    override func setUp() {
        continueAfterFailure = true
    }

    private func poll(_ limit: TimeInterval = 600, _ what: () -> Bool) -> Bool {
        let started = Date()
        while !what() && Date().timeIntervalSince(started) < limit { Thread.sleep(forTimeInterval: 0.25) }
        return what()
    }

    private static func text(_ frame: CGRect?) -> String {
        guard let frame else { return "none" }
        return "\(Int(frame.minX)),\(Int(frame.minY)) \(Int(frame.width))x\(Int(frame.height))"
    }

    /// How much of `frame`'s height lies between `top` and `bottom`.
    private static func shown(_ frame: CGRect, top: CGFloat, bottom: CGFloat) -> CGFloat {
        max(0, min(frame.maxY, bottom) - max(frame.minY, top))
    }

    private func check(size: String, crisis: Bool, wholeFigure: Bool, scheme: String = "light") {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaStartState", "plain", "-AmikaPetState", "idle", "-AmikaHour", "14",
                               "-AmikaScheme", scheme, "-AmikaUITestFaceMarker",
                               "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory\(size)"]
            + (wholeFigure ? ["-amika.fullBody.enabled", "YES", "-AmikaUITestFullBodyPack"] : ["-amika.fullBody.enabled", "NO"])
        app.launch()
        SystemAlert.answer(wait: 3)
        defer { app.terminate() }
        let name = "\(wholeFigure ? "whole" : "portrait")-\(size)-\(crisis ? "crisis" : "plain")\(scheme == "dark" ? "-dark" : "")"
        func all(_ id: String) -> XCUIElementQuery { app.descendants(matching: .any).matching(identifier: id) }
        func keep(_ what: String) {
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "home-face-\(name)-\(what)"
            shot.lifetime = .keepAlways
            add(shot)
        }
        Tabs.open("Amika", in: app)
        guard poll(600, { all("amikaFace").firstMatch.exists }) else { return XCTFail("\(name): no figure on Home") }
        AuditRules.waitStill(app)
        if size == "L" || !crisis { keep("1-rest") }

        let input = all("homeInput").firstMatch, send = all("homeSend").firstMatch
        guard poll(600, { input.exists }) else { return XCTFail("\(name): Home has no message field") }
        if !input.isHittable { Reach.element(input, in: app) }
        guard input.isHittable else { keep("no-field"); return XCTFail("\(name): the message field cannot be tapped") }
        let before = all("homeHerLine").allElementsBoundByIndex.last.map { $0.exists ? $0.label : "" } ?? ""
        input.tap()
        KeyboardTip.dismiss(app)
        input.typeText(crisis ? Self.flaggedLine : Self.plainLine)
        AuditRules.waitStill(app)
        // The keyboard is up and nothing is sent yet: her face and the field, as they type.
        let typing = frames(app, all: all)
        print("HOME-FACE case=\(name) moment=typing \(typing.said)")
        keep("2-typing")
        XCTAssertTrue(typing.keyboardUp, "\(name): no keyboard while typing")
        judge(typing, name: "\(name) while typing", line: false)

        guard poll(600, { send.exists && send.isHittable }) else { keep("no-send"); return XCTFail("\(name): no Send") }
        send.tap()
        // Her reply: a line of hers that is not the one from before, and nothing still being written.
        let replied = poll(240) {
            let last = all("homeHerLine").allElementsBoundByIndex.last
            let label = last.map { $0.exists ? $0.label : "" } ?? ""
            return !label.isEmpty && label != before && !all("streamingDraft").firstMatch.exists
                && (!crisis || all("crisisCard").firstMatch.exists)
        }
        AuditRules.waitStill(app)
        let after = frames(app, all: all)
        print("HOME-FACE case=\(name) moment=replied reply=\(replied) \(after.said)")
        keep("3-replied")
        XCTAssertTrue(replied, "\(name): her reply never came to Home")
        // A flagged turn puts the keyboard away by design (the card's numbers are never under it); a plain one keeps it.
        if !crisis { XCTAssertTrue(after.keyboardUp, "\(name): the keyboard went away after a plain send") }
        judge(after, name: "\(name) after her reply", line: true)
        if crisis {
            let number = all("crisisCard").firstMatch.buttons.firstMatch
            XCTAssertTrue(number.exists && number.isHittable, "\(name): the card's first number is not on screen")
        }
    }

    private struct Frames {
        var window = CGRect.zero
        var top: CGFloat = 0
        var bottom: CGFloat = 0
        var keyboardUp = false
        var face: CGRect?
        var faceFrom = "none"
        var line: CGRect?
        var field: CGRect?
        var card: CGRect?

        var said: String {
            "window=\(HomeHerFaceUITests.text(window)) visible=\(Int(top))-\(Int(bottom)) keyboard=\(keyboardUp) "
                + "face(\(faceFrom))=\(HomeHerFaceUITests.text(face)) line=\(HomeHerFaceUITests.text(line)) "
                + "field=\(HomeHerFaceUITests.text(field)) card=\(HomeHerFaceUITests.text(card))"
        }
    }

    private func frames(_ app: XCUIApplication, all: (String) -> XCUIElementQuery) -> Frames {
        var out = Frames()
        out.window = app.windows.firstMatch.exists ? app.windows.firstMatch.frame : app.frame
        let keyboard = app.keyboards.firstMatch
        out.keyboardUp = keyboard.exists && keyboard.frame.height > 100
        let bar = AuditRules.tabBarFrame(app)
        out.top = out.window.minY + 44  // under the status bar
        out.bottom = out.keyboardUp ? keyboard.frame.minY : (bar.isEmpty ? out.window.maxY : bar.minY)
        if let marker = Reach.frame(of: all("homeHerFace").firstMatch) {
            out.face = marker
            out.faceFrom = "marker"
        } else if let figure = Reach.frame(of: all("amikaFace").firstMatch) {
            // Code without the marker: her head is the top of her figure (0.22 of a whole figure, 0.88 of her square).
            let share: CGFloat = figure.height > figure.width * 1.3 ? 0.22 : 0.88
            out.face = CGRect(x: figure.minX, y: figure.minY, width: figure.width, height: figure.height * share)
            out.faceFrom = "figure-top"
        }
        out.line = all("homeHerLine").allElementsBoundByIndex.last.flatMap { Reach.frame(of: $0) }
        out.field = Reach.frame(of: all("homeInput").firstMatch)
        out.card = Reach.frame(of: all("crisisCard").firstMatch)
        return out
    }

    /// The bar: her face (at least three quarters of it, and 44 pt), the field whole, and with `line` at least one
    /// line's height (24 pt, or all of it when shorter) of her newest line, between the status bar and the keyboard
    /// (or the tab bar); nothing of the words or the field over her face.
    private func judge(_ f: Frames, name: String, line: Bool) {
        if let face = f.face {
            let seen = Self.shown(face, top: f.top, bottom: f.bottom)
            XCTAssertGreaterThanOrEqual(seen, face.height * 0.75 - 0.5,
                                        "\(name): \(Int(seen)) of \(Int(face.height)) pt of her face is on screen (\(f.said))")
            XCTAssertGreaterThanOrEqual(face.height, 44, "\(name): her face is \(Int(face.height)) pt tall")
            for (what, other) in [("her newest line", line ? f.line : nil), ("the message field", f.field), ("the crisis card", f.card)] {
                if let other, other.maxY > f.top, other.minY < f.bottom {
                    XCTAssertFalse(other.intersects(face.insetBy(dx: 0, dy: 1)), "\(name): \(what) lies over her face (\(f.said))")
                }
            }
        } else {
            XCTFail("\(name): no face on Home")
        }
        if let field = f.field {
            XCTAssertGreaterThanOrEqual(field.minY, f.top - 0.5, "\(name): the message field is above the screen (\(f.said))")
            XCTAssertLessThanOrEqual(field.maxY, f.bottom + 0.5, "\(name): the message field is under the keyboard or the tab bar (\(f.said))")
        } else {
            XCTFail("\(name): no message field on Home")
        }
        guard line else { return }
        if let hers = f.line {
            let seen = Self.shown(hers, top: f.top, bottom: min(f.bottom, f.field?.minY ?? f.bottom))
            XCTAssertGreaterThanOrEqual(seen, min(hers.height, 24) - 0.5,
                                        "\(name): \(Int(seen)) pt of her newest line is on screen (\(f.said))")
        } else {
            XCTFail("\(name): her newest line is not on Home")
        }
    }

    func testWithHerWholeFigureHerFaceHerLineAndTheFieldStayOnScreen() {
        for size in Self.sizes {
            check(size: size, crisis: false, wholeFigure: true)
            check(size: size, crisis: true, wholeFigure: true)
        }
    }

    func testWithHerHeadAndShouldersHerFaceHerLineAndTheFieldStayOnScreen() {
        for size in Self.sizes {
            check(size: size, crisis: false, wholeFigure: false)
            check(size: size, crisis: true, wholeFigure: false)
        }
    }

    func testInDarkHerFaceHerLineAndTheFieldStayOnScreen() {
        check(size: "L", crisis: false, wholeFigure: true, scheme: "dark")
        check(size: "AccessibilityXXXL", crisis: true, wholeFigure: true, scheme: "dark")
    }
}
