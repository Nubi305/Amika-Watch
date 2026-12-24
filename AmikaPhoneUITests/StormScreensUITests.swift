// Runs on the macOS runner (.github/workflows/stability.yml, job release-screens); not compiled in the Linux container.
import UIKit
import XCTest

/// release-gate (docs/briefs/release-gate.md, step 2): one picture of every surface the person sees, from the Release
/// app with no test switch. The job runs it with no art imported and with the made-up test pack laid down
/// (storm_seed_pack.py); .github/scripts/storm_screens.py prints the pictures and reads which look of hers is on each.
/// Setup's screens and the crisis card come from StormBarUITests, which takes the same pictures as it walks.
///
/// Each surface is its own test, so one that cannot be reached costs only its own picture: it prints
/// `SCREENS-NOT-MEASURED surface=... reason=...` and the job's summary fails on it. Every wait polls for its event,
/// and all the waits of one test share 480 s (within R-97200's 600), so one lost surface cannot use up the job's time.
/// Made-up words only (D-009).
final class StormScreensUITests: XCTestCase {
    private var env: [String: String] { ProcessInfo.processInfo.environment }
    private var deadline = Date.distantFuture
    private var springboard: XCUIApplication { XCUIApplication(bundleIdentifier: "com.apple.springboard") }

    /// Which pass this is (none, pack, pack-dark-large); nil outside the release-screens job.
    static func pass(_ env: [String: String]) -> String? { env["STORM_SCREENS"].flatMap { $0.isEmpty ? nil : $0 } }

    override func setUpWithError() throws {
        continueAfterFailure = true
        guard Self.pass(env) != nil else { throw XCTSkip("only the release-screens job runs this (STORM_SCREENS)") }
        deadline = Date().addingTimeInterval(480)
    }

    // MARK: helpers

    /// Keeps a picture under the name storm_screens.py reads. With one of iOS's alerts up it is a picture of the alert:
    /// kept under another name, and the surface is not counted.
    static func keep(_ shot: XCUIScreenshot, _ surface: String, in test: XCTestCase) {
        var surface = surface
        if XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch.exists {
            let which = pass(ProcessInfo.processInfo.environment) ?? "-"
            print("SCREENS-NOT-MEASURED surface=\(surface) device=iphone pass=\(which) reason=an-alert-is-over-it")
            surface = "alert-over-\(surface)"
        }
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = "screen-\(surface)"
        attachment.lifetime = .keepAlways
        test.add(attachment)
        hand(shot.pngRepresentation, surface)
        print("SCREENS-TAKEN surface=\(surface)")
    }

    /// The picture as a file for the job to print at once (storm_screens.py follow), so a time limit later in the pass
    /// cannot lose it. One that cannot be written is printed from its attachment when the pass ends.
    private static func hand(_ png: Data, _ surface: String) {
        guard let folder = ProcessInfo.processInfo.environment["STORM_SHOTS"], !folder.isEmpty else { return }
        try? png.write(to: URL(fileURLWithPath: folder).appendingPathComponent("screen-\(surface).png"), options: .atomic)
    }

    private func missed(_ surface: String, _ reason: String) {
        print("SCREENS-NOT-MEASURED surface=\(surface) device=iphone pass=\(Self.pass(env) ?? "-") reason=\(reason)")
        XCTFail("\(surface): \(reason)")
    }

    /// A row that was not reached: what is on the screen instead, in words and in a picture that does not count.
    private func lost(_ app: XCUIApplication, _ surface: String, _ reason: String) {
        print("SCREENS-SEES surface=\(surface) pass=\(Self.pass(env) ?? "-") app-state=\(app.state.rawValue) on-screen=\(Self.labels(app))")
        Self.keep(app.screenshot(), "not-reached-\(surface)", in: self)
        missed(surface, reason)
    }

    /// The labels on screen now, top to bottom, from one snapshot; "id=" where an element has an identifier.
    private static func labels(_ app: XCUIApplication) -> [String] {
        // .snapshot() is main-actor isolated (Xcode 26); XCTest runs this on the main thread.
        MainActor.assumeIsolated { labelsOnMain(app) }
    }

