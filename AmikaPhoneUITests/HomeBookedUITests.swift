// Runs on the macOS CI runner (Compile's probe); not compiled in the Linux container.
import XCTest

/// app-pro (the lead's order of 2026-12-24, from the person's phone: an alarm she confirmed could be found nowhere):
/// what she has set is on Home. With three made-up bookings (`-AmikaUITestBooked`: a timer, an alarm, a reminder; D-009)
/// Home's row names how many and the next; the list shows each with its time; one tap cancels one and the others
/// stay; with all cancelled the list and Home's row say nothing is set. At the default text size, a large one and the
/// largest accessibility size, with her whole figure and with her head and shoulders. At the ordinary sizes the row is
/// on screen with her face, with no scroll, measured as frames. No assertion reads the hour (R-024).
final class HomeBookedUITests: XCTestCase {
    static let sizes = ["L", "XXXL", "AccessibilityXXXL"]
    static let ids = ["ui-test-timer", "ui-test-alarm", "ui-test-reminder"]
    static let titles = ["ui-test-timer": "Bread timer", "ui-test-alarm": "Alarm", "ui-test-reminder": "Water the ferns"]

    override func setUp() {
        continueAfterFailure = true
    }

    private func poll(_ limit: TimeInterval, _ what: () -> Bool) -> Bool {
        let started = Date()
        while !what() && Date().timeIntervalSince(started) < limit { Thread.sleep(forTimeInterval: 0.25) }
        return what()
    }

    /// Scrolls up, a bounded number of times, until `element` can be tapped.
    private func reach(_ element: XCUIElement, in app: XCUIApplication) -> Bool {
        for _ in 0..<14 where !(element.exists && element.isHittable) { app.swipeUp() }
        return element.exists && element.isHittable
    }

    private func check(size: String, wholeFigure: Bool) {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaStartState", "plain", "-AmikaPetState", "idle", "-AmikaHour", "14",
                               "-AmikaUITestFaceMarker", "-AmikaUITestBooked",
                               "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory\(size)"]
            + (wholeFigure ? ["-amika.fullBody.enabled", "YES", "-AmikaUITestFullBodyPack"] : ["-amika.fullBody.enabled", "NO"])
        app.launch()
        SystemAlert.answer(wait: 3)
        defer { app.terminate() }
        let name = "\(wholeFigure ? "whole" : "portrait")-\(size)"
        let ordinary = !size.hasPrefix("Accessibility")
        func all(_ id: String) -> XCUIElementQuery { app.descendants(matching: .any).matching(identifier: id) }
        func keep(_ what: String) {
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "home-booked-\(name)-\(what)"
            shot.lifetime = .keepAlways
            add(shot)
        }
        Tabs.open("Amika", in: app)
        guard poll(600, { all("amikaFace").firstMatch.exists }) else { return XCTFail("\(name): no figure on Home") }
        AuditRules.waitStill(app)

        // Home's row: how many, and the next to ring.
        let row = all("homeBooked").firstMatch
        guard poll(600, { row.exists }) else { keep("no-row"); return XCTFail("\(name): Home has no row for what she has set") }
        XCTAssertTrue(poll(60, { row.label.contains("3 set") && row.label.contains("Bread timer") }),
                      "\(name): the row reads \"\(row.label)\", not 3 set and the timer next")
        if ordinary {
            // With her on screen: the row and her face both inside the window, nothing scrolled.
            let window = app.windows.firstMatch.frame
            let face = all("homeHerFace").firstMatch
            XCTAssertTrue(row.isHittable, "\(name): the row is not on screen as Home opens")
            XCTAssertTrue(face.exists, "\(name): no face marker")
            if face.exists {
                let f = face.frame
                print("HOME-BOOKED \(name) window \(Int(window.width))x\(Int(window.height)) row \(Int(row.frame.minY))-\(Int(row.frame.maxY)) face \(Int(f.minY))-\(Int(f.maxY))")
                XCTAssertTrue(f.minY >= window.minY && f.maxY <= window.maxY, "\(name): her face is not whole on screen with the row")
                XCTAssertTrue(row.frame.maxY <= f.minY || row.frame.minY >= f.maxY, "\(name): the row lies over her face")
            }
        }
        keep("1-home")
        guard reach(row, in: app) else { keep("row-not-reached"); return XCTFail("\(name): the row cannot be reached") }
        row.tap()

        // The list: each of the three, with a time.
        guard poll(600, { all("booked-ui-test-timer").firstMatch.exists }) else { keep("no-list"); return XCTFail("\(name): no list") }
        for id in Self.ids {
            let line = all("booked-\(id)").firstMatch
            XCTAssertTrue(line.exists, "\(name): \(id) is not listed")
            guard line.exists, let title = Self.titles[id] else { continue }
            XCTAssertTrue(line.label.contains(title), "\(name): \(id) reads \"\(line.label)\"")
            XCTAssertTrue(line.label.contains(" at "), "\(name): \(id) shows no time: \"\(line.label)\"")
        }
        keep("2-list")

        // One tap cancels one; the others stay.
        let cancelAlarm = all("bookedCancel-ui-test-alarm").firstMatch
        guard reach(cancelAlarm, in: app) else { keep("no-cancel"); return XCTFail("\(name): the alarm's Cancel cannot be reached") }
        cancelAlarm.tap()
        XCTAssertTrue(poll(600, { !all("booked-ui-test-alarm").firstMatch.exists }), "\(name): the alarm is still listed after Cancel")
        XCTAssertTrue(all("booked-ui-test-timer").firstMatch.exists, "\(name): the timer left with the alarm")
        XCTAssertTrue(all("booked-ui-test-reminder").firstMatch.exists, "\(name): the reminder left with the alarm")

        // All cancelled: the list says nothing is set.
        for id in ["ui-test-timer", "ui-test-reminder"] {
            let cancel = all("bookedCancel-\(id)").firstMatch
            guard reach(cancel, in: app) else { keep("no-cancel-\(id)"); return XCTFail("\(name): \(id)'s Cancel cannot be reached") }
            cancel.tap()
            XCTAssertTrue(poll(600, { !all("booked-\(id)").firstMatch.exists }), "\(name): \(id) is still listed after Cancel")
        }
        let nothing = all("bookedNothing").firstMatch
        XCTAssertTrue(poll(600, { nothing.exists }), "\(name): the empty list does not say so")
        if nothing.exists { XCTAssertTrue(nothing.label.contains("Nothing is set"), "\(name): the empty list reads \"\(nothing.label)\"") }
        keep("3-nothing")

        // And Home's row says the same.
        let done = all("bookedDone").firstMatch
        guard poll(600, { done.exists && done.isHittable }) else { return XCTFail("\(name): no Done") }
        done.tap()
        XCTAssertTrue(poll(600, { row.exists && row.label.contains("Nothing is set") }),
                      "\(name): Home's row reads \"\(row.exists ? row.label : "none")\" with nothing set")
        keep("4-home-nothing")
    }

    func testWithHerWholeFigureWhatSheSetIsListedAndCancels() {
        for size in Self.sizes { check(size: size, wholeFigure: true) }
    }

    func testWithHerHeadAndShouldersWhatSheSetIsListedAndCancels() {
        for size in Self.sizes { check(size: size, wholeFigure: false) }
    }
}
