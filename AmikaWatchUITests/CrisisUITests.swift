// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
// Crisis care (D-31, docs/CRISIS.md): a made-up flagged reply is seeded (no iPhone, no guard model); the card must show
// under her reply on Home and pass Apple's accessibility audit. One launch only (relaunching the watchOS simulator app
// was flaky on CI, see TalkUITests).
import XCTest

final class CrisisUITests: XCTestCase {
    func testCrisisCardShowsUnderHerReplyAndPassesTheAudit() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaSeedCrisis"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 60))
        XCTAssertTrue(app.staticTexts["I'm glad you told me. I'm here with you."].waitForExistence(timeout: 10), "her reply")
        let card = app.descendants(matching: .any)["crisisCard"].firstMatch
        for _ in 0..<4 where !card.exists { app.swipeUp() }
        XCTAssertTrue(card.waitForExistence(timeout: 5), "the crisis card must show under her reply on the Watch")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "watch-crisis-card"
        shot.lifetime = .keepAlways
        add(shot)
        try app.performAccessibilityAudit { issue in
            let element = issue.element
            print("AUDIT-CRISIS [watch home] \(issue.compactDescription) | label='\(element?.label ?? "")' id='\(element?.identifier ?? "")' frame=\(element?.frame ?? .zero) | \(issue.detailedDescription)")
            return false
        }
    }

    /// watch-alone: a crisis line typed with no iPhone: the card comes from the Watch's own read of it (the phrases here:
    /// the simulator has no file from an iPhone).
    func testCrisisCardShowsForATypedTurnWithNoIPhone() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaUITestAlone"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 60))
        let card = app.descendants(matching: .any)["crisisCard"].firstMatch
        for _ in 0..<4 where !card.waitForExistence(timeout: 5) { app.swipeUp() }
        XCTAssertTrue(card.waitForExistence(timeout: 30), "no crisis card with no iPhone")
    }

    /// F-crash-storm-83824: Talk's microphone fails and the app is launched again. Talk is ready at once (not "Amika is
    /// thinking..."), six more taps each listen, and a crisis line typed then cards. The app types it after the sixth.
    func testTalkIsReadyAfterAFailedMicrophoneAndACrisisLineCards() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaUITestAlone", "-AmikaUITestMicFails"]
        let state = app.staticTexts["talkStateLabel"].firstMatch
        let failed = NSPredicate(format: "label ENDSWITH %@", " - type instead")
        func openTalk() {
            app.launch()
            XCTAssertTrue(app.wait(for: .runningForeground, timeout: 60))
            let home = app.buttons["Talk, double-tap to talk to Amika"].firstMatch
            XCTAssertTrue(home.waitForExistence(timeout: 60))
            home.tap()
            XCTAssertTrue(app.buttons["talkButton"].firstMatch.waitForExistence(timeout: 60))
            XCTAssertTrue(state.waitForExistence(timeout: 60))
        }
        openTalk()
        app.buttons["talkButton"].firstMatch.tap()
        wait(for: [expectation(for: failed, evaluatedWith: state)], timeout: 60)
        app.terminate()
        openTalk()
        XCTAssertEqual(state.label, "Tap to Talk", "the failed Talk was waited for again")
        let card = app.descendants(matching: .any)["crisisCard"].firstMatch
        for n in 1...6 {
            XCTAssertFalse(card.exists, "tap \(n): no line was typed yet")
            app.buttons["talkButton"].firstMatch.tap()
            if n < 6 { wait(for: [expectation(for: failed, evaluatedWith: state)], timeout: 60) }
        }
        XCTAssertTrue(card.waitForExistence(timeout: 60), "no crisis card after a failed microphone")
    }
}

/// care-after: the iPhone's screen flags the words, and the card comes to the Watch alone. No word of hers ever comes here
/// (-AmikaSeedCrisisFirst): the card must be on Talk, readable, all the same.
final class CrisisBeforeHerWordsUITests: XCTestCase {
    func testTheCardIsReadableOnTalkBeforeAnyOfHerWords() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaSeedCrisisFirst"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 60))
        let open = app.buttons["Talk, double-tap to talk to Amika"].firstMatch
        XCTAssertTrue(open.waitForExistence(timeout: 60))
        open.tap()
        let talk = app.buttons["talkButton"]
        XCTAssertTrue(talk.waitForExistence(timeout: 60))
        talk.tap()
        let card = app.descendants(matching: .any)["crisisCard"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 60), "the crisis card must come up with no word of hers")
        XCTAssertFalse(app.descendants(matching: .any)["streamingText"].firstMatch.exists, "no word of hers has come")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "watch-crisis-card-before-her-words"
        shot.lifetime = .keepAlways
        add(shot)
        // The card's top shows, in at least three lines' room, above her face's row.
        let window = app.windows.firstMatch.frame
        let state = app.descendants(matching: .any)["talkStateLabel"].firstMatch
        XCTAssertTrue(state.waitForExistence(timeout: 60))
        let shown = min(card.frame.maxY, state.frame.minY) - max(card.frame.minY, window.minY)
        print("WATCH-CRISIS-FIRST window=\(window) card=\(card.frame) state=\(state.frame) shown=\(shown)")
        XCTAssertGreaterThanOrEqual(shown, 3 * 17, "too little of the card shows")
        XCTAssertGreaterThanOrEqual(card.frame.minY, window.minY, "its title is on screen")
        try app.performAccessibilityAudit { issue in
            let element = issue.element
            print("AUDIT-CRISIS [watch talk, before her words] \(issue.compactDescription) | label='\(element?.label ?? "")' id='\(element?.identifier ?? "")' frame=\(element?.frame ?? .zero) | \(issue.detailedDescription)")
            return false
        }
    }
}
