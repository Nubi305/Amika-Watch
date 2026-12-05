// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
// phone-ship: her mind's download card (Settings > Her Mind > Her mind on this iPhone), in a seeded state (-AmikaSeedMindDownload: a made-up 2.5 GB mind,
// no network), at the default text size and at the largest accessibility size. Its words say the size, that her mind
// stays on the phone, Wi-Fi unless the user allows cellular, and that until then her replies are "lite"; every control has a
// VoiceOver label; Apple's audit counts nothing on the card (AuditRules: only D-46 and the tab-bar rules are skipped).
import XCTest

final class MindDownloadUITests: XCTestCase {
    private static let largest = "UICTContentSizeCategoryAccessibilityXXXL"
    /// The card's elements in each state, by identifier.
    /// The ask is a text per paragraph (MindDownloadText.askParagraphs): as one it was 602 pt tall at the largest size,
    /// taller than the space between the bars, and the audit called it clipped (probe run 47550242118).
    private static let askWords = ["mindDownloadStatus"] + (1...4).map { "mindDownloadStatus.\($0)" }
    private static let askIDs = askWords + ["mindDownloadCellular", "mindDownloadStart", "modelsKeepOnDelete"]
    private static let progressIDs = ["mindDownloadStatus", "modelsKeepOnDelete"]

    override func setUp() {
        continueAfterFailure = true  // every state and size is reported
    }

    func testTheAskSaysSizeLicenceWiFiAndLiteAndPassesTheAudit() {
        for size in [nil, Self.largest] {
            let app = launch(state: "ask", size: size)
            let words = Self.askWords.map { reach(app, $0).label }.joined(separator: " ")
            for part in ["2.5 GB", "Apache-2.0", "stays on this iPhone", "Wi-Fi unless you allow cellular", "\"lite\""] {
                XCTAssertTrue(words.contains(part), "the ask must say '\(part)': \(words)")
            }
            XCTAssertTrue(reach(app, "mindDownloadCellular").exists, "cellular is the user's choice, off until they allow it")
            XCTAssertTrue(reach(app, "mindDownloadStart").label.contains("2.5 GB"), "the button names the size")
            audit(app, ids: Self.askIDs, prefix: "AUDIT-MIND-ASK-\(size == nil ? "default" : "ax")")
            app.terminate()
        }
    }

    func testTheProgressShowsOnTheCardAndPassesTheAudit() {
        for size in [nil, Self.largest] {
            let app = launch(state: "progress", size: size)
            let status = reach(app, "mindDownloadStatus")
            XCTAssertEqual(status.label, "Downloading her mind: 42% of 2.5 GB")
            audit(app, ids: Self.progressIDs, prefix: "AUDIT-MIND-PROGRESS-\(size == nil ? "default" : "ax")")
            app.terminate()
        }
    }

