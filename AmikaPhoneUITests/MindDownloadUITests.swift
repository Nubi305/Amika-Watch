// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
// phone-ship: her mind's download card (Settings > Her Mind > Her mind on this iPhone), in a seeded state (-AmikaSeedMindDownload: a made-up 2.5 GB mind,
// no network), at the default text size and at the largest accessibility size. Its words say the size, that her mind
// stays on the phone, Wi-Fi unless the user allows cellular, and that until then her replies are "lite"; every control has a
// VoiceOver label; Apple's audit counts nothing on the card (AuditRules: only D-46 and the tab-bar rules are skipped).
import XCTest
import AmikaCore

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

    /// bar-fix: a download iOS would not run says so and offers Try again; the card said "Downloading" for good.
    func testADownloadTheSystemRefusesSaysSoAndOffersTryAgain() {
        let app = launch(state: "refused", size: nil)
        reach(app, "mindDownloadStart").tap()
        let again = app.buttons["Try again"].firstMatch
        XCTAssertTrue(again.waitForExistence(timeout: 600), "Try again")  // ends on the event (R-97200)
        XCTAssertEqual(reach(app, "mindDownloadStatus").label, SetupMind.failedLine(.refused, shortBy: nil))
        XCTAssertFalse(app.buttons["Resume"].exists, "nothing is paused")
        app.terminate()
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
        Reach.element(link, in: app)  // both ways: swipes up lost rows at the largest size (nightly 49032989540)
        XCTAssertTrue(link.exists, "Her Mind must have the row that opens her mind's download")
        XCTAssertTrue(link.label.contains(state != "progress" ? "Ready to download (2.5 GB)" : "42% of 2.5 GB"),
                      "the row says where the download stands: \(link.label)")
        link.tap()
        XCTAssertTrue(app.navigationBars["Her mind on this iPhone"].waitForExistence(timeout: 600),  // ends on the event (F-ci-113)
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
        // Drags of 200 pt, less than the band between the bars: a swipe moved a short paragraph from below the band
        // to above it in one go at the largest size, and 26 swipes never found it (probe run 47575364050).
        for _ in 0..<12 where !clear(app, id) { drag(app, by: -200); swipes += 1 }
        for _ in 0..<24 where !clear(app, id) { drag(app, by: 200); swipes += 1 }
        // Probe run 47567043462 took 555 s from launch to the first audit and was stopped at 31 min: where it goes.
        print("AUDIT-MIND-TIME reach \(id): \(swipes) swipe(s), \(Int(Date().timeIntervalSince(started))) s")
        XCTAssertTrue(element.exists, "\(id) must be reachable on the card's screen")
        return element
    }

    /// On screen and clear of the top bars and the tab bar, read from one snapshot: element by element, each check
    /// took 60 to 80 s on the runner (probe run 47575364050, AUDIT-MIND-TIME, with no swipe at all).
    private func clear(_ app: XCUIApplication, _ id: String) -> Bool {
        guard let (frame, top, bottom) = MainActor.assumeIsolated({ Self.placeOnMain(app, id) }) else { return false }
        // Taller than the space between the bars (the ask's words at the largest size, probe run 47545200417:
        // never 'clear', and the swipes ended with it out of the lazy list): its top below the bar is enough.
        if frame.height >= bottom - top { return frame.minY >= top && frame.minY < bottom }
        return frame.minY >= top && frame.maxY < bottom
    }

    /// The element's frame, the top bar's foot and the tab bar's top (the window's foot without one), or nil when the
    /// element is not loaded.
    @MainActor
    private static func placeOnMain(_ app: XCUIApplication, _ id: String) -> (CGRect, CGFloat, CGFloat)? {
        guard let root = try? app.snapshot() else { return nil }
        var frame: CGRect?
        var top: CGFloat = 0
        var tabTop: CGFloat?
        var stack = [root]
        while let node = stack.popLast() {
            if frame == nil, node.identifier == id, !node.frame.isEmpty { frame = node.frame }
            if node.elementType == .navigationBar, top == 0 { top = node.frame.maxY }
            if node.elementType == .tabBar, !node.frame.isEmpty { tabTop = node.frame.minY }
            stack.append(contentsOf: node.children)
        }
        guard let frame else { return nil }
        return (frame, top, tabTop ?? root.frame.maxY)
    }

    /// Drags the list by dy points (negative: content up), in the left margin, 12 pt more for touch slop (run
    /// 47538123209).
    private func drag(_ app: XCUIApplication, by dy: CGFloat) {
        let window = app.windows.firstMatch.frame
        let y = dy < 0 ? window.maxY - 150 : window.midY - 100
        let start = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 8, dy: y))
        // Slow, with a hold at the end: a fast drag flung the list on past the element, 36 drags and no stop on it
        // (probe run 47582191431, mindDownloadStatus.2 and mindDownloadCellular at the largest size).
        start.press(forDuration: 0.2, thenDragTo: start.withOffset(CGVector(dx: 0, dy: dy + (dy < 0 ? -12 : 12))),
                    withVelocity: .slow, thenHoldForDuration: 0.5)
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
            let now = ids.filter { clear(app, $0) }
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
