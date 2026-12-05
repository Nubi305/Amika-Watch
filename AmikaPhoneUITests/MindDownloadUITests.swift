// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
// phone-ship: her mind's download card in Settings, in a seeded state (-AmikaSeedMindDownload: a made-up 2.5 GB mind,
// no network), at the default text size and at the largest accessibility size. Its words say the size, that her mind
// stays on the phone, Wi-Fi unless the user allows cellular, and that until then her replies are "lite"; every control has a
// VoiceOver label; Apple's audit counts nothing on the card (AuditRules: only D-46 and the tab-bar rules are skipped).
import XCTest

final class MindDownloadUITests: XCTestCase {
    private static let largest = "UICTContentSizeCategoryAccessibilityXXXL"
    /// The card's elements in each state, by identifier.
    private static let askIDs = ["mindDownloadStatus", "mindDownloadCellular", "mindDownloadStart", "modelsKeepOnDelete"]
    private static let progressIDs = ["mindDownloadStatus", "modelsKeepOnDelete"]

    override func setUp() {
        continueAfterFailure = true  // every state and size is reported
    }

    func testTheAskSaysSizeLicenceWiFiAndLiteAndPassesTheAudit() {
        for size in [nil, Self.largest] {
            let app = launch(state: "ask", size: size)
            let status = reach(app, "mindDownloadStatus")
            let words = status.label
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
        return app
    }

    /// Scrolls Settings until the element is on screen and clear of the tab bar.
    @discardableResult
    private func reach(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        let element = app.descendants(matching: .any)[id].firstMatch
        for _ in 0..<16 where !(element.exists && element.isHittable && element.frame.maxY < AuditRules.tabBarFrame(app).minY) {
            app.swipeUp()
        }
        XCTAssertTrue(element.exists, "\(id) must be reachable in Settings")
        return element
    }

    /// Every control of the card has a VoiceOver label, and the audit counts nothing on it. The card is taller than
    /// the screen at the largest size, so it is audited at each of its elements in turn (each scrolled into view).
    private func audit(_ app: XCUIApplication, ids: [String], prefix: String) {
        let counted = Counted()  // a box: Swift 6 refuses an audit handler that changes a local var (F-build-75)
        for id in ids {
            let element = reach(app, id)
            XCTAssertFalse(element.label.isEmpty, "\(id) has no VoiceOver label")
            AuditRules.settle(app)
            let tabBar = AuditRules.tabBarFrame(app)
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
        }
        for issue in counted.items { XCTFail("\(prefix): \(issue)") }
    }

    private final class Counted: @unchecked Sendable {  // only touched on the test's thread
        var items: [String] = []
    }
}
