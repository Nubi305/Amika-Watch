// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
// docs/briefs/first-run.md, step 5: the first run's new parts as Compile probes. Her look's setup step with no pack
// (Later skips, Add her look opens the Files picker filtered to .zip), Home's stand-in card (shows, dismisses for good,
// gone once a pack is kept: the made-up grey pack of -AmikaUITestFullBodyPack, D-009), her mind's download in each
// state from a fake (-AmikaSeedMindDownload: a made-up 2.5 GB mind, no network), the cellular offer only on cellular,
// and Apple's audit on each at the default and the largest size, light and dark. Every wait polls for its event,
// bounded at 600 s (R-97200).
import XCTest
import AmikaCore

final class FirstRunUITests: XCTestCase {
    private static let largest = "UICTContentSizeCategoryAccessibilityXXXL"
    private static let limit: TimeInterval = 600
    /// Default and largest size, light and dark.
    private static let looks: [(size: String?, scheme: String?)] = [(nil, nil), (largest, nil), (nil, "dark"), (largest, "dark")]

    override func setUp() {
        continueAfterFailure = true  // every state, size and scheme is reported
    }

    // MARK: - Step 1: her look in setup

    func testHerLookStepLaterSkipsAndAddOpensThePicker() throws {
        let app = launch(["-AmikaResetOnboarding"])
        toLookStep(app)
        XCTAssertTrue(labelled(app, "This is the stand-in look").exists, "the step says the look shown is the stand-in")
        XCTAssertTrue(labelled(app, "art pack").exists, "where her real look comes from")
        shot(app, "look-step")

        // Add her look: the system's Files picker (fileImporter, .zip only). Its words are iOS's own, so any of them.
        tap(app, "onboardingLookAdd")
        let cancel = app.buttons["Cancel"].firstMatch
        let picker = poll { cancel.exists || app.staticTexts["Recents"].exists || app.buttons["Browse"].exists
            || app.staticTexts["Browse"].exists }
        if !picker { print("FIRST-RUN picker not seen; the tree:\n\(app.debugDescription)") }
        XCTAssertTrue(picker, "Add her look opens the Files picker")
        shot(app, "look-picker")
        // Closed with its own button: Cancel, or the X of iOS 26's picker (probe run 50571298163), else a swipe down.
        if cancel.exists { cancel.tap() } else if app.buttons["Close"].exists { app.buttons["Close"].firstMatch.tap() }
        else { app.swipeDown(velocity: .fast) }
        XCTAssertTrue(poll { !app.staticTexts["Recents"].exists && !cancel.exists }, "the picker closes")
        XCTAssertTrue(app.buttons["onboardingLookLater"].firstMatch.waitForExistence(timeout: Self.limit),
                      "back on her look's step, nothing imported")
        XCTAssertFalse(element(app, "onboardingLookAdded").exists, "a cancelled pick adds nothing")

        // Later: on to the disclaimer, with the way back named.
        tap(app, "onboardingLookLater")
        waitForTitle(app, "Before we start")
    }

    func testHerLookStepPassesTheAuditAtEverySizeLightAndDark() throws {
        for look in Self.looks {
            let app = launch(["-AmikaResetOnboarding"], size: look.size, scheme: look.scheme)
            toLookStep(app)
            let name = "look-\(look.size == nil ? "default" : "ax")-\(look.scheme ?? "light")"
            shot(app, name)
            try audit(app, name, tabBar: .zero)
            app.terminate()
        }
    }

    // MARK: - Step 2: Home's card while the stand-in shows

    func testHomeCardShowsDismissesForGoodAndIsGoneWithAPack() throws {
        let app = launch(["-AmikaUITestFreshHerLookCard"])
        let card = element(app, "herLookCard")
        XCTAssertTrue(reveal(app, card), "Home shows the stand-in card with no pack kept")
        XCTAssertEqual(element(app, "herLookCardLine").label, HerLookText.homeCard)
        XCTAssertTrue(element(app, "herLookCardAdd").exists, "one tap to the picker")
        shot(app, "home-card")
        try audit(app, "home-card-default-light", tabBar: AuditRules.tabBarFrame(app))

        // Don't show again: gone, and still gone on the next launch.
        let dismiss = element(app, "herLookCardDismiss")
        XCTAssertTrue(reveal(app, dismiss))
        dismiss.tap()
        XCTAssertTrue(poll { !card.exists }, "Don't show again takes the card away")
        app.terminate()
        let again = launch([])
        XCTAssertTrue(again.tabBars.buttons["Amika"].waitForExistence(timeout: Self.limit))
        XCTAssertFalse(reveal(again, element(again, "herLookCard"), swipes: 6), "dismissed for good")
        again.terminate()

        // A pack kept (the made-up grey pack, D-009): gone, though never dismissed.
        let withPack = launch(["-AmikaUITestFreshHerLookCard", "-AmikaUITestFullBodyPack"])
        XCTAssertTrue(withPack.tabBars.buttons["Amika"].waitForExistence(timeout: Self.limit))
        XCTAssertTrue(poll { !element(withPack, "herLookCard").exists }, "no stand-in card once a pack is kept")
        shot(withPack, "home-with-pack")
    }

