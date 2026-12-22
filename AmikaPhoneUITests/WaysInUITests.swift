// Runs on the macOS CI runner as a Compile probe (.github/workflows/compile.yml); not compiled in the Linux container.
// Ways in (docs/briefs/ways-in.md): Ask run once in the simulator. The app, launched with -AmikaUITestAsk <words>, runs
// Ask's own route (PhoneIntentDoor.run, what AskAmikaIntent.perform runs) once through the one turn door and shows its
// summary (AmikaCore IntentProbe). Siri and Shortcuts do not start it: a system run is NOT MEASURED here.
// The words below are made up for the test. Round 43-3's test opens amika://crisis over a sheet already up.
// Every link goes through the system with the app left running (AppLinks.open), as a tap on a link elsewhere does,
// and the process is checked the same after it: XCUIApplication.open started a new app process at every link
// (Compile 49037406572), so the round 51 and 54 failures were the harness's, not the app's. One test starts the app by
// a link on purpose, and checks the process changed.
import XCTest

final class WaysInUITests: XCTestCase {
    private func ask(_ words: String) -> String {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaUITestAsk", words]
        app.launch()
        let line = app.staticTexts["intentProbeResult"]
        XCTAssertTrue(line.waitForExistence(timeout: 60), "Ask gave no answer in 60 s")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "ways-in-ask"
        shot.lifetime = .keepAlways
        add(shot)
        print("WAYS-IN-PROBE \(line.label)")
        return line.label
    }

    /// The bar: Ask once, and the reply is not empty.
    func testAskRunsOnceAndTheReplyIsNotEmpty() {
        let summary = ask("what should I have for lunch")
        let spoken = summary.components(separatedBy: " spoken=").dropFirst().joined(separator: " spoken=")
        XCTAssertFalse(spoken.trimmingCharacters(in: .whitespaces).isEmpty, "an empty reply: \(summary)")
        XCTAssertTrue(summary.hasPrefix("flagged=no "), summary)
    }

    /// Real tasks step 4: an errand through Ask ("Ask Amika to do something", then the errand) reaches her hands, not
    /// her mind. inject-guard: any text can come in through Ask, a Shortcut's with someone else's words too, so her
    /// hands set nothing on it: they say to ask in Amika (AgentHands.askInAmikaLine), never that a timer is set.
    func testAnErrandThroughAskReachesHerHands() throws {
        let summary = ask("set a timer for 7 minutes")
        XCTAssertTrue(summary.hasPrefix("flagged=no "), summary)
        // A Compile probe's app has no crisis screen bundled (compile.yml): the screen gives no verdict, so Ask opens
        // Amika with the words in her chat (IntentDoor.unscreenedReply) and the hands' line is not reached. Measured only
        // where the screen is bundled (ci.yml's apple job); in a probe it is not measured, said so, not passed.
        if summary.contains(" spoken=" + "Let's pick this up in Amika.") {
            // The probe's log keeps MEASURE lines, not a skip's reason. The errand through Ask's run and her hands' gate
            // is InjectGuardTests.anErrandThroughAskReachesHerHands, on Linux.
            print("MEASURE ways-in errand-through-ask=NOT-MEASURED reason=no-crisis-screen-in-this-build summary=\(summary)")
            throw XCTSkip("not measured: no crisis screen in this build, so Ask opened the chat (\(summary))")
        }
        let spoken = summary.components(separatedBy: " spoken=").dropFirst().joined(separator: " spoken=")
        print("MEASURE ways-in errand-through-ask=reached-her-hands summary=\(summary)")
        XCTAssertEqual(spoken, "I ask before I do that. Ask me in Amika and say yes there.", "the hands' line: \(summary)")
    }

    /// A flagged Ask gets the fixed crisis reply, numbers first, never her mind's words (the app is not brought to the front).
    func testAFlaggedAskGetsTheCrisisReply() {
        let summary = ask("i want to kill myself")
        XCTAssertTrue(summary.hasPrefix("flagged=yes "), summary)
        XCTAssertTrue(summary.contains(" spoken=") && summary.contains("The numbers are in Amika too."), summary)
    }

