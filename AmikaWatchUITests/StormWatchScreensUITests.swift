// Runs on the macOS runner (.github/workflows/stability.yml, job release-screens); not compiled in the Linux container.
import XCTest

/// release-gate (docs/briefs/release-gate.md, step 2): the Watch app's Home and Talk, from the Release app with no test
/// switch, one picture each (StormScreensUITests is the iPhone's).
/// Every wait polls for its event; all of them share 300 s (within R-97200's 600). watchOS's own alert (notifications, on
/// a first launch) is answered on the way: run 50974316515 waited 600 s behind it and took its picture for her Home.
final class StormWatchScreensUITests: XCTestCase {
    private var deadline = Date.distantFuture
    private var carousel: XCUIApplication { XCUIApplication(bundleIdentifier: "com.apple.Carousel") }
    private var pass: String { ProcessInfo.processInfo.environment["STORM_SCREENS"] ?? "" }

    override func setUpWithError() throws {
        continueAfterFailure = true
        guard !pass.isEmpty else { throw XCTSkip("only the release-screens job runs this (STORM_SCREENS)") }
        deadline = Date().addingTimeInterval(300)
    }

    /// `within`: at most this much of the time all the waits share, so that one surface leaves some for the next.
    private func poll(within seconds: TimeInterval = 300, until done: () -> Bool) -> Bool {
        let last = min(deadline, Date().addingTimeInterval(seconds))
        while Date() < last {
            answerAlert()
            if done() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        }
        return false
    }

    private var alertTaps: [String: Int] = [:]  // per alert (its words and buttons), how often it was answered

    /// The alert's words and its buttons' names, on one line.
    private func words(of alert: XCUIElement) -> (words: String, buttons: [String]) {
        let said = ([alert.label] + alert.staticTexts.allElementsBoundByIndex.prefix(4).map { $0.label }).joined(separator: " / ")
        return (String(said.prefix(160)).replacingOccurrences(of: "\n", with: " ").replacingOccurrences(of: "\"", with: "'"),
                alert.buttons.allElementsBoundByIndex.map { String($0.label.prefix(30)) })
    }

    /// As StormWatchBarUITests answers it, and printed the first time: run 51317083583 answered fifteen in one pass and its
    /// log never said which. One that stays gets its other buttons in turn, each twice at most, and is then left alone.
    private func answerAlert() {
        let alert = carousel.alerts.firstMatch
        guard alert.exists else { return }
        let buttons = alert.buttons.allElementsBoundByIndex.filter { $0.exists }
        let (said, names) = words(of: alert)
        let key = said + names.joined(separator: "|")
        let taps = alertTaps[key, default: 0]
        alertTaps[key] = taps + 1
        if taps == 0 { print("STORM-ALERT watch-screens pass=\(pass) words=\"\(said)\" buttons=\(names)") }
        guard !buttons.isEmpty, taps < buttons.count * 2, names.count == buttons.count else {
            if taps == buttons.count * 2 { print("STORM-ALERT watch-screens pass=\(pass) stays after \(taps) taps; left alone") }
            return
        }
        // Allow or OK first, else the last button (watchOS puts the one that goes on there); then the others.
        let start = ["Allow", "OK"].compactMap { names.firstIndex(of: $0) }.first ?? buttons.count - 1
        let choice = (start + taps) % buttons.count
        buttons[choice].tap()
        print("SCREENS-WATCH alert answered with \"\(names[choice])\"")
    }

    private func missed(_ surface: String, _ reason: String) {
        print("SCREENS-NOT-MEASURED surface=\(surface) device=watch pass=\(pass) reason=\(reason)")
        XCTFail("\(surface): \(reason)")
    }

    /// The picture, once `anchor` can be tapped: nothing of the system's is over it. When it never can, the picture is
    /// taken all the same, under another name so that it does not count, and the reason says which it was: an alert, with
    /// its words, or an anchor that is not in reach with no alert there (run 51317083583 called both an alert).
    private func keep(_ app: XCUIApplication, _ surface: String, clear anchor: XCUIElement) {
        RunLoop.current.run(until: Date().addingTimeInterval(3))  // pacing: a transition ends before the picture
        let alert = carousel.alerts.firstMatch
        var name = surface
        if !poll(within: 90, until: { !alert.exists && anchor.exists && anchor.isHittable }) {
            name = "unclear-\(surface)"
            if alert.exists {
                missed(surface, "covered-by-an-alert alert=\"\(words(of: alert).words)\"")
            } else {
                missed(surface, "anchor-not-hittable anchor-exists=\(anchor.exists) app-state=\(app.state.rawValue)")
            }
        }
        let shot = app.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = "screen-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
        // For the job to print at once (storm_screens.py follow); failing that it is printed from the attachment.
        if let folder = ProcessInfo.processInfo.environment["STORM_SHOTS"], !folder.isEmpty {
            try? shot.pngRepresentation.write(to: URL(fileURLWithPath: folder).appendingPathComponent("screen-\(name).png"), options: .atomic)
        }
        print("SCREENS-TAKEN surface=\(name)")
    }

    func testHomeAndTalk() {
        let app = XCUIApplication()
        app.launch()
        // Her stage, on Home's first screen: "Tap to Talk" is under the fold, so it says nothing of what covers Home.
        let stage = app.descendants(matching: .any)["holdToTalkArea"].firstMatch
        let fromHome = app.buttons["Talk, double-tap to talk to Amika"].firstMatch
        let talk = app.buttons["talkButton"].firstMatch
        guard poll(until: { stage.exists || fromHome.exists || talk.exists }) else {
            missed("watch-home", "home-did-not-open")
            return missed("watch-talk", "home-did-not-open")
        }
        keep(app, "watch-home", clear: stage)
        // "Tap to Talk" is under her stage, below the fold: it is scrolled to with the Crown and tapped again every 15 s
        // until Talk is there, as StormWatchBarUITests does. Run 51317083583 waited 300 s for it to come into reach by
        // itself, twice, while the bar's own walk on the same app scrolled to it and opened Talk.
        var tried: Date?
        var taps = 0
        let open = poll(until: {
            if talk.exists { return true }
            if carousel.alerts.firstMatch.exists { return false }  // the Crown moves nothing under an alert
            if let tried, Date().timeIntervalSince(tried) < 15 { return false }
            guard fromHome.exists else { return false }
            let reached = CrownScroll.reach(fromHome)
            if reached { fromHome.tap() }
            taps += reached ? 1 : 0
            tried = Date()
            print("SCREENS-WATCH pass=\(pass) home talk \(reached ? "tap \(taps)" : "not in reach")")
            return false
        })
        guard open else { return missed("watch-talk", taps > 0 ? "talk-did-not-open" : "no-talk-on-home") }
        keep(app, "watch-talk", clear: talk)
    }
}
