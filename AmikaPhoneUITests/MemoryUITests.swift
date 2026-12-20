// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// "What she remembers" (docs/briefs/memory-see.md) with a made-up memory of 12 facts (`-AmikaSeedMemory`,
/// AmikaCore MemoryScreenSeed): the screen lists all 12, Forget removes one and Undo within 10 s brings it back,
/// and Apple's accessibility audit passes on it in light and dark and at the largest text size.
final class MemoryUITests: XCTestCase {
    private func launch(scheme: String = "light", extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaSeedMemory", "-AmikaScheme", scheme] + extra
        app.launch()
        return app
    }

    private func screenshot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "phone-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// Settings > Privacy & Data > What she remembers (a pushed screen: scrolling back up cannot dismiss it).
    /// Where a slow test's time goes (the lead, after Compile 49045527626: the sheet tests took about 3 min each):
    /// one "TIMING" line per step, seconds since the last one.
    private var lap = Date()
    private func timing(_ step: String, _ function: String = #function) {
        print("MEASURE TIMING \(function) \(step) \(String(format: "%.1f", Date().timeIntervalSince(lap))) s")
        lap = Date()
    }

    private func openFromSettings(_ app: XCUIApplication) {
        SettingsNav.open(.privacy, in: app)
        let row = app.buttons["memorySettingsRow"].firstMatch
        for _ in 0..<4 where !(row.exists && row.isHittable) { app.swipeUp() }
        XCTAssertTrue(row.waitForExistence(timeout: 600), "no What she remembers row in Privacy & Data")
        row.tap()
        reachFirstFact(app)
    }

    /// The first fact, polled for up to 600 s (R-97200), with a swipe while it is not built: at accessibilityXXXL the
    /// screen's notes fill it and the list makes no fact row until it is scrolled to (ci-green, run 50477846239: the
    /// screen was open, its export note audited at y 818, and no `memoryFact` came within the old 10 s wait).
    private func reachFirstFact(_ app: XCUIApplication) {
        let first = facts(app).firstMatch
        let started = Date()
        var swipes = 0
        // No swipe while the screen is still coming in: at the default size the first fact is on it, and the other
        // tests read the list from its top.
        _ = first.waitForExistence(timeout: 15)
        while !first.exists, Date().timeIntervalSince(started) < 600 {
            if swipes < 12 { app.swipeUp(); swipes += 1 } else { _ = first.waitForExistence(timeout: 5) }
        }
        print("MEASURE MEMORY-FIRST-FACT after \(swipes) swipe(s), \(Int(Date().timeIntervalSince(started))) s")
        XCTAssertTrue(first.exists, "no fact on the memory screen")
    }

    private func openFromHome(_ app: XCUIApplication) {
        let open = app.buttons["memoryButton"]
        for _ in 0..<8 where !open.exists || !open.isHittable { app.swipeUp() }
        XCTAssertTrue(open.waitForExistence(timeout: 600), "no What she remembers button on Home")
        open.tap()
        reachFirstFact(app)
    }

    private func facts(_ app: XCUIApplication) -> XCUIElementQuery {
        app.descendants(matching: .any).matching(identifier: "memoryFact")
    }

    /// Every fact's label, scrolling down the list once (then back up).
    private func labels(_ app: XCUIApplication, scrollBack: Bool) -> Set<String> {
        var seen = Set<String>()
        var unchanged = 0
        for _ in 0..<12 {
            let before = seen.count
            for e in facts(app).allElementsBoundByIndex where e.exists && !e.label.isEmpty { seen.insert(e.label) }
            unchanged = seen.count == before ? unchanged + 1 : 0
            if unchanged >= 2 { break }
            app.swipeUp()
        }
        if scrollBack { for _ in 0..<8 { app.swipeDown() } }
        return seen
    }