    private func launch(state: String, size: String?) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaSeedMindDownload", state]
            + (size.map { ["-UIPreferredContentSizeCategoryName", $0] } ?? [])
        app.launch()
        SettingsNav.open(.mind, in: app)
        // The card is on its own screen (probe run 47531554516: inline in Her Mind's six sections, the audit scrolled
        // the page and left the card under the top bars, and the swipes lost it at the largest size).
        let link = app.buttons["mindDownloadLink"].firstMatch
        for _ in 0..<8 where !(link.exists && link.isHittable) { app.swipeUp() }
        XCTAssertTrue(link.exists, "Her Mind must have the row that opens her mind's download")
        XCTAssertTrue(link.label.contains(state == "ask" ? "Ready to download (2.5 GB)" : "42% of 2.5 GB"),
                      "the row says where the download stands: \(link.label)")
        link.tap()
        XCTAssertTrue(app.navigationBars["Her mind on this iPhone"].waitForExistence(timeout: 5),
                      "the row opens the card's own screen")
        return app
    }

    /// Scrolls the card's screen until the element is on screen and clear of the top bars and the tab bar, looking
    /// below and then above: Apple's audit scrolls the page itself (run 47514814572), and an element under the
    /// navigation bar fails contrast there (probe run 47531554516: 'Read the licence' at y 66, 'Allow cellular' at 134).
    @discardableResult
    private func reach(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        let element = app.descendants(matching: .any)[id].firstMatch
        let started = Date()
        var swipes = 0
        for _ in 0..<8 where !clear(app, element) { app.swipeUp(); swipes += 1 }
        for _ in 0..<16 where !clear(app, element) { app.swipeDown(); swipes += 1 }
        for _ in 0..<2 where !clear(app, element) { app.swipeUp(); swipes += 1 }  // just under the tab bar on the way up
        // Probe run 47567043462 took 555 s from launch to the first audit and was stopped at 31 min: where it goes.
        print("AUDIT-MIND-TIME reach \(id): \(swipes) swipe(s), \(Int(Date().timeIntervalSince(started))) s")
        XCTAssertTrue(element.exists, "\(id) must be reachable on the card's screen")
        return element
    }

    /// On screen and clear of the top bars and the tab bar.
    private func clear(_ app: XCUIApplication, _ element: XCUIElement) -> Bool {
        guard element.exists && element.isHittable else { return false }
        let top = app.navigationBars.firstMatch.exists ? app.navigationBars.firstMatch.frame.maxY : 0
        let tabBar = AuditRules.tabBarFrame(app)
        let bottom = tabBar.isEmpty ? app.windows.firstMatch.frame.maxY : tabBar.minY
        // Taller than the space between the bars (the ask's words at the largest size, probe run 47545200417:
        // never 'clear', and the swipes ended with it out of the lazy list): its top below the bar is enough.
        if element.frame.height >= bottom - top { return element.frame.minY >= top }
        return element.frame.minY >= top && element.frame.maxY < bottom
    }

    /// Every control of the card has a VoiceOver label, and the audit counts nothing on it. The card is taller than
    /// the screen at the largest size, so it is audited at each of its elements in turn (each scrolled into view).
    private func audit(_ app: XCUIApplication, ids: [String], prefix: String) {
        let counted = Counted()  // a box: Swift 6 refuses an audit handler that changes a local var (F-build-75)
        // An audit covers every element clear of the bars when it runs: one audit per screen position, not one per
        // element (8 elements twice ran past the probe's 31-minute stop, run 47567043462).
        var covered = Set<String>()
        for id in ids where !covered.contains(id) {
            let started = Date()
            let element = reach(app, id)
            XCTAssertFalse(element.label.isEmpty, "\(id) has no VoiceOver label")
            AuditRules.settle(app)
            let tabBar = AuditRules.tabBarFrame(app)
            // What this audit covers: the elements clear of the bars as it starts (the audit scrolls the page itself).
            let now = ids.filter { clear(app, app.descendants(matching: .any)[$0].firstMatch) }
            let card = ids.map { app.descendants(matching: .any)[$0].firstMatch }.filter { $0.exists }.map { $0.frame }
            add(AuditRules.evidence(app, "mind-\(prefix)-\(id)"))
            do {
                try app.performAccessibilityAudit { issue in
                    guard let frame = issue.element?.frame, !frame.isEmpty else {
                        // No element to place: AuditRules measures every text on screen (D-167).
                        return AuditRules.handle(issue, prefix: prefix, screen: "phone settings mind", tabBar: tabBar)
                    }
                    guard card.contains(where: { $0.intersects(frame) }) else {
                        print("\(prefix) (not the card) \(issue.compactDescription) | label='\(issue.element?.label ?? "")'")
                        return true
                    }
                    if AuditRules.handle(issue, prefix: prefix, screen: "phone settings mind", tabBar: tabBar) { return true }
                    counted.items.append("\(issue.compactDescription) label='\(issue.element?.label ?? "")' id='\(issue.element?.identifier ?? "")'")
                    return true
                }
            } catch {
                counted.items.append("audit could not run: \(error)")
            }
            // An element-less issue: every text and button on screen with its frame, and a fullres shot (AuditRules).
            if let shot = AuditRules.describeElementless(app, prefix: prefix, screen: "phone settings mind") { add(shot) }
            covered.formUnion(now + [id])
            print("AUDIT-MIND-TIME audit at \(id): \(Int(Date().timeIntervalSince(started))) s, covered \(now)")
        }
        for issue in counted.items { XCTFail("\(prefix): \(issue)") }
    }

    private final class Counted: @unchecked Sendable {  // only touched on the test's thread
        var items: [String] = []
    }
}
