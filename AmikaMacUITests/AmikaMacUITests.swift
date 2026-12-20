// Amika on the Mac, driven like a user would (docs/MAC_APP.md). The app runs with -AmikaUITest: a pretend Bridge
// with made-up mail, no Keychain, no microphone, no hotkey, no notifications. Her face is the drawn one (D-009).
import Darwin
import AppKit
import XCTest

final class AmikaMacUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        // A clean slate each time: she is on the desk, nothing typed, nothing remembered from the last test.
        app.launchArguments = ["-AmikaUITest", "-amika.mac.onDesk", "YES", "-amika.mac.clickThrough", "NO",
                               "-ApplePersistenceIgnoreState", "YES"] + extra
        app.launch()
        XCTAssertTrue(mainWindow(app).waitForExistence(timeout: 20), "the full window did not open")
        return app
    }

    @MainActor
    private func mainWindow(_ app: XCUIApplication) -> XCUIElement { app.windows["amikaMain"] }

    @MainActor
    private func deskWindow(_ app: XCUIApplication) -> XCUIElement {
        // The desk window's content, not `app.windows["amikaDesk"]`: the borderless panel was not listed among the
        // windows in the first Mac UI run, its content was.
        app.descendants(matching: .any)["amikaDeskContent"].firstMatch
    }

    @MainActor
    private func open(_ section: String, in app: XCUIApplication) {
        let row = mainWindow(app).descendants(matching: .any)["sidebar-\(section)"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), "no sidebar row for \(section)")
        if !row.isHittable {
            // Two runs found the sidebar above the top of the screen; say where the window was.
            print("AUDIT-NOTE [Mac window] sidebar-\(section) not hittable: row \(row.frame), window \(mainWindow(app).frame)")
        }
        row.click()
    }

    @MainActor
    private func text(_ id: String, in app: XCUIApplication) -> XCUIElement {
        mainWindow(app).descendants(matching: .any)[id].firstMatch
    }

    /// Something in the full window that shows `words`. macOS gives a text's words as its value, a combined
    /// element's as its label. "value CONTAINS" over every element timed out in two Mac UI runs (a sidebar row's or
    /// a toggle's value is a number, not text); the desk window, with neither, answered it. So: labels of any element,
    /// values of texts and text fields only.
    @MainActor
    private func says(_ words: String, in app: XCUIApplication) -> Shown {
        says(words, within: mainWindow(app))
    }

    @MainActor
    private func says(_ words: String, within scope: XCUIElement) -> Shown {
        let value = NSPredicate(format: "value CONTAINS %@", words)
        return Shown(queries: [scope.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", words)),
                               scope.staticTexts.matching(value), scope.textFields.matching(value), scope.textViews.matching(value)])
    }

    @MainActor
    private func shoot(_ element: XCUIElement, _ name: String) {
        let attachment = XCTAttachment(screenshot: element.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    private func audit(_ app: XCUIApplication, _ screen: String) throws {
        Thread.sleep(forTimeInterval: 0.6)  // let the section settle
        let window = mainWindow(app).exists ? mainWindow(app).frame : .zero
        let touchBar = touchBarFrame(app)
        try app.performAccessibilityAudit { issue in
            MacAuditRules.handle(issue, screen: screen, window: window, touchBar: touchBar)
        }
    }

    /// The system Touch Bar's frame, or .zero when there is none.
    @MainActor
    private func touchBarFrame(_ app: XCUIApplication) -> CGRect {
        let bar = app.touchBars.firstMatch
        return bar.exists ? bar.frame : .zero
    }

    // MARK: Every window passes Apple's accessibility audit

    @MainActor
    func testEverySectionOfTheFullWindowPassesTheAccessibilityAudit() throws {
        let app = launch()
        for section in ["home", "digest", "approvals", "status", "settings"] {
            open(section, in: app)
            try audit(app, section)
            shoot(mainWindow(app), "mac-\(section)")
        }
    }

    @MainActor
    func testTheDeskWindowShowsHerAndPassesTheAudit() throws {
        let app = launch()
        let desk = deskWindow(app)
        XCTAssertTrue(desk.waitForExistence(timeout: 10), "she is not on the desk")
        XCTAssertTrue(desk.descendants(matching: .any)["amikaFace"].firstMatch.exists, "the desk window has no face")
        XCTAssertTrue(desk.descendants(matching: .any)["deskTalk"].firstMatch.exists, "the desk window has no Talk button")
        try audit(app, "desk")
        shoot(desk, "mac-desk")
    }

    @MainActor
    func testTheFullWindowInDarkModePassesTheAudit() throws {
        let app = launch(["-AmikaScheme", "dark"])
        for section in ["home", "digest"] {
            open(section, in: app)
            try audit(app, "\(section) dark")
            shoot(mainWindow(app), "mac-\(section)-dark")
        }
    }

    // MARK: The desk window

    @MainActor
    func testDoubleClickingHerOpensTheFullWindow() {
        let app = launch()
        let desk = deskWindow(app)
        XCTAssertTrue(desk.waitForExistence(timeout: 10))
        mainWindow(app).buttons[XCUIIdentifierCloseWindow].click()
        XCTAssertTrue(mainWindow(app).waitForNonExistence(timeout: 5), "the full window did not close")
        desk.descendants(matching: .any)["amikaFace"].firstMatch.doubleClick()
        XCTAssertTrue(mainWindow(app).waitForExistence(timeout: 5), "double-clicking her did not open the full window")
    }

    /// Desk life (docs/briefs/desk-life.md): her whole figure in a transparent window, light and dark, audited.
    @MainActor
    func testHerWholeFigureOnTheDeskInLightAndDark() throws {
        for scheme in ["light", "dark"] {
            let app = launch(["-AmikaScheme", scheme])
            let desk = deskWindow(app)
            XCTAssertTrue(desk.waitForExistence(timeout: 600), "she is not on the desk (\(scheme))")
            let figure = desk.descendants(matching: .any)["amikaFace"].firstMatch
            XCTAssertTrue(figure.exists, "the desk window has no figure (\(scheme))")
            // Her whole figure: taller than wide (the old desk window showed a square face).
            XCTAssertGreaterThan(figure.frame.height, figure.frame.width, "her figure is not her whole body (\(scheme))")
            try audit(app, "desk life \(scheme)")
            shoot(desk, "mac-desk-life-\(scheme)")
            app.terminate()
        }
    }

    /// Right-click on her opens her menu: size, wandering, pace, quiet, what she checks, off the desk.
    @MainActor
    func testRightClickingHerOpensHerMenu() {
        let app = launch()
        let desk = deskWindow(app)
        XCTAssertTrue(desk.waitForExistence(timeout: 600), "she is not on the desk")
        // The full window closed first: on the runner's small screen it and she overlap, and she goes behind it.
        mainWindow(app).buttons[XCUIIdentifierCloseWindow].click()
        XCTAssertTrue(mainWindow(app).waitForNonExistence(timeout: 600), "the full window did not close")
        desk.descendants(matching: .any)["amikaFace"].firstMatch.rightClick()
        // UI tests keep her still: the menu offers to start wandering.
        for title in ["Open Amika", "Size", "Wander", "Pace", "Quiet until tomorrow", "What she checks", "Take her off the desk"] {
            XCTAssertTrue(app.menuItems[title].waitForExistence(timeout: 600), "her menu has no \(title)")
        }
        app.menuItems["What she checks"].hover()
        for title in ["Mail", "Messages", "Updates", "Calendar (set on your iPhone)", "Reminders (set in what she may do)"] {
            XCTAssertTrue(app.menuItems[title].waitForExistence(timeout: 600), "What she checks has no \(title)")
        }
        // Mail, Messages and Updates are off until they are turned on.
        for title in ["Mail", "Messages", "Updates"] {
            XCTAssertNotEqual(app.menuItems[title].value as? Int, 1, "\(title) is on by default")
        }
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "mac-desk-menu"
        shot.lifetime = .keepAlways
        add(shot)
        app.typeKey(.escape, modifierFlags: [])
        app.typeKey(.escape, modifierFlags: [])
    }

    /// Step 3: something new (the stub's made-up event in 10 minutes) comes as a silent bubble over her head, with no
    /// content in it; a click offers Hear it, Open and Later (no Reply for an event), and Later puts it away.
    @MainActor
    func testSomethingNewComesAsASilentBubbleSheOffersToOpen() {
        let app = launch(["-AmikaDeskGlance"])
        let desk = deskWindow(app)
        XCTAssertTrue(desk.waitForExistence(timeout: 600), "she is not on the desk")
        mainWindow(app).buttons[XCUIIdentifierCloseWindow].click()
        XCTAssertTrue(mainWindow(app).waitForNonExistence(timeout: 600), "the full window did not close")
        let glance = desk.descendants(matching: .any)["deskGlance"].firstMatch
        XCTAssertTrue(glance.waitForExistence(timeout: 600), "no bubble for what is new")
        XCTAssertEqual(glance.label, "Your next event starts in 10 minutes")
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "mac-desk-glance"
        shot.lifetime = .keepAlways
        add(shot)
        glance.click()
        for title in ["Hear it", "Open Calendar", "Later"] {
            XCTAssertTrue(app.menuItems[title].waitForExistence(timeout: 600), "the bubble's menu has no \(title)")
        }
        XCTAssertFalse(app.menuItems["Reply"].exists, "an event offers Reply")
        app.menuItems["Later"].click()
        XCTAssertTrue(glance.waitForNonExistence(timeout: 600), "Later left the bubble up")
    }

    /// Step 4, energy: her CPU over a minute on the desk standing still, then a minute wandering (a walk every 3 s),
    /// read from `ps` as the process's CPU time. Printed as DESK-CPU lines for the report; a bound of 25 % of one core
    /// only catches a runaway loop, the numbers are what is judged.
    @MainActor
    func testDeskLifeCPUOverAMinuteStillAndAMinuteWandering() throws {
        for (mode, extra) in [("still", [String]()), ("wandering", ["-AmikaDeskWander", "-AmikaDeskWanderEvery", "3"])] {
            let app = launch(extra)
            XCTAssertTrue(deskWindow(app).waitForExistence(timeout: 600), "she is not on the desk")
            mainWindow(app).buttons[XCUIIdentifierCloseWindow].click()
            XCTAssertTrue(mainWindow(app).waitForNonExistence(timeout: 600), "the full window did not close")
            guard let pid = Self.amikaPID() else {
                print("DESK-CPU \(mode): not measured (the app's process was not found)")
                app.terminate()
                continue
            }
            Thread.sleep(forTimeInterval: 5)  // settle: the launch's own work is not desk life's
            let first = Self.cpuSeconds(pid)
            guard let start = first.seconds else {
                print("DESK-CPU \(mode): not measured (\(first.why))")
                app.terminate()
                continue
            }
            let began = Date()
            Thread.sleep(forTimeInterval: 60)
            let elapsed = Date().timeIntervalSince(began)
            let second = Self.cpuSeconds(pid)
            guard let end = second.seconds else {
                print("DESK-CPU \(mode): not measured (\(second.why))")
                app.terminate()
                continue
            }
            let percent = (end - start) / elapsed * 100
            print(String(format: "DESK-CPU %@: %.1f %% of one core over %.0f s (%.2f s of CPU, read with %@)",
                         mode, percent, elapsed, end - start, second.why))
            XCTAssertLessThan(percent, 25, "desk life used \(percent) % of a core \(mode)")
            app.terminate()
        }
    }

    /// The app's process: the running app whose bundle id ends in ".amikawatch.mac" (the prefix is the build's).
    @MainActor
    private static func amikaPID() -> pid_t? {
        NSWorkspace.shared.runningApplications.first { $0.bundleIdentifier?.hasSuffix(".amikawatch.mac") == true }?.processIdentifier
    }

    /// The process's CPU time so far, in seconds (user and system), and why not when it cannot be read.
    /// proc_pid_rusage first: run 50610894495's runner could not use `ps` ("ps did not answer"). Its times are in Mach
    /// ticks on Apple silicon, so they go through the timebase; on Intel the timebase is 1/1.
    private static func cpuSeconds(_ pid: pid_t) -> (seconds: Double?, why: String) {
        var info = rusage_info_v2()
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(pid, RUSAGE_INFO_V2, $0) }
        }
        if result == 0 {
            var base = mach_timebase_info_data_t()
            mach_timebase_info(&base)
            let ticks = Double(info.ri_user_time + info.ri_system_time)
            return (ticks * Double(base.numer) / Double(base.denom) / 1e9, "proc_pid_rusage")
        }
        let rusageWhy = "proc_pid_rusage gave \(result), errno \(errno)"
        let ps = Process()
        ps.executableURL = URL(fileURLWithPath: "/bin/ps")
        ps.arguments = ["-o", "time=", "-p", String(pid)]
        let out = Pipe(), err = Pipe()
        ps.standardOutput = out
        ps.standardError = err
        do { try ps.run() } catch { return (nil, "\(rusageWhy); ps did not start: \(error)") }
        ps.waitUntilExit()
        let text = String(decoding: out.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = text.split(separator: ":").map { Double($0) }
        guard !parts.isEmpty, parts.allSatisfy({ $0 != nil }) else {
            let said = String(decoding: err.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            return (nil, "\(rusageWhy); ps exit \(ps.terminationStatus), out '\(text.prefix(40))', err '\(said.prefix(120))'")
        }
        return (parts.compactMap { $0 }.reduce(0) { $0 * 60 + $1 }, "ps")
    }

    @MainActor
    func testTakingHerOffTheDeskHidesTheDeskWindow() {
        let app = launch()
        XCTAssertTrue(deskWindow(app).waitForExistence(timeout: 10))
        open("settings", in: app)
        let toggle = text("onDeskToggle", in: app)
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        toggle.click()
        XCTAssertTrue(deskWindow(app).waitForNonExistence(timeout: 5), "she is still on the desk")
        toggle.click()
        XCTAssertTrue(deskWindow(app).waitForExistence(timeout: 5), "she did not come back to the desk")
    }

    // MARK: Connecting

    @MainActor
    func testAnUnpairedMacPairsWithOnePressAndNoTyping() {
        let app = launch(["-AmikaUITestUnpaired"])
        // Not paired: the window opens on Status with the way to pair.
        let pair = text("pair", in: app)
        XCTAssertTrue(pair.waitForExistence(timeout: 10), "no Pair button on an unpaired Mac")
        XCTAssertTrue(says("This Mac is not paired with the Bridge yet.", in: app).exists)
        shoot(mainWindow(app), "mac-status-unpaired")
        pair.click()
        let message = text("pairingMessage", in: app)
        XCTAssertTrue(message.waitForExistence(timeout: 10))
        XCTAssertTrue(says("Paired. The key is in this Mac's Keychain.", in: app).waitForExistence(timeout: 5))
        XCTAssertTrue(text("unpair", in: app).waitForExistence(timeout: 5), "still offers to pair after pairing")
    }

    @MainActor
    func testABridgeThatIsNotRunningShowsTheOneLineFix() {
        let app = launch(["-AmikaUITestBridgeDown"])
        open("status", in: app)
        XCTAssertTrue(says("Bridge offline", in: app).waitForExistence(timeout: 10))
        let fix = text("statusFix", in: app)
        XCTAssertTrue(fix.waitForExistence(timeout: 5))
        XCTAssertTrue(says(".venv/bin/python main.py", in: app).exists, "the fix does not say how to start the Bridge")
        shoot(mainWindow(app), "mac-status-bridge-down")
    }

    // MARK: Talking

    @MainActor
    func testTypedWordsGetHerAnswer() {
        let app = launch()
        open("home", in: app)
        let field = text("typeField", in: app)
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.click()
        field.typeText("Where are you?\n")
        XCTAssertTrue(says("I'm right here on your desk.", in: app).waitForExistence(timeout: 10), "her answer did not appear")
        shoot(mainWindow(app), "mac-home-answer")
    }

    /// D-68: the Mac talks through POST /talk, so the reply's `care` puts the crisis card and the medical note
    /// under her line.
    @MainActor
    func testAFlaggedReplyShowsTheCrisisCardAndTheMedicalNote() throws {
        let app = launch()
        open("home", in: app)
        let field = text("typeField", in: app)
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.click()
        field.typeText("care card test\n")
        XCTAssertTrue(says("I'm here with you.", in: app).waitForExistence(timeout: 10), "her answer did not appear")
        let window = mainWindow(app)
        XCTAssertTrue(window.descendants(matching: .any)["crisisCard"].firstMatch.waitForExistence(timeout: 10), "no crisis card")
        XCTAssertTrue(window.descendants(matching: .any)["medicalNote"].firstMatch.exists, "no medical note")
        XCTAssertTrue(window.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'crisisRow-'")).firstMatch.exists,
                      "the card has no number to call")
        // The card is judged here, as on the iPhone (CrisisUITests): an issue on an element inside the card fails the
        // test. Issues elsewhere on Home belong to the Home audit (testEverySection...) and are printed, not counted;
        // run 47030663261 found one "Parent/Child mismatch" on an element with no frame, which cannot be placed.
        // The whole card is in view before it is judged: Mac UI runs 50606139730 and 50610894495 found its last line
        // below the conversation's edge (1.82:1 under the soft edge). Its frame inside the conversation, the same twice
        // half a second apart.
        let conversation = window.descendants(matching: .any)["conversation"].firstMatch
        XCTAssertTrue(conversation.waitForExistence(timeout: 10), "no conversation")
        var last = CGRect.null
        var shown = false
        var still = 0  // checks in a row with the card not moving: 20 (10 s) settled outside is a failure, not a wait
        let settling = Date()
        while Date().timeIntervalSince(settling) < 600, still < 20 {
            let now = window.descendants(matching: .any)["crisisCard"].firstMatch.frame
            if now == last, conversation.frame.insetBy(dx: -1, dy: -1).contains(now) { shown = true; break }
            still = now == last ? still + 1 : 0
            last = now
            Thread.sleep(forTimeInterval: 0.5)
        }
        XCTAssertTrue(shown, "the crisis card is not wholly in view: \(last) outside \(conversation.frame)")
        let card = window.descendants(matching: .any)["crisisCard"].firstMatch.frame
        let windowFrame = window.frame
        let touchBar = touchBarFrame(app)
        Thread.sleep(forTimeInterval: 0.6)
        try app.performAccessibilityAudit { issue in
            let frame = issue.element?.frame ?? .zero
            let inCard = !frame.isEmpty && card.intersects(frame)
            return MacAuditRules.handle(issue, screen: "home with the crisis card", window: windowFrame, touchBar: touchBar,
                                        prefix: inCard ? "AUDIT" : "AUDIT-OUTSIDE-CARD") || !inCard
        }
        shoot(window, "mac-home-crisis-card")
    }

    /// The card is never left behind a click: said out loud to the desk window with the full window closed, a
    /// flagged reply opens the full window with the card showing.
    @MainActor
    func testAFlaggedReplyFromTheDeskWindowOpensTheFullWindowWithTheCard() {
        let app = launch(["-AmikaUITestCareOnTalk"])
        let desk = deskWindow(app)
        XCTAssertTrue(desk.waitForExistence(timeout: 10))
        mainWindow(app).buttons[XCUIIdentifierCloseWindow].click()
        XCTAssertTrue(mainWindow(app).waitForNonExistence(timeout: 5), "the full window did not close")
        let talk = desk.descendants(matching: .any)["deskTalk"].firstMatch
        talk.click()
        XCTAssertTrue(says("Send", within: desk).waitForExistence(timeout: 5), "pressing Talk on the desk window did not start listening")
        desk.descendants(matching: .any)["deskTalk"].firstMatch.click()
        XCTAssertTrue(mainWindow(app).waitForExistence(timeout: 10), "the flagged reply did not open the full window")
        XCTAssertTrue(mainWindow(app).descendants(matching: .any)["crisisCard"].firstMatch.waitForExistence(timeout: 10),
                      "the full window opened without the crisis card showing")
        shoot(mainWindow(app), "mac-desk-crisis-card")
    }

    /// Her art pack (made-up flat-colour art here) is fetched from the Bridge, decoded on the Mac and drawn; Delete
    /// All removes it.
    @MainActor
    func testTheArtPackFromTheBridgeIsDrawnAndDeleteAllRemovesIt() {
        let app = launch(["-AmikaUITestArt"])
        open("status", in: app)
        let status = text("artPackStatus", in: app)
        XCTAssertTrue(status.waitForExistence(timeout: 10))
        let drawn = NSPredicate(format: "label == %@ OR value == %@", "From the Bridge on this Mac", "From the Bridge on this Mac")
        wait(for: [expectation(for: drawn, evaluatedWith: status)], timeout: 15)
        open("home", in: app)
        XCTAssertTrue(mainWindow(app).descendants(matching: .any)["amikaFace"].firstMatch.waitForExistence(timeout: 5))
        shoot(mainWindow(app), "mac-home-art-pack")
        open("settings", in: app)
        let word = text("deleteWord", in: app)
        XCTAssertTrue(word.waitForExistence(timeout: 5))
        word.click()
        word.typeText("DELETE")
        text("deleteAll", in: app).click()
        XCTAssertTrue(says("Deleted. Amika keeps nothing on this Mac.", in: app).waitForExistence(timeout: 10))
        open("status", in: app)
        let gone = NSPredicate(format: "label == %@ OR value == %@", "Drawn face", "Drawn face")
        wait(for: [expectation(for: gone, evaluatedWith: text("artPackStatus", in: app))], timeout: 15)
    }

    @MainActor
    func testTheTalkButtonListensThenSends() {
        let app = launch()
        open("home", in: app)
        let talk = mainWindow(app).buttons["talkButton"].firstMatch
        XCTAssertTrue(talk.waitForExistence(timeout: 10))
        talk.click()
        XCTAssertTrue(says("Listening…", in: app).waitForExistence(timeout: 5), "pressing Talk did not start listening")
        shoot(mainWindow(app), "mac-home-listening")
        mainWindow(app).buttons["talkButton"].firstMatch.click()
        XCTAssertTrue(says("You said: Hello Amika", in: app).waitForExistence(timeout: 10), "what was heard is not shown")
    }

    /// Barge-in: while she is still thinking, Talk cuts her off and listens at once; the Bridge is told (its next
    /// answer says it got the Stop), and the cut turn is not reported as a failure.
    @MainActor
    func testTalkCutsHerOffWhileSheIsThinking() {
        let app = launch()
        open("home", in: app)
        let field = text("typeField", in: app)
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.click()
        field.typeText("slow thinking test\n")
        XCTAssertTrue(says("Thinking…", in: app).waitForExistence(timeout: 10), "she did not start thinking")
        XCTAssertTrue(mainWindow(app).buttons["stopHer"].firstMatch.waitForExistence(timeout: 5), "no Stop while she thinks")
        let talk = mainWindow(app).buttons["talkButton"].firstMatch
        XCTAssertTrue(talk.isEnabled, "Talk is disabled while she thinks")
        talk.click()
        XCTAssertTrue(says("Listening…", in: app).waitForExistence(timeout: 5), "Talk did not cut her off and listen")
        shoot(mainWindow(app), "mac-home-cut-while-thinking")
        mainWindow(app).buttons["talkButton"].firstMatch.click()
        XCTAssertTrue(says("You cut me off. I'm listening.", in: app).waitForExistence(timeout: 10),
                      "the Stop did not reach the Bridge, or the next turn was not answered")
        XCTAssertFalse(says("could not answer", in: app).exists, "the cut turn was reported as a failure")
    }

    @MainActor
    func testADeniedMicrophoneIsExplainedInPlainWords() {
        let app = launch(["-AmikaUITestMicDenied"])
        open("home", in: app)
        XCTAssertTrue(says("System Settings > Privacy & Security > Microphone", in: app).waitForExistence(timeout: 10),
                      "a denied microphone is not explained")
        shoot(mainWindow(app), "mac-home-mic-denied")
    }

    // MARK: Nothing is sent or approved without the user's Yes

    @MainActor
    func testAReplyIsSentOnlyAfterYes() {
        let app = launch()
        open("digest", in: app)
        let reply = text("replyButton-m-1", in: app)
        XCTAssertTrue(reply.waitForExistence(timeout: 10), "no message needing a reply")
        reply.click()
        let notYet = mainWindow(app).buttons["Not yet"].firstMatch
        XCTAssertTrue(notYet.waitForExistence(timeout: 5), "no confirmation before sending")
        shoot(mainWindow(app), "mac-digest-confirm")
        notYet.click()
        XCTAssertFalse(says("Sent to Sam Rivera.", in: app).waitForExistence(timeout: 2), "sent without a Yes")
        XCTAssertTrue(text("replyButton-m-1", in: app).exists, "the message went away without a reply")
        text("replyButton-m-1", in: app).click()
        let yes = mainWindow(app).buttons["Yes, send"].firstMatch
        XCTAssertTrue(yes.waitForExistence(timeout: 5))
        yes.click()
        XCTAssertTrue(says("Sent to Sam Rivera.", in: app).waitForExistence(timeout: 10), "the reply was not sent after Yes")
    }

    @MainActor
    func testAnApprovalWaitsForItsOwnButton() {
        let app = launch()
        open("approvals", in: app)
        let approve = text("approve-ap-1", in: app)
        XCTAssertTrue(approve.waitForExistence(timeout: 10), "the waiting approval is not shown")
        XCTAssertTrue(text("deny-ap-1", in: app).exists, "no way to deny")
        approve.click()
        XCTAssertTrue(says("Approved.", in: app).waitForExistence(timeout: 10))
        XCTAssertTrue(says("Nothing is waiting for your Yes.", in: app).waitForExistence(timeout: 5))
    }

    // MARK: Settings

    @MainActor
    func testAHotkeyThatWouldSwallowTypingIsRefused() {
        let app = launch()
        open("settings", in: app)
        let field = text("hotkeyField", in: app)
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.click()
        field.typeKey("a", modifierFlags: .command)
        field.typeText("A\n")
        XCTAssertTrue(text("hotkeyError", in: app).waitForExistence(timeout: 5), "a bare letter was accepted as the hotkey")
        field.click()
        field.typeKey("a", modifierFlags: .command)
        field.typeText("cmd+shift+k\n")
        XCTAssertTrue(says("Hold Shift+Command+K to talk to Amika.", in: app).waitForExistence(timeout: 5))
    }

    @MainActor
    func testDeleteAllNeedsTheWordAndClearsTheMac() {
        let app = launch()
        open("home", in: app)
        XCTAssertTrue(says("Good morning, Amika.", in: app).waitForExistence(timeout: 10), "the chat history did not load")
        open("settings", in: app)
        let button = text("deleteAll", in: app)
        XCTAssertTrue(button.waitForExistence(timeout: 10))
        XCTAssertFalse(button.isEnabled, "Delete All is enabled before the word is typed")
        let word = text("deleteWord", in: app)
        word.click()
        word.typeText("DELETE")
        XCTAssertTrue(button.isEnabled)
        button.click()
        XCTAssertTrue(says("Deleted. Amika keeps nothing on this Mac.", in: app).waitForExistence(timeout: 10))
        open("home", in: app)
        XCTAssertFalse(says("Good morning, Amika.", in: app).exists, "the conversation is still shown after Delete All")
    }

    // MARK: Menu bar

    @MainActor
    func testTheMenuBarExtraOffersTheSixThings() throws {
        let app = launch()
        let item = app.statusItems.firstMatch
        guard item.waitForExistence(timeout: 5) else {
            // Not measured: this runner does not expose the app's menu bar extra to UI tests.
            throw XCTSkip("AUDIT-NOTE [Mac menu] the menu bar extra is not reachable from UI tests on this runner: not measured")
        }
        item.click()
        for title in ["Show Amika", "On the desk", "Talk", "Quiet until tomorrow", "Settings…", "Quit Amika"] {
            XCTAssertTrue(app.menuItems[title].firstMatch.waitForExistence(timeout: 5), "the menu has no \"\(title)\"")
        }
        app.menuItems["Settings…"].firstMatch.click()
        XCTAssertTrue(text("hotkeyField", in: app).waitForExistence(timeout: 5), "Settings… did not open the settings")
    }
}

/// Words shown by any of a few queries; waits like an element does.
struct Shown {
    let queries: [XCUIElementQuery]

    @MainActor
    var exists: Bool { queries.contains { $0.firstMatch.exists } }

    @MainActor
    func waitForExistence(timeout: TimeInterval) -> Bool {
        let end = Date().addingTimeInterval(timeout)
        repeat {
            if exists { return true }
            Thread.sleep(forTimeInterval: 0.25)
        } while Date() < end
        return exists
    }
}
