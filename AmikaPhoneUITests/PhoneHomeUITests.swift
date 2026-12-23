// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// phone-amika (docs/briefs/phone-amika.md, spec 13 "the Phone app shows full Amika, full chat and camera view"):
/// Amika is Home. Her face keeps her page (app-pro step 1: one screen with her words and the pinned message bar; she
/// takes what they leave, never less than her floor); his and her last lines start below her chin, never over her face; "Look with me" opens a camera window over her (a placeholder with the same identifier
/// on the simulator) and Look works from it in Demo Mode; at the largest text size everything is reachable and no
/// text is clipped; Apple's audit passes under the shared rules (AuditRules.swift: D-122, D-167, D-168, D-174).
final class PhoneHomeUITests: XCTestCase {
    private static let largest = "UICTContentSizeCategoryAccessibilityXXXL"
    /// AmikaCore PhoneHomeLayout.wordsStart less a margin: a portrait's chin is at most at 0.88 of her square.
    private static let chin: CGFloat = 0.88

    override func setUp() {
        continueAfterFailure = true
    }

    private func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"] + extra
        addUIInterruptionMonitor(withDescription: "Camera or microphone permission") { alert in
            for label in ["Don’t Allow", "Don't Allow", "Not Now", "OK", "Allow"] where alert.buttons[label].exists {
                alert.buttons[label].tap()
                return true
            }
            return false
        }
        app.launch()
        return app
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "phone-home-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Swipes up (then back down) until the element is on screen and can be tapped.
    @discardableResult
    private func reach(_ app: XCUIApplication, _ target: XCUIElement, swipes: Int = 8) -> Bool {
        for _ in 0..<swipes where !(target.exists && target.isHittable) { app.swipeUp() }
        for _ in 0..<swipes where !(target.exists && target.isHittable) { app.swipeDown() }
        guard target.exists && target.isHittable else { return false }
        reveal(app, target)
        return target.exists && target.isHittable
    }

    /// The band Home's page scrolls in: below the Demo Mode banner (a VStack above the page) and above the
    /// tab bar.
    private func visibleBand(_ app: XCUIApplication) -> (top: CGFloat, bottom: CGFloat) {
        let banner = element(app, "demoModeBanner")
        let bar = app.tabBars.firstMatch
        let window = app.windows.firstMatch.frame
        return (banner.exists ? banner.frame.maxY : window.minY, bar.exists ? bar.frame.minY : window.maxY)
    }