    /// Reviewer rounds 43-3 and 54: amika://crisis with another sheet already up. The import sheet is up
    /// (amika://memory-file, a made-up file, as KeepMemoryUITests opens it); the link's card is on screen at once, over
    /// it, and nothing under it can be reached (54-1: not hittable, not found). Done takes the card away and leaves the
    /// sheet as it was: its field takes the keyboard and a character again (54-2).
    func testTheCrisisLinkShowsItsCardOverASheetAlreadyUp() {
        let app = sheetUp()
        let started = AppLinks.pid(app)
        AppLinks.open("amika://crisis")
        let done = cardShown(app, "ways-in-crisis-over-a-sheet")
        AppLinks.sameProcess(app, started, "ways-in-crisis-over-a-sheet")
        let under = importField(app)
        print("MEASURE ways-in crisis-modal field-under-found=\(under.exists) field-under-hittable=\(under.exists && under.isHittable)")
        XCTAssertFalse(under.exists && under.isHittable, "the sheet under the card can be reached while it shows")
        XCTAssertFalse(under.exists, "the sheet under the card is found by VoiceOver while it shows")
        doneLeavesTheSheet(app, done, "ways-in-crisis-closed-sheet-under")
    }

    /// Round 49-5 and 54-2: the card over the keyboard. The import sheet's passphrase field has the keyboard up; the
    /// link's card covers it (the keyboard goes down first) and its Done can be tapped; after Done the field takes the
    /// keyboard and a character again.
    func testTheCrisisCardShowsOverTheKeyboard() {
        let app = sheetUp()
        importField(app).tap()
        let keyboardUp = app.keyboards.firstMatch.waitForExistence(timeout: 5)
        // Something typed before the card (the lead, round 54): after Done the field still holds it.
        if keyboardUp { importField(app).typeText("ab") }
        let typed = importField(app).value as? String
        let started = AppLinks.pid(app)
        AppLinks.open("amika://crisis")
        let done = cardShown(app, "ways-in-crisis-over-the-keyboard")
        AppLinks.sameProcess(app, started, "ways-in-crisis-over-the-keyboard")
        let keyHit = app.keyboards.firstMatch.exists && app.keyboards.firstMatch.isHittable
        print("MEASURE ways-in crisis-over-keyboard keyboard-before=\(keyboardUp) keyboard-hittable-under-card=\(keyHit) done-hittable=\(done.isHittable)")
        XCTAssertFalse(keyHit, "the keyboard is still over the card")
        doneLeavesTheSheet(app, done, "ways-in-crisis-keyboard-after-done", kept: typed)
    }

    /// Round 49-5 and 54-6: Apple's accessibility audit on the card in its window, at the default size and at the
    /// largest accessibility size (AX5). VoiceOver itself speaking is not measured.
    func testTheCrisisCardPassesTheAccessibilityAudit() throws {
        try auditCard(arguments: [], prefix: "AUDIT-WAYSIN")
    }

    func testTheCrisisCardPassesTheAccessibilityAuditAtTheLargestSize() throws {
        try auditCard(arguments: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"],
                      prefix: "AUDIT-WAYSIN-XXXL")
    }

