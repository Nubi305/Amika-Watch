// Runs on the macOS CI runner (Compile's probe, ci.yml); not compiled in the Linux container.
import CoreLocation
import XCTest

/// "Her hands, proven on this phone": Settings > About > Run her checkup > Test Her Hands, in the simulator, with the
/// iPhone's own stores. Each row is printed ("MEASURE HANDS ..."). Granted and refused for real through iOS's prompts
/// where a test can answer them; notifications and AlarmKit have no reset, so their refusals are made up in the app
/// (-AmikaHandsStates) and say only that the row names them and nothing is tried. Waits poll, bounded at 600 s (R-97200).
final class HandsProofUITests: XCTestCase {
    private static let abilities = ["alarm", "timer", "reminder", "urgentReminder", "calendarEvent", "readToday", "placeSearch",
                                    "driveTime", "leaveNudge", "placeReminder", "contact", "message"]
    private static let sizes = ["XS", "S", "M", "L", "XL", "XXL", "XXXL", "AccessibilityM", "AccessibilityL", "AccessibilityXL",
                                "AccessibilityXXL", "AccessibilityXXXL"]

    override func setUp() {
        continueAfterFailure = true
        XCUIDevice.shared.location = XCUILocation(location: CLLocation(latitude: 37.3349, longitude: -122.0090))  // Apple Park
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func poll(_ done: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(600)
        while Date() < deadline {
            if done() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        }
        return false
    }

    /// `-AmikaUITestBridge`, not `-AmikaUITest`: the permission prompts are iOS's own.
    private func launch(_ more: [String], reset: Bool = true) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITestBridge", "-AmikaHandsToolsOn"] + (reset ? ["-AmikaUITestResetCaches"] : []) + more
        app.launch()
        SystemAlert.answer(wait: 5)
        return app
    }

    private func openCheckup(_ app: XCUIApplication) -> Bool {
        SettingsNav.open(.about, in: app)
        let link = element(app, "checkupLink")
        guard CheckupReading.reach(link, in: app) else { XCTFail("no Run her checkup"); return false }
        link.tap()
        return true
    }

    /// Runs her hands and reads the rows from the report's text, each by its ability's name.
    private func run(_ app: XCUIApplication, _ name: String) -> [String] {
        guard openCheckup(app) else { return [] }
        let button = element(app, "handsRun")
        guard CheckupReading.reach(button, in: app) else { XCTFail("no Test Her Hands"); return [] }
        button.tap()
        let report = element(app, "checkupReport")
        XCTAssertTrue(CheckupReading.wait(app, for: "made-up items left behind"), "\(name): no report within 600 s")
        let rows = report.label.split(separator: "\n").map(String.init).filter { $0.hasPrefix("her hands") }
        for row in rows { print("MEASURE HANDS \(name) | \(row)") }
        XCTAssertEqual(rows.count, Self.abilities.count + 1, "\(name): \(rows)")
        XCTAssertTrue(rows.contains { $0.contains("made-up items left behind: 0 ") && $0.hasSuffix("PASS") }, "\(name): something was left: \(rows)")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "hands-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
        return rows
    }

    /// Answers the prompts iOS shows for `permission`'s line, with the first of `labels` each has.
    private func tapLine(_ permission: String, in app: XCUIApplication, answer labels: [String]) {
        let line = element(app, "hands.permission.\(permission)")
        guard Reach.element(line, in: app, drags: 20) else { return XCTFail("no line for \(permission)") }
        let before = line.label
        line.tap()
        let alert = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch
        guard alert.waitForExistence(timeout: 20) else { return print("MEASURE HANDS no prompt for \(permission): \(line.label)") }
        print("MEASURE HANDS prompt for \(permission): \(alert.label) \(alert.buttons.allElementsBoundByIndex.map { $0.label })")
        press(labels, on: alert)
        // Contacts ask twice: Continue, then which to share, on a screen of a process of its own (since iOS 18, as other
        // developers report; Compile 51550877693 found no alert there). The line reads the new state after the last answer.
        let which = XCUIApplication(bundleIdentifier: "com.apple.ContactsUI.LimitedAccessPromptView")
        var told = false
        let settled = poll {
            if alert.exists { press(labels, on: alert); return false }
            if permission == "contacts", [.runningForeground, .runningBackground].contains(which.state), which.buttons.firstMatch.exists {
                if !told { print("MEASURE HANDS second question for contacts: \(which.buttons.allElementsBoundByIndex.map { $0.label })") }
                told = true
                press(labels, on: which)
                return false
            }
            return line.exists && line.label != before
        }
        print("MEASURE HANDS line \(permission): \(line.label)")
        XCTAssertTrue(settled, "\(permission): the line stayed \(before); the second question's process: state \(which.state.rawValue)")
    }