    /// Hittable is not whole: CI run 47385559777 left homeInput's top at y 223 under a banner ending at 234. Drags the
    /// page slowly (no fling) until the element lies wholly in the visible band, when it fits there.
    private func reveal(_ app: XCUIApplication, _ target: XCUIElement) {
        let window = app.windows.firstMatch
        for _ in 0..<4 {
            let band = visibleBand(app)
            let f = target.frame
            guard f.height <= band.bottom - band.top - 16 else { return }
            let margin: CGFloat = 12
            let shift: CGFloat
            if f.minY < band.top + 1 { shift = band.top + margin - f.minY }
            else if f.maxY > band.bottom - 1 { shift = band.bottom - margin - f.maxY }
            else { return }
            let x = window.frame.width / 2
            let start = band.top + (band.bottom - band.top) / 2 - shift / 2
            let from = window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: start))
            let to = window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: start + shift))
            from.press(forDuration: 0.1, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.3)
        }
    }

    /// Scrolls Home back to its top.
    private func top(_ app: XCUIApplication) {
        for _ in 0..<4 { app.swipeDown() }
    }

    // MARK: - She is the screen

    func testHerFaceKeepsHerPageAndHerWordsStayBelowHerFace() {
        let app = launch(["-AmikaSeedLite"])
        let face = element(app, "amikaFace")
        XCTAssertTrue(face.waitForExistence(timeout: 30), "no face on Home")
        let window = app.windows.firstMatch.frame
        let frame = face.frame
        let ratio = frame.height / max(1, window.height)
        print("AUDIT-HOME-FACE face=\(frame) window=\(window) heightShare=\(String(format: "%.3f", ratio))")
        // app-pro step 1 (docs/briefs/app-pro.md) replaced phone-amika's "0.6 of the window, the rest one scroll
        // away": her page is now one screen with her words and the pinned message bar on it, and she takes what the
        // greeting and her words leave of it, never less than her floor (AmikaCore PhoneHomeLayout.page: 0.34 of the
        // room between her top and the bar). The share of the window is printed above for the record.
        let messageBar = element(app, "homeMessageBar")
        XCTAssertTrue(messageBar.exists, "no message bar on Home")
        let room = messageBar.frame.minY - frame.minY
        XCTAssertGreaterThanOrEqual(frame.height, room * 0.34 - 1, "her face is \(frame.height) pt of the \(room) pt between her top and the bar")
        XCTAssertGreaterThanOrEqual(frame.height, 150, "her face is \(frame.height) pt")
        XCTAssertLessThanOrEqual(frame.minY + frame.height * Self.chin, messageBar.frame.minY, "her chin is under the message bar")
        shot(app, "stage")

        // The chat overlay: his and her last lines (the seeded made-up exchange), over her lower part.
        let hers = element(app, "homeHerLine")
        let his = element(app, "homeHisLine")
        XCTAssertTrue(hers.waitForExistence(timeout: 5), "no her-line bubble on Home")
        XCTAssertTrue(hers.label.contains("I'm here, the short version of me"), "her line: '\(hers.label)'")
        XCTAssertTrue(his.exists && his.label.contains("Are you there?"), "his line: '\(his.label)'")
        let chinY = frame.minY + frame.height * Self.chin
        for id in ["homeHisLine", "homeHerLine", "phoneTalkButton", "lookWithMeButton", "homeChatHistory", "homeInput"] {
            let item = element(app, id)
            XCTAssertTrue(item.exists, "no \(id) on Home")
            print("AUDIT-HOME-WORDS \(id) frame=\(item.frame) chinY=\(chinY)")
            XCTAssertGreaterThanOrEqual(item.frame.minY, chinY - 1, "\(id) covers her face")
        }
        // Over her: the first words start inside her square, not below a card.
        XCTAssertLessThan(his.frame.minY, frame.maxY, "the words do not lie over her")
        // She owns the first screen: what comes after her page (the status chips) starts under the pinned message
        // bar at rest (cut off by the page's edge there), never in the faded band just above the tab bar (CI run
        // 47296620287 named a chip at y 769 above a bar at 791).
        let chip = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == 'Watch not connected' OR label == 'Watch connected'")).firstMatch
        let bar = messageBar.frame
        print("AUDIT-HOME-CHIP chip=\(chip.frame) messageBar=\(bar) tabBar=\(app.tabBars.firstMatch.frame)")
        if chip.exists, bar.height > 0 {
            XCTAssertGreaterThanOrEqual(chip.frame.minY, bar.minY, "a status chip shows above the message bar at rest")
        }
    }

    func testChatHistoryOpensTheWholeConversation() {
        let app = launch(["-AmikaSeedLite"])
        let history = element(app, "homeChatHistory")
        XCTAssertTrue(history.waitForExistence(timeout: 30))
        XCTAssertTrue(reach(app, history), "Chat history not reachable")
        history.tap()
        XCTAssertTrue(app.tabBars.buttons["Chat"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.tabBars.buttons["Chat"].isSelected, "Chat history did not open Chat")
        XCTAssertTrue(element(app, "chatInput").waitForExistence(timeout: 5), "no Chat composer")
    }

    func testTypingOnHomeFillsTheComposer() {
        let app = launch(["-AmikaUITestResetCaches"])
        let input = element(app, "homeInput")
        XCTAssertTrue(input.waitForExistence(timeout: 30), "no composer on Home")
        XCTAssertTrue(reach(app, input))
        input.tap()
        input.typeText("Hello")
        XCTAssertTrue(element(app, "homeSend").waitForExistence(timeout: 5), "no Send once something is typed")
    }

    // MARK: - Look with me

    func testLookWithMeShowsThePreviewAndLooksFromItInDemoMode() throws {
        let app = launch(["-AmikaUITestResetCaches"])
        let open = element(app, "lookWithMeButton")
        XCTAssertTrue(open.waitForExistence(timeout: 30), "no Look with me on Home")
        XCTAssertTrue(reach(app, open))
        open.tap()
        let preview = element(app, "lookPreview")
        XCTAssertTrue(preview.waitForExistence(timeout: 10), "no camera preview (or its placeholder) after Look with me")
        print("AUDIT-HOME-LOOK preview=\(preview.frame) label='\(preview.label)'")
        XCTAssertTrue(preview.label.contains("Back camera preview"), "preview label: '\(preview.label)'")
        shot(app, "look-window")

        // Front or back.
        let flip = element(app, "lookFlipCamera")
        XCTAssertTrue(flip.exists, "no camera switch")
        flip.tap()
        // Polled, no XCTestExpectation (sending self to it is an error under Swift 6 strict concurrency, PetUITests).
        let flipped = Date().addingTimeInterval(5)
        while !preview.label.contains("Front camera preview") && Date() < flipped {
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }
        XCTAssertTrue(preview.label.contains("Front camera preview"), "after the switch: '\(preview.label)'")

        // Back to the top (reach may have scrolled): the audit then sees Home as it opens, the chips below the fold.
        top(app)
        try audit(app, "look-window")

        // Look from the window. Demo Mode (no Bridge on the simulator): she answers without taking a photo.
        let demo = element(app, "demoModeBanner").exists
        let before = element(app, "homeHerLine").label
        let lookButton = element(app, "lookFromPreview")
        XCTAssertTrue(lookButton.exists && lookButton.isEnabled, "no Look in the camera window")
        lookButton.tap()
        // Lets the interruption monitor answer a permission alert, if one came: a tap on the greeting, which does nothing.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.12)).tap()
        let hers = element(app, "homeHerLine")
        let deadline = Date().addingTimeInterval(20)
        while hers.label == before && Date() < deadline { RunLoop.current.run(until: Date().addingTimeInterval(0.25)) }
        print("AUDIT-HOME-LOOK demo=\(demo) answer='\(hers.label)'")
        XCTAssertNotEqual(hers.label, before, "her line did not change after Look")
        if demo {
            XCTAssertTrue(hers.label.contains("Demo Mode: I can't see yet"), "Demo Mode Look answer: '\(hers.label)'")
            // No photo was taken (spec 17): the Eyes log says so.
            Tabs.open("Camera", in: app)
            XCTAssertTrue(app.staticTexts["No photos taken"].waitForExistence(timeout: 5), "a photo was logged in Demo Mode")
            Tabs.open("Amika", in: app)
        }
        shot(app, "look-answered")

        // Close: the window goes.
        let close = element(app, "lookClose")
        if close.exists {
            close.tap()
            XCTAssertTrue(preview.waitForNonExistence(timeout: 5), "the camera window stayed after Close")
        }
    }

    func testHomeAuditPassesInDarkWithTheCameraWindowOpen() throws {
        let app = launch(["-AmikaSeedLite", "-AmikaScheme", "dark"])
        let open = element(app, "lookWithMeButton")
        XCTAssertTrue(open.waitForExistence(timeout: 30))
        try audit(app, "dark")
        XCTAssertTrue(reach(app, open))
        open.tap()
        XCTAssertTrue(element(app, "lookPreview").waitForExistence(timeout: 10))
        top(app)
        try audit(app, "dark-look-window")
    }

    // MARK: - Largest text size

    func testEverythingReachableAndNothingClippedAtTheLargestTextSize() {
        let app = launch(["-AmikaSeedLite", "-UIPreferredContentSizeCategoryName", Self.largest])
        let face = element(app, "amikaFace")
        XCTAssertTrue(face.waitForExistence(timeout: 30), "no face on Home")
        let window = app.windows.firstMatch.frame
        print("AUDIT-HOME-FACE-AX5 face=\(face.frame) window=\(window) heightShare=\(String(format: "%.3f", face.frame.height / max(1, window.height)))")
        auditClipped(app, at: "top")
        for id in ["amikaFace", "homeHerLine", "homeHisLine", "phoneTalkButton", "lookWithMeButton", "homeChatHistory", "homeInput"] {
            let item = element(app, id)
            let reached = reach(app, item)
            print("AUDIT-HOME-AX5 \(id) reached=\(reached) frame=\(item.frame)")
            XCTAssertTrue(reached, "\(id) not reachable at accessibilityXXXL")
            if id == "homeInput", reached {
                checkComposerHoldsPlaceholder(app, item)
                checkNoDrift(app, item)
            }
            if reached { auditClipped(app, at: id, anchor: item) }
        }
        let open = element(app, "lookWithMeButton")
        if reach(app, open) {
            open.tap()
            for id in ["lookPreview", "lookFromPreview", "lookFlipCamera", "lookClose"] {
                let item = element(app, id)
                XCTAssertTrue(item.waitForExistence(timeout: 5) && reach(app, item), "\(id) not reachable at accessibilityXXXL")
            }
            auditClipped(app, at: "look window")
        }
        shot(app, "ax5")
    }

    /// CI run 47385559777: at accessibilityXXXL the 'Message Amika' placeholder text was 125 pt tall in a 63 pt field
    /// whose top lay under the Demo Mode banner. The field holds its placeholder, and reach() leaves it below the banner.
    private func checkComposerHoldsPlaceholder(_ app: XCUIApplication, _ field: XCUIElement) {
        let band = visibleBand(app)
        let f = field.frame
        print("AUDIT-HOME-COMPOSER field=\(f) band=\(band)")
        XCTAssertGreaterThanOrEqual(f.minY, band.top - 1, "homeInput's top is under the Demo Mode banner")
        XCTAssertLessThanOrEqual(f.maxY, band.bottom + 1, "homeInput's bottom is under the tab bar")
        let texts = app.staticTexts.matching(NSPredicate(format: "label == %@", "Message Amika")).allElementsBoundByIndex
        for text in texts where text.exists {
            let t = text.frame
            guard t.intersects(f) else { continue }
            print("AUDIT-HOME-COMPOSER placeholder=\(t)")
            XCTAssertLessThanOrEqual(t.height, f.height + 1, "the placeholder (\(t.height) pt) is taller than its field (\(f.height) pt)")
        }
    }

    /// CI runs 47385559777 and 47417221050: homeInput's frame went from y 223 / 237 to y 1563 during the audit, the page
    /// back at its top. Does Home move by itself, with no audit running? (He would be thrown to the top while typing.)
    /// Ten seconds, the anchor's frame each second (AUDIT-HOME-DRIFT).
    private func checkNoDrift(_ app: XCUIApplication, _ anchor: XCUIElement) {
        let start = anchor.frame
        var widest: CGFloat = 0
        for second in 1...10 {
            Thread.sleep(forTimeInterval: 1)
            let now = anchor.exists ? anchor.frame : .zero
            widest = max(widest, abs(now.minY - start.minY))
            print("AUDIT-HOME-DRIFT t=\(second)s frame=\(now) start=\(start)")
        }
        XCTAssertLessThanOrEqual(widest, 2, "Home moved \(widest) pt by itself in 10 s with no audit running")
    }

    // MARK: - Which section holds the element-less clipped text

    /// Bisect: one launch per Home section hidden (AmikaCore HomeBisect, test-only), at accessibilityXXXL; reach
    /// homeInput (Chat history when the composer is hidden), run the text-clipped audit, print AUDIT-HOME-BISECT
    /// <section hidden> issues=<n> elementless=<n>. The section whose removal clears the element-less issue holds the
    /// text. Evidence: it fails only when Home cannot be reached; the clip itself fails
    /// testEverythingReachableAndNothingClippedAtTheLargestTextSize. Run 47437996197 found the Home chips this way.
    /// Opt-in (11 launches): skipped unless the test runner has AMIKA_HOME_BISECT=1 (xcodebuild passes
    /// TEST_RUNNER_AMIKA_HOME_BISECT=1 through as AMIKA_HOME_BISECT).
    func testBisectTheElementlessClippedTextAtTheLargestTextSize() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["AMIKA_HOME_BISECT"] == "1",
                          "opt-in: set TEST_RUNNER_AMIKA_HOME_BISECT=1 to bisect Home's sections")
        let sections = ["none", "banner", "header", "lines", "actions", "composer", "chips", "approvals", "sparks",
                        "helpers", "journal"]
        for section in sections {
            var arguments = ["-AmikaSeedLite", "-UIPreferredContentSizeCategoryName", Self.largest]
            if section != "none" { arguments += ["-AmikaHideHomeSection", section] }
            let app = launch(arguments)
            XCTAssertTrue(element(app, "amikaFace").waitForExistence(timeout: 30), "no face on Home (\(section) hidden)")
            let anchor = element(app, section == "composer" ? "homeChatHistory" : "homeInput")
            let reached = reach(app, anchor)
            XCTAssertTrue(reached, "anchor not reachable with \(section) hidden")
            AuditRules.settle(app, timeout: 5)
            let found = HomeCollected()
            do {
                try app.performAccessibilityAudit(for: .textClipped) { issue in
                    let element = issue.element
                    let elementless = element == nil || element?.frame == .zero
                    print("AUDIT-HOME-BISECT-ISSUE \(section) hidden: elementless=\(elementless) auditType=\(issue.auditType.rawValue) \(issue.compactDescription) | detail='\(issue.detailedDescription)' label='\(element?.label ?? "")' id='\(element?.identifier ?? "")' frame=\(element?.frame ?? .zero)")
                    found.items.append(element?.label ?? issue.compactDescription)
                    if elementless { found.elementlessCount += 1 }
                    return true
                }
            } catch {
                print("AUDIT-HOME-BISECT \(section) audit did not run: \(error)")
            }
            print("AUDIT-HOME-BISECT \(section) hidden reached=\(reached) anchor=\(anchor.exists ? anchor.frame : .zero) issues=\(found.items.count) elementless=\(found.elementlessCount)")
            app.terminate()
        }
    }

    // MARK: - Helpers

    /// Apple's text-clipped audit on what is on screen now; every issue fails (as DynamicTypeUITests). An issue with no
    /// element (run 47329011475: label '', frame zero, at homeInput) names nothing, so every text, field and button on
    /// screen is printed with its frame (AUDIT- lines: ci.yml's log grep keeps them) with a full-resolution screenshot
    /// ("fullres-", printed by ci.yml) to find the clipped text in.
    private func auditClipped(_ app: XCUIApplication, at place: String, anchor: XCUIElement? = nil) {
        AuditRules.settle(app, timeout: 5)
        // What the audit is about to see. Run 47352586384 showed the page had moved 1320 pt between reach() and the
        // on-screen dump taken after the audit, so the dump alone does not say what the audit saw: keep a screenshot
        // and the anchor's frame from just before, and print them when an issue names no element.
        let before = app.screenshot()
        let anchorBefore = anchor.map { $0.exists ? $0.frame : .zero } ?? .zero
        let screenBefore = onScreen(app)
        let clipped = HomeCollected()
        do {
            try app.performAccessibilityAudit(for: .textClipped) { issue in
                let element = issue.element
                print("AUDIT-DT-CLIPPED [Home] (\(place)) \(issue.compactDescription) | label='\(element?.label ?? "")' id='\(element?.identifier ?? "")' frame=\(element?.frame ?? .zero) auditType=\(issue.auditType.rawValue) detail='\(issue.detailedDescription)'")
                clipped.items.append(element?.label ?? issue.compactDescription)
                if element == nil || element?.frame == .zero { clipped.elementless = true }
                return true
            }
        } catch {
            XCTFail("Home: text-clipped audit could not run at accessibilityXXXL: \(error)")
        }
        if clipped.elementless {
            let anchorAfter = anchor.map { $0.exists ? $0.frame : .zero } ?? .zero
            print("AUDIT-HOME-MOVED (\(place)) anchor before the audit=\(anchorBefore) after=\(anchorAfter)")
            for line in screenBefore { print("AUDIT-HOME-BEFORE (\(place)) \(line)") }
            let shot = XCTAttachment(screenshot: before)
            shot.name = "fullres-home-ax5-\(place.replacingOccurrences(of: " ", with: "-").lowercased())-before"
            shot.lifetime = .keepAlways
            add(shot)
            describeScreen(app, at: place)
        }
        for text in clipped.items { XCTFail("Home: text clipped at accessibilityXXXL (\(place)): '\(text)'") }
    }

    /// Every text, field and button on screen with its frame, as lines.
    private func onScreen(_ app: XCUIApplication) -> [String] {
        let bar = app.tabBars.firstMatch
        var lines = ["tabBar exists=\(bar.exists) frame=\(bar.exists ? bar.frame : .zero)"]
        let items = app.staticTexts.allElementsBoundByIndex + app.textFields.allElementsBoundByIndex
            + app.textViews.allElementsBoundByIndex + app.buttons.allElementsBoundByIndex
        for item in items where item.exists {
            let f = item.frame
            lines.append("type=\(item.elementType.rawValue) label='\(item.label.prefix(60))' id='\(item.identifier)' frame=(\(Int(f.minX)), \(Int(f.minY)), \(Int(f.width)), \(Int(f.height)))")
        }
        return lines
    }

    /// Every text, field and button on screen with its frame, the tab bar's, and a full-resolution screenshot.
    private func describeScreen(_ app: XCUIApplication, at place: String) {
        let bar = app.tabBars.firstMatch
        print("AUDIT-HOME-ONSCREEN (\(place)) tabBar exists=\(bar.exists) frame=\(bar.exists ? bar.frame : .zero) window=\(app.windows.firstMatch.frame)")
        let items = app.staticTexts.allElementsBoundByIndex + app.textFields.allElementsBoundByIndex
            + app.textViews.allElementsBoundByIndex + app.buttons.allElementsBoundByIndex
        for item in items where item.exists {
            let f = item.frame
            print("AUDIT-HOME-ONSCREEN (\(place)) type=\(item.elementType.rawValue) label='\(item.label.prefix(60))' id='\(item.identifier)' frame=(\(Int(f.minX)), \(Int(f.minY)), \(Int(f.width)), \(Int(f.height))) hittable=\(item.isHittable)")
        }
        AuditRules.describeSystem(prefix: "AUDIT-HOME", screen: place)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "fullres-home-ax5-\(place.replacingOccurrences(of: " ", with: "-").lowercased())"
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// The full audit under the shared rules (AuditRules.swift), as PhoneWiringUITests' audit.
    private func audit(_ app: XCUIApplication, _ screen: String) throws {
        AuditRules.settle(app)
        try AuditRules.steadyAudit(app, prefix: "AUDIT", screen: "home-\(screen)", tabBar: AuditRules.tabBarFrame(app),
                                   in: self, evidence: "home-\(screen)")
    }
}

/// Issues collected inside the audit's handler (a class: the handler closure is `sending`, Swift 6).
private final class HomeCollected: @unchecked Sendable {
    var items: [String] = []
    var elementless = false
    var elementlessCount = 0
}
