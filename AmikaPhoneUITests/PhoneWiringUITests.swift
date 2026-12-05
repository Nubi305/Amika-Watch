// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// phone-wiring (docs/SPEC_STATUS.md 2.6, 2.10): the iPhone screens for what the Bridge client already does.
/// The Bridge is the one inside the app (-AmikaUITestBridge, AmikaCore UITestBridge): two digest items, two chat
/// turns, mail accounts, /debug, /feedback and, when asked, /export. Nothing these tests show is saved, except in
/// the relaunch test, which clears it again.
final class PhoneWiringUITests: XCTestCase {
    private var clearCachesAfter = false

    override func setUp() {
        continueAfterFailure = false
    }

    override func tearDown() {
        if clearCachesAfter {
            let app = XCUIApplication()
            app.launchArguments = ["-AmikaUITestResetCaches"]
            app.launch()
            app.terminate()
            clearCachesAfter = false
        }
    }

    private func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITestBridge", "-AmikaUITestResetCaches"] + extra
        app.launch()
        return app
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func labelled(_ app: XCUIApplication, _ text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    /// Scrolls until `target` can be tapped.
    private func reach(_ app: XCUIApplication, _ target: XCUIElement, swipes: Int = 16) {
        for _ in 0..<swipes where !(target.exists && target.isHittable) { app.swipeUp() }
    }

    private func audit(_ app: XCUIApplication, _ screen: String) throws {
        AuditRules.settle(app)
        let tabBar = app.tabBars.firstMatch.exists ? app.tabBars.firstMatch.frame : .zero
        add(AuditRules.evidence(app, "wiring-\(screen)"))
        // Through the audit's own failures, so an issue with no element still gets its evidence printed (Debug
        // and the thread stopped at the audit in CI run 47091853132, with nothing printed); stops after.
        continueAfterFailure = true
        // Counted, not testRun?.hasSucceeded: that reads false until the test has stopped, so every wiring audit
        // failed with no issue printed (CI run 47172303568: camera-denied, chat, digest, reconnect, feedback,
        // quiet-hours, mail-accounts).
        let failuresBefore = testRun?.totalFailureCount ?? 0
        let audited = Result { try app.performAccessibilityAudit { issue in
            AuditRules.handle(issue, prefix: "AUDIT", screen: "wiring-\(screen)", tabBar: tabBar)
        } }
        if let shot = AuditRules.describeElementless(app, prefix: "AUDIT", screen: "wiring-\(screen)") { add(shot) }
        continueAfterFailure = false
        try audited.get()
        if (testRun?.totalFailureCount ?? 0) > failuresBefore { XCTFail("wiring-\(screen): the audit failed (lines above)") }  // stops here
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "phone-wiring-\(screen)"
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func openDigest(_ app: XCUIApplication) {
        app.tabBars.buttons["Digest"].tap()
    }

    private func openSettings(_ app: XCUIApplication, _ group: SettingsNav.Group, link id: String) {
        SettingsNav.open(group, in: app)
        let link = element(app, id)
        reach(app, link)
        XCTAssertTrue(link.waitForExistence(timeout: 5), "no \(id) in Settings")
        link.tap()
    }

    // MARK: - 1. Chat survives a relaunch, and can be searched

    func testChatSurvivesRelaunchAndSearches() throws {
        clearCachesAfter = true
        let first = launch(["-AmikaUITestKeepCaches"])
        first.tabBars.buttons["Chat"].tap()
        XCTAssertTrue(labelled(first, "Good morning Amika").waitForExistence(timeout: 10), "the Bridge's history did not load")
        try audit(first, "chat")
        XCUIDevice.shared.press(.home)  // lets the app write what it keeps
        Thread.sleep(forTimeInterval: 2)
        first.terminate()

        // No Bridge at all this time: what shows is what the iPhone kept.
        let second = XCUIApplication()
        second.launch()
        second.tabBars.buttons["Chat"].tap()
        XCTAssertTrue(labelled(second, "Good morning Amika").waitForExistence(timeout: 10), "Chat was empty after a relaunch")
        XCTAssertTrue(labelled(second, "Two people are waiting on you").exists)

        // An in-list text field, not the system search bar (ChatSearchField, as the Digest's, D-25).
        let search = element(second, "chatSearchField")
        XCTAssertTrue(search.waitForExistence(timeout: 5), "no search field in Chat")
        search.tap()
        search.typeText("zebra")
        XCTAssertTrue(labelled(second, "No match in your conversation").waitForExistence(timeout: 5))
        second.terminate()
    }

    func testChatAndHomeEmptyStatesWithoutHistory() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITestResetCaches"]
        app.launch()
        XCTAssertTrue(labelled(app, "Say Hi to Amika to start").waitForExistence(timeout: 5))
        XCTAssertTrue(element(app, "phoneTalkButton").exists, "no Talk button on Home")
        app.tabBars.buttons["Chat"].tap()
        XCTAssertTrue(labelled(app, "Say Hi to Amika to start").waitForExistence(timeout: 5))
    }

    // MARK: - 2. Mail: Reconnect explains the PC step; accounts and Disconnect in Settings

    func testDisconnectedGmailOffersReconnectWithThePCStep() throws {
        let app = launch(["-AmikaUITestGmailDisconnected"])
        openDigest(app)
        XCTAssertTrue(labelled(app, "Gmail disconnected").waitForExistence(timeout: 10), "no disconnected banner")
        let reconnect = app.buttons["Reconnect"].firstMatch
        XCTAssertTrue(reconnect.waitForExistence(timeout: 5))
        reconnect.tap()
        XCTAssertTrue(labelled(app, "python -m bridge.connect gmail").waitForExistence(timeout: 5), "the PC command is not shown")
        try audit(app, "reconnect")
        let check = element(app, "reconnectCheckAgainButton")
        reach(app, check, swipes: 4)
        check.tap()
        XCTAssertTrue(labelled(app, "Gmail is still disconnected").waitForExistence(timeout: 10))
    }

    func testSettingsShowsAccountsAndDisconnectsAndHasNoIMessageSwitch() throws {
        let app = launch()
        SettingsNav.open(.bridge, in: app)
        let link = element(app, "mailAccountsLink")
        reach(app, link)
        XCTAssertTrue(link.waitForExistence(timeout: 5), "no Accounts link")
        let iMessage = app.switches.matching(NSPredicate(format: "label CONTAINS[c] %@", "iMessage"))
        XCTAssertEqual(iMessage.count, 0, "the iMessage switch is still shown (D-45)")
        link.tap()
        XCTAssertTrue(labelled(app, "me@example.com").waitForExistence(timeout: 10), "the account's address is not shown")
        try audit(app, "mail-accounts")
        let disconnect = element(app, "mailDisconnect-gmail")
        XCTAssertTrue(disconnect.waitForExistence(timeout: 5))
        disconnect.tap()
        let confirm = app.alerts.buttons["Disconnect"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "Disconnect did not ask first")
        confirm.tap()
        XCTAssertTrue(labelled(app, "Gmail disconnected. The Bridge deleted its sign-in").waitForExistence(timeout: 10))
    }

    // MARK: - 3. Quiet Hours pickers

    func testQuietHoursHasStartAndEndPickers() throws {
        let app = launch()
        openSettings(app, .hourly, link: "quietHoursLink")
        XCTAssertTrue(element(app, "quietHoursStart").waitForExistence(timeout: 5), "no start time picker")
        XCTAssertTrue(element(app, "quietHoursEnd").exists, "no end time picker")
        XCTAssertTrue(element(app, "quietHoursNote").exists)
        try audit(app, "quiet-hours")
    }

    // MARK: - 4. Thread actions; a failed reply keeps its draft and offers Retry

    func testDigestShowsBadgesFilterAndMoreLine() throws {
        let app = launch()
        openDigest(app)
        XCTAssertTrue(labelled(app, "Sarah Lee").waitForExistence(timeout: 10), "the digest did not load")
        XCTAssertTrue(labelled(app, "Attachment").exists, "no paperclip badge")
        XCTAssertTrue(labelled(app, "Invite").exists, "no invite badge")
        XCTAssertTrue(element(app, "digestSourceFilter").exists, "no source filter")
        XCTAssertTrue(labelled(app, "98 more").exists, "no '98 more' line")
        XCTAssertTrue(labelled(app, "Open Gmail to see all").exists)
        try audit(app, "digest")
        app.tabBars.buttons["Amika"].tap()
        try audit(app, "home")
    }

    func testMarkDoneFromTheThreadScreen() throws {
        let app = launch()
        openDigest(app)
        let row = labelled(app, "Sarah Lee")
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
        let done = element(app, "threadAction-markDone")
        XCTAssertTrue(done.waitForExistence(timeout: 5), "no Mark Done on the thread screen")
        XCTAssertTrue(element(app, "threadAction-snooze").exists)
        XCTAssertTrue(element(app, "threadAction-muteSender").exists)
        // Run 47457820967: the empty Reply field grew from one line to about three during the audit (its Dynamic
        // Type check), and everything below moved 42 pt. The field keeps its height across the audit.
        let reply = element(app, "replyField")
        let replyBefore = reply.frame
        try audit(app, "thread")
        print("AUDIT-THREAD-REPLY before=\(replyBefore) after=\(reply.frame)")
        XCTAssertEqual(reply.frame.height, replyBefore.height, accuracy: 1, "the Reply field changed height during the audit")
        done.tap()
        XCTAssertTrue(labelled(app, "Marked done").waitForExistence(timeout: 10), "no result line after Mark Done")
        XCTAssertFalse(labelled(app, "Dinner Friday?").exists, "the thread is still in the digest")
    }

    func testFailedReplyKeepsDraftAndRetrySends() {
        let app = launch(["-AmikaUITestReplyFailsOnce"])
        openDigest(app)
        let row = labelled(app, "Sarah Lee")
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
        let chip = element(app, "suggestedReplyChip")
        XCTAssertTrue(chip.waitForExistence(timeout: 5))
        chip.tap()
        element(app, "replySendButton").tap()
        let confirm = app.buttons["Send Reply"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "the reply was not confirmed first")
        confirm.tap()
        let status = element(app, "replyStatus")
        XCTAssertTrue(status.waitForExistence(timeout: 10))
        XCTAssertTrue(status.label.hasPrefix("Not sent"), "status was '\(status.label)'")
        XCTAssertEqual(element(app, "replyField").value as? String, "Yes, 7 works.", "the draft was not kept")
        let retry = element(app, "replyRetryButton")
        XCTAssertTrue(retry.exists, "no Retry after a failed send")
        retry.tap()
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
        XCTAssertTrue(labelled(app, "Reply sent to Sarah Lee").waitForExistence(timeout: 10))
    }

    // MARK: - 5. Debug info and Report Bug; the PC clock warning

    func testDebugInfoShowsStatusesAndCopiesAReport() throws {
        let app = launch(["-AmikaUITestClockAhead"])
        openSettings(app, .about, link: "debugInfoLink")
        XCTAssertTrue(labelled(app, "Bridge version").waitForExistence(timeout: 10))
        XCTAssertTrue(labelled(app, "Watch link").exists)
        // Debug Info hides the tab bar (SettingsWiringViews.swift), so no row can straddle it at audit time.
        let bar = app.tabBars.firstMatch
        let hidden = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: bar)
        XCTAssertEqual(XCTWaiter.wait(for: [hidden], timeout: 5), .completed, "Debug Info must hide the tab bar")
        try audit(app, "debug")
        let clock = labelled(app, "Mac clock")
        reach(app, clock, swipes: 6)
        XCTAssertTrue(clock.waitForExistence(timeout: 10), "no Mac clock warning with the Bridge 12 minutes ahead")
        let copy = element(app, "copyReportButton")
        reach(app, copy, swipes: 8)
        // CI run 47230154742: 'reportCopied' was not there 5 s after the tap. The note is a new row under Share
        // Report: with Copy Report reached at the screen's bottom edge the row is created below it, off screen,
        // where the Form has not made it yet. So: let the swipes stop, tap, and if the note is not there, bring the
        // rows below into view and look again (a missing note after that is a real failure).
        Thread.sleep(forTimeInterval: 1)
        XCTAssertTrue(copy.isHittable, "Copy Report is not tappable at \(copy.frame)")
        copy.tap()
        let copied = element(app, "reportCopied")
        if !copied.waitForExistence(timeout: 3) {
            print("AUDIT-DEBUG reportCopied not found 3 s after the tap; Copy Report frame=\(copy.frame), swiping up once")
            app.swipeUp()
        }
        XCTAssertTrue(copied.waitForExistence(timeout: 5), "no 'copied' note after Copy Report")
        XCTAssertTrue(element(app, "shareReportButton").exists, "no Share Report")
    }