    /// The first of `labels` the alert has a button for. By its beginning: "Share All 6 Contacts" has a count in it.
    private func press(_ labels: [String], on alert: XCUIElement) {
        for label in labels {
            let button = alert.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", label)).firstMatch
            if button.exists, button.isHittable { return button.tap() }
        }
    }

    /// iOS may show no "Change to Always" (with an approximate location it showed none: Compile 51538682094): the line's
    /// tap then opens Amika's page in Settings, and Always and Precise Location are set there, as a person would.
    private func alwaysInSettings(_ app: XCUIApplication) {
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        guard settings.wait(for: .runningForeground, timeout: 60) else {
            return XCTFail("Location always: no prompt, and its tap did not open Settings")
        }
        func said(_ what: String) {
            let lines = settings.debugDescription.split(separator: "\n").filter { $0.contains("label: '") || $0.contains("identifier: '") }
            print("MEASURE HANDS Settings: \(what)")
            for line in lines.prefix(60) { print("MEASURE HANDS Settings | \(line.trimmingCharacters(in: .whitespaces).prefix(200))") }
            XCTFail("Settings: \(what)")
        }
        func row(_ name: String) -> XCUIElement {
            settings.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
        }
        func tapRow(_ name: String, swipes: Int = 0) -> Bool {
            let found = row(name)
            for _ in 0..<swipes where !(found.waitForExistence(timeout: 5) && found.isHittable) { settings.swipeUp() }
            guard found.waitForExistence(timeout: 60), found.isHittable else { return false }
            found.tap()
            return true
        }
        if !row("Location").waitForExistence(timeout: 60) {
            // iOS opened Settings at its top, not at her page (Compile 51562499848). Printed, not a failure of
            // hers: the line names the way, and that way is what must work. A second tap, to know if only the first misses.
            print("MEASURE HANDS Settings opened at \(settings.navigationBars.firstMatch.identifier), not at her page")
            app.activate()
            let line = element(app, "hands.permission.locationAlways")
            if line.waitForExistence(timeout: 20) { line.tap() }
            _ = settings.wait(for: .runningForeground, timeout: 60)
            print("MEASURE HANDS Settings on a second tap: her page \(row("Location").waitForExistence(timeout: 20))")
        }
        if !row("Location").exists {
            guard tapRow("Apps", swipes: 8), tapRow("Amika", swipes: 8) else { return said("no Apps > Amika") }
        }
        guard tapRow("Location") else { return said("no Location row") }
        let always = row("Always")
        guard always.waitForExistence(timeout: 60) else { return said("no Always row") }
        always.tap()
        let precise = settings.switches["Precise Location"].firstMatch
        guard precise.waitForExistence(timeout: 60) else { return said("no Precise Location switch") }
        if (precise.value as? String) != "1" {
            let knob = precise.switches.firstMatch
            (knob.exists ? knob : precise).tap()
        }
        if !poll({ (precise.value as? String) == "1" }) { said("Precise Location stayed off") }
        print("MEASURE HANDS Always and Precise Location set in Settings")
        app.activate()
    }

    private func openAbilities(_ app: XCUIApplication) -> Bool {
        SettingsNav.open(.mind, in: app)
        let link = element(app, "settings.agentTools")
        guard CheckupReading.reach(link, in: app) else { XCTFail("no What she can do"); return false }
        link.tap()
        return true
    }

    private func reset(_ app: XCUIApplication) {
        for resource in [XCUIProtectedResource.calendar, .contacts, .location] { app.resetAuthorizationStatus(for: resource) }
    }

    /// Every permission granted, through its line in Settings: every row reads back, and nothing is left. A simulator
    /// with no Messages account has no message sheet; its row must then say exactly that.
    func testAGrantedEveryRowReadsBack() {
        reset(XCUIApplication())
        let app = launch([])
        guard openAbilities(app) else { return }
        let allow = ["Allow Full Access", "Allow While Using App", "Change to Always Allow", "Share All", "Continue", "Allow", "OK"]
        for permission in ["notifications", "alarms", "location", "locationAlways", "calendars", "contacts"] {
            tapLine(permission, in: app, answer: allow)
            if permission == "locationAlways", !element(app, "hands.permission.locationAlways").label.contains("Allowed.") {
                alwaysInSettings(app)
                // iOS can end an app whose permission changes in Settings: it is back at Home then
                if !element(app, "hands.permission.calendars").waitForExistence(timeout: 20), !openAbilities(app) { return }
            }
        }
        // in the same process, as a person does: what they just allowed must work before any relaunch
        for row in run(app, "granted") where !row.contains("made-up items left behind") {
            if row.contains("message draft"), row.contains("Messages is not set up on this iPhone") { continue }
            XCTAssertTrue(row.contains(": done and read back") && row.hasSuffix(" PASS"), row)
        }
    }