    func testListsAllTwelveFromHome() {
        for scheme in ["light", "dark"] {
            let app = launch(scheme: scheme)
            openFromHome(app)
            screenshot(app, "memory-\(scheme)")
            XCTAssertTrue(app.staticTexts["Coming up"].firstMatch.waitForExistence(timeout: 600), "no Coming up heading first")
            let all = labels(app, scrollBack: false)
            XCTAssertEqual(all.count, 12, "facts listed: \(all.sorted())")
            app.terminate()
        }
    }

    func testForgetThenUndoWithinTenSeconds() {
        let app = launch()
        openFromSettings(app)
        let first = facts(app).firstMatch
        let label = first.label
        XCTAssertFalse(label.isEmpty)
        first.tap()
        let forget = app.buttons["memoryForget"].firstMatch
        XCTAssertTrue(forget.waitForExistence(timeout: 600), "no Forget on the fact's screen")
        forget.tap()
        var confirm = app.buttons["memoryForgetConfirm"].firstMatch
        if !confirm.waitForExistence(timeout: 5) {
            confirm = app.sheets.buttons["Forget"].firstMatch.exists ? app.sheets.buttons["Forget"].firstMatch
                : app.alerts.buttons["Forget"].firstMatch.exists ? app.alerts.buttons["Forget"].firstMatch
                : app.buttons.matching(NSPredicate(format: "label == 'Forget'")).element(boundBy: 0)
        }
        XCTAssertTrue(confirm.waitForExistence(timeout: 600), "no Forget confirm")
        let forgotAt = Date()
        confirm.tap()
        let undo = app.buttons["memoryUndo"].firstMatch
        XCTAssertTrue(undo.waitForExistence(timeout: 600), "no Undo after Forget")
        XCTAssertTrue(app.staticTexts["memoryAfterForget"].firstMatch.exists, "no line that she may still know it")
        let gone = facts(app).matching(NSPredicate(format: "label == %@", label)).firstMatch
        XCTAssertFalse(gone.exists, "the forgotten fact is still listed")
        screenshot(app, "memory-forgotten")
        XCTAssertLessThan(Date().timeIntervalSince(forgotAt), 10, "Undo was not reached within 10 s")
        undo.tap()
        XCTAssertTrue(facts(app).matching(NSPredicate(format: "label == %@", label)).firstMatch.waitForExistence(timeout: 600),
                      "Undo did not bring the fact back")
        XCTAssertFalse(app.buttons["memoryUndo"].exists)
        XCTAssertEqual(labels(app, scrollBack: false).count, 12)
    }