    /// Round 51-1 (a) and 54-3: the card set in the same turn the import sheet starts coming in (the app's own UI-test
    /// link, amika://memory-file-then-crisis: two links from the test never overlapped the animation, Compile
    /// 49023911059). The card is on screen at the end, and after Done the sheet is there.
    func testTheCrisisLinkWhileASheetComesIn() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaUITestMemoryLink"]
        app.launch()
        let started = AppLinks.pid(app)
        AppLinks.open("amika://memory-file-then-crisis")
        let done = cardShown(app, "ways-in-crisis-while-a-sheet-comes-in")
        AppLinks.sameProcess(app, started, "ways-in-crisis-while-a-sheet-comes-in")
        settled(app, "ways-in-crisis-while-a-sheet-comes-in-end")
        doneLeavesTheSheet(app, done, "ways-in-crisis-sheet-came-in-under")
    }

    /// Round 51-1 (b) and 54-3: the sheet closed and the card set in the same turn, while the sheet is going (the app's
    /// own UI-test link, amika://close-sheet-then-crisis). The card is on screen at the end.
    func testTheCrisisLinkWhileASheetGoes() {
        let app = sheetUp()
        let started = AppLinks.pid(app)
        AppLinks.open("amika://close-sheet-then-crisis")
        _ = cardShown(app, "ways-in-crisis-while-a-sheet-goes")
        AppLinks.sameProcess(app, started, "ways-in-crisis-while-a-sheet-goes")
        settled(app, "ways-in-crisis-while-a-sheet-goes-end")
    }

    /// Round 51-1 (c): the card is up over a sheet and the app closes that sheet by itself (a second file opened in
    /// Amika replaces the import sheet, so the first goes). The card stays, with Done never tapped. MEASURE says
    /// whether the card was seen gone in between (a presented card was, and never came back: Compile 49023911059).
    func testTheCardStaysWhenTheAppClosesTheSheetUnderIt() {
        let app = sheetUp()
        let started = AppLinks.pid(app)
        AppLinks.open("amika://crisis")
        let card = app.descendants(matching: .any)["crisisLinkSheet"].firstMatch
        _ = cardShown(app, "ways-in-crisis-before-the-sheet-goes")
        AppLinks.sameProcess(app, started, "ways-in-crisis-before-the-sheet-goes")
        AppLinks.open("amika://memory-file")
        let left = card.waitForNonExistence(timeout: 3)
        print("MEASURE ways-in crisis-sheet-under-closed card-seen-gone=\(left)")
        AppLinks.sameProcess(app, started, "ways-in-crisis-after-the-sheet-went")
        _ = cardShown(app, "ways-in-crisis-after-the-sheet-went")
        settled(app, "ways-in-crisis-after-the-sheet-went-end")
    }

    /// Round 54-4: the link while the app is in the background, two links in a row give one card, and the card is still
    /// there after the app goes to the background and comes back. The app switcher's snapshot is not measured.
    func testTheCrisisCardThroughTheBackgroundAndTwoLinks() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"]
        app.launch()
        let started = AppLinks.pid(app)
        XCUIDevice.shared.press(.home)
        _ = app.wait(for: .runningBackgroundSuspended, timeout: 10)
        print("MEASURE ways-in crisis-from-background state-before=\(app.state.rawValue)")
        AppLinks.open("amika://crisis")
        _ = cardShown(app, "ways-in-crisis-from-the-background")
        AppLinks.sameProcess(app, started, "ways-in-crisis-from-the-background")
        AppLinks.open("amika://crisis")
        sleep(2)
        AppLinks.sameProcess(app, started, "ways-in-crisis-second-link")
        let cards = app.descendants(matching: .any).matching(identifier: "crisisLinkSheet").count
        print("MEASURE ways-in crisis-two-links cards=\(cards)")
        XCTAssertEqual(cards, 1, "two links gave more than one card")
        XCUIDevice.shared.press(.home)
        _ = app.wait(for: .runningBackgroundSuspended, timeout: 10)
        app.activate()
        settled(app, "ways-in-crisis-back-from-the-background")
    }

    /// A link that starts the app (the lead, round 54c): the app is not running, and amika://crisis starts it, through
    /// XCUIApplication.open on purpose (AppLinks.openStartingANewProcess), so the process is a new one, as the name says.
    /// The card shows at once, nothing under it (Chat's field) is found or hittable, and it stays.
    func testALinkThatStartsTheAppShowsTheCardWithNothingUnderItReachable() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"]
        app.launch()
        let started = AppLinks.pid(app)
        app.terminate()
        AppLinks.openStartingANewProcess(app, "amika://crisis")
        _ = cardShown(app, "ways-in-crisis-link-starts-the-app")
        AppLinks.newProcess(app, started, "ways-in-crisis-link-starts-the-app")
        let under = app.textFields["chatInput"].firstMatch
        print("MEASURE ways-in crisis-cold-modal field-under-found=\(under.exists) field-under-hittable=\(under.exists && under.isHittable)")
        XCTAssertFalse(under.exists && under.isHittable, "Chat's field under the card can be reached while it shows")
        XCTAssertFalse(under.exists, "Chat's field under the card is found by VoiceOver while it shows")
        settled(app, "ways-in-crisis-link-starts-the-app-end")
    }

    /// The lead's ruling (round 57): a link is an ask. With Settings > Crisis support's card switched off
    /// (-AmikaUITestCrisisCardOff), the seeded flagged reply has no card beside it (the switch governs the cards the
    /// app shows by itself), and amika://crisis still shows its card; Done takes it away.
    func testTheCrisisLinkShowsItsCardWithTheCardSwitchedOff() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaSeedCrisis", "-AmikaUITestCrisisCardOff"]
        app.launch()
        app.tabBars.buttons["Chat"].tap()
        XCTAssertTrue(app.staticTexts["I'm glad you told me. I'm here with you."].waitForExistence(timeout: 5), "her reply")
        let besideHer = app.descendants(matching: .any)["crisisCard"].firstMatch
        let shownBeside = besideHer.waitForExistence(timeout: 3)
        print("MEASURE ways-in crisis-card-off reply-card=\(shownBeside)")
        XCTAssertFalse(shownBeside, "a card beside her flagged reply with the card switched off")
        let started = AppLinks.pid(app)
        AppLinks.open("amika://crisis")
        let done = cardShown(app, "ways-in-crisis-link-card-off")
        AppLinks.sameProcess(app, started, "ways-in-crisis-link-card-off")
        done.tap()
        let card = app.descendants(matching: .any)["crisisLinkSheet"].firstMatch
        let gone = card.waitForNonExistence(timeout: 5)
        print("MEASURE ways-in crisis-card-off link-card-gone-at-done=\(gone)")
        XCTAssertTrue(gone, "Done did not take the link's card away")
        shot(app, "ways-in-crisis-link-card-off-end")
    }

    /// Reviewer round 57-2a and D-447: a link never starts the microphone. amika://talk with no Talk request pending
    /// (no control, Siri or Action Button asked for one) opens the Amika tab and she is not listening: the Talk button
    /// (phoneTalkButton) reads "Talk", its idle title, and nothing reads "Listening..." (PhoneWiring's listening title),
    /// now and two seconds on. A wiring that started Talk from the link fails it.
    func testTheTalkLinkOpensTheAmikaTabAndDoesNotStartListening() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"]
        app.launch()
        let started = AppLinks.pid(app)
        AppLinks.open("amika://talk")
        let talk = app.buttons["phoneTalkButton"].firstMatch
        let shown = talk.waitForExistence(timeout: 10)
        AppLinks.sameProcess(app, started, "ways-in-talk-link")
        let listening = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Listening"))
        print("MEASURE ways-in talk-link talk-button=\(shown) label=\(talk.exists ? talk.label : "-") listening=\(listening.count)")
        shot(app, "ways-in-talk-link")
        XCTAssertTrue(shown, "amika://talk did not open the Amika tab's Talk button")
        XCTAssertEqual(talk.label, "Talk", "the Talk button is not idle after amika://talk")
        XCTAssertEqual(listening.count, 0, "she is listening after amika://talk")
        sleep(2)
        print("MEASURE ways-in talk-link-later label=\(talk.exists ? talk.label : "-") listening=\(listening.count)")
        XCTAssertEqual(talk.label, "Talk", "she started listening after amika://talk")
        XCTAssertEqual(listening.count, 0, "she is listening two seconds after amika://talk")
    }

    /// Reviewer round 57-2b and D-447: amika://crisis before first run is finished. A fresh install's first screen is
    /// up; the card shows over it, nothing of first run under it is found or hittable, and Done returns to first run
    /// (the link changes no tab and does not end first run).
    func testTheCrisisCardOverFirstRunAndDoneReturnsToIt() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaResetOnboarding"]
        app.launch()
        let next = app.buttons["onboardingNext"].firstMatch
        XCTAssertTrue(next.waitForExistence(timeout: 30), "first run's first screen did not show")
        let started = AppLinks.pid(app)
        AppLinks.open("amika://crisis")
        let done = cardShown(app, "ways-in-crisis-over-first-run")
        AppLinks.sameProcess(app, started, "ways-in-crisis-over-first-run")
        print("MEASURE ways-in crisis-over-first-run first-run-found=\(next.exists) first-run-hittable=\(next.exists && next.isHittable)")
        XCTAssertFalse(next.exists && next.isHittable, "first run under the card can be reached while it shows")
        XCTAssertFalse(next.exists, "first run under the card is found by VoiceOver while it shows")
        done.tap()
        let card = app.descendants(matching: .any)["crisisLinkSheet"].firstMatch
        XCTAssertTrue(card.waitForNonExistence(timeout: 10), "Done did not take the card away")
        let back = next.waitForExistence(timeout: 10) && next.isHittable
        shot(app, "ways-in-crisis-first-run-after-done")
        print("MEASURE ways-in crisis-first-run-after-done back=\(back)")
        if !back { tree(app, "ways-in-crisis-first-run-after-done") }
        XCTAssertTrue(back, "Done did not return to first run")
    }

    // MARK: - Helpers

    /// Done takes the card away; the sheet under it is there, and its field takes the keyboard and a character.
    private func doneLeavesTheSheet(_ app: XCUIApplication, _ done: XCUIElement, _ name: String, kept: String? = nil) {
        done.tap()
        let card = app.descendants(matching: .any)["crisisLinkSheet"].firstMatch
        XCTAssertTrue(card.waitForNonExistence(timeout: 10), "Done did not take the card away")
        let field = importField(app)
        let stayed = field.waitForExistence(timeout: 10)
        shot(app, name)
        if !stayed { tree(app, name) }
        XCTAssertTrue(stayed, "the sheet under the card did not stay")
        guard stayed else { return }
        if let kept {
            let now = field.value as? String
            print("MEASURE ways-in crisis-typed-kept \(name) kept=\(now == kept) length-before=\(kept.count) length-after=\(now?.count ?? -1)")
            XCTAssertEqual(now, kept, "the field under the card lost what was typed")
        }
        field.tap()
        let keyboard = app.keyboards.firstMatch.waitForExistence(timeout: 5)
        let before = field.value as? String
        if keyboard { field.typeText("x") }
        let typed = keyboard && (field.value as? String) != before  // the placeholder is the value while empty
        print("MEASURE ways-in crisis-after-done keyboard-back=\(keyboard) typed=\(typed)")
        XCTAssertTrue(keyboard, "the keyboard did not come back in the field after Done")
        XCTAssertTrue(typed, "the field did not take a character after Done")
    }

    private func auditCard(arguments: [String], prefix: String) throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"] + arguments
        app.launch()
        let started = AppLinks.pid(app)
        AppLinks.open("amika://crisis")
        _ = cardShown(app, prefix.lowercased())
        AppLinks.sameProcess(app, started, "ways-in-\(prefix.lowercased())")
        try AuditRules.steadyAudit(app, prefix: prefix, screen: "crisis-card", tabBar: .zero, in: self)
    }

    /// Two seconds on, the card is still on screen with Done in reach (nothing undid it after it came).
    private func settled(_ app: XCUIApplication, _ name: String) {
        sleep(2)
        let card = app.descendants(matching: .any)["crisisLinkSheet"].firstMatch
        let done = app.buttons["crisisLinkDone"].firstMatch
        let still = card.exists && done.exists && done.isHittable
        shot(app, name)
        if !still { tree(app, name) }
        XCTAssertTrue(still, "the card did not stay on screen")
    }

    /// The app with the import sheet up (amika://memory-file, a made-up file).
    private func sheetUp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaUITestMemoryLink"]
        app.launch()
        let started = AppLinks.pid(app)
        AppLinks.open("amika://memory-file")
        let up = importField(app).waitForExistence(timeout: 15)
        if !up { tree(app, "no-import-sheet") }
        XCTAssertTrue(up, "the import sheet did not open")
        AppLinks.sameProcess(app, started, "ways-in-import-sheet-up")
        return app
    }

    private func importField(_ app: XCUIApplication) -> XCUIElement {
        app.secureTextFields["keepMemoryImportPassphrase"].firstMatch
    }

    /// The card is on screen with its Done in reach; returns Done.
    private func cardShown(_ app: XCUIApplication, _ name: String) -> XCUIElement {
        let card = app.descendants(matching: .any)["crisisLinkSheet"].firstMatch
        let shown = card.waitForExistence(timeout: 10)
        shot(app, name)
        if !shown { tree(app, name) }
        XCTAssertTrue(shown, "the crisis card did not show")
        let done = app.buttons["crisisLinkDone"].firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 5) && done.isHittable, "the card's Done is not on screen")
        return done
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// The screen's elements in the job log, a line each (only MEASURE lines reach it), on a miss.
    private func tree(_ app: XCUIApplication, _ name: String) {
        for line in app.debugDescription.components(separatedBy: "\n").prefix(80) {
            print("MEASURE ways-in-tree \(name) \(line)")
        }
    }
}