    func testHomeCardPassesTheAuditAtEverySizeLightAndDark() throws {
        for look in Self.looks {
            let app = launch(["-AmikaUITestFreshHerLookCard"], size: look.size, scheme: look.scheme)
            let card = element(app, "herLookCard")
            XCTAssertTrue(reveal(app, card), "the card on Home")
            clearTheTop(app)
            XCTAssertTrue(element(app, "herLookCardLine").isHittable, "the card still on Home")
            let name = "home-card-\(look.size == nil ? "default" : "ax")-\(look.scheme ?? "light")"
            shot(app, name)
            try audit(app, name, tabBar: AuditRules.tabBarFrame(app))
            app.terminate()
        }
    }

    // MARK: - Step 3: the download says what it waits for

    /// Each seed, its line on her mind's card (Settings), its action, and the cellular offer only on cellular.
    private static let states: [(seed: String, line: String, action: String?)] = [
        ("cellular", "Waiting for Wi-Fi", "useCellular"),
        ("downloading", "Downloading her mind: 42% of 2.5 GB", "pause"),
        ("progress", "Downloading her mind: 42% of 2.5 GB", "pause"),
        ("lowdata", "Low Data Mode is on", "downloadAnyway"),
        ("lowpower", "Low Power Mode is on", nil),
        ("failed", "", "retry"),
        ("nospace", "Not enough space", "checkSpace"),
        ("offline", "Offline", nil),
    ]

    func testEachDownloadStateSaysWhatItWaitsForAndOffersCellularOnlyOnCellular() throws {
        for state in Self.states {
            let app = launch(["-AmikaSeedMindDownload", state.seed] + (state.seed == "nospace" ? ["-AmikaUITestLowSpace"] : []))
            openMindCard(app)
            let line = element(app, "mindDownloadStatus")
            XCTAssertTrue(line.waitForExistence(timeout: Self.limit), "\(state.seed): the line")
            print("FIRST-RUN download \(state.seed): '\(line.label)'")
            if !state.line.isEmpty { XCTAssertTrue(line.label.contains(state.line), "\(state.seed): '\(line.label)'") }
            if state.seed == "downloading" {
                let detail = element(app, "mindDownloadDetail")
                XCTAssertTrue(detail.waitForExistence(timeout: Self.limit))
                XCTAssertTrue(detail.label.contains("MB/s") && detail.label.contains("left"), "speed and time left: '\(detail.label)'")
            }
            if let action = state.action {
                XCTAssertTrue(element(app, "mindDownloadAction-\(action)").exists, "\(state.seed): \(action)")
            }
            XCTAssertEqual(element(app, "mindDownloadAction-useCellular").exists, state.seed == "cellular",
                           "\(state.seed): the cellular offer only on cellular")
            shot(app, "download-\(state.seed)")
            app.terminate()
        }
    }