    @MainActor
    private static func labelsOnMain(_ app: XCUIApplication) -> [String] {
        guard app.state == .runningForeground, let root = try? app.snapshot() else { return ["not-read"] }
        var found: [String] = []
        var left: [any XCUIElementSnapshot] = [root]
        while let node = left.popLast(), found.count < 40 {
            if !node.label.isEmpty, node.elementType != .application, node.frame.intersects(root.frame) {
                let words = String(node.label.prefix(50)).replacingOccurrences(of: "\n", with: " ")
                let said = node.identifier.isEmpty ? words : "\(words) id=\(node.identifier)"
                if found.last != said { found.append(said) }
            }
            left.append(contentsOf: node.children.reversed())
        }
        return found
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    @discardableResult
    private func poll(until done: () -> Bool) -> Bool {
        while Date() < deadline {
            if done() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        }
        return false
    }

    /// Lets an animation or a system transition end before a picture. Pacing, not a wait for anything.
    private func settle(_ seconds: TimeInterval = 3) { RunLoop.current.run(until: Date().addingTimeInterval(seconds)) }

    private func launched() -> XCUIApplication? {
        let app = XCUIApplication()
        app.launch()
        return poll { app.tabBars.buttons["Amika"].exists } ? app : nil
    }

    // MARK: the app's own screens

    func testHome() {
        guard let app = launched() else { return missed("home", "app-did-not-open") }
        Tabs.open("Amika", in: app)
        guard poll(until: { element(app, "amikaFace").exists }) else { return missed("home", "no-face-element") }
        settle()
        Self.keep(app.screenshot(), "home", in: self)
    }

    func testArtInSettings() {
        guard let app = launched() else { return missed("settings-art", "app-did-not-open") }
        SettingsNav.open(.appearance, in: app)  // first in the group (docs/briefs/ship-fix.md, 5)
        let row = element(app, "artPackStatus")
        // Thirty drags took six minutes of run 51317083583's first pass for a row that was not there.
        guard Reach.element(row, in: app, drags: 12) else { return lost(app, "settings-art", "row-not-reached") }
        print("SCREENS-SAYS surface=settings-art pass=\(Self.pass(env) ?? "-") text=\"\(row.label) \((row.value as? String) ?? "")\"")
        settle(1)
        Self.keep(app.screenshot(), "settings-art", in: self)
    }

    func testCheckup() {
        guard let app = launched() else { return missed("checkup", "app-did-not-open") }
        SettingsNav.open(.about, in: app)
        let link = element(app, "checkupLink")
        guard Reach.element(link, in: app, drags: 30) else { return lost(app, "checkup", "link-not-reached") }
        link.tap()
        let run = element(app, "checkupRun")
        guard poll(until: { run.exists && run.isHittable }) else { return missed("checkup", "no-run-button") }
        // The report is under the fold, so a picture of the page is the same before and after the run (2 to 3 minutes):
        // the plain pass and the pack's run it and print its lines, so one that is lost leaves the other's (run
        // 51317083583: the only one that ran it never ended, and nobody saw a line of it).
        if Self.pass(env) == "pack-dark-large" {
            settle(1)
            return Self.keep(app.screenshot(), "checkup", in: self)
        }
        run.tap()
        let report = element(app, "checkupReport")
        guard poll(until: { report.exists && report.label.contains("summary:") }) else { return missed("checkup", "no-report-in-time") }
        // Every line: storm_screens.py names the ones that failed. "Her look: ..." is among them once the checkup has it
        // (claude/v15-one-look). The report holds numbers, the model's name and versions only (CheckupReport).
        for line in report.label.split(separator: "\n") { print("SCREENS-CHECKUP pass=\(Self.pass(env) ?? "-") line=\"\(line)\"") }
        settle(1)
        Self.keep(app.screenshot(), "checkup", in: self)
    }

    // MARK: outside the app

    /// Her floating window. iOS offers no Picture in Picture in CI's simulator, so the window over other apps is looked
    /// for but its absence fails nothing (storm_screens.py names it never seen here). What it would show is on Home:
    /// the picture layer the system floats, 30 x 40 points in the bottom left corner, cut out.
    func testFloat() {
        guard let app = launched() else { return missed("float", "app-did-not-open") }
        SettingsNav.open(.appearance, in: app)
        let toggle = app.switches["floatSwitch"].firstMatch
        guard Reach.element(toggle, in: app, drags: 30) else { return lost(app, "float", "no-float-switch") }
        if (toggle.value as? String) != "1" { toggle.switches.firstMatch.tap() }
        guard poll(until: { (toggle.value as? String) == "1" }) else { return missed("float", "switch-stayed-off") }
        Tabs.open("Amika", in: app)
        guard poll(until: { element(app, "amikaFace").exists }) else { return missed("float", "no-home") }
        settle(6)  // the inline layer plays before the system can float it
        let screen = XCUIScreen.main.screenshot().image
        if let cut = Self.corner(of: screen, points: CGRect(x: 0, y: 74, width: 34, height: 60)) {
            let attachment = XCTAttachment(image: cut)
            attachment.name = "screen-float-layer"
            attachment.lifetime = .keepAlways
            add(attachment)
            cut.pngData().map { Self.hand($0, "float-layer") }
            print("SCREENS-TAKEN surface=float-layer")
        } else {
            missed("float-layer", "picture-not-cut")
        }
        XCUIDevice.shared.press(.home)
        guard poll(until: { app.state != .runningForeground }) else { return missed("float", "app-did-not-leave") }
        settle()
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        settings.launch()
        guard poll(until: { settings.state == .runningForeground }) else { return missed("float", "ios-settings-did-not-open") }
        settle()
        // The system's window for it. Its name is Apple's own and may change: the lines that mention it are printed.
        let tree = springboard.debugDescription.split(separator: "\n").filter {
            $0.range(of: "PIP|Picture in Picture|PictureInPicture", options: .regularExpression) != nil
        }
        for line in tree.prefix(5) { print("SCREENS-FLOAT \(line.trimmingCharacters(in: .whitespaces).prefix(160))") }
        if tree.isEmpty {
            print("SCREENS-NOT-MEASURED surface=float device=iphone pass=\(Self.pass(env) ?? "-") reason=no-picture-in-picture-window-on-this-simulator")
        } else {
            Self.keep(XCUIScreen.main.screenshot(), "float", in: self)
        }
        settings.terminate()
    }

    /// A box near the bottom left corner of a screenshot, at its own scale; `y` is its distance from the bottom.
    private static func corner(of image: UIImage, points: CGRect) -> UIImage? {
        guard let whole = image.cgImage else { return nil }
        let scale = CGFloat(whole.width) / image.size.width
        let box = CGRect(x: points.minX * scale, y: CGFloat(whole.height) - points.maxY * scale,
                         width: points.width * scale, height: points.height * scale)
        return whole.cropping(to: box).map { UIImage(cgImage: $0) }
    }

    /// Her Live Activity: it starts in front while she thinks for longer than StillThinking.after (12 s), so the
    /// message is long enough to keep a small mind reading, then Notification Center's cover shows the Lock Screen.
    func testLiveActivity() {
        guard let app = launched() else { return missed("live-activity", "app-did-not-open") }
        Tabs.open("Chat", in: app)
        let input = element(app, "chatInput")
        guard poll(until: { input.exists && input.isHittable }) else { return missed("live-activity", "no-message-field") }
        input.tap()
        input.typeText(String(repeating: "Today was long: the bus was late, the meeting ran over, and the soup I made was too salty. ", count: 24))
        let send = element(app, "chatSend")
        guard poll(until: { send.exists && send.isHittable }) else { return missed("live-activity", "no-send") }
        send.tap()
        let status = element(app, "chatStatus")
        let hers = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Amika: '"))
        let before = hers.count
        var thinking = false
        poll {
            thinking = status.exists && status.label.contains("still thinking")
            return thinking || hers.count > before
        }
        guard thinking else { return missed("live-activity", "she-answered-before-12-s") }
        settle(1)
        let top = springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.0))
        top.press(forDuration: 0.1, thenDragTo: springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.95)))
        // Her card has to be on it: in run 50974316515's first pass it was not, and the bare Lock Screen counted.
        let card = springboard.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Thinking'")).firstMatch
        let shown = poll { card.exists || hers.count > before }  // her reply ends the activity
        settle()
        let there = shown && card.exists
        Self.keep(XCUIScreen.main.screenshot(), there ? "live-activity" : "no-live-activity", in: self)
        XCUIDevice.shared.press(.home)
        if !there { missed("live-activity", "no-activity-on-the-lock-screen") }
    }

    /// The small Home Screen widget, added as a person adds it: hold an empty spot, Edit, Add Widget, search.
    func testWidget() {
        guard launched() != nil else { return missed("widget", "app-did-not-open") }  // she writes the widget's data
        settle()
        XCUIDevice.shared.press(.home)
        guard poll(until: { springboard.icons.firstMatch.exists }) else { return missed("widget", "no-home-screen") }
        settle()
        springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.72)).press(forDuration: 2.5)
        let edit = springboard.buttons["Edit"].firstMatch
        guard poll(until: { edit.exists && edit.isHittable }) else { return missed("widget", "no-edit-button") }
        edit.tap()
        let add = springboard.buttons["Add Widget"].firstMatch
        guard poll(until: { add.exists && add.isHittable }) else { return missed("widget", "no-add-widget") }
        add.tap()
        let search = springboard.searchFields.firstMatch
        guard poll(until: { search.exists && search.isHittable }) else { return missed("widget", "no-widget-search") }
        search.tap()
        search.typeText("Amika")
        let cell = springboard.collectionViews.cells.containing(NSPredicate(format: "label CONTAINS 'Amika'")).firstMatch
        guard poll(until: { cell.exists && cell.isHittable }) else { return missed("widget", "not-in-the-gallery") }
        cell.tap()
        let place = springboard.buttons.matching(NSPredicate(format: "label CONTAINS 'Add Widget'")).firstMatch
        guard poll(until: { place.exists && place.isHittable }) else { return missed("widget", "no-add-in-the-gallery") }
        settle()
        place.tap()
        settle()
        let done = springboard.buttons["Done"].firstMatch
        if done.exists, done.isHittable { done.tap() }
        settle()
        // The widget is the "Amika" icon that is far larger than an app's; cut out, so the app's icon is not on it.
        let icons = springboard.icons.matching(NSPredicate(format: "label CONTAINS 'Amika'"))
        guard let widget = icons.allElementsBoundByIndex.last(where: { $0.frame.width > 120 }) else {
            Self.keep(XCUIScreen.main.screenshot(), "no-widget", in: self)
            return missed("widget", "not-on-the-home-screen-after-adding")
        }
        Self.keep(widget.screenshot(), "widget", in: self)
    }
}
