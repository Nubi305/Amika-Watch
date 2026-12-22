// Runs on the macOS CI runner (.github/workflows/ci.yml, Compile's probe); not compiled in the Linux container.
import XCTest

/// crash-hunt step 3: her reply to a long message comes on screen. In release probe 50806131934 her second turn's line
/// was relayed (its stage log: relay-shown shown=true) but no line of hers came on screen after "long" (50718324397:
/// after "emoji-only"): Chat only started at the bottom and its list is lazy. Chat now follows each new line
/// (ChatView.follow). With no mind on the simulator her real turn answers in a few seconds ("I can't answer yet"),
/// so this runs the real text path (`-AmikaProbeRealTurn`, simulator only) quickly. Waits poll, bounded at 600 s.
final class ChatFollowsUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    /// The chat lines in the tree, top to bottom (Chat's list is lazy: a line off screen is not in it).
    private func lines(_ app: XCUIApplication) -> [String] {
        // .snapshot() is main-actor isolated (Xcode 26); XCTest runs this on the main thread (ReleaseProbeUITests' shape).
        MainActor.assumeIsolated { Self.linesOnMain(app) }
    }

    @MainActor
    private static func linesOnMain(_ app: XCUIApplication) -> [String] {
        guard let root = try? app.snapshot() else { return [] }
        var out: [String] = []
        var stack: [XCUIElementSnapshot] = [root]
        while let node = stack.popLast() {
            if node.identifier == "chatHerLine" || node.identifier == "chatHisLine" { out.append(node.identifier) }
            stack.append(contentsOf: node.children.reversed())
        }
        return out
    }

    private func send(_ app: XCUIApplication, _ text: String) {
        let input = element(app, "chatInput")
        XCTAssertTrue(input.waitForExistence(timeout: 60), "no chat field")
        input.tap()
        input.typeText(text)
        let send = element(app, "chatSend")
        XCTAssertTrue(send.waitForExistence(timeout: 30), "no Send")
        send.tap()
    }

    /// Polls until her line is the last chat line in the tree and Stop is gone, at most 600 s (R-97200).
    private func herLineIsLast(_ app: XCUIApplication) -> Bool {
        let started = Date()
        while Date().timeIntervalSince(started) < 600 {
            if !element(app, "chatStop").exists, lines(app).last == "chatHerLine" { return true }
            Thread.sleep(forTimeInterval: 0.5)
        }
        return false
    }

    func testHerReplyToALongMessageComesOnScreen() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaProbeRealTurn", "-AmikaUITestResetCaches"]
        app.launch()
        app.tabBars.buttons["Chat"].tap()
        send(app, "Hi Amika, how are you today?")
        XCTAssertTrue(herLineIsLast(app), "her reply to a short message is not on screen: \(lines(app))")
        send(app, String(repeating: "I had a long day at work and I want to tell you all about it, from the morning bus to the late meeting. ", count: 18))
        XCTAssertTrue(herLineIsLast(app), "her reply to a long message is not on screen: \(lines(app))")
        send(app, "😀🎉❤️👍🏽")
        XCTAssertTrue(herLineIsLast(app), "her reply to an emoji-only message is not on screen: \(lines(app))")
    }
}