    // MARK: - 6. Send Feedback; Export My Data only when the Bridge can

    func testFeedbackSendsAndExportIsHiddenWithoutTheCapability() throws {
        let app = launch()
        openSettings(app, .about, link: "feedbackLink")
        let said = element(app, "feedbackSaid")
        XCTAssertTrue(said.waitForExistence(timeout: 5))
        XCTAssertFalse(element(app, "sendFeedbackButton").isEnabled, "Send Feedback is enabled with nothing to send")
        try audit(app, "feedback")
        said.tap()
        said.typeText("It is Tuesday")
        element(app, "sendFeedbackButton").tap()
        XCTAssertTrue(labelled(app, "Thanks - saved on your Mac").waitForExistence(timeout: 10))
        XCTAssertFalse(element(app, "exportDataButton").exists, "Export My Data is shown though the Bridge cannot export")
    }

    func testExportShowsWhenTheBridgeCanExport() {
        let app = launch(["-AmikaUITestExport"])
        openSettings(app, .about, link: "feedbackLink")
        let export = element(app, "exportDataButton")
        XCTAssertTrue(export.waitForExistence(timeout: 10), "no Export My Data though the Bridge offers /export")
        export.tap()
        XCTAssertTrue(element(app, "exportShareLink").waitForExistence(timeout: 10), "the export did not arrive")
    }

    // MARK: - 7. Camera: the permission row, and the Desk Mode placeholder

    func testCameraDeniedOffersOpenSettings() throws {
        let app = launch(["-AmikaUITestCameraDenied"])
        app.tabBars.buttons["Camera"].tap()
        let open = element(app, "cameraOpenSettingsButton")
        reach(app, open, swipes: 4)
        XCTAssertTrue(open.waitForExistence(timeout: 5), "no Open Settings when the camera is denied")
        XCTAssertTrue(element(app, "deskModePlaceholder").exists, "no Desk Mode placeholder")
        try audit(app, "camera-denied")
    }
}