    func testTheCellularOfferSaysTheSizeFirstAndStartsOnlyWhenTapped() throws {
        let app = launch(["-AmikaSeedMindDownload", "cellular"])
        openMindCard(app)
        let offer = element(app, "mindDownloadAction-useCellular")
        XCTAssertTrue(offer.waitForExistence(timeout: Self.limit))
        XCTAssertEqual(offer.label, "Download on cellular (2.5 GB)")
        XCTAssertTrue(element(app, "mindDownloadStatus").label.contains("Waiting for Wi-Fi"), "never automatic")
        offer.tap()
        let confirm = app.buttons["mindDownloadConfirmCellular"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: Self.limit), "a question first")
        XCTAssertTrue(labelled(app, "Download 2.5 GB on cellular?").exists, "the size in the question")
        shot(app, "download-cellular-question")
        confirm.tap()
        let line = element(app, "mindDownloadStatus")
        XCTAssertTrue(poll { line.label.contains("Downloading her mind") }, "on its way once allowed: '\(line.label)'")
    }

    func testEachDownloadStatePassesTheAuditAtEverySizeLightAndDark() throws {
        for state in ["cellular", "downloading", "lowdata", "nospace"] {
            for look in Self.looks {
                let app = launch(["-AmikaSeedMindDownload", state] + (state == "nospace" ? ["-AmikaUITestLowSpace"] : []),
                                 size: look.size, scheme: look.scheme)
                openMindCard(app)
                XCTAssertTrue(element(app, "mindDownloadStatus").waitForExistence(timeout: Self.limit))
                let name = "download-\(state)-\(look.size == nil ? "default" : "ax")-\(look.scheme ?? "light")"
                shot(app, name)
                try audit(app, name, tabBar: AuditRules.tabBarFrame(app))
                app.terminate()
            }
        }
    }

    // MARK: - Helpers

    private func launch(_ extra: [String], size: String? = nil, scheme: String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"] + extra
            + (size.map { ["-UIPreferredContentSizeCategoryName", $0] } ?? [])
            + (scheme.map { ["-AmikaScheme", $0] } ?? [])
        addUIInterruptionMonitor(withDescription: "system alert") { alert in
            for label in ["Don\u{2019}t Allow", "Don't Allow", "Not Now", "OK"] where alert.buttons[label].exists {
                alert.buttons[label].tap()
                return true
            }
            return false
        }
        app.launch()
        return app
    }

    private func toLookStep(_ app: XCUIApplication) {
        waitForTitle(app, "Meet Amika on your wrist")
        tap(app, "onboardingNext")
        waitForTitle(app, "Her look")
        XCTAssertTrue(app.buttons["onboardingLookAdd"].firstMatch.exists, "Add her look")
        XCTAssertTrue(app.buttons["onboardingLookLater"].firstMatch.exists, "Later")
    }

    /// Settings > Her Mind > Her mind on this iPhone (its own screen, as MindDownloadUITests opens it).
    private func openMindCard(_ app: XCUIApplication) {
        SettingsNav.open(.mind, in: app)
        let link = app.buttons["mindDownloadLink"].firstMatch
        Reach.element(link, in: app)
        XCTAssertTrue(link.exists, "Her Mind's row that opens the download")
        link.tap()
        XCTAssertTrue(app.navigationBars["Her mind on this iPhone"].waitForExistence(timeout: Self.limit))
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    private func labelled(_ app: XCUIApplication, _ text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    private func tap(_ app: XCUIApplication, _ id: String, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons[id].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: Self.limit), "no \(id)", file: file, line: line)
        for _ in 0..<12 where !button.isHittable { app.swipeUp() }
        button.tap()
    }

    private func waitForTitle(_ app: XCUIApplication, _ title: String, file: StaticString = #filePath, line: UInt = #line) {
        let step = app.staticTexts.matching(NSPredicate(format: "identifier == 'onboardingTitle' AND label == %@", title)).firstMatch
        let shown = step.waitForExistence(timeout: Self.limit)
        XCTAssertTrue(shown, "the step '\(title)' did not show", file: file, line: line)
    }

    /// Scrolls Home until the element is on screen and hittable (both ways), or gives up after `swipes` each way.
    @discardableResult
    private func reveal(_ app: XCUIApplication, _ target: XCUIElement, swipes: Int = 14) -> Bool {
        _ = app.tabBars.buttons["Amika"].waitForExistence(timeout: Self.limit)
        for _ in 0..<swipes where !(target.exists && target.isHittable) { app.swipeUp() }
        for _ in 0..<swipes where !(target.exists && target.isHittable) { app.swipeDown() }
        return target.exists && target.isHittable
    }

    /// Compile 50613051639: scrolling to the card left Home's header (the message field) half under the Demo Mode banner,
    /// and the audit measured the clipped placeholder over the banner (1.16:1); Compile 50621431459: taken fully under
    /// the banner, the audit still flagged it there. So the header is brought fully below the banner, with the card's
    /// line still on screen; where that can't be (the larger sizes), it goes well past the top of the screen. A slow drag
    /// each time. Nothing changes when the header is fully shown or off the screen.
    private func clearTheTop(_ app: XCUIApplication) {
        let input = app.descendants(matching: .any)["homeInput"].firstMatch
        let banner = app.descendants(matching: .any)["demoModeBanner"].firstMatch
        let line = app.descendants(matching: .any)["herLookCardLine"].firstMatch
        guard input.exists, banner.exists else { return }
        let top = banner.frame.maxY, field = input.frame
        guard field.minY < top, field.maxY > 0 else { return }
        let down = top - field.minY + 12
        drag(app, by: down)
        if line.exists && line.isHittable { return }
        drag(app, by: -(down + field.maxY + 200))
    }

    /// Drags the content by `dy` points (positive: down), slowly, with a hold so it does not coast.
    private func drag(_ app: XCUIApplication, by dy: CGFloat) {
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: dy > 0 ? 0.35 : 0.7))
        start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: 0, dy: dy)),
                    withVelocity: .slow, thenHoldForDuration: 0.5)
    }

    /// Polls for a condition, every half second, bounded at 600 s (R-97200).
    private func poll(_ condition: () -> Bool) -> Bool {
        let started = Date()
        while Date().timeIntervalSince(started) < Self.limit {
            if condition() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        }
        return condition()
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "first-run-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func audit(_ app: XCUIApplication, _ screen: String, tabBar: CGRect) throws {
        AuditRules.settle(app)
        try AuditRules.steadyAudit(app, prefix: "AUDIT-FIRST-RUN", screen: screen, tabBar: tabBar, in: self,
                                   evidence: "first-run-\(screen)", failNow: false).failures
            .forEach { XCTFail("\(screen): \($0)") }
    }
}
