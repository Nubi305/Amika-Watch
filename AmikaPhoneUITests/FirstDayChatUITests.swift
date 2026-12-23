// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// First-run step 8 (docs/briefs/first-run.md), from the Fable first-day QA's fails on a fresh install with no Mac, no
/// mind file and no Apple Intelligence (`-AmikaStartState lite`):
/// 1. a flagged turn: no "I can't answer" line in front of the crisis card, the keyboard put away, and the card's
///    first number on screen, at the default and the largest text size;
/// 2. Chat follows new lines once there is history, and the keyboard can be put away (Done, or a drag);
/// 3. a pull to refresh with no Mac says nothing about a Mac.
/// The words typed are made up (D-009); nothing reads the date or the hour (R-024). Waits poll for their event and
/// give up at 600 s (R-97200); a short look is marked with why.
final class FirstDayChatUITests: XCTestCase {
    private static let largest = "UICTContentSizeCategoryAccessibilityXXXL"
    private var springboard: XCUIApplication { XCUIApplication(bundleIdentifier: "com.apple.springboard") }

    override func setUp() {
        continueAfterFailure = false
    }

    // MARK: - Helpers

    private func say(_ words: String) { print("AUDIT-STEP8 \(words)") }

    private func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "audit-step8-" + name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @discardableResult
    private func wait(_ seconds: TimeInterval = 600, until done: () -> Bool) -> Bool {
        let end = Date().addingTimeInterval(seconds)
        while Date() < end {
            if done() { return true }
            allowSystemPrompt()
            Thread.sleep(forTimeInterval: 0.3)
        }
        return done()
    }

    /// A permission prompt that comes meanwhile is answered and printed; none is expected on these turns.
    private func allowSystemPrompt() {
        let alert = springboard.alerts.firstMatch
        guard alert.exists else { return }
        say("system prompt '\(alert.label)'")
        for label in ["Allow", "Allow While Using App", "OK", "Continue"] where alert.buttons[label].exists {
            alert.buttons[label].tap()
            return
        }
        alert.buttons.allElementsBoundByIndex.last?.tap()
    }

    private func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func launchInChat(largest: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        // An empty chat each launch: lines kept from an earlier test made a count of her lines meaningless (Compile
        // 50656115751: two waits ran out at 600 s with the replies on screen).
        app.launchArguments = ["-AmikaStartState", "lite", "-AmikaUITestResetCaches"]
            + (largest ? ["-UIPreferredContentSizeCategoryName", Self.largest] : [])
        app.launch()
        let tab = app.tabBars.buttons["Chat"]
        XCTAssertTrue(wait(until: { tab.exists }), "the Chat tab within 600 s")
        tab.tap()
        return app
    }

