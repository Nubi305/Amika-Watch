// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
// Crisis care (D-31, docs/CRISIS.md): a made-up flagged reply is seeded (no Bridge, no guard model); the card must
// show beside her reply in Chat with its call button, and pass Apple's accessibility audit.
import XCTest

final class CrisisUITests: XCTestCase {
    func testCrisisCardShowsBesideHerReplyAndPassesTheAudit() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaSeedCrisis"]
        app.launch()
        app.tabBars.buttons["Chat"].tap()
        XCTAssertTrue(app.staticTexts["I'm glad you told me. I'm here with you."].waitForExistence(timeout: 5), "her reply")
        let card = app.descendants(matching: .any)["crisisCard"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5), "the crisis card must show beside her reply")
        let call = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ OR label BEGINSWITH %@", "crisisRow-", "Call ")).firstMatch
        XCTAssertTrue(call.waitForExistence(timeout: 5), "the card must offer a number to call")
        XCTAssertGreaterThanOrEqual(call.frame.height, 44, "tap target")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "phone-chat-crisis-card"
        shot.lifetime = .keepAlways
        add(shot)
        // Her reply and the card are judged here (auditReplyAndCard): only D-46 is skipped, and logged (CI run
        // 46941263767 failed on D-46 alone). The rest of the Chat screen belongs to the design audit (DesignUITests),
        // so its issues are printed but not counted.
        // Settled first, as every other audit: auditing as soon as the card appeared measured her reply and the
        // card's title mid-transition, "Contrast failed" (CI run 47009983251).
        AuditRules.settle(app)
        let counted = auditReplyAndCard(app, card: card, prefix: "AUDIT-CRISIS")
        for issue in counted { XCTFail("crisis reply or card: \(issue)") }
    }

    /// Seeded check (D-76): with -AmikaUITestLowContrastProbe the card shows one line in a colour that fails contrast
    /// on purpose (debug builds only). The same judging as above must count it, so the card's own failures still fail.
    func testALowContrastLineInTheCardIsCounted() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaSeedCrisis", "-AmikaUITestLowContrastProbe"]
        app.launch()
        app.tabBars.buttons["Chat"].tap()
        let card = app.descendants(matching: .any)["crisisCard"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5), "the crisis card must show beside her reply")
        XCTAssertTrue(app.staticTexts["crisisContrastProbe"].waitForExistence(timeout: 5), "the probe line must show")
        AuditRules.settle(app)
        let counted = auditReplyAndCard(app, card: card, prefix: "AUDIT-CRISIS-PROBE")
        XCTAssertTrue(counted.contains { $0.contains("crisisContrastProbe") },
                      "the probe's failed contrast was not counted: \(counted)")
    }

    /// Her reply is the most important text in the app, so it is judged with the card, every issue on either counted
    /// (the lead's decision, 2026-12-03). Chat opens at its end, which put her reply and the card's top under the
    /// navigation bar and the Demo Mode banner, where the audit measured them against the bars ("Contrast failed",
    /// CI run 47040633621). So the conversation is first pulled down, with a slow drag from the left margin (no fling,
    /// not on a Call button), until her reply is clear of the bars. Returns the counted issues (also printed).
    private func auditReplyAndCard(_ app: XCUIApplication, card: XCUIElement, prefix: String) -> [String] {
        let reply = app.staticTexts["I'm glad you told me. I'm here with you."].firstMatch
        let banner = app.descendants(matching: .any)["demoModeBanner"].firstMatch
        let nav = app.navigationBars.firstMatch
        let topEdge = max(nav.exists ? nav.frame.maxY : 0, banner.exists ? banner.frame.maxY : 0)
        for _ in 0..<4 where reply.frame.minY < topEdge + 8 {
            let gap = topEdge + 12 - reply.frame.minY
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0)).withOffset(CGVector(dx: 10, dy: topEdge + 40))
            start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: 0, dy: gap)))
            Thread.sleep(forTimeInterval: 0.8)
        }
        AuditRules.settle(app)
        let replyFrame = reply.frame.insetBy(dx: -2, dy: -2)
        let cardFrame = card.frame.insetBy(dx: -1, dy: -1)
        print("\(prefix)-FRAMES top=\(topEdge) reply=\(reply.frame) card=\(card.frame) clear=\(reply.frame.minY >= topEdge)")
        let counted = Counted()
        let tabBar = AuditRules.tabBarFrame(app)
        do {
            try app.performAccessibilityAudit { issue in
                let frame = issue.element?.frame
                let judged = frame.map { replyFrame.intersects($0) || cardFrame.intersects($0) } ?? true
                guard judged else {
                    // Chat's other content belongs to the design audit (DesignUITests): printed, not counted.
                    _ = AuditRules.handle(issue, prefix: "\(prefix) (not her reply or the card)", screen: "phone chat", tabBar: tabBar)
                    return true
                }
                // Only D-46 (partially unsupported Dynamic Type) is skipped here; contrast counts wherever it sits.
                if AuditRules.handle(issue, prefix: prefix, screen: "phone chat", tabBar: .zero) { return true }
                counted.items.append("\(issue.compactDescription) label='\(issue.element?.label ?? "")' id='\(issue.element?.identifier ?? "")'")
                return true
            }
        } catch {
            counted.items.append("audit could not run: \(error)")
        }
        return counted.items
    }

    private final class Counted: @unchecked Sendable {  // only touched on the test's thread
        var items: [String] = []
    }

    func testSettingsHasTheCrisisSupportRows() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"]
        app.launch()
        app.tabBars.buttons["Settings"].tap()
        let toggle = app.switches["crisisCardToggle"]
        for _ in 0..<8 where !toggle.exists { app.swipeUp() }
        XCTAssertTrue(toggle.exists, "Settings must have the crisis card switch")
        XCTAssertEqual(toggle.value as? String, "1", "the card is on by default")
        XCTAssertTrue(app.buttons["crisisCountryPicker"].exists || app.otherElements["crisisCountryPicker"].exists
                      || app.staticTexts["Helpline country"].exists, "Settings must let the user choose the country")
    }
}
