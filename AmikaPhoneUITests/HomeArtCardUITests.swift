// Runs on the macOS CI runner (Compile's probe); not compiled in the Linux container.
import XCTest

/// No art pack (docs/briefs/alive-phone.md, step 5; ArtCard): Home shows "Bring her to life: import her art" with its
/// steps, once; Not Now ends it for good; with a pack kept it never shows; in care it never shows. She wanders with
/// the placeholder glow all the while. Made-up art only (`-AmikaUITestFullBodyPack`, never her private pack, D-009); the
/// hour is fixed (R-024). `-AmikaArtCard` lets the card show under `-AmikaUITest`.
final class HomeArtCardUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// `fresh`: the card's "done" mark starts cleared and no pack is kept (launch arguments, so a run before this one
    /// does not count).
    private func launch(_ extra: [String] = [], fresh: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaArtCard", "-AmikaWander", "-AmikaPetState", "idle", "-AmikaHour", "14"]
            + (fresh ? ["-amika.artCard.done", "NO"] : [])
            // No pack an earlier test kept on this simulator (the made-up one), unless this launch installs it.
            + (fresh && !extra.contains("-AmikaUITestFullBodyPack") ? ["-AmikaUITestNoPack"] : []) + extra
        app.launch()
        return app
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    /// Polls until `element` is gone, bounded at 600 s.
    private func waitGone(_ element: XCUIElement) -> Bool {
        let started = Date()
        while element.exists && Date().timeIntervalSince(started) < 600 { Thread.sleep(forTimeInterval: 0.2) }
        return !element.exists
    }

    func testTheCardShowsWithoutAPackOnceAndNotNowEndsIt() throws {
        let app = launch(fresh: true)
        let card = element(app, "artCard")
        XCTAssertTrue(card.waitForExistence(timeout: 60), "no art card on Home without a pack")
        XCTAssertTrue(app.staticTexts["Bring her to life: import her art"].exists, "the card's title")
        let steps = element(app, "artCardSteps")
        XCTAssertTrue(steps.label.contains("1.") && steps.label.contains("3."), "the steps: \(steps.label)")
        XCTAssertTrue(element(app, "artCardImport").isHittable, "Import Her Art on the card")
        // Steal #18: the card names the states a pack fills.
        let states = element(app, "artCardStates")
        XCTAssertTrue(states.exists && states.label.contains("walk"), "the pack's states: \(states.label)")
        // She lives as the placeholder glow under the card: the wander probe is there.
        XCTAssertTrue(element(app, "homeWanderProbe").waitForExistence(timeout: 60), "no wander under the card")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "home-art-card"
        shot.lifetime = .keepAlways
        add(shot)
        element(app, "artCardDismiss").tap()
        XCTAssertTrue(waitGone(card), "Not Now did not dismiss the card")
        app.terminate()
        // Once: the next launch (the mark kept) shows no card.
        let again = launch(fresh: false)
        XCTAssertTrue(element(again, "amikaFace").waitForExistence(timeout: 60), "no figure on Home")
        XCTAssertFalse(element(again, "artCard").exists, "the card came back after Not Now")
    }

    /// Review-64: Apple's accessibility audit with the card on Home, at the default size and at the largest
    /// accessibility size (AX5): its title, steps and buttons fit, read and are reachable (AuditRules' shared rules).
    func testTheCardPassesTheAccessibilityAudit() throws {
        try auditCard([], prefix: "AUDIT-ARTCARD")
    }

    func testTheCardPassesTheAccessibilityAuditAtTheLargestSize() throws {
        try auditCard(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"],
                      prefix: "AUDIT-ARTCARD-XXXL")
    }

    private func auditCard(_ extra: [String], prefix: String) throws {
        let app = launch(extra, fresh: true)
        let card = element(app, "artCard")
        XCTAssertTrue(card.waitForExistence(timeout: 60), "no art card on Home without a pack")
        // At AX5 the card may run below the fold: its Import and Not Now are scrolled to, never cut off.
        let dismiss = element(app, "artCardDismiss")
        var swipes = 0
        while !dismiss.isHittable && swipes < 6 { app.swipeUp(); swipes += 1 }
        XCTAssertTrue(dismiss.isHittable, "Not Now out of reach at this size")
        XCTAssertTrue(element(app, "artCardImport").exists, "Import Her Art on the card")
        try AuditRules.steadyAudit(app, prefix: prefix, screen: "home-art-card", tabBar: AuditRules.tabBarFrame(app), in: self)
    }

    func testNoCardWithAPackOrInCare() throws {
        let pack = launch(["-AmikaUITestFullBodyPack", "-amika.fullBody.enabled", "YES"], fresh: true)
        XCTAssertTrue(element(pack, "amikaFace").waitForExistence(timeout: 60), "no figure on Home")
        // The stand-in pack installs as Home appears: poll until the card is gone, bounded at 600 s.
        XCTAssertTrue(waitGone(element(pack, "artCard")), "the card shows with a pack kept")
        pack.terminate()
        let care = launch(["-AmikaUITestCare"], fresh: true)
        XCTAssertTrue(element(care, "amikaFace").waitForExistence(timeout: 60), "no figure on Home")
        XCTAssertFalse(element(care, "artCard").exists, "the card shows in care")
    }
}