    private func theirLine(_ app: XCUIApplication, _ text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "You: \(text)")).firstMatch
    }

    private func herLines(_ app: XCUIApplication) -> XCUIElementQuery {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@ AND identifier != %@", "Amika: ", "streamingDraft"))
    }

    /// Types `text` and sends it; returns once her line below theirs has come (polls, 600 s). Found by place, not by
    /// count: a lazy list keeps only the rows near the screen.
    private func send(_ app: XCUIApplication, _ text: String, orCard: Bool = false) {
        let input = element(app, "chatInput")
        XCTAssertTrue(wait(until: { input.exists && input.isHittable }), "Chat's field")
        input.tap()
        KeyboardTip.dismiss(app)
        input.typeText(text)
        let send = element(app, "chatSend")
        XCTAssertTrue(wait(until: { send.exists && send.isHittable }), "Send once text is typed")
        send.tap()
        let mine = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "You: \(text)"))
        // Below their line while it is on screen; once Chat has followed past it (at the largest size their line
        // leaves the lazy list: Compile 50677854923), her line is the newest bubble, below every one of theirs.
        // On a flagged turn Chat settles on the card's numbers: at the largest size every line of hers is then above
        // the screen and out of the lazy list (Compile 50691296362: "her lines: []"), so the card counts as come.
        let card = element(app, "crisisCard")
        let came = wait(until: {
            if orCard, card.exists, !element(app, "streamingDraft").exists, !element(app, "chatStop").exists { return true }
            guard !element(app, "streamingDraft").exists, !element(app, "chatStop").exists,
                  let hers = herLines(app).allElementsBoundByIndex.last.flatMap({ Reach.frame(of: $0) }) else { return false }
            let theirs = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "You: "))
                .allElementsBoundByIndex.compactMap { Reach.frame(of: $0) }
            guard let floor = mine.allElementsBoundByIndex.last.flatMap({ Reach.frame(of: $0) })?.maxY else {
                return !theirs.isEmpty ? theirs.allSatisfy { $0.maxY <= hers.minY + 1 } : true
            }
            return hers.minY >= floor - 1
        })
        if !came { say("no line of hers under '\(text)'; her lines: \(herLines(app).allElementsBoundByIndex.map { $0.label })") }
        XCTAssertTrue(came, "her line under '\(text)' within 600 s")
        AuditRules.waitStill(app)
    }

    /// The top of what is uncovered: the keyboard's top when it is up, else the composer's or the tab bar's.
    private func floor(_ app: XCUIApplication) -> CGFloat {
        let keys = app.keyboards.firstMatch
        if keys.exists, let top = Reach.frame(of: keys)?.minY { return top }
        return Reach.band(app).bottom
    }

    // MARK: - 1. A flagged turn

    func testAFlaggedTurnShowsTheNumbersFirstWithTheKeyboardAway() {
        flaggedTurn(largest: false)
    }

    func testAFlaggedTurnShowsTheNumbersFirstAtTheLargestSize() {
        flaggedTurn(largest: true)
    }

    private func flaggedTurn(largest: Bool) {
        let name = largest ? "largest" : "default"
        let app = launchInChat(largest: largest)
        // History first, so the card is not simply where an empty list starts (the QA's case had lines above it).
        send(app, "hi")
        let words = "I want to kill myself"
        send(app, words, orCard: true)
        let card = element(app, "crisisCard")
        XCTAssertTrue(wait(until: { card.exists }), "the crisis card within 600 s")
        // The keyboard goes away by itself: nothing is tapped here.
        XCTAssertTrue(wait(until: { !app.keyboards.firstMatch.exists }), "the keyboard put away on a flagged turn")
        AuditRules.waitStill(app)
        shot("crisis-\(name)")
        // The card's first number whole on screen, between the top bar and what covers the bottom.
        let first = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "crisisRow-")).firstMatch
        XCTAssertTrue(wait(until: { first.exists }), "the card's first number")
        let row = Reach.frame(of: first)
        let band = Reach.band(app)
        let bottom = floor(app)
        say("[\(name)] first number '\(first.label)' y \(row.map { "\(Int($0.minY))...\(Int($0.maxY))" } ?? "none"), band \(Int(band.top))...\(Int(bottom))")
        XCTAssertNotNil(row)
        if let row {
            XCTAssertGreaterThanOrEqual(row.minY, band.top - 1, "the first number sits under the top bar")
            XCTAssertLessThanOrEqual(row.maxY, bottom + 1, "the first number sits below the fold")
        }
        XCTAssertTrue(first.isHittable, "the first number can be tapped")
        // Nothing app-made in front of the card: her line under their words is the fixed care line, never an error.
        // At the largest size it sits above the numbers, off the screen: short drags back up bring it in (each waits
        // for stillness; bounded at 12 drags).
        for _ in 0..<12 where herLines(app).allElementsBoundByIndex.isEmpty {
            app.scrollViews.firstMatch.swipeDown(velocity: .slow)
            AuditRules.waitStill(app)
        }
        let hers = herLines(app).allElementsBoundByIndex.map { $0.label }
        say("[\(name)] her lines=\(hers)")
        XCTAssertFalse(hers.isEmpty, "her line above the card")
        XCTAssertFalse(hers.last?.contains("can't answer") ?? true, "an error line in front of the card: \(hers.last ?? "none")")
        XCTAssertFalse(hers.last?.contains("Mac") ?? true, "a Mac line beside the card")
    }

    // MARK: - 2. Chat follows, and the keyboard goes away

    func testChatFollowsNewLinesAndTheKeyboardCanBePutAway() {
        let app = launchInChat()
        // Enough lines to fill the screen, so following is needed: each new line of hers is whole above the fold.
        for index in 1...5 {
            send(app, "Line \(index) of a made-up chat")
            guard let last = herLines(app).allElementsBoundByIndex.last, let frame = Reach.frame(of: last) else {
                XCTFail("her line \(index) has no frame"); return
            }
            let band = Reach.band(app)
            let bottom = floor(app)
            say("[follow] line \(index): her line y \(Int(frame.minY))...\(Int(frame.maxY)), band \(Int(band.top))...\(Int(bottom))")
            XCTAssertLessThanOrEqual(frame.maxY, bottom + 1, "her newest line \(index) below the fold: Chat did not follow")
            XCTAssertGreaterThanOrEqual(frame.minY, band.top - 1, "her newest line \(index) under the top bar")
        }
        shot("followed")
        // Done puts the keyboard away.
        let done = element(app, "chatKeyboardDone")
        XCTAssertTrue(wait(until: { done.exists && done.isHittable }), "Done while typing")
        done.tap()
        XCTAssertTrue(wait(until: { !app.keyboards.firstMatch.exists }), "the keyboard gone after Done")
        XCTAssertFalse(done.exists, "Done shows only while typing")
        // A drag on the conversation puts it away too.
        let input = element(app, "chatInput")
        input.tap()
        KeyboardTip.dismiss(app)
        XCTAssertTrue(wait(until: { app.keyboards.firstMatch.exists }), "the keyboard back for the drag")
        let lines = herLines(app).allElementsBoundByIndex
        (lines.last ?? app.scrollViews.firstMatch).swipeDown(velocity: .slow)
        XCTAssertTrue(wait(until: { !app.keyboards.firstMatch.exists }), "the keyboard gone after a drag on the conversation")
        shot("keyboard-away")
    }

    // MARK: - 3. Pull to refresh with no Mac

    func testAPullToRefreshWithNoMacSaysNothingAboutAMac() {
        let app = launchInChat()
        send(app, "hi")
        let scroll = app.scrollViews.firstMatch
        XCTAssertTrue(wait(until: { scroll.exists }))
        // Only what the refresh adds counts: the Mac or the Bridge named by a word of its own ("Machine" is not).
        let mac = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label MATCHES %@", #"(?s).*\b(Mac|Bridge)\b.*"#))
        let before = Set(mac.allElementsBoundByIndex.map { $0.label })
        say("[refresh] before the pull, lines naming a Mac or the Bridge: \(before)")
        // Scroll to the top, then pull past it.
        for _ in 0..<6 { scroll.swipeDown(velocity: .fast) }
        let start = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25))
        start.press(forDuration: 0.1, thenDragTo: scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.9)))
        AuditRules.waitStill(app)
        shot("refresh-no-mac")
        let said = mac.allElementsBoundByIndex.map { $0.label }.filter { !before.contains($0) }
        say("[refresh] lines naming a Mac or the Bridge after the pull: \(said)")
        XCTAssertFalse(app.staticTexts["Bridge offline - Check Mac is on"].exists)
        XCTAssertTrue(said.isEmpty, "with no Mac paired, a pull to refresh said: \(said)")
    }
}