    /// Calendar, contacts and location refused for real: the rows that need each name it, and nothing is left behind.
    func testBRefusedForRealIsNamed() {
        reset(XCUIApplication())
        let app = launch([])
        guard openAbilities(app) else { return }
        for permission in ["location", "calendars", "contacts"] { tapLine(permission, in: app, answer: ["Don’t Allow", "Don't Allow"]) }
        app.terminate()
        let rows = run(launch([]), "refused")
        for (ability, name) in [("calendar event", "Calendars, full access: refused"), ("read today's events", "Calendars, full access: refused"),
                                ("place search near me", "Location while using: refused"), ("drive time", "Location while using: refused"),
                                ("place reminder", "Location always, Precise on: refused"), ("contact lookup", "Contacts: refused")] {
            XCTAssertTrue(rows.contains { $0.contains("\(ability): blocked: ") && $0.contains(name) && $0.hasSuffix(" BLOCKED") }, "\(ability): \(rows)")
        }
    }

    /// Each permission in turn, made up as refused in the app: its rows name it, and the stores hold nothing after.
    func testCEachRefusalInTurnIsNamed() {
        for (permission, title, ability) in [
            ("notifications", "Notifications", "reminder"), ("alarms", "Alarms (AlarmKit)", "alarm"), ("location", "Location while using", "drive time"),
            ("locationAlways", "Location always, Precise on", "place reminder"), ("calendars", "Calendars, full access", "calendar event"),
            ("contacts", "Contacts", "contact lookup")] {
            let app = launch(["-AmikaHandsStates", "\(permission)=refused"])
            let rows = run(app, "made-up-refused-\(permission)")
            XCTAssertTrue(rows.contains { $0.hasPrefix("her hands, \(ability): blocked: ") && $0.contains("\(title): refused") }, "\(permission): \(rows)")
            app.terminate()
        }
    }

    /// The rows at every text size, in two parts so that each ends within a probe (Compile 51605267470: ten sizes took
    /// 19 minutes, the largest the longest).
    func testDRowsAtEveryTextSize() { rows(at: Array(Self.sizes.prefix(9))) }

    func testERowsAtTheLargestTextSizes() { rows(at: Array(Self.sizes.dropFirst(9))) }

    /// Each row is reached, whole inside the screen's width, with its words in it.
    private func rows(at sizes: [String]) {
        for size in sizes {
            let started = Date()
            defer { print("MEASURE HANDS rows at \(size): \(Int(Date().timeIntervalSince(started))) s") }
            let app = launch(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory\(size)"], reset: size == sizes.first)
            guard openCheckup(app) else { continue }
            if size == sizes.first {  // the rows are kept: one run is enough for every size
                let button = element(app, "handsRun")
                XCTAssertTrue(CheckupReading.reach(button, in: app))
                button.tap()
                XCTAssertTrue(CheckupReading.wait(app, for: "made-up items left behind"), "no rows within 600 s")
                app.terminate()  // opened again below, at the top of the list
                app.launchArguments.removeAll { $0 == "-AmikaUITestResetCaches" }
                app.launch()
                guard openCheckup(app) else { continue }
            }
            let width = app.windows.firstMatch.frame.width
            for ability in Self.abilities {
                let row = element(app, "hands.row.\(ability)")
                // the largest rows are taller than the band: in the tree and drawn is enough, then its frame is read
                guard poll({
                    if row.exists, row.frame.height > 0 { return true }
                    Reach.drag(app, up: true)
                    return false
                }) else { return XCTFail("\(size): no row for \(ability)") }  // one miss ends the test, not 144 waits
                let frame = row.frame
                XCTAssertTrue(frame.minX >= 0 && frame.maxX <= width + 0.5, "\(size): \(ability) is \(frame) in \(width)")
                XCTAssertTrue(["done", "blocked", "failed"].contains { row.label.contains($0) }, "\(size): \(row.label)")
            }
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "hands-rows-\(size)"
            shot.lifetime = .keepAlways
            add(shot)
            if size.hasSuffix("AccessibilityXXXL") || size == "L" {
                do { try app.performAccessibilityAudit(for: [.textClipped]) } catch { XCTFail("\(size): \(error)") }
            }
            app.terminate()
        }
    }
}