    func testForgetWithoutUndoStaysForgotten() {
        let app = launch()
        openFromSettings(app)
        let first = facts(app).firstMatch
        let label = first.label
        first.tap()
        let forget = app.buttons["memoryForget"].firstMatch
        XCTAssertTrue(forget.waitForExistence(timeout: 600))
        forget.tap()
        // the sheet is up at once with a progress row; the confirm comes once the plan is worked out
        _ = app.buttons["memoryForgetConfirm"].firstMatch.waitForExistence(timeout: 10)
        let confirm = app.buttons.matching(NSPredicate(format: "identifier == 'memoryForgetConfirm' OR label == 'Forget'"))
            .allElementsBoundByIndex.last { $0.exists && $0.isHittable }
        XCTAssertNotNil(confirm, "no Forget confirm")
        confirm?.tap()
        let undo = app.buttons["memoryUndo"].firstMatch
        XCTAssertTrue(undo.waitForExistence(timeout: 600))
        // The window passes: Undo goes, and the fact stays gone.
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: undo)
        XCTAssertEqual(XCTWaiter.wait(for: [gone], timeout: 20), .completed, "Undo still offered after its 10 s")
        // What is true after a Forget does not depend on the 10 s window (the lead, round 4d): the sentence stays.
        XCTAssertTrue(app.descendants(matching: .any)["memoryAfterForgetStays"].waitForExistence(timeout: 600),
                      "the after-Forget sentence went with the Undo window")
        XCTAssertFalse(facts(app).matching(NSPredicate(format: "label == %@", label)).firstMatch.exists)
        XCTAssertEqual(labels(app, scrollBack: false).count, 11)
    }

    func testMemoryAccessibilityAudit() throws {
        for scheme in ["light", "dark"] {
            let app = launch(scheme: scheme)
            openFromHome(app)
            // A sheet over the tab bar: the under-the-tab-bar rule (D-25) is off here, as for the Journal. Steady:
            // run again from where it began if the content moved under the audit (AuditRules.steadyAudit).
            try AuditRules.steadyAudit(app, prefix: "AUDIT", screen: "Memory-\(scheme)", tabBar: .zero, in: self)
            app.terminate()
        }
    }

    /// memory-time: "What she said she'd do" lists her promise, and a fact's screen says why she remembers it.
    func testWhatSheSaidSheWouldDoAndWhySheRemembers() throws {
        let app = launch(extra: ["-AmikaSeedPromise"])
        openFromSettings(app)
        let promise = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@",
                                                                             "how the radio repair goes")).firstMatch
        for _ in 0..<6 where !(promise.exists && promise.isHittable) { app.swipeUp() }
        XCTAssertTrue(promise.waitForExistence(timeout: 600), "her promise is not under What she said she'd do")
        screenshot(app, "memory-promises")
        for _ in 0..<8 { app.swipeDown() }
        let first = facts(app).firstMatch
        for _ in 0..<6 where !(first.exists && first.isHittable) { app.swipeUp() }
        first.tap()
        XCTAssertTrue(app.buttons["memoryForget"].firstMatch.waitForExistence(timeout: 600))
        let why = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Why she remembers this")).firstMatch
        for _ in 0..<4 where !why.exists { app.swipeUp() }
        XCTAssertTrue(why.waitForExistence(timeout: 600), "no Why she remembers this on the fact's screen")
        let since = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Since ")).firstMatch
        XCTAssertTrue(since.waitForExistence(timeout: 600), "no Since line under Why she remembers this")
        screenshot(app, "memory-why")
        AuditRules.settle(app)
        try app.performAccessibilityAudit { issue in
            AuditRules.handle(issue, prefix: "AUDIT", screen: "MemoryWhy", tabBar: AuditRules.tabBarFrame(app))
        }
    }

    func testMemoryFactScreenAccessibilityAudit() throws {
        let app = launch()
        openFromSettings(app)
        facts(app).firstMatch.tap()
        XCTAssertTrue(app.buttons["memoryForget"].firstMatch.waitForExistence(timeout: 600))
        AuditRules.settle(app)
        try app.performAccessibilityAudit { issue in
            AuditRules.handle(issue, prefix: "AUDIT", screen: "MemoryFact", tabBar: AuditRules.tabBarFrame(app))
        }
    }

    /// The confirm sheet (memory-see, the lead's 21:45 rule): every list it counts opens before the tap; Keep it
    /// leaves the fact; the audit passes on it in light and dark.
    func testForgetSheetShowsBeforeItRemoves() throws {
        lap = Date()
        for scheme in ["light", "dark"] {
            let app = launch(scheme: scheme)
            timing("\(scheme) launch")
            openFromSettings(app)
            timing("\(scheme) open memory")
            // the fact opened must still be listed after Keep it (counting the whole list cost ~25 s a scheme)
            let first = facts(app).firstMatch
            let name = first.label
            first.tap()
            let forget = app.buttons["memoryForget"].firstMatch
            XCTAssertTrue(forget.waitForExistence(timeout: 600))
            forget.tap()
            XCTAssertTrue(app.buttons["memoryForgetConfirm"].firstMatch.waitForExistence(timeout: 600), "no confirm sheet")
            timing("\(scheme) sheet up")
            for id in ["memoryForgetLines", "memoryForgetFacts", "memoryForgetStaying", "memoryForgetMaybeMore"] {
                let row = app.descendants(matching: .any).matching(identifier: id).firstMatch
                if row.exists { row.tap() }
            }
            // round 3: the sheet says how many things go and what Forget cannot promise
            XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "memoryForgetGoing").firstMatch.exists,
                          "the sheet does not say how many things go")
            let maybe = app.descendants(matching: .any).matching(identifier: "memoryForgetMaybeRow").firstMatch
            if maybe.exists { maybe.tap() }  // ticked; Keep it below still removes nothing
            AuditRules.settle(app)
            timing("\(scheme) lists opened, settled")
            screenshot(app, "memory-forget-sheet-\(scheme)")
            try app.performAccessibilityAudit { issue in
                AuditRules.handle(issue, prefix: "AUDIT", screen: "MemoryForgetSheet-\(scheme)", tabBar: .zero)
            }
            timing("\(scheme) audit")
            let keep = app.buttons["memoryForgetKeep"].firstMatch
            XCTAssertTrue(keep.exists, "no Keep it on the confirm")
            keep.tap()
            XCTAssertTrue(forget.waitForExistence(timeout: 600), "Keep it left the fact's screen")
            app.navigationBars.buttons.element(boundBy: 0).tap()
            XCTAssertTrue(facts(app).matching(NSPredicate(format: "label == %@", name)).firstMatch.waitForExistence(timeout: 600),
                          "Keep it removed the fact")
            timing("\(scheme) Keep it, count again")
            app.terminate()
            timing("\(scheme) terminate")
        }
    }

    /// MS-2: a Fix that changes more than the fact (a later line says the fern's old words) asks first; the sheet
    /// passes the audit in light and dark; Leave it changes nothing.
    func testFixSheetShowsBeforeItChanges() throws {
        lap = Date()
        for scheme in ["light", "dark"] {
            let app = launch(scheme: scheme)
            timing("\(scheme) launch")
            openFromSettings(app)
            timing("\(scheme) open memory")
            let fern = facts(app).matching(NSPredicate(format: "label CONTAINS %@", "Doris")).firstMatch
            for _ in 0..<6 where !(fern.exists && fern.isHittable) { app.swipeUp() }
            XCTAssertTrue(fern.waitForExistence(timeout: 600), "no fern on the memory screen")
            fern.tap()
            let field = app.descendants(matching: .any).matching(identifier: "memoryFixField").firstMatch
            XCTAssertTrue(field.waitForExistence(timeout: 600))
            // the field holds the fact's words: the cursor at their end, they are deleted, then the new ones typed
            field.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.9)).tap()
            field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 60))
            timing("\(scheme) find the fern, open it")
            field.typeText("He keeps a fern called Doris in the kitchen.")
            timing("\(scheme) type")
            app.buttons["memoryFixSave"].firstMatch.tap()
            XCTAssertTrue(app.buttons["memoryFixConfirm"].firstMatch.waitForExistence(timeout: 600), "no Fix confirm sheet")
            timing("\(scheme) sheet up")
            // the line that says the old words leads the second heading as its first group, unticked (the lead's
            // structural ruling)
            let group = app.descendants(matching: .any).matching(identifier: "memoryFixGroupRow").firstMatch
            XCTAssertTrue(group.exists, "the line that says the old words is not on the sheet")
            AuditRules.settle(app)
            screenshot(app, "memory-fix-sheet-\(scheme)")
            timing("\(scheme) settled")
            try app.performAccessibilityAudit { issue in
                AuditRules.handle(issue, prefix: "AUDIT", screen: "MemoryFixSheet-\(scheme)", tabBar: .zero)
            }
            timing("\(scheme) audit")
            let keep = app.buttons["memoryFixKeep"].firstMatch
            XCTAssertTrue(keep.exists, "no Leave it on the Fix confirm")
            keep.tap()
            XCTAssertTrue(field.waitForExistence(timeout: 600), "Leave it left the fact's screen")
            app.navigationBars.buttons.element(boundBy: 0).tap()
            XCTAssertTrue(facts(app).matching(NSPredicate(format: "label CONTAINS %@", "stairs")).firstMatch.waitForExistence(timeout: 600),
                          "Leave it changed the fact")
            timing("\(scheme) Leave it, check")
            app.terminate()
            timing("\(scheme) terminate")
        }
    }

    /// The first group (the lead's structural ruling): its one control ticks every row of it and unticks them again;
    /// the default tap leaves them, and the screen then says how many stayed and opens to them.
    func testFixGroupControlTicksAllAndDefaultLeavesThem() {
        let app = launch()
        openFromSettings(app)
        let fern = facts(app).matching(NSPredicate(format: "label CONTAINS %@", "Doris")).firstMatch
        for _ in 0..<6 where !(fern.exists && fern.isHittable) { app.swipeUp() }
        XCTAssertTrue(fern.waitForExistence(timeout: 600), "no fern on the memory screen")
        fern.tap()
        let field = app.descendants(matching: .any).matching(identifier: "memoryFixField").firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 600))
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.9)).tap()
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 60))
        field.typeText("He keeps a fern called Doris in the kitchen.")
        app.buttons["memoryFixSave"].firstMatch.tap()
        XCTAssertTrue(app.buttons["memoryFixConfirm"].firstMatch.waitForExistence(timeout: 600), "no Fix confirm sheet")
        let rows = app.descendants(matching: .any).matching(identifier: "memoryFixGroupRow")
        let all = app.buttons["memoryFixGroupTickAll"].firstMatch
        XCTAssertTrue(all.exists && rows.count > 0, "no first group with its control on the Fix sheet")
        XCTAssertTrue(rows.allElementsBoundByIndex.allSatisfy { !$0.isSelected }, "a first-group row starts ticked")
        all.tap()
        XCTAssertTrue(rows.allElementsBoundByIndex.allSatisfy { $0.isSelected }, "the control left a row of its group unticked")
        all.tap()
        XCTAssertTrue(rows.allElementsBoundByIndex.allSatisfy { !$0.isSelected }, "the control did not untick its group")
        let n = rows.count
        app.buttons["memoryFixConfirm"].firstMatch.tap()
        // the fact's screen closes by itself: on the list, the count of the group's lines that stayed opens to them
        let left = app.descendants(matching: .any).matching(identifier: "memoryGroupLeft").firstMatch
        XCTAssertTrue(left.waitForExistence(timeout: 600), "the screen does not say the group's lines stayed")
        XCTAssertTrue(left.label.hasPrefix("\(n) line"), "the count of lines that stayed is not the group's: \(left.label)")
        left.tap()
        screenshot(app, "memory-group-left")
    }

    func testMemoryAuditAtTheLargestTextSize() throws {
        let app = launch(extra: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        openFromSettings(app)
        AuditRules.settle(app)
        screenshot(app, "memory-xxxl")
        // Through the steady audit, as the light and dark audits above: Compile 50584727188 failed here on two
        // element-less issues whose element was gone by the audit, while the list moved under it after the swipe
        // that finds the first fact. A failure that holds still still fails by name.
        try AuditRules.steadyAudit(app, prefix: "AUDIT", screen: "Memory-XXXL", tabBar: AuditRules.tabBarFrame(app),
                                   in: self)
    }

    // MARK: "She learned"

    private func openCard(_ app: XCUIApplication) -> XCUIElementQuery {
        Tabs.open("Chat", in: app)
        let facts = app.descendants(matching: .any).matching(identifier: "learnedFact")
        let first = facts.firstMatch
        for _ in 0..<6 where !(first.exists && first.isHittable) { app.swipeUp() }
        if !first.waitForExistence(timeout: 10) {
            // what Chat held instead, for the log (run 47731640158 found no card)
            screenshot(app, "learned-card-missing")
            let texts = app.staticTexts.allElementsBoundByIndex.prefix(30).map { $0.label }
            XCTFail("no She learned card in Chat; Chat shows: \(texts)")
        }
        return facts
    }

    func testLearnedCardShowsBothAndForgetLeavesOne() {
        let app = launch(extra: ["-AmikaSeedLearnedCard"])
        let facts = openCard(app)
        XCTAssertEqual(facts.count, 2, "card facts: \(facts.allElementsBoundByIndex.map { $0.label })")
        screenshot(app, "learned-card")
        // Forget on the knees fact: one tap. Not the canoe fact: on the screen seed "I restore old radios…" may say it,
        // so its Forget opens the confirm sheet (Compile 49045527626; pinned in LearnedCardSeedTests).
        let forget = app.buttons.matching(NSPredicate(format: "identifier == 'learnedForget' AND label CONTAINS 'knees'")).firstMatch
        XCTAssertTrue(forget.exists)
        // F-ci-133: what the tap aimed at and what was there before and after
        print("MEASURE CARD-TAP before: frame \(forget.frame) hittable \(forget.isHittable) rows \(facts.allElementsBoundByIndex.map { $0.label })")
        forget.tap()
        XCTAssertFalse(app.sheets.firstMatch.exists, "the knees fact's Forget is one tap")
        _ = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "count == 1"), object: facts)], timeout: 5)
        print("MEASURE CARD-TAP after: rows \(facts.allElementsBoundByIndex.map { $0.label }) sheet confirm \(app.buttons["memoryForgetConfirm"].exists)")
        let one = NSPredicate(format: "count == 1")
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: one, object: facts)], timeout: 600), .completed,
                       "after Forget on one: \(facts.count)")
        // Keep on the other: the card goes, the fact stays in her memory
        app.buttons.matching(NSPredicate(format: "identifier == 'learnedKeep' AND label CONTAINS 'canoe'")).firstMatch.tap()
        XCTAssertFalse(app.descendants(matching: .any)["learnedCard"].waitForExistence(timeout: 2))
    }

    func testLearnedCardAccessibilityAudit() throws {
        // Run 49031857745 (821 s): the labels moved 26 pt and the 'Chat' title shrank 20 pt mid-audit (the large title
        // collapsing), "still moving after 2 attempts", and the dark contrast failure it named was taken mid-move. So the
        // card is first scrolled until the large title has collapsed, then contrast runs on its own, then every other
        // check (as EasySetupUITests and CrisisUITests), each through steadyAudit, which prints when the page moved.
        // No rule is widened. The whole test is bounded: each pass prints its seconds and the test fails over 300 s.
        let started = Date()
        let passes: [(String, XCUIAccessibilityAuditType)] = [("contrast", .contrast),
                                                              ("other", XCUIAccessibilityAuditType.all.subtracting(.contrast))]
        for scheme in ["light", "dark"] {
            let app = launch(scheme: scheme, extra: ["-AmikaSeedLearnedCard"])
            let facts = openCard(app)
            collapseTitle(app, keeping: facts.firstMatch)
            for (pass, types) in passes {
                let passStarted = Date()
                try AuditRules.steadyAudit(app, for: types, prefix: "AUDIT", screen: "LearnedCard-\(scheme)-\(pass)",
                                           tabBar: AuditRules.tabBarFrame(app), in: self)
                print("AUDIT-TIME [LearnedCard-\(scheme)-\(pass)] \(Int(Date().timeIntervalSince(passStarted).rounded())) s")
            }
            app.terminate()
        }
        let seconds = Date().timeIntervalSince(started)
        XCTAssertLessThan(seconds, 300, "the learned-card audit took \(Int(seconds)) s")
    }

    /// Scrolls Chat a short way so its large title collapses before an audit, and back if that took the card off screen.
    private func collapseTitle(_ app: XCUIApplication, keeping element: XCUIElement) {
        let bar = app.navigationBars.firstMatch
        let tall = bar.exists ? bar.frame.height : 0
        if element.exists && element.isHittable {
            let start = element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -80)))
        }
        AuditRules.settle(app)
        if !(element.exists && element.isHittable) { app.swipeUp(); AuditRules.settle(app) }
        print("AUDIT-TITLE [LearnedCard] bar height \(Int(tall)) -> \(bar.exists ? Int(bar.frame.height) : 0) pt; card hittable: \(element.exists && element.isHittable)")
    }
}
