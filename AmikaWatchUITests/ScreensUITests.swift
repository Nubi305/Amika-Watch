// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// The Watch screens piece (docs/SPEC_STATUS.md 2.8): Retry on the banner, the two rows of Home buttons, the Digest
/// rows, a reply that fails then is retried, Mark Done, the kept Look and Try Again / Cancel, the typed fallback
/// when the mic is denied, Replay, the new Settings rows. `-AmikaUITestScreens` seeds the data and stands in for
/// the iPhone (WatchViewModel.seedScreensUITest); nothing is saved.
/// One launch, like TalkUITests: relaunching the watchOS simulator app between tests was flaky on CI.
final class ScreensUITests: XCTestCase {
    private func audit(_ app: XCUIApplication, _ screen: String) throws {
        try app.performAccessibilityAudit { issue in
            let element = issue.element
            print("AUDIT-WATCH [screens-\(screen)] \(issue.compactDescription) | label='\(element?.label ?? "")' id='\(element?.identifier ?? "")' frame=\(element?.frame ?? .zero) | \(issue.detailedDescription)")
            return false
        }
    }

    /// Scrolls with the Digital Crown until the element can be tapped (`delta` < 0 scrolls up). The crown touches
    /// nothing on screen: finger drags here started on her face or turned into "swipe up = Settings" at the end of
    /// Home (spec 19.2); CI run 47014616003 left Tap to Talk unhittable after 16 of them. WatchReplyUITests scrolls
    /// Home the same way.
    /// The turning is CrownScroll's (small steps, a check after each, then the other way), so a lazy List row is not
    /// turned past; a negative `delta` starts upward.
    private func reach(_ element: XCUIElement, in app: XCUIApplication, _ what: String, delta: Double = 0.5,
                       file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), "missing \(what)", file: file, line: line)
        CrownScroll.reach(element, step: delta < 0 ? -0.2 : 0.2)
        XCTAssertTrue(element.isHittable, "\(what) cannot be tapped", file: file, line: line)
    }

    private func label(_ element: XCUIElement, becomes predicate: String, _ argument: String, timeout: TimeInterval = 15) {
        let done = expectation(for: NSPredicate(format: predicate, argument), evaluatedWith: element)
        wait(for: [done], timeout: timeout)
    }

    func testWatchScreens() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaUITestScreens"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 60))
        let width = Int(app.windows.firstMatch.frame.width)
        func shot(_ name: String) {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = "watch\(width)-screens-\(name)"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        func back() { app.navigationBars.buttons.firstMatch.tap() }
        // watch-link step 7, HIG 8: each main screen has its short title (AmikaCore WatchScreenTitle).
        func titled(_ title: String) {
            let inBar = app.navigationBars[title].exists || app.navigationBars.staticTexts[title].exists
            XCTAssertTrue(inBar || app.staticTexts[title].firstMatch.waitForExistence(timeout: 5), "no title \(title)")
        }

        // Home: the Bridge-offline banner offers Retry; the four buttons are 44 pt or more.
        XCTAssertTrue(app.buttons["Talk, double-tap to talk to Amika"].firstMatch.waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Retry"].firstMatch.waitForExistence(timeout: 10), "no Retry on the Bridge-offline banner")
        shot("home")
        try audit(app, "home")
        let digestButton = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Digest'")).firstMatch
        let homeButtons = [digestButton, app.buttons["Look, double-tap to let Amika see"].firstMatch,
                           app.buttons["Settings"].firstMatch, app.buttons["quickIdeaButton"].firstMatch]
        for button in homeButtons {
            XCTAssertTrue(button.waitForExistence(timeout: 10), "missing a Home button")
            XCTAssertGreaterThanOrEqual(button.frame.width, 44, "\(button.label) is narrower than 44 pt")
            XCTAssertGreaterThanOrEqual(button.frame.height, 44, "\(button.label) is lower than 44 pt")
        }

        // Swipe left on Home = Digest (spec 19.2), from beside the clock so the hold-to-talk area is not touched.
        // Recorded, not asserted: how the simulator delivers the drag is what this measures.
        let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.2))
        let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.2))
        from.press(forDuration: 0.05, thenDragTo: to)
        let danaRow = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Dana Lee'")).firstMatch
        let swipeOpened = danaRow.waitForExistence(timeout: 5)
        print("AUDIT-WATCH [screens-swipe] swipe left on Home opened the Digest: \(swipeOpened)")
        if swipeOpened { back() }

        // Talk: her last answer can be replayed; the mic is denied, so the next step is typing.
        let talkLink = app.buttons["Talk, double-tap to talk to Amika"].firstMatch
        // A scroll that begins on her face must be silent: no mic, no Listening (HoldTouch.pressDelay). One short
        // drag from her face (15% of the screen: under the 40 pt swipe); the trace is what the hold area made of it,
        // with its timing in this simulator.
        let face = app.buttons["holdToTalkArea"].firstMatch
        if face.waitForExistence(timeout: 5) {
            let start = face.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4))
            start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -0.15 * app.frame.height)))
        }
        reach(talkLink, in: app, "Tap to Talk")
        let trace = app.staticTexts["holdTrace"].firstMatch
        let traced = trace.exists ? trace.label : "no drag started on her"
        print("AUDIT-WATCH [screens-scroll] hold area after scrolling Home: \(traced)")
        XCTAssertFalse(traced.hasPrefix("held"), "a scroll on Home opened the mic: \(traced)")
        talkLink.tap()
        let talk = app.buttons["talkButton"].firstMatch
        XCTAssertTrue(talk.waitForExistence(timeout: 10))
        titled("Talk")
        XCTAssertTrue(app.buttons["replayButton"].firstMatch.waitForExistence(timeout: 5), "no Replay for her last answer")
        talk.tap()
        let typeInstead = app.buttons["typeInsteadButton"].firstMatch
        XCTAssertTrue(typeInstead.waitForExistence(timeout: 10), "mic denied did not offer typing")
        XCTAssertEqual(app.staticTexts["talkStateLabel"].firstMatch.label, "Mic not allowed - type instead")
        shot("talk-mic-denied")
        try audit(app, "talk-mic-denied")
        typeInstead.tap()
        XCTAssertTrue(app.buttons["typedSendButton"].firstMatch.waitForExistence(timeout: 10), "missing the typed screen")
        XCTAssertFalse(app.buttons["typedSendButton"].firstMatch.isEnabled, "Send is enabled with nothing typed")
        shot("typed")
        try audit(app, "typed")
        back()
        // Replay: tapping it starts her speaking, so Stop takes its place.
        let replay = app.buttons["replayButton"].firstMatch
        XCTAssertTrue(replay.waitForExistence(timeout: 10))
        replay.tap()
        let stop = app.buttons["Stop"].firstMatch
        XCTAssertTrue(stop.waitForExistence(timeout: 10), "Replay did not start her speaking")
        shot("talk-replaying")
        stop.tap()  // the turn ends, so the Look below is not queued behind it
        back()

        reach(digestButton, in: app, "Digest button")
        digestButton.tap()

        // Digest: rows with initial, source and status; the thread; a reply that fails, then the retry.
        XCTAssertTrue(danaRow.waitForExistence(timeout: 10), "missing the NEEDS REPLY row")
        titled("Digest")
        shot("digest")
        try audit(app, "digest")
        // Sam's WAITING row is below the fold, and the list only builds rows near the screen.
        let samRow = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Sam Ortiz'")).firstMatch
        XCTAssertTrue(samRow.exists || CrownScroll.reach(samRow), "missing the WAITING row")
        reach(danaRow, in: app, "Dana Lee's row", delta: -0.5)
        danaRow.tap()
        let suggestion = app.buttons["On my way"].firstMatch
        reach(suggestion, in: app, "the suggested reply")
        titled("Message")
        suggestion.tap()
        let send = app.buttons["Send"].firstMatch
        reach(send, in: app, "Send")
        send.tap()
        // HIG 7: the confirmation's buttons are verbs, Send and Cancel, never Yes / No.
        let confirm = app.buttons["replyConfirmSend"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 10), "no confirmation before sending")
        XCTAssertEqual(confirm.label, "Send")
        XCTAssertEqual(app.buttons["replyConfirmCancel"].firstMatch.label, "Cancel")
        XCTAssertFalse(app.buttons["Yes"].exists || app.buttons["No"].exists, "the confirmation still says Yes / No")
        confirm.tap()
        let status = app.staticTexts["replyStatus"].firstMatch
        XCTAssertTrue(status.waitForExistence(timeout: 10), "no reply status")
        label(status, becomes: "label BEGINSWITH %@", "Not sent")
        let retry = app.buttons["replyRetryButton"].firstMatch
        reach(retry, in: app, "Retry under the failed reply")
        shot("thread-failed")
        try audit(app, "thread")
        retry.tap()
        label(status, becomes: "label == %@", "Sent")
        XCTAssertTrue(app.buttons["openOnPhoneButton"].firstMatch.exists, "missing Open on iPhone")
        let markDone = app.buttons["markDoneButton"].firstMatch
        reach(markDone, in: app, "Mark Done")
        markDone.tap()
        // Marked done: the thread screen closes and the row is gone.
        let sam = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Sam Ortiz'")).firstMatch
        XCTAssertTrue(sam.waitForExistence(timeout: 10), "the thread screen did not close after Mark Done")
        XCTAssertFalse(danaRow.exists, "the thread marked done is still in the Digest")
        shot("digest-after-done")
        back()

        // Look: the kept description, then a Look that fails offers Try Again and Cancel.
        let look = app.buttons["Look, double-tap to let Amika see"].firstMatch
        reach(look, in: app, "Look button")
        look.tap()
        let lookLabel = app.staticTexts["lookStateLabel"].firstMatch
        XCTAssertTrue(lookLabel.waitForExistence(timeout: 10))
        titled("Look")
        XCTAssertEqual(lookLabel.label, "She saw: Kitchen, coffee mug")
        let lookNow = app.buttons["Look Now"].firstMatch
        reach(lookNow, in: app, "Look Now")
        lookNow.tap()
        let tryAgain = app.buttons["lookTryAgainButton"].firstMatch
        XCTAssertTrue(tryAgain.waitForExistence(timeout: 25), "no Try Again after a Look with no iPhone")
        shot("look-failed")
        try audit(app, "look-failed")
        let cancel = app.buttons["lookCancelButton"].firstMatch
        reach(cancel, in: app, "Cancel")
        cancel.tap()
        label(lookLabel, becomes: "label == %@", "She saw: Kitchen, coffee mug")
        back()

        // Settings: the rows the spec lists, the volume slider, About.
        let settings = app.buttons["Settings"].firstMatch
        reach(settings, in: app, "Settings button")
        settings.tap()
        // Its first row: the list builds only rows near the screen, so a row further down may not exist yet.
        let firstRow = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Hourly Time Voice'")).firstMatch
        XCTAssertTrue(firstRow.waitForExistence(timeout: 10), "Settings did not open")
        titled("Settings")
        let version = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Version'")).firstMatch
        CrownScroll.reach(version, steps: 30)
        XCTAssertTrue(version.exists, "missing About > Version")
        shot("settings-about")
        try audit(app, "settings-about")
        back()
    }
}
